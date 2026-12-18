extends Node
## Crash and bug reporting. Reports are queued locally first, then uploaded to
## GitHub as issues when a transport is configured:
##   - OREBOUND_REPORT_ENDPOINT (a relay that opens the issue), or
##   - OREBOUND_GITHUB_TOKEN / GITHUB_TOKEN (direct REST API), or
##   - the authenticated GitHub CLI (`gh`) on the player's machine.
## With no transport the report stays in user://reports/pending and the UI can
## open a prefilled GitHub issue URL instead. No token is ever shipped with the
## game.

const API_URL := "https://api.github.com"
const DEFAULT_REPO := "cpyatescy-cmd/orebound"
const CRASH_BRANCH := "crash-reports"
const DEFAULT_CONFIG_PATH := "user://orebound_reporting.json"
const DEFAULT_REPORTS_DIR := "user://reports"
const DEFAULT_PENDING_DIR := "user://reports/pending"
const DEFAULT_SEEN_PATH := "user://reports/seen_sessions.json"
const MAX_LOG_LINES := 240
const MAX_ATTEMPTS := 5
const MAX_SEEN := 300

var config_path := DEFAULT_CONFIG_PATH
var reports_dir := DEFAULT_REPORTS_DIR
var pending_dir := DEFAULT_PENDING_DIR
var seen_path := DEFAULT_SEEN_PATH

var _defaults: Dictionary = {}
var _config: Dictionary = {}
var _seen: Array = []
var _http: HTTPRequest
var _selftest := false
var _busy := false
var _last_error := ""
var _last_issue_url := ""
var _gh_exe := ""
var _gh_checked := false
var _retry_timer := 0.0
var _gh_thread: Thread


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_selftest = OS.get_cmdline_user_args().has("--selftest") \
		or OS.get_cmdline_args().has("--selftest")
	_load_defaults()
	_load_config()
	_ensure_dirs()
	_seen = _load_seen()
	_http = HTTPRequest.new()
	_http.timeout = 25.0
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_http)
	if not _selftest:
		call_deferred("_startup")


func _exit_tree() -> void:
	if _gh_thread != null and _gh_thread.is_started():
		_gh_thread.wait_to_finish()
	_gh_thread = null


func _process(delta: float) -> void:
	if _selftest or _busy:
		return
	_retry_timer -= delta
	if _retry_timer > 0.0:
		return
	_retry_timer = 60.0
	if pending_count() > 0:
		flush_queue()


func _startup() -> void:
	var debug := get_node_or_null("/root/DebugLog")
	var previous: Dictionary = {}
	if debug != null:
		var stored = debug.get("previous_session")
		if stored is Dictionary:
			previous = stored
	if not previous.is_empty() and not bool(previous.get("clean", true)):
		report_previous_session(previous)
	flush_queue()


func use_test_paths() -> void:
	config_path = "user://selftest_reporting.json"
	reports_dir = "user://selftest_reports"
	pending_dir = "user://selftest_reports/pending"
	seen_path = "user://selftest_reports/seen_sessions.json"
	_ensure_dirs()
	_seen = _load_seen()


func use_default_paths() -> void:
	config_path = DEFAULT_CONFIG_PATH
	reports_dir = DEFAULT_REPORTS_DIR
	pending_dir = DEFAULT_PENDING_DIR
	seen_path = DEFAULT_SEEN_PATH
	_ensure_dirs()
	_seen = _load_seen()


func is_prerelease() -> bool:
	var version := _version().to_lower()
	return version.contains("alpha") or version.contains("beta") or version.contains("rc")


func channel() -> String:
	var version := _version().to_lower()
	if version.contains("alpha"):
		return "alpha"
	if version.contains("beta"):
		return "beta"
	if version.contains("rc"):
		return "release-candidate"
	return "production"


func auto_crash_enabled() -> bool:
	if _config.has("auto_crash"):
		return bool(_config.get("auto_crash", false))
	if is_prerelease():
		return bool(_defaults.get("auto_crash_prerelease", true))
	return bool(_defaults.get("auto_crash_production", false))


func set_auto_crash(enabled: bool) -> void:
	_config["auto_crash"] = enabled
	_save_config()


func include_logs_default() -> bool:
	return bool(_config.get("include_logs", _defaults.get("include_logs", true)))


