extends Node
## Checks the public GitHub releases feed and installs desktop updates.
##
## Desktop installs download the matching executable, verify it against the
## release SHA256SUMS asset, then hand off to a tiny helper that waits for this
## process to exit before replacing and relaunching the binary. Android opens
## the APK download in the browser (the system package installer handles it);
## iOS opens the release page because apps cannot self-install outside the App
## Store.

signal update_available(info: Dictionary)
signal update_none(message: String)
signal download_progress(downloaded: int, total: int)
signal update_ready(message: String)
signal update_error(message: String)

const REPOSITORY := "cpyatescy-cmd/orebound"
const API_LATEST := "https://api.github.com/repos/%s/releases/latest" % REPOSITORY
const USER_AGENT := "Orebound-Updater"
const MAX_BODY_CHARS := 6000

var checking := false
var downloading := false
var update_info: Dictionary = {}

var _manual := false
var _http: HTTPRequest
var _asset_http: HTTPRequest
var _sums_http: HTTPRequest
var _asset_path := ""
var _sums_text := ""
var _asset_name := ""
var _expected_sha := ""
var _downloaded_bytes := 0
var _total_bytes := 0
var _progress_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = _make_http()
	_http.request_completed.connect(_on_latest_completed)
	_asset_http = _make_http()
	_asset_http.request_completed.connect(_on_asset_completed)
	_sums_http = _make_http()
	_sums_http.request_completed.connect(_on_sums_completed)


func _make_http() -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	return http


func _process(delta: float) -> void:
	if not downloading or _asset_http == null or _asset_http.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		return
	_progress_timer -= delta
	if _progress_timer > 0.0:
		return
	_progress_timer = 0.25
	_downloaded_bytes = _asset_http.get_downloaded_bytes()
	_total_bytes = _asset_http.get_body_size()
	download_progress.emit(_downloaded_bytes, _total_bytes)


func check_for_updates(manual: bool = false) -> void:
	if checking or downloading:
		return
	checking = true
	_manual = manual
	var err := _http.request(API_LATEST, [
		"Accept: application/vnd.github+json",
		"User-Agent: %s" % USER_AGENT,
		"X-GitHub-Api-Version: 2022-11-28",
	])
	if err != OK:
		checking = false
		if manual:
			update_error.emit("Could not start the update check.")


func download_and_install() -> void:
	if update_info.is_empty():
		update_error.emit("No update is available.")
		return
	var platform := String(update_info.get("platform", OS.get_name()))
	var url := String(update_info.get("asset_url", ""))
	var release_url := String(update_info.get("release_url", ""))
	if platform != "Windows" and platform != "Linux":
		if not url.is_empty():
			OS.shell_open(url)
		else:
			OS.shell_open(release_url)
		update_ready.emit("Opened the download in your browser.")
		return
	if OS.has_feature("editor"):
		OS.shell_open(release_url)
		update_ready.emit("Editor build: opened the release page.")
		return
	if String(_sums_url()).is_empty():
		update_error.emit("This release has no checksum manifest.")
		return
	downloading = true
	_asset_name = String(update_info.get("asset_name", "Orebound-update"))
	_asset_path = ProjectSettings.globalize_path("user://updates/%s" % _asset_name)
	DirAccess.make_dir_recursive_absolute(_asset_path.get_base_dir())
	_expected_sha = ""
	_sums_text = ""
	_downloaded_bytes = 0
	_total_bytes = 0
	_progress_timer = 0.0
	_asset_http.download_file = _asset_path
	var err: int = _asset_http.request(url, [
		"User-Agent: %s" % USER_AGENT,
	])
	if err != OK:
		downloading = false
		update_error.emit("Could not start the download.")
		return
	update_ready.emit("Downloading %s..." % _asset_name)


func _sums_url() -> String:
	return String(update_info.get("sums_url", ""))


func _on_latest_completed(result: int, code: int, _headers: PackedStringArray,
		body: PackedByteArray) -> void:
	checking = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if _manual:
			update_none.emit("Could not reach GitHub releases.")
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not (data is Dictionary):
		if _manual:
			update_none.emit("GitHub returned an unreadable release.")
		return
	var tag := String(data.get("tag_name", ""))
	if not is_newer(tag, Game.VERSION):
		if _manual:
			update_none.emit("Orebound is up to date (%s)." % Game.VERSION)
		return
	var assets: Array = data.get("assets", [])
	var platform := OS.get_name()
	var suffix := asset_suffix(platform)
	var asset := find_asset(assets, suffix)
	var sums := find_asset(assets, "SHA256SUMS.txt")
	var info := {
		"version": tag.trim_prefix("v").trim_prefix("V"),
		"tag": tag,
		"name": String(data.get("name", tag)),
		"release_url": String(data.get("html_url", "https://github.com/%s/releases" % REPOSITORY)),
		"notes": clean_notes(String(data.get("body", ""))),
		"platform": platform,
		"asset_name": String(asset.get("name", "")),
		"asset_url": String(asset.get("browser_download_url", "")),
		"asset_size": int(asset.get("size", 0)),
		"sums_url": String(sums.get("browser_download_url", "")),
	}
	update_info = info
	update_available.emit(info)


