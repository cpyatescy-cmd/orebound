extends Node
## Persistent debug log and crash detector. The engine logger captures runtime
## errors; a small session heartbeat is written every couple of seconds so a
## hard crash still leaves useful state for the next launch.

const CrashLoggerScript := preload("res://scripts/services/game_crash_logger.gd")

var log_path := "user://logs/orebound_debug.log"
var session_path := "user://logs/orebound_session.json"
var started_at := ""
var _started_ms := 0
var _heartbeat_timer := 0.0
var _heartbeat_count := 0
var _clean := false
var _logger: Variant
var _writing_session := false
var previous_session: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started_ms = Time.get_ticks_msec()
	started_at = Time.get_datetime_string_from_system()
	_ensure_log_dir()
	_logger = CrashLoggerScript.new()
	_logger.path = log_path
	OS.add_logger(_logger)
	get_tree().root.close_requested.connect(_on_window_close_requested)
	_report_previous_session()
	_clean = false
	_write_session()
	print("[DEBUG] debug log: %s" % ProjectSettings.globalize_path(log_path))
	log_debug("Session started", "platform=%s version=%s debug=%s pid=%d" % [
		OS.get_name(), String(Engine.get_version_info().get("string", "")),
		str(OS.is_debug_build()), OS.get_process_id(),
	])


func _process(delta: float) -> void:
	_heartbeat_timer -= delta
	if _heartbeat_timer > 0.0:
		return
	_heartbeat_timer = 2.0
	heartbeat()


func heartbeat() -> void:
	_heartbeat_count += 1
	_write_session()


func snapshot() -> Dictionary:
	var state := {
		"time": Time.get_datetime_string_from_system(),
		"uptime_seconds": int((Time.get_ticks_msec() - _started_ms) / 1000.0),
		"scene": "",
		"system": "",
		"ship": "",
		"credits": 0,
		"hull": 0.0,
		"fuel": 0.0,
		"cargo_units": 0,
		"cargo_used": 0,
		"active_contracts": [],
		"net_mode": "off",
		"players": 0,
	}
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		state["scene"] = tree.current_scene.scene_file_path
	var game := get_node_or_null("/root/Game")
	if game != null:
		state["system"] = String(game.current_system)
		state["ship"] = String(game.current_ship)
		state["credits"] = int(game.credits)
		state["hull"] = float(game.hull)
		state["fuel"] = float(game.fuel)
		state["cargo_units"] = int(game.cargo_total_units())
		state["cargo_used"] = int(game.cargo_used())
		state["active_contracts"] = game.active_contracts.duplicate()
	var net := get_node_or_null("/root/Net")
	if net != null:
		state["net_mode"] = String(net.mode)
		state["players"] = int(net.players.size())
	return state


func mark_clean_exit(reason: String) -> void:
	if _clean:
		return
	_clean = true
	set_process(false)
	var session := _read_session()
	session["clean"] = true
	session["exit_reason"] = reason
	session["ended"] = Time.get_datetime_string_from_system()
	session["uptime_seconds"] = int((Time.get_ticks_msec() - _started_ms) / 1000.0)
	_write_session_data(session)
	log_debug("Clean exit", reason)


func log_debug(message: String, details: String = "") -> void:
	if _logger == null:
		return
	var text := message
	if not details.is_empty():
		text += "  //  " + details
	_logger._append("DEBUG", text)


func log_error(message: String) -> void:
	if _logger != null:
		_logger._append("ERROR", message)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		mark_clean_exit("window_close_request")


func _on_window_close_requested() -> void:
	mark_clean_exit("window_close_request")


func _exit_tree() -> void:
	if _clean:
		return
	var session := _read_session()
	session["clean"] = false
	session["exit_reason"] = "autoload_exit_without_clean_marker"
	session["ended"] = Time.get_datetime_string_from_system()
	_write_session_data(session)
	log_debug("Unclean shutdown detected in _exit_tree")


func _ensure_log_dir() -> void:
	var dir := log_path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))


func _write_session() -> void:
	if _clean:
		return
	var data := {
		"started": started_at,
		"clean": false,
		"pid": OS.get_process_id(),
		"last_heartbeat": Time.get_datetime_string_from_system(),
		"heartbeat_count": _heartbeat_count,
		"state": snapshot(),
	}
	_write_session_data(data)


func _write_session_data(data: Dictionary) -> void:
	if _writing_session:
		return
	_writing_session = true
	var file := FileAccess.open(session_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.flush()
		file.close()
	_writing_session = false


func _read_session() -> Dictionary:
	if not FileAccess.file_exists(session_path):
		return {}
	var file := FileAccess.open(session_path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


func _report_previous_session() -> void:
	var previous := _read_session()
	if previous.is_empty() or bool(previous.get("clean", true)):
		return
	previous_session = previous
	var details := JSON.stringify(previous, "\t")
	log_debug("PREVIOUS SESSION ENDED UNEXPECTEDLY", details)