func max_log_lines() -> int:
	return MAX_LOG_LINES


func set_include_logs(enabled: bool) -> void:
	_config["include_logs"] = enabled
	_save_config()


func repository() -> String:
	var repo := String(_config.get("repository", _defaults.get("repository", DEFAULT_REPO)))
	return repo if not repo.is_empty() else DEFAULT_REPO


func labels() -> Array:
	var value = _config.get("labels", _defaults.get("labels", []))
	return value if value is Array else []


func transport_mode() -> String:
	var endpoint := String(_config.get("endpoint", _defaults.get("endpoint", "")))
	if not endpoint.is_empty():
		return "webhook"
	if not _github_token().is_empty():
		return "github"
	if not _gh_path().is_empty():
		return "gh"
	return "local"


func last_issue_url() -> String:
	return _last_issue_url


func last_error() -> String:
	return _last_error


func pending_count() -> int:
	return _pending_files().size()


func clear_pending() -> void:
	for path in _pending_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func report_previous_session(session: Dictionary) -> String:
	if _selftest or not should_report_session(session):
		return ""
	var session_id := _session_id(session)
	if session_id.is_empty() or session_id in _seen:
		return ""
	_seen.append(session_id)
	if _seen.size() > MAX_SEEN:
		_seen = _seen.slice(_seen.size() - MAX_SEEN, _seen.size())
	_save_seen()
	var report := build_crash_report(session)
	_queue_report(report)
	if transport_mode() != "local":
		flush_queue()
	return String(report.get("id", ""))


func should_report_session(session: Dictionary) -> bool:
	if session.is_empty() or bool(session.get("clean", true)):
		return false
	if not auto_crash_enabled():
		return false
	# A second launch can read the session file of a game that is still running.
	# Reporting that as a crash creates duplicate issues for one session.
	if _session_is_live(session):
		return false
	return not _session_id(session).is_empty()


func session_id(session: Dictionary) -> String:
	return _session_id(session)


func session_is_live(session: Dictionary) -> bool:
	return _session_is_live(session)



func build_crash_report(session: Dictionary) -> Dictionary:
	var state: Dictionary = session.get("state", {})
	var where := String(state.get("system", "unknown"))
	var ship := String(state.get("ship", "unknown"))
	var report := _new_report(
		"crash",
		"The previous session ended unexpectedly (unclean shutdown, crash or power loss).",
		"",
		include_logs_default())
	report["title"] = "[Crash] %s // %s on %s // %s / %s" % [
		_version(), OS.get_name(), _platform_label(), where, ship,
	]
	report["session"] = session
	report["context"] = _tech_context()
	report["log_tail"] = _collect_log_tail(MAX_LOG_LINES)
	return report


func submit_manual(description: String, screenshot_path: String = "",
		include_logs: bool = true, kind: String = "bug") -> Dictionary:
	var text := description.strip_edges()
	if text.is_empty():
		return { "ok": false, "error": "Describe the problem first." }
	if kind != "feature":
		kind = "bug"
	var report := _new_report(kind, text, screenshot_path, include_logs)
	var report_path := _queue_report(report)
	if transport_mode() == "local":
		_last_error = "No report transport configured; report saved locally."
		return {
			"ok": false,
			"queued": true,
			"local": true,
			"url": issue_url(report),
			"error": _last_error,
		}
	while _busy:
		await get_tree().process_frame
	_busy = true
	var result: Dictionary = await _dispatch(report)
	_busy = false
	if bool(result.get("ok", false)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(report_path))
		_last_issue_url = String(result.get("url", ""))
		_last_error = ""
		result["queued"] = false
		return result
	report["attempts"] = 1
	report["last_error"] = String(result.get("error", "upload failed"))
	_write_json(report_path, report)
	_last_error = String(result.get("error", "upload failed"))
	result["queued"] = true
	if String(result.get("url", "")).is_empty():
		result["url"] = issue_url(report)
	return result


