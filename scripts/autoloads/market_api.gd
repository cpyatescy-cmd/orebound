extends Node
## Small local HTTP API exposing live market, factory and server data.
##
## GET  /api/markets, /api/factories, /api/server, /api/players, /api/galaxy,
##      /api/mods, /api/content, /api/orders, /api/chat, /api/health
## GET  /api/server/dashboard   combined server stats, players and log tails
## GET  /api/server/logs        tail the debug/server logs
## POST /api/admin/command      run an admin command (X-Admin-Token required)
## GET  /server.html            live server dashboard
## CORS is open so a local webpage can read it directly.

const PORT := 8787
const LOG_CHUNK := 65536

var _server := TCPServer.new()
var _clients: Array = []
var _buffers: Dictionary = {}
var _retry := 0.0
var _enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_listen()


func _listen() -> void:
	if not _enabled:
		return
	var err := _server.listen(PORT, "127.0.0.1")
	if err == OK:
		print("[MarketAPI] http://127.0.0.1:%d/api/markets" % PORT)
		_retry = 0.0
	else:
		# Another game or test process may already own the port. Keep the game
		# quiet and retry later instead of logging a spurious engine error.
		print("[MarketAPI] port %d busy; retrying in 10s" % PORT)
		_retry = 10.0


func stop() -> void:
	## Clients joining a host do not run a local API. The host or dedicated
	## server owns the only live instance for the session.
	_enabled = false
	_server.stop()
	for client in _clients:
		if is_instance_valid(client):
			client.disconnect_from_host()
	_clients.clear()
	_buffers.clear()
	_retry = 0.0


func start() -> void:
	_enabled = true
	if not _server.is_listening():
		_listen()


func _process(delta: float) -> void:
	if not _enabled:
		return
	if not _server.is_listening():
		_retry -= delta
		if _retry <= 0.0:
			_listen()
		return
	while _server.is_connection_available():
		var conn: StreamPeerTCP = _server.take_connection()
		_clients.append(conn)
		_buffers[conn] = ""
	for client in _clients.duplicate():
		var peer: StreamPeerTCP = client
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clients.erase(client)
			_buffers.erase(client)
			continue
		if peer.get_available_bytes() > 0:
			_buffers[client] = String(_buffers.get(client, "")) + peer.get_utf8_string(peer.get_available_bytes())
		var raw := String(_buffers.get(client, ""))
		var header_end := raw.find("\r\n\r\n")
		if header_end < 0:
			continue
		var head := raw.substr(0, header_end)
		var body := raw.substr(header_end + 4)
		var content_length := _content_length(head)
		if body.to_utf8_buffer().size() < content_length:
			continue
		if content_length > 0 and body.length() > content_length:
			body = body.substr(0, content_length)
		_respond(peer, head, body)
		_clients.erase(client)
		_buffers.erase(client)


func _content_length(head: String) -> int:
	for line in head.split("\r\n"):
		var idx := line.find(":")
		if idx <= 0:
			continue
		if line.substr(0, idx).strip_edges().to_lower() == "content-length":
			return int(line.substr(idx + 1).strip_edges())
	return 0