func _on_asset_completed(result: int, code: int, _headers: PackedStringArray,
		_body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		downloading = false
		update_error.emit("Update download failed.")
		return
	var sums_url := _sums_url()
	if sums_url.is_empty():
		downloading = false
		update_error.emit("This release has no checksum manifest.")
		return
	var err := _sums_http.request(sums_url, ["User-Agent: %s" % USER_AGENT])
	if err != OK:
		downloading = false
		update_error.emit("Could not download the checksum manifest.")


func _on_sums_completed(result: int, code: int, _headers: PackedStringArray,
		body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		downloading = false
		update_error.emit("Could not download the checksum manifest.")
		return
	_sums_text = body.get_string_from_utf8()
	_expected_sha = checksum_for(_sums_text, _asset_name)
	if _expected_sha.is_empty():
		downloading = false
		update_error.emit("No checksum found for %s." % _asset_name)
		return
	var actual := FileAccess.get_sha256(_asset_path).to_lower()
	if actual != _expected_sha:
		downloading = false
		update_error.emit("Update checksum did not match; download discarded.")
		DirAccess.remove_absolute(_asset_path)
		return
	downloading = false
	_install_desktop(_asset_path)


func _install_desktop(new_path: String) -> void:
	var exe_path := OS.get_executable_path()
	if exe_path.is_empty() or not FileAccess.file_exists(exe_path):
		update_error.emit("Cannot locate the running executable.")
		return
	var helper_dir := ProjectSettings.globalize_path("user://updates")
	DirAccess.make_dir_recursive_absolute(helper_dir)
	if OS.get_name() == "Windows":
		var helper := helper_dir.path_join("orebound_updater.cmd")
		var text := "@echo off\r\n" \
			+ "title Orebound Updater\r\n" \
			+ ":wait\r\n" \
			+ "tasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul\r\n" % [OS.get_process_id(), OS.get_process_id()] \
			+ "if not errorlevel 1 (\r\n" \
			+ "  timeout /t 1 /nobreak >nul\r\n" \
			+ "  goto wait\r\n" \
			+ ")\r\n" \
			+ "copy /Y \"%s\" \"%s\" >nul\r\n" % [new_path, exe_path] \
			+ "if errorlevel 1 (\r\n" \
			+ "  echo Could not replace the Orebound executable. > \"%s\"\r\n" % helper_dir.path_join("update_error.txt") \
			+ "  pause\r\n" \
			+ "  exit /b 1\r\n" \
			+ ")\r\n" \
			+ "start \"\" \"%s\"\r\n" % exe_path \
			+ "del \"%~f0\" >nul 2>&1\r\n"
		_write_helper(helper, text)
		OS.create_process("cmd.exe", ["/c", helper])
	else:
		var helper := helper_dir.path_join("orebound_updater.sh")
		var text := "#!/bin/sh\n" \
			+ "while kill -0 %d 2>/dev/null; do sleep 1; done\n" % OS.get_process_id() \
			+ "cp \"%s\" \"%s\" || exit 1\n" % [new_path, exe_path] \
			+ "chmod +x \"%s\"\n" % exe_path \
			+ "cd \"%s\"\n" % exe_path.get_base_dir() \
			+ "nohup \"%s\" >/dev/null 2>&1 &\n" % exe_path \
			+ "rm -f \"$0\"\n"
		_write_helper(helper, text)
		OS.create_process("/bin/sh", [helper])
	update_ready.emit("Installing Orebound %s; the game will restart." % String(update_info.get("version", "")))
	DebugLog.mark_clean_exit("update_restart")
	get_tree().quit()


func _write_helper(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


static func asset_suffix(platform: String) -> String:
	match platform:
		"Windows":
			return "-windows.exe"
		"Linux":
			return "-linux.x86_64"
		"Android":
			return "-android.apk"
		"iOS":
			return "-ios-xcode.zip"
	return ""


static func find_asset(assets: Array, suffix: String) -> Dictionary:
	for asset in assets:
		if not (asset is Dictionary):
			continue
		var name := String(asset.get("name", ""))
		if name.ends_with(suffix):
			return asset
	return {}


static func checksum_for(text: String, filename: String) -> String:
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var parts := line.split(" ", false)
		if parts.size() < 2:
			continue
		var name := String(parts[parts.size() - 1]).trim_prefix("*")
		if name == filename:
			var digest := String(parts[0]).to_lower()
			if digest.length() == 64:
				return digest
	return ""


static func version_parts(value: String) -> Array:
	var text := value.strip_edges()
	if text.begins_with("v") or text.begins_with("V"):
		text = text.substr(1)
	var regex := RegEx.new()
	regex.compile("^(\\d+)\\.(\\d+)([A-Za-z]*)(\\d*)$")
	var found := regex.search(text)
	if found == null:
		return []
	var stage := found.get_string(3).to_lower()
	var rank := 3
	if stage == "alpha":
		rank = 0
	elif stage == "beta":
		rank = 1
	elif stage == "rc":
		rank = 2
	elif stage != "":
		rank = 3
	return [
		int(found.get_string(1)), int(found.get_string(2)), rank,
		int(found.get_string(4)) if not found.get_string(4).is_empty() else 0,
	]


static func is_newer(candidate: String, current: String) -> bool:
	var a := version_parts(candidate)
	var b := version_parts(current)
	if a.is_empty() or b.is_empty():
		return candidate != current
	for i in range(a.size()):
		if int(a[i]) > int(b[i]):
			return true
		if int(a[i]) < int(b[i]):
			return false
	return false


static func clean_notes(text: String) -> String:
	var cleaned := text.strip_edges()
	if cleaned.length() > MAX_BODY_CHARS:
		cleaned = cleaned.substr(0, MAX_BODY_CHARS) + "\n\n[...]"
	return cleaned