func flush_queue() -> void:
	if _selftest or _busy:
		return
	if transport_mode() == "local":
		return
	_busy = true
	for path in _pending_files():
		var report := _read_json(path)
		if report.is_empty():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			continue
		var attempts := int(report.get("attempts", 0))
		if attempts >= MAX_ATTEMPTS:
			continue
		var result: Dictionary = await _dispatch(report)
		report["attempts"] = attempts + 1
		report["last_attempt"] = Time.get_datetime_string_from_system()
		report["last_error"] = String(result.get("error", ""))
		if bool(result.get("ok", false)):
			_last_issue_url = String(result.get("url", ""))
			_last_error = ""
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			_last_error = String(result.get("error", "upload failed"))
			_write_json(path, report)
	_busy = false


func issue_url(report: Dictionary) -> String:
	var body := _report_body(report, "")
	if body.length() > 6000:
		body = body.substr(0, 6000) + "\n\n*[body truncated for URL]*"
	var title := String(report.get("title", "[Bug] Orebound report"))
	return "https://github.com/%s/issues/new?title=%s&body=%s" % [
		repository(), title.uri_encode(), body.uri_encode(),
	]


func save_screenshot(image: Image, prefix: String = "bug") -> String:
	if image == null or image.is_empty():
		return ""
	var img: Image = image.duplicate()
	var max_w := 1280
	var max_h := 720
	if img.get_width() > max_w or img.get_height() > max_h:
		var scale := minf(float(max_w) / float(img.get_width()), float(max_h) / float(img.get_height()))
		var w := maxi(1, int(round(float(img.get_width()) * scale)))
		var h := maxi(1, int(round(float(img.get_height()) * scale)))
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var filename := "%s_%s.jpg" % [prefix, _stamp()]
	var path := reports_dir.path_join(filename)
	_ensure_dirs()
	var err := img.save_jpg(ProjectSettings.globalize_path(path), 0.82)
	if err != OK:
		return ""
	return path


func build_issue_body(report: Dictionary, screenshot_url: String = "") -> String:
	return _report_body(report, screenshot_url)


func tech_context() -> Dictionary:
	return _tech_context()


# ------------------------------------------------------------------ body

func _report_body(report: Dictionary, screenshot_url: String) -> String:
	var context: Dictionary = report.get("context", {})
	var session: Dictionary = report.get("session", {})
	var kind := String(report.get("kind", "bug"))
	var lines: Array[String] = []
	if kind == "crash":
		lines.append("## Automatic crash report")
		lines.append("")
		lines.append("Orebound detected that the previous session did not exit cleanly.")
	elif kind == "feature":
		lines.append("## Manual feature request")
		lines.append("")
	else:
		lines.append("## Manual bug report")
		lines.append("")
	lines.append(String(report.get("description", "")).strip_edges())
	lines.append("")
	lines.append("### Tech info")
	lines.append("")
	lines.append("| Field | Value |")
	lines.append("| --- | --- |")
	for key in ["version", "channel", "platform", "os", "cpu", "cores", "memory",
			"gpu", "gpu_vendor", "renderer", "display", "locale", "debug_build",
			"system", "ship", "net_mode", "players", "mods"]:
		if context.has(key):
			lines.append("| %s | %s |" % [_md_cell(key.capitalize()), _md_cell(str(context[key]))])
	lines.append("")
	lines.append("### Session snapshot")
	lines.append("")
	lines.append("~~~json")
	lines.append(JSON.stringify(session if not session.is_empty() else context.get("session", {}), "\t"))
	lines.append("~~~")
	if bool(report.get("include_logs", true)):
		var tail := String(report.get("log_tail", ""))
		if tail.is_empty():
			tail = _collect_log_tail(MAX_LOG_LINES)
		if not tail.is_empty():
			var tail_lines := tail.split("\n").size()
			lines.append("")
			lines.append("### Debug log")
			lines.append("")
			lines.append("<details><summary>Last %d lines of orebound_debug.log</summary>" % tail_lines)
			lines.append("")
			lines.append("~~~text")
			lines.append(tail.replace("~~~", "~ ~ ~"))
			lines.append("~~~")
			lines.append("")
			lines.append("</details>")
	if not screenshot_url.is_empty():
		lines.append("")
		lines.append("### Screenshot")
		lines.append("")
		lines.append("![screenshot](%s)" % screenshot_url)
	elif not String(report.get("screenshot", "")).is_empty():
		lines.append("")
		lines.append("### Screenshot")
		lines.append("")
		lines.append("Saved locally at `%s`; attach it to this issue if needed." % String(report.get("screenshot", "")))
	lines.append("")
	lines.append("---")
	lines.append("*Generated by Orebound %s (%s build).*" % [_version(), channel()])
	return "\n".join(lines)