func _respond(peer: StreamPeerTCP, head: String, body_in: String) -> void:
	var lines := head.split("\r\n")
	var request := lines[0].split(" ")
	var method := String(request[0]) if request.size() > 0 else "GET"
	var target := String(request[1]) if request.size() > 1 else "/"
	var path := target.split("?")[0]
	var query := target.split("?")[1] if target.contains("?") else ""
	var headers: Dictionary = {}
	for i in range(1, lines.size()):
		var line := lines[i]
		var idx := line.find(":")
		if idx > 0:
			headers[line.substr(0, idx).strip_edges().to_lower()] = line.substr(idx + 1).strip_edges()
	var body := ""
	var code := "200 OK"
	var content_type := "application/json; charset=utf-8"
	if method == "OPTIONS":
		code = "204 No Content"
	elif path == "/api/health":
		body = JSON.stringify({ "ok": true, "game": "Orebound", "api": "market+factory+server" })
	elif path == "/api/markets":
		body = JSON.stringify(Game.market_snapshot())
	elif path.begins_with("/api/markets/"):
		var sid := path.trim_prefix("/api/markets/").strip_edges()
		var snap := Game.market_snapshot()
		var found := _snapshot_system(snap, sid)
		if found.is_empty():
			code = "404 Not Found"
			body = JSON.stringify({ "error": "unknown system", "system": sid })
		else:
			body = JSON.stringify(found)
	elif path == "/api/factories" or path == "/api/outposts" or path == "/api/production":
		body = JSON.stringify(Game.factory_snapshot())
	elif path.begins_with("/api/factories/"):
		var sid := path.trim_prefix("/api/factories/").strip_edges()
		var found := _snapshot_system(Game.factory_snapshot(), sid)
		if found.is_empty():
			code = "404 Not Found"
			body = JSON.stringify({ "error": "unknown system", "system": sid })
		else:
			body = JSON.stringify(found)
	elif path == "/api/server":
		body = JSON.stringify(Net.server_snapshot())
	elif path == "/api/server/dashboard":
		body = JSON.stringify(_dashboard())
	elif path == "/api/server/logs":
		body = JSON.stringify(_logs(_query_int(query, "lines", 160)))
	elif path == "/api/players":
		body = JSON.stringify({ "generated_at": Time.get_datetime_string_from_system(true), "players": Net.players_snapshot() })
	elif path == "/api/galaxy":
		var details: Array = []
		var discovered_lookup := {}
		for sid in Game.discovered_systems:
			discovered_lookup[String(sid)] = true
		for sid in DB.system_ids_sorted():
			var id := String(sid)
			var data := DB.system_data(id)
			details.append({
				"id": id,
				"name": String(data.get("name", id)),
				"tier": int(data.get("tier", 0)),
				"core": bool(data.get("core", false)),
				"claimable": bool(data.get("claimable", false)),
				"risk": Game.system_risk(id),
				"generated": bool(data.get("generated", false)),
				"discovered": discovered_lookup.has(id),
			})
		body = JSON.stringify({
			"seed": Game.galaxy_seed,
			"core": DB.core_system_ids(),
			"systems": DB.system_ids_sorted(),
			"details": details,
			"discovered": Game.discovered_systems,
		})
	elif path == "/api/mods":
		body = JSON.stringify({
			"generated_at": Time.get_datetime_string_from_system(true),
			"hash": DB.content_hash,
			"mods": DB.mods,
			"warnings": DB.content_warnings,
		})
	elif path == "/api/content":
		body = JSON.stringify({
			"generated_at": Time.get_datetime_string_from_system(true),
			"hash": DB.content_hash,
			"valid": DB.content_valid(),
			"warnings": DB.content_warnings,
			"counts": {
				"items": DB.items.size(),
				"recipes": DB.recipes.size(),
				"systems": DB.systems.size(),
				"skills": DB.skills.size(),
				"contracts": DB.contracts.size(),
				"factory_modules": DB.factory_modules.size(),
				"salvage_tiers": DB.salvage.size(),
			},
		})
	elif path == "/api/orders":
		var orders := Game.trade_orders_snapshot()
		orders["generated_at"] = Time.get_datetime_string_from_system(true)
		body = JSON.stringify(orders)
	elif path == "/api/chat":
		body = JSON.stringify({
			"generated_at": Time.get_datetime_string_from_system(true),
			"online": Net.online_count(),
			"lines": Net.chat_lines(40),
			"leaderboard": Net.leaderboard(8),
		})
	elif path == "/api/admin/command":
		var result := _admin_command(method, headers, query, body_in)
		code = String(result.get("code", "200 OK"))
		body = JSON.stringify(result.get("body", {}))
	elif path == "/api/admin/mod/activate":
		var result := _admin_mod_activate(method, headers, body_in)
		code = String(result.get("code", "200 OK"))
		body = JSON.stringify(result.get("body", {}))
	elif path == "/api/admin/mod/deactivate":
		var result := _admin_mod_deactivate(method, headers, body_in)
		code = String(result.get("code", "200 OK"))
		body = JSON.stringify(result.get("body", {}))
	elif path == "/" or path == "/index.html":
		body = _web_index()
		content_type = "text/html; charset=utf-8"
	elif path == "/market.html" or path == "/factory.html" or path == "/server.html":
		body = FileAccess.get_file_as_string("res://web/%s" % path.trim_prefix("/"))
		content_type = "text/html; charset=utf-8"
	else:
		code = "404 Not Found"
		body = JSON.stringify({ "error": "not found", "path": path })
	var response := "HTTP/1.1 %s\r\nContent-Type: %s\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS\r\nAccess-Control-Allow-Headers: Content-Type, X-Admin-Token\r\nCache-Control: no-store\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [
		code, content_type, body.to_utf8_buffer().size(), body,
	]
	peer.put_data(response.to_utf8_buffer())
	peer.disconnect_from_host()


