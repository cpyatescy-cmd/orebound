extends Node
## Small local HTTP API exposing live market prices for external tools.
## GET /api/markets            all systems
## GET /api/markets/<system>   one system
## GET /api/health             liveness
## CORS is open so a local webpage can read it directly.

const PORT := 8787

var _server := TCPServer.new()
var _clients: Array = []
var _retry := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_listen()


func _listen() -> void:
	var err := _server.listen(PORT, "127.0.0.1")
	if err == OK:
		print("[MarketAPI] http://127.0.0.1:%d/api/markets" % PORT)
		_retry = 0.0
	else:
		# Another game or test process may already own the port. Keep the game
		# quiet and retry later instead of logging a spurious engine error.
		print("[MarketAPI] port %d busy; retrying in 10s" % PORT)
		_retry = 10.0


func _process(delta: float) -> void:
	if not _server.is_listening():
		_retry -= delta
		if _retry <= 0.0:
			_listen()
		return
	while _server.is_connection_available():
		_clients.append(_server.take_connection())
	for client in _clients.duplicate():
		var peer: StreamPeerTCP = client
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_clients.erase(client)
			continue
		if peer.get_available_bytes() <= 0:
			continue
		var raw := peer.get_utf8_string(peer.get_available_bytes())
		if not raw.contains("\r\n\r\n"):
			continue
		_respond(peer, raw)
		_clients.erase(client)


func _respond(peer: StreamPeerTCP, raw: String) -> void:
	var first := raw.split("\r\n")[0]
	var path := "/"
	var parts := first.split(" ")
	if parts.size() >= 2:
		path = parts[1].split("?")[0]
	var body := ""
	var code := "200 OK"
	var content_type := "application/json; charset=utf-8"
	if path == "/api/health":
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
	elif path == "/api/players":
		body = JSON.stringify({ "generated_at": Time.get_datetime_string_from_system(true), "players": Net.players_snapshot() })
	elif path == "/api/galaxy":
		body = JSON.stringify({
			"seed": Game.galaxy_seed,
			"core": DB.core_system_ids(),
			"systems": DB.system_ids_sorted(),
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
	elif path == "/" or path == "/index.html":
		body = _web_index()
		content_type = "text/html; charset=utf-8"
	elif path == "/market.html" or path == "/factory.html":
		body = FileAccess.get_file_as_string("res://web/%s" % path.trim_prefix("/"))
		content_type = "text/html; charset=utf-8"
	else:
		code = "404 Not Found"
		body = JSON.stringify({ "error": "not found", "path": path })
	var response := "HTTP/1.1 %s\r\nContent-Type: %s\r\nAccess-Control-Allow-Origin: *\r\nCache-Control: no-store\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [
		code, content_type, body.to_utf8_buffer().size(), body,
	]
	peer.put_data(response.to_utf8_buffer())
	peer.disconnect_from_host()


func _snapshot_system(snap: Dictionary, sid: String) -> Dictionary:
	for sys in snap.get("systems", []):
		if String(sys.get("id", "")) == sid:
			return sys
	return {}


func _web_index() -> String:
	return """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Orebound API</title>
<style>
body{margin:0;font-family:ui-monospace,Consolas,monospace;background:#070d16;color:#dbe7f3;padding:48px}
h1{color:#4fd1ff;letter-spacing:.16em;margin:0 0 8px}p{color:#7f90a8;max-width:720px;line-height:1.6}
a{display:block;color:#ffcf6b;font-size:18px;margin:18px 0;text-decoration:none}a:hover{color:#6ee7a8}
code{color:#6ee7a8}.card{background:#0c1724;border:1px solid #1d3448;border-radius:8px;padding:22px 26px;max-width:760px}
</style></head><body><div class="card">
<h1>ORE BOUND // LOCAL API</h1>
<p>The game or dedicated server is running. These pages auto-refresh from the local API.</p>
<a href="/market.html">Live markets &rarr;</a>
<a href="/factory.html">Factories, outposts, production and server data &rarr;</a>
<p>Raw JSON: <code>/api/markets</code> &middot; <code>/api/factories</code> &middot; <code>/api/orders</code> &middot; <code>/api/chat</code> &middot; <code>/api/content</code> &middot; <code>/api/server</code> &middot; <code>/api/players</code> &middot; <code>/api/health</code></p>
</div></body></html>"""