func _tech_context() -> Dictionary:
	var state := {
		"system": "", "ship": "", "credits": 0, "hull": 0.0, "fuel": 0.0,
		"cargo_units": 0, "active_contracts": [], "net_mode": "off", "players": 0,
	}
	var game := get_node_or_null("/root/Game")
	if game != null:
		state["system"] = String(game.current_system)
		state["ship"] = String(game.current_ship)
		state["credits"] = int(game.credits)
		state["hull"] = float(game.hull)
		state["fuel"] = float(game.fuel)
		state["cargo_units"] = int(game.cargo_total_units())
		state["active_contracts"] = game.active_contracts.duplicate()
	var net := get_node_or_null("/root/Net")
	if net != null:
		state["net_mode"] = String(net.mode)
		state["players"] = int(net.players.size())
	var mod_names := PackedStringArray()
	var db := get_node_or_null("/root/DB")
	if db != null:
		for mod in db.mods:
			if mod is Dictionary:
				mod_names.append(String(mod.get("name", mod.get("id", "mod"))))
	var mem := OS.get_memory_info()
	var mem_mb := int(round(float(mem.get("physical", 0)) / 1048576.0))
	var display_size := DisplayServer.screen_get_size()
	var gpu := ""
	var gpu_vendor := ""
	if RenderingServer.has_method("get_video_adapter_name"):
		gpu = String(RenderingServer.get_video_adapter_name())
	if RenderingServer.has_method("get_video_adapter_vendor"):
		gpu_vendor = String(RenderingServer.get_video_adapter_vendor())
	return {
		"version": _version(),
		"channel": channel(),
		"platform": _platform_label(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"cpu": OS.get_processor_name(),
		"cores": OS.get_processor_count(),
		"memory": "%d MB" % mem_mb,
		"gpu": gpu,
		"gpu_vendor": gpu_vendor,
		"renderer": String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"display": "%dx%d" % [display_size.x, display_size.y],
		"locale": OS.get_locale(),
		"debug_build": OS.is_debug_build(),
		"system": state.get("system", ""),
		"ship": state.get("ship", ""),
		"net_mode": state.get("net_mode", "off"),
		"players": state.get("players", 0),
		"mods": ", ".join(mod_names),
		"session": state,
		"engine": String(Engine.get_version_info().get("string", "")),
	}


# ------------------------------------------------------------------ queue

func _new_report(kind: String, description: String, screenshot_path: String,
		include_logs: bool) -> Dictionary:
	var first := description.strip_edges().split("\n")[0]
	if first.length() > 84:
		first = first.substr(0, 81) + "..."
	var prefix := "[Feature]" if kind == "feature" else "[Bug]"
	var title := "%s %s // %s" % [prefix, first, _version()]
	return {
		"id": _new_id(kind),
		"kind": kind,
		"created": Time.get_datetime_string_from_system(),
		"title": title,
		"description": description,
		"screenshot": screenshot_path,
		"include_logs": include_logs,
		"context": _tech_context(),
		"attempts": 0,
	}


func _queue_report(report: Dictionary) -> String:
	_ensure_dirs()
	var path := pending_dir.path_join("%s.json" % String(report.get("id", _new_id("report"))))
	_write_json(path, report)
	return path


func _dispatch(report: Dictionary) -> Dictionary:
	match transport_mode():
		"webhook":
			return await _dispatch_webhook(report)
		"github":
			return await _dispatch_github(report)
		"gh":
			return await _dispatch_gh(report)
	return {
		"ok": false,
		"queued": true,
		"local": true,
		"url": issue_url(report),
		"error": "No report transport configured.",
	}


func _dispatch_webhook(report: Dictionary) -> Dictionary:
	var endpoint := String(_config.get("endpoint", _defaults.get("endpoint", "")))
	if endpoint.is_empty():
		return { "ok": false, "error": "Empty report endpoint." }
	var payload := {
		"repository": repository(),
		"title": String(report.get("title", "Orebound report")),
		"body": _report_body(report, ""),
		"labels": labels(),
		"report": report,
	}
	var shot := String(report.get("screenshot", ""))
	if not shot.is_empty() and FileAccess.file_exists(shot):
		payload["screenshot_name"] = shot.get_file()
		payload["screenshot_base64"] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(shot))
	var res := await _http_json(HTTPClient.METHOD_POST, endpoint, payload, false)
	if bool(res.get("ok", false)):
		var data: Dictionary = res.get("data", {})
		return {
			"ok": true,
			"url": String(data.get("html_url", data.get("url", ""))),
		}
	return { "ok": false, "error": String(res.get("error", "Webhook failed.")) }


