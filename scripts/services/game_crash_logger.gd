extends Logger
## Captures engine errors into the same debug log used by DebugLog.
## Regular messages are left to the engine so the console stays readable.

var path := "user://logs/orebound_debug.log"
var _writing := false


func _log_message(message: String, error: bool) -> void:
	if error:
		_append("ENGINE", message)


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
	var lines: Array[String] = []
	lines.append("function=%s" % function)
	lines.append("location=%s:%d" % [file, line])
	lines.append("code=%s" % code)
	lines.append("rationale=%s" % rationale)
	lines.append("error_type=%d" % error_type)
	for backtrace in script_backtraces:
		if backtrace != null:
			lines.append(String(backtrace.format(0, 4)))
	_append("ERROR", "\n".join(lines))


func _append(level: String, text: String) -> void:
	if _writing or path.is_empty() or text.is_empty():
		return
	_writing = true
	var dir := path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line("[%s] [%s] %s" % [Time.get_datetime_string_from_system(), level, text])
		file.flush()
		file.close()
	_writing = false