func _admin_command(method: String, headers: Dictionary, query: String, body_in: String) -> Dictionary:
	if method != "POST" and method != "GET":
		return { "code": "405 Method Not Allowed", "body": { "ok": false, "error": "POST required" } }
	if not (Net.is_host or Net.is_server):
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "not hosting a server" } }
	var token := String(headers.get("x-admin-token", ""))
	if token.is_empty():
		token = _query_param(query, "token")
	if token.is_empty() or token != Net.admin_token:
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "bad admin token" } }
	var command := ""
	if method == "POST":
		var parsed = JSON.parse_string(body_in)
		if parsed is Dictionary:
			command = String(parsed.get("command", ""))
	else:
		command = _query_param(query, "cmd")
	command = command.strip_edges()
	if command.is_empty():
		return { "code": "400 Bad Request", "body": { "ok": false, "error": "empty command" } }
	var output := Net.run_command(command)
	return {
		"code": "200 OK",
		"body": { "ok": true, "command": command, "output": output },
	}


func _admin_mod_activate(method: String, headers: Dictionary, body_in: String) -> Dictionary:
	if method != "POST":
		return { "code": "405 Method Not Allowed", "body": { "ok": false, "error": "POST required" } }
	if not (Net.is_host or Net.is_server):
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "not hosting a server" } }
	var token := String(headers.get("x-admin-token", ""))
	if token.is_empty() or token != Net.admin_token:
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "bad admin token" } }
	var parsed = JSON.parse_string(body_in)
	if not (parsed is Dictionary):
		return { "code": "400 Bad Request", "body": { "ok": false, "error": "invalid JSON" } }
	var package = parsed.get("package", parsed)
	if not (package is Dictionary):
		return { "code": "400 Bad Request", "body": { "ok": false, "error": "missing mod package" } }
	var result := Net.activate_runtime_mod(package)
	return {
		"code": "200 OK" if bool(result.get("ok", false)) else "400 Bad Request",
		"body": result,
	}


func _admin_mod_deactivate(method: String, headers: Dictionary, body_in: String) -> Dictionary:
	if method != "POST":
		return { "code": "405 Method Not Allowed", "body": { "ok": false, "error": "POST required" } }
	if not (Net.is_host or Net.is_server):
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "not hosting a server" } }
	var token := String(headers.get("x-admin-token", ""))
	if token.is_empty() or token != Net.admin_token:
		return { "code": "403 Forbidden", "body": { "ok": false, "error": "bad admin token" } }
	var parsed = JSON.parse_string(body_in)
	if not (parsed is Dictionary):
		return { "code": "400 Bad Request", "body": { "ok": false, "error": "invalid JSON" } }
	var id := String(parsed.get("id", "")).strip_edges()
	if id.is_empty():
		var pkg = parsed.get("package", {})
		if pkg is Dictionary:
			id = String(pkg.get("id", "")).strip_edges()
	if id.is_empty():
		return { "code": "400 Bad Request", "body": { "ok": false, "error": "missing mod id" } }
	var result := Net.deactivate_runtime_mod(id)
	return {
		"code": "200 OK" if bool(result.get("ok", false)) else "400 Bad Request",
		"body": result,
	}