func _dispatch_github(report: Dictionary) -> Dictionary:
	var repo := repository()
	var base := "%s/repos/%s" % [API_URL, repo]
	var branch_ok := await _github_ensure_branch()
	var screenshot_url := ""
	if branch_ok:
		screenshot_url = await _github_upload_screenshot(report)
	var payload := {
		"title": String(report.get("title", "Orebound report")),
		"body": _report_body(report, screenshot_url),
	}
	var issue_labels := labels()
	if not issue_labels.is_empty():
		payload["labels"] = issue_labels
	var res := await _http_json(HTTPClient.METHOD_POST, base + "/issues", payload, true)
	if bool(res.get("ok", false)):
		var data: Dictionary = res.get("data", {})
		return {
			"ok": true,
			"url": String(data.get("html_url", "")),
			"number": int(data.get("number", 0)),
		}
	return { "ok": false, "error": String(res.get("error", "GitHub issue creation failed.")) }


func _dispatch_gh(report: Dictionary) -> Dictionary:
	_gh_thread = Thread.new()
	var err := _gh_thread.start(_dispatch_gh_sync.bind(report))
	if err != OK:
		_gh_thread = null
		return { "ok": false, "error": "Could not start the GitHub CLI worker." }
	while _gh_thread.is_alive():
		await get_tree().process_frame
	var result = _gh_thread.wait_to_finish()
	_gh_thread = null
	return result if result is Dictionary else { "ok": false, "error": "GitHub CLI worker failed." }


func _dispatch_gh_sync(report: Dictionary) -> Dictionary:
	var gh := _gh_path()
	if gh.is_empty():
		return { "ok": false, "error": "GitHub CLI not found." }
	var repo := repository()
	var screenshot_url := ""
	var shot := String(report.get("screenshot", ""))
	if not shot.is_empty() and FileAccess.file_exists(shot):
		screenshot_url = _gh_upload_screenshot_sync(shot, repo)
	var body := _report_body(report, screenshot_url)
	var body_path := _temp_path("orebound_issue_body", ".md")
	_write_text(body_path, body)
	var args := [
		"issue", "create", "--repo", repo,
		"--title", String(report.get("title", "Orebound report")),
		"--body-file", body_path,
	]
	for label in labels():
		args.append("--label")
		args.append(String(label))
	var output: Array = []
	var code := OS.execute(gh, args, output, true)
	DirAccess.remove_absolute(body_path)
	if code != 0:
		return { "ok": false, "error": "gh issue create failed: %s" % _last_line(output) }
	var url := _last_line(output)
	return { "ok": true, "url": url } if not url.is_empty() else { "ok": false, "error": "gh returned no issue URL." }


func _github_ensure_branch() -> bool:
	var repo := repository()
	var ref_url := "%s/repos/%s/git/ref/heads/%s" % [API_URL, repo, CRASH_BRANCH]
	var res := await _http_json(HTTPClient.METHOD_GET, ref_url, {}, true)
	if bool(res.get("ok", false)):
		return true
	var main_res := await _http_json(HTTPClient.METHOD_GET,
		"%s/repos/%s/git/ref/heads/main" % [API_URL, repo], {}, true)
	if not bool(main_res.get("ok", false)):
		return false
	var main_data: Dictionary = main_res.get("data", {})
	var main_obj: Dictionary = main_data.get("object", {})
	var sha := String(main_obj.get("sha", ""))
	if sha.is_empty():
		return false
	var create := await _http_json(HTTPClient.METHOD_POST,
		"%s/repos/%s/git/refs" % [API_URL, repo],
		{ "ref": "refs/heads/%s" % CRASH_BRANCH, "sha": sha }, true)
	return bool(create.get("ok", false)) or int(create.get("code", 0)) == 422


