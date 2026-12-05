extends Node
## Dedicated-server file/console logger. Disabled for normal play and tests.

var enabled := false
var path := "user://logs/server.log"
var _file: FileAccess


func _exit_tree() -> void:
	close()


func start(custom_path: String = "") -> void:
	if enabled:
		return
	path = custom_path if not custom_path.is_empty() else "user://logs/server.log"
	var dir := path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_file = FileAccess.open(path, FileAccess.READ_WRITE)
	if _file == null:
		_file = FileAccess.open(path, FileAccess.WRITE)
	if _file != null:
		_file.seek_end()
	enabled = true
	info("Server logging started")


func close() -> void:
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	enabled = false


func absolute_path() -> String:
	return ProjectSettings.globalize_path(path)


func log_line(level: String, message: String) -> void:
	var line := "[%s] [%s] %s" % [Time.get_datetime_string_from_system(), level, message]
	print(line)
	if _file != null:
		_file.store_line(line)
		_file.flush()


func info(message: String) -> void:
	log_line("INFO", message)


func warn(message: String) -> void:
	log_line("WARN", message)


func error(message: String) -> void:
	log_line("ERROR", message)


func net(message: String) -> void:
	log_line("NET", message)


func admin(command: String, result: String) -> void:
	log_line("ADMIN", "> %s" % command)
	if not result.is_empty():
		for line in result.split("\n"):
			log_line("ADMIN", "  %s" % line)