func _dashboard() -> Dictionary:
	return {
		"generated_at": Time.get_datetime_string_from_system(true),
		"server": Net.server_snapshot(),
		"players": Net.players_snapshot(),
		"ledger": {
			"mode": Ledger.mode_label(),
			"corporations": Ledger.corporations.size(),
			"contracts": Ledger.open_contracts().size(),
			"orders": Ledger.open_orders().size(),
			"territory": Ledger.territory.size(),
		},
		"logs": _logs(160),
	}


func _logs(max_lines: int) -> Dictionary:
	return {
		"generated_at": Time.get_datetime_string_from_system(true),
		"debug": _tail_file(DebugLog.log_path, max_lines),
		"server": _tail_file(ServerLog.path, max_lines) if ServerLog.enabled else [],
	}


func _tail_file(path: String, max_lines: int) -> Array:
	if path.is_empty() or not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var length := file.get_length()
	if length <= 0:
		file.close()
		return []
	var start := maxi(0, length - LOG_CHUNK)
	file.seek(start)
	var text := file.get_buffer(length - start).get_string_from_utf8()
	file.close()
	var lines := text.split("\n")
	if start > 0 and lines.size() > 1:
		lines.remove_at(0)
	var out: Array = []
	var begin := maxi(0, lines.size() - maxi(1, max_lines))
	for i in range(begin, lines.size()):
		var line := String(lines[i]).strip_edges()
		if not line.is_empty():
			out.append(line)
	return out


func _snapshot_system(snap: Dictionary, sid: String) -> Dictionary:
	for sys in snap.get("systems", []):
		if String(sys.get("id", "")) == sid:
			return sys
	return {}


func _query_param(query: String, key: String) -> String:
	for pair in query.split("&"):
		var idx := pair.find("=")
		if idx < 0:
			continue
		if pair.substr(0, idx) == key:
			return pair.substr(idx + 1)
	return ""


func _query_int(query: String, key: String, fallback: int) -> int:
	var value := _query_param(query, key)
	return clampi(int(value), 20, 500) if value.is_valid_int() else fallback


func _web_index() -> String:
	return """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Orebound API</title>
<style>
body{margin:0;font-family:ui-monospace,Consolas,monospace;background:#070d16;color:#dbe7f3;padding:48px}
h1{color:#4fd1ff;letter-spacing:.16em;margin:0 0 8px}p{color:#7f90a8;max-width:760px;line-height:1.6}
a{display:block;color:#ffcf6b;font-size:18px;margin:18px 0;text-decoration:none}a:hover{color:#6ee7a8}
code{color:#6ee7a8}.card{background:#0c1724;border:1px solid #1d3448;border-radius:8px;padding:22px 26px;max-width:760px}
</style></head><body><div class="card">
<h1>ORE BOUND // LOCAL API</h1>
<p>The game or dedicated server is running. These pages auto-refresh from the local API.</p>
<a href="/server.html">Live server dashboard, players, logs and admin &rarr;</a>
<a href="/market.html">Live markets &rarr;</a>
<a href="/factory.html">Factories, outposts, production and server data &rarr;</a>
<p>Raw JSON: <code>/api/server/dashboard</code> &middot; <code>/api/server/logs</code> &middot; <code>/api/markets</code> &middot; <code>/api/factories</code> &middot; <code>/api/orders</code> &middot; <code>/api/chat</code> &middot; <code>/api/content</code> &middot; <code>/api/server</code> &middot; <code>/api/players</code> &middot; <code>/api/health</code></p>
</div></body></html>"""