func _github_upload_screenshot(report: Dictionary) -> String:
	var shot := String(report.get("screenshot", ""))
	if shot.is_empty() or not FileAccess.file_exists(shot):
		return ""
	var bytes := FileAccess.get_file_as_bytes(shot)
	var payload := {
		"message": "Add report screenshot %s" % shot.get_file(),
		"content": Marshalls.raw_to_base64(bytes),
		"branch": CRASH_BRANCH,
	}
	var res := await _http_json(HTTPClient.METHOD_PUT,
		"%s/repos/%s/contents/%s/%s" % [API_URL, repository(), CRASH_BRANCH, shot.get_file()],
		payload, true)
	if not bool(res.get("ok", false)):
		return ""
	var data: Dictionary = res.get("data", {})
	var content: Dictionary = data.get("content", {})
	var url := String(content.get("download_url", ""))
	if url.is_empty():
		url = "https://raw.githubusercontent.com/%s/%s/%s/%s" % [
			repository(), CRASH_BRANCH, CRASH_BRANCH, shot.get_file()]
	return url


func _gh_upload_screenshot_sync(shot: String, repo: String) -> String:
	_gh_ensure_branch_sync(repo)
	var bytes := FileAccess.get_file_as_bytes(shot)
	var payload := {
		"message": "Add report screenshot %s" % shot.get_file(),
		"content": Marshalls.raw_to_base64(bytes),
		"branch": CRASH_BRANCH,
	}
	var payload_path := _temp_path("orebound_report_upload", ".json")
	_write_text(payload_path, JSON.stringify(payload))
	var gh := _gh_path()
	var output: Array = []
	var code := OS.execute(gh, [
		"api", "--method", "PUT",
		"repos/%s/contents/%s/%s" % [repo, CRASH_BRANCH, shot.get_file()],
		"--input", payload_path, "--jq", ".content.download_url",
	], output, true)
	DirAccess.remove_absolute(payload_path)
	if code != 0:
		return ""
	var url := _last_line(output)
	if url.is_empty():
		url = "https://raw.githubusercontent.com/%s/%s/%s/%s" % [
			repo, CRASH_BRANCH, CRASH_BRANCH, shot.get_file()]
	return url


func _gh_ensure_branch_sync(repo: String) -> bool:
	var gh := _gh_path()
	var output: Array = []
	var code := OS.execute(gh, ["api", "repos/%s/git/ref/heads/%s" % [repo, CRASH_BRANCH]], output, true)
	if code == 0:
		return true
	output.clear()
	code = OS.execute(gh, ["api", "repos/%s/git/ref/heads/main" % repo, "--jq", ".object.sha"], output, true)
	if code != 0:
		return false
	var sha := _last_line(output)
	if sha.is_empty():
		return false
	output.clear()
	code = OS.execute(gh, [
		"api", "--method", "POST", "repos/%s/git/refs" % repo,
		"-f", "ref=refs/heads/%s" % CRASH_BRANCH, "-f", "sha=" + sha,
	], output, true)
	return code == 0


# ------------------------------------------------------------------ HTTP

func _http_json(method: int, url: String, payload: Dictionary = {},
		auth: bool = true) -> Dictionary:
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"X-GitHub-Api-Version: 2022-11-28",
		"User-Agent: Orebound-Reporter",
	])
	if auth:
		var token := _github_token()
		if not token.is_empty():
			headers.append("Authorization: Bearer %s" % token)
	var body := ""
	if method != HTTPClient.METHOD_GET and not payload.is_empty():
		body = JSON.stringify(payload)
	var err := _http.request(url, headers, method, body)
	if err != OK:
		return { "ok": false, "error": "HTTP request could not start (%d)." % err }
	var response: Array = await _http.request_completed
	var transport := int(response[0])
	var code := int(response[1])
	var bytes: PackedByteArray = response[3]
	var text := bytes.get_string_from_utf8()
	var parsed = JSON.parse_string(text) if not text.is_empty() else {}
	var data: Dictionary = parsed if parsed is Dictionary else {}
	var ok := transport == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
	return {
		"ok": ok,
		"code": code,
		"data": data,
		"text": text,
		"error": "" if ok else "HTTP %d: %s" % [code, text.left(240)],
	}


# ------------------------------------------------------------------ helpers

func _version() -> String:
	return String(ProjectSettings.get_setting("application/config/version",
		"0.0.0"))


func _platform_label() -> String:
	if OS.has_feature("android"):
		return "Android"
	if OS.has_feature("ios"):
		return "iOS"
	if OS.has_feature("linux"):
		return "Linux"
	if OS.has_feature("macos"):
		return "macOS"
	if OS.has_feature("windows"):
		return "Windows"
	return OS.get_name()


func _github_token() -> String:
	for key in ["OREBOUND_GITHUB_TOKEN", "GITHUB_TOKEN"]:
		var value := OS.get_environment(key).strip_edges()
		if not value.is_empty():
			return value
	return String(_config.get("github_token", "")).strip_edges()


func _gh_path() -> String:
	if _gh_checked:
		return _gh_exe
	_gh_checked = true
	_gh_exe = ""
	if FileAccess.file_exists("C:/Program Files/GitHub CLI/gh.exe"):
		_gh_exe = "C:/Program Files/GitHub CLI/gh.exe"
		return _gh_exe
	var output: Array = []
	var code := OS.execute("gh", ["--version"], output, true)
	if code == 0:
		_gh_exe = "gh"
	return _gh_exe


func _load_defaults() -> void:
	var file := FileAccess.open("res://data/reporting.json", FileAccess.READ)
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary:
			_defaults = parsed
	if _defaults.is_empty():
		_defaults = {
			"repository": DEFAULT_REPO,
			"branch": CRASH_BRANCH,
			"endpoint": "",
			"labels": [],
			"auto_crash_prerelease": true,
			"auto_crash_production": false,
			"include_logs": true,
		}


func _load_config() -> void:
	_config = _read_json(config_path)
	if _config.is_empty():
		_config = {}


func _save_config() -> void:
	_ensure_dirs()
	_write_json(config_path, _config)


func _load_seen() -> Array:
	var data = _read_json(seen_path)
	if data is Array:
		return data
	return []


func _save_seen() -> void:
	_ensure_dirs()
	_write_json(seen_path, _seen)


func _session_id(session: Dictionary) -> String:
	# Identity must stay stable while a session runs. Heartbeat fields change
	# every couple of seconds, so including them defeated duplicate detection.
	var started := String(session.get("started", "")).strip_edges()
	if started.is_empty():
		started = "%s|%s" % [
			String(session.get("last_heartbeat", "")),
			String(session.get("heartbeat_count", 0)),
		]
	return started.sha256_text()


func _session_is_live(session: Dictionary) -> bool:
	var pid := int(session.get("pid", 0))
	if pid <= 0 or pid == OS.get_process_id():
		return false
	return OS.is_process_running(pid)



func _new_id(prefix: String) -> String:
	return "%s_%s_%d" % [prefix, _stamp(), randi() % 100000]


func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_").replace(" ", "_")


func _collect_log_tail(max_lines: int) -> String:
	var path := "user://logs/orebound_debug.log"
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	var lines := text.split("\n")
	var start := maxi(0, lines.size() - max_lines)
	var tail: Array[String] = []
	for i in range(start, lines.size()):
		tail.append(String(lines[i]))
	return "\n".join(tail).strip_edges()


func _ensure_dirs() -> void:
	for dir in [reports_dir, pending_dir, seen_path.get_base_dir(), config_path.get_base_dir()]:
		if not String(dir).is_empty():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(String(dir)))


func _pending_files() -> Array:
	var out: Array = []
	var dir := DirAccess.open(pending_dir)
	if dir == null:
		return out
	for name in dir.get_files():
		if name.ends_with(".json"):
			out.append(pending_dir.path_join(name))
	out.sort()
	return out


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


func _write_json(path: String, data) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()
	return true


func _write_text(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	file.close()
	return true


func _temp_path(prefix: String, suffix: String) -> String:
	var dir := ProjectSettings.globalize_path("user://tmp")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir.path_join("%s_%s%s" % [prefix, _stamp(), suffix])


func _last_line(output: Array) -> String:
	for i in range(output.size() - 1, -1, -1):
		var line := String(output[i]).strip_edges()
		if not line.is_empty():
			return line
	return ""


func _md_cell(text: String) -> String:
	return text.replace("|", "\\|").replace("\n", " ").strip_edges()

