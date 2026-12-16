extends Node
## Direct client <-> client multiplayer scaffolding and the headless server
## runtime. The host is peer 1 and relays lightweight player state. A real
## dedicated deployment can run this same node headless with `--server`; the
## admin console and HTTP snapshots are designed for that split later.

signal players_changed(players: Dictionary)
signal remote_state(peer_id: int, pos: Vector2, rot: float, system_id: String, credits: int)
signal remote_left(peer_id: int)
signal connected
signal disconnected
signal welcome_received(seed_value: int, game_mode: String)
signal invite_ready(code: String)
signal notice(text: String)
signal chat_received(from_name: String, text: String, channel: String)
signal mod_activated(package: Dictionary)
signal mod_deactivated(id: String)

const MAX_PLAYERS := 8
const DEFAULT_PORT := 8790
const ADMIN_PORT := 8788
const MODE_ONLINE := "online"
## Player-vs-player damage is only permitted in systems at this tier or higher.
const PVP_MIN_TIER := 2
const CHAT_MAX_LINES := 80
const CHAT_MAX_LEN := 160
const CHAT_COOLDOWN := 0.35

var mode := "off"
var is_host := false
var is_server := false
var is_client := false
var port := DEFAULT_PORT
var invite_code := ""
var host_name := "Host"
var session_token := ""
var admin_token := ""
var players: Dictionary = {}
var peer_addresses: Dictionary = {}
var scores: Dictionary = {}
var last_error := ""
var started_at := 0
var _pending_name := "Pilot"
var _pending_avatar := "vey"
var _pending_code := ""
var _publish_timer := 0.0
var _signals_bound := false
var _rejoin_timer := -1.0
var _rejoin_code := ""
var _rejoin_name := ""
var _rejoin_avatar := "vey"
var _rejoining := false
var _admin_server := TCPServer.new()
var _admin_clients: Array = []
var _admin_buffers: Dictionary = {}
var _admin_enabled := false
var _console_log: Array = []
var chat_log: Array = []
var _last_dm: Dictionary = {}
var _chat_times: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	started_at = Time.get_ticks_msec()


func _process(delta: float) -> void:
	_poll_admin()
	if _rejoin_timer > 0.0:
		_rejoin_timer -= delta
		if _rejoin_timer <= 0.0:
			_perform_rejoin()
		return
	_publish_timer += delta
	if connection_ready() and _publish_timer >= 0.1:
		_publish_timer = 0.0
		publish_local_state()


# ---------------------------------------------------------------- lifecycle

func active() -> bool:
	return mode != "off"


func connection_ready() -> bool:
	## A client can join asynchronously; do not send RPCs until ENet reports
	## the connection is established. Hosts are usable as soon as they listen.
	if not active():
		return false
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer:
		return false
	if is_host:
		return true
	return peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func online_count() -> int:
	var count := 0
	for peer_id in players.keys():
		if is_server and int(peer_id) == 1:
			continue
		count += 1
	return count


func host_game(p_name: String, p_port: int = DEFAULT_PORT, p_avatar: String = "vey") -> bool:
	close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p_port, MAX_PLAYERS)
	if err != OK:
		last_error = "Could not listen on port %d (error %d)" % [p_port, err]
		notice.emit(last_error)
		return false
	multiplayer.multiplayer_peer = peer
	mode = MODE_ONLINE
	is_host = true
	is_client = false
	port = p_port
	host_name = sanitize_name(p_name)
	MarketAPI.start()
	session_token = _make_token()
	admin_token = Crypto.new().generate_random_bytes(16).hex_encode()
	invite_code = make_invite_code(local_ip(), port, session_token)
	players.clear()
	peer_addresses.clear()
	scores.clear()
	_bind_multiplayer()
	if not is_server:
		_register_player(1, host_name, p_avatar)
	started_at = Time.get_ticks_msec()
	_append_chat("SYSTEM", "Channel online. Press T to chat. /help lists commands.", "system")
	invite_ready.emit(invite_code)
	notice.emit("Hosting %s on port %d. Invite code ready." % [mode.to_upper(), port])
	players_changed.emit(players)
	print("[NET] hosting %s on %s:%d  code=%s" % [mode, local_ip(), port, invite_code])
	print("[NET] admin web: http://127.0.0.1:8787/server.html?token=%s" % admin_token)
	return true


func join_game(code: String, p_name: String, p_avatar: String = "vey") -> bool:
	var info := parse_invite_code(code)
	if info.is_empty():
		last_error = "Invalid invite code"
		notice.emit(last_error)
		return false
	close()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(String(info["ip"]), int(info["port"]))
	if err != OK:
		last_error = "Could not connect to %s:%d (error %d)" % [String(info["ip"]), int(info["port"]), err]
		notice.emit(last_error)
		return false
	multiplayer.multiplayer_peer = peer
	mode = "client"
	is_client = true
	invite_code = code.strip_edges()
	session_token = String(info["token"])
	_pending_name = sanitize_name(p_name)
	_pending_avatar = p_avatar if Game.is_valid_avatar(p_avatar) else String(Game.AVATAR_IDS[0])
	_pending_code = invite_code
	port = int(info["port"])
	players.clear()
	peer_addresses.clear()
	scores.clear()
	_bind_multiplayer()
	MarketAPI.stop()
	print("[NET] joining %s:%d" % [String(info["ip"]), port])
	return true


func start_dedicated_server(p_name: String, p_port: int, seed_value: int, log_file: String = "") -> bool:
	is_server = true
	_admin_enabled = true
	ServerLog.start(log_file)
	if not host_game(p_name, p_port):
		ServerLog.error("Could not start dedicated server: %s" % last_error)
		return false
	if seed_value != 0:
		Game.new_galaxy(seed_value)
	_start_admin_console()
	Ledger.load_server_state()
	ServerLog.info("Dedicated server mode=%s port=%d seed=%d mods=%d" % [mode, port, Game.galaxy_seed, DB.mods.size()])
	print("============================================================")
	print(" OREBOUND DEDICATED SERVER")
	print(" mode=%s  port=%d  max_players=%d  seed=%d" % [mode, port, MAX_PLAYERS, Game.galaxy_seed])
	print(" invite=%s" % invite_code)
	print(" admin console: 127.0.0.1:%d   (type help, or run .\\play.ps1 -Admin)" % ADMIN_PORT)
	print(" admin web:   http://127.0.0.1:8787/server.html?token=%s" % admin_token)
	print(" data API:    http://127.0.0.1:8787/api/server")
	print(" log:         %s" % ServerLog.absolute_path())
	print(" stop:        .\\play.bat -Stop   (Ctrl-C force-quits)")
	print("============================================================")
	return true


func close() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "off"
	is_host = false
	is_client = false
	invite_code = ""
	session_token = ""
	players.clear()
	peer_addresses.clear()
	scores.clear()
	chat_log.clear()
	_last_dm.clear()
	_chat_times.clear()
	stop_admin_console()
	if not _rejoining:
		MarketAPI.start()
	players_changed.emit(players)


func _bind_multiplayer() -> void:
	if _signals_bound:
		return
	_signals_bound = true
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _on_connected_to_server() -> void:
	print("[NET] connected, sending hello")
	rpc_id(1, "hello", _pending_name, session_token, DB.content_hash, _pending_avatar)


func content_matches(hash: String) -> bool:
	return not hash.is_empty() and hash == DB.content_hash


func _on_connection_failed() -> void:
	last_error = "Connection failed"
	is_client = false
	mode = "off"
	multiplayer.multiplayer_peer = null
	MarketAPI.start()
	notice.emit(last_error)
	disconnected.emit()


func _on_server_disconnected() -> void:
	last_error = "Host disconnected"
	is_client = false
	mode = "off"
	multiplayer.multiplayer_peer = null
	players.clear()
	peer_addresses.clear()
	players_changed.emit(players)
	MarketAPI.start()
	notice.emit(last_error)
	disconnected.emit()


func _on_peer_connected(peer_id: int) -> void:
	if is_host:
		print("[NET] peer %d connected" % peer_id)
		if ServerLog.enabled:
			ServerLog.net("peer %d connected" % peer_id)
		players_changed.emit(players)


func _on_peer_disconnected(peer_id: int) -> void:
	print("[NET] peer %d disconnected" % peer_id)
	if ServerLog.enabled:
		ServerLog.net("peer %d disconnected" % peer_id)
	var who := String(players.get(peer_id, {}).get("name", "peer %d" % peer_id))
	players.erase(peer_id)
	if active():
		_broadcast_chat("SYSTEM", "%s left the channel" % who, "system")
	scores.erase(str(peer_id))
	peer_addresses.erase(str(peer_id))
	players_changed.emit(players)
	remote_left.emit(peer_id)
	if is_host and active():
		rpc("sync_players", players)


func _register_player(peer_id: int, p_name: String, p_avatar: String = "vey", address: String = "") -> void:
	var avatar := p_avatar if Game.is_valid_avatar(p_avatar) else String(Game.AVATAR_IDS[0])
	players[peer_id] = {
		"name": sanitize_name(p_name),
		"avatar": avatar,
		"system": Game.current_system,
		"credits": Game.credits,
		"score": 0,
		"host": peer_id == 1,
		"ready": true,
	}
	peer_addresses[str(peer_id)] = address
	if not scores.has(str(peer_id)):
		scores[str(peer_id)] = 0


func _name_in_use(name: String, except_peer: int = 0) -> bool:
	var wanted := sanitize_name(name).to_lower()
	for peer_id in players.keys():
		if int(peer_id) == except_peer:
			continue
		if String(players[peer_id].get("name", "")).to_lower() == wanted:
			return true
	return false


func _peer_address(peer_id: int) -> String:
	if not (multiplayer.multiplayer_peer is ENetMultiplayerPeer):
		return ""
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var packet := enet.get_peer(peer_id)
	if packet == null:
		return ""
	return String(packet.get_remote_address())


func _is_local_address(address: String) -> bool:
	if address.is_empty():
		return false
	if address == "127.0.0.1" or address == "::1":
		return true
	var server_ip := local_ip()
	return not server_ip.is_empty() and address == server_ip


# ---------------------------------------------------------------- RPC

@rpc("any_peer", "call_remote", "reliable")
func hello(p_name: String, token: String, content_hash: String = "", p_avatar: String = "vey") -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if token != session_token:
		rpc_id(peer_id, "kicked", "Invalid session token")
		return
	if not content_matches(content_hash):
		if DB.has_runtime_mod() and content_hash == DB.base_content_hash:
			rpc_id(peer_id, "apply_runtime_mod", DB.runtime_mod_package)
		else:
			rpc_id(peer_id, "kicked", "Content mismatch. Host hash %s, client hash %s." % [
				DB.content_hash.substr(0, 12), content_hash.substr(0, 12),
			])
			if ServerLog.enabled:
				ServerLog.warn("Rejected peer %d: content hash mismatch" % peer_id)
			return
	if players.size() >= MAX_PLAYERS:
		rpc_id(peer_id, "kicked", "Server is full (8 players)")
		return
	var clean_name := sanitize_name(p_name)
	if clean_name.is_empty():
		clean_name = "Pilot"
	if _name_in_use(clean_name):
		rpc_id(peer_id, "kicked", "Callsign already in use")
		return
	var address := _peer_address(peer_id)
	if _is_local_address(address):
		# A dedicated server may run one local player instance. A player-hosted
		# game already has its one local player (the host), so it may not.
		if not is_server:
			rpc_id(peer_id, "kicked", "A player instance is already running on this machine")
			return
		for existing in peer_addresses.values():
			if _is_local_address(String(existing)):
				rpc_id(peer_id, "kicked", "Only one local player may join the dedicated server")
				return
	else:
		for existing in peer_addresses.values():
			if not String(existing).is_empty() and String(existing) == address:
				rpc_id(peer_id, "kicked", "Another player is already connected from this machine")
				return
	_register_player(peer_id, clean_name, p_avatar, address)
	print("[NET] %s joined as peer %d" % [clean_name, peer_id])
	if ServerLog.enabled:
		ServerLog.net("%s joined as peer %d" % [clean_name, peer_id])
	rpc_id(peer_id, "welcome", Game.galaxy_seed, players, session_token)
	Ledger.send_snapshot(peer_id)
	rpc("sync_players", players)
	players_changed.emit(players)
	notice.emit("%s joined" % sanitize_name(p_name))
	_broadcast_chat("SYSTEM", "%s joined the channel" % sanitize_name(p_name), "system")


@rpc("authority", "call_remote", "reliable")
func welcome(seed_value: int, roster: Dictionary, _token: String) -> void:
	mode = MODE_ONLINE
	players = roster
	players_changed.emit(players)
	welcome_received.emit(seed_value, mode)
	_append_chat("SYSTEM", "Connected to server. Press T to chat. /help lists commands.", "system")
	notice.emit("Joined session. Seed %d. PVP is enabled in tier %d+ systems." % [seed_value, PVP_MIN_TIER])
	connected.emit()


@rpc("authority", "call_remote", "reliable")
func kicked(reason: String) -> void:
	last_error = reason
	notice.emit("Kicked: %s" % reason)
	close()
	disconnected.emit()


@rpc("authority", "call_remote", "reliable")
func sync_players(roster: Dictionary) -> void:
	players = roster
	players_changed.emit(players)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func submit_state(pos: Vector2, rot: float, system_id: String, credits: int) -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not players.has(peer_id):
		return
	players[peer_id]["system"] = system_id
	players[peer_id]["credits"] = credits
	rpc("apply_remote_state", peer_id, pos, rot, system_id, credits)
	_apply_remote_state(peer_id, pos, rot, system_id, credits)


@rpc("authority", "call_remote", "unreliable_ordered")
func apply_remote_state(peer_id: int, pos: Vector2, rot: float, system_id: String, credits: int) -> void:
	_apply_remote_state(peer_id, pos, rot, system_id, credits)


func _apply_remote_state(peer_id: int, pos: Vector2, rot: float, system_id: String, credits: int) -> void:
	if players.has(peer_id):
		players[peer_id]["system"] = system_id
		players[peer_id]["credits"] = credits
	remote_state.emit(peer_id, pos, rot, system_id, credits)


func local_peer_id() -> int:
	if not active():
		return 1
	var id := multiplayer.get_unique_id()
	return id if id != 0 else 1


func pvp_allowed(system_id: String) -> bool:
	## PVP is a property of the system, not the session. Tier 0-1 space is
	## protected; from tier 2 outward players may damage each other.
	if system_id.is_empty():
		return false
	return int(DB.system_data(system_id).get("tier", 0)) >= PVP_MIN_TIER


func report_pvp_damage(target_peer: int, amount: float) -> void:
	## Called by the attacking client when its weapons hit a remote player.
	var self_id := local_peer_id()
	if not connection_ready() or amount <= 0.0:
		return
	if target_peer == self_id or not players.has(target_peer):
		return
	if not pvp_allowed(Game.current_system):
		return
	if is_host:
		_route_pvp_damage(self_id, target_peer, amount)
	else:
		rpc_id(1, "request_pvp_damage", target_peer, amount)


@rpc("any_peer", "call_remote", "reliable")
func request_pvp_damage(target_peer: int, amount: float) -> void:
	if not is_host:
		return
	var attacker := multiplayer.get_remote_sender_id()
	if attacker <= 0:
		return
	_route_pvp_damage(attacker, target_peer, amount)


func _route_pvp_damage(attacker: int, target: int, amount: float) -> void:
	## Host-side gate: both pilots must be in the same tier 2+ system.
	if attacker == target or amount <= 0.0:
		return
	if not players.has(attacker) or not players.has(target):
		return
	var attacker_system := String(players[attacker].get("system", ""))
	var target_system := String(players[target].get("system", ""))
	if attacker_system.is_empty() or attacker_system != target_system:
		return
	if not pvp_allowed(attacker_system):
		return
	var damage := clampf(amount, 0.0, 500.0)
	if target == 1:
		_apply_pvp_damage(damage, attacker)
	else:
		rpc_id(target, "receive_pvp_damage", damage, attacker)


@rpc("authority", "call_remote", "reliable")
func receive_pvp_damage(amount: float, attacker_peer: int) -> void:
	_apply_pvp_damage(amount, attacker_peer)


func _apply_pvp_damage(amount: float, attacker_peer: int) -> void:
	var attacker_name := String(players.get(attacker_peer, {}).get("name", "Pilot"))
	Game.damage_player(amount)
	Game.enter_combat("pvp")
	notice.emit("PVP hit from %s for %d damage" % [attacker_name, int(round(amount))])


func transfer_cargo(target_peer_id: int, item_id: String, amount: int) -> bool:
	## Called after the sender has already reserved the cargo locally.
	if not connection_ready() or amount <= 0 or not DB.has_item(item_id):
		return false
	var self_id := local_peer_id()
	if target_peer_id == self_id or not players.has(target_peer_id):
		return false
	if String(players[target_peer_id].get("system", "")) != Game.current_system:
		return false
	if is_host:
		_route_cargo_transfer(self_id, target_peer_id, item_id, amount)
	else:
		rpc_id(1, "request_cargo_transfer", target_peer_id, item_id, amount)
	return true


func _route_cargo_transfer(sender_peer: int, target_peer: int, item_id: String, amount: int) -> void:
	if target_peer == 1:
		_deliver_cargo_transfer(sender_peer, 1, item_id, amount)
	else:
		rpc_id(target_peer, "receive_cargo_transfer", sender_peer, item_id, amount)


@rpc("any_peer", "call_remote", "reliable")
func request_cargo_transfer(target_peer: int, item_id: String, amount: int) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		return
	if not players.has(sender) or not players.has(target_peer):
		rpc_id(sender, "receive_cargo_transfer_error", item_id, amount, "Target pilot is offline")
		return
	if sender == target_peer:
		rpc_id(sender, "receive_cargo_transfer_error", item_id, amount, "Choose another pilot")
		return
	if String(players[sender].get("system", "")) != String(players[target_peer].get("system", "")):
		rpc_id(sender, "receive_cargo_transfer_error", item_id, amount, "Target pilot is in another system")
		return
	if amount <= 0 or not DB.has_item(item_id):
		rpc_id(sender, "receive_cargo_transfer_error", item_id, amount, "Invalid cargo transfer")
		return
	_route_cargo_transfer(sender, target_peer, item_id, amount)


@rpc("authority", "call_remote", "reliable")
func receive_cargo_transfer(sender_peer: int, item_id: String, amount: int) -> void:
	_deliver_cargo_transfer(sender_peer, local_peer_id(), item_id, amount)


func _deliver_cargo_transfer(sender_peer: int, target_peer: int, item_id: String, amount: int) -> void:
	var accepted := Game.add_item(item_id, amount)
	if accepted > 0:
		Game.toast.emit("Received %d %s from %s" % [
			accepted, DB.item_name(item_id), String(players.get(sender_peer, {}).get("name", "Pilot")),
		], Color("#6ee7a8"))
	if is_host:
		_finish_cargo_transfer(sender_peer, item_id, amount, accepted, target_peer)
	else:
		rpc_id(1, "submit_cargo_transfer_result", sender_peer, item_id, amount, accepted)


@rpc("any_peer", "call_remote", "reliable")
func submit_cargo_transfer_result(sender_peer: int, item_id: String, amount: int, accepted: int) -> void:
	if not is_host:
		return
	var target_peer := multiplayer.get_remote_sender_id()
	if target_peer <= 0:
		return
	_finish_cargo_transfer(sender_peer, item_id, amount, accepted, target_peer)


func _finish_cargo_transfer(sender_peer: int, item_id: String, amount: int, accepted: int, target_peer: int) -> void:
	var target_name := String(players.get(target_peer, {}).get("name", "Pilot"))
	if sender_peer == 1:
		Game.resolve_cargo_transfer(item_id, amount, accepted, target_name)
	elif players.has(sender_peer):
		rpc_id(sender_peer, "receive_cargo_transfer_result", item_id, amount, accepted, target_name)


@rpc("authority", "call_remote", "reliable")
func receive_cargo_transfer_result(item_id: String, amount: int, accepted: int, target_name: String) -> void:
	Game.resolve_cargo_transfer(item_id, amount, accepted, target_name)


@rpc("authority", "call_remote", "reliable")
func receive_cargo_transfer_error(item_id: String, amount: int, reason: String) -> void:
	Game.cancel_cargo_transfer(item_id, amount, reason)


@rpc("authority", "call_remote", "reliable")
func server_message(text: String) -> void:
	notice.emit(text)


@rpc("any_peer", "call_remote", "reliable")
func report_score(points: int) -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 0 or not players.has(peer_id):
		return
	points = clampi(points, 0, 100000)
	scores[str(peer_id)] = int(scores.get(str(peer_id), 0)) + points
	players[peer_id]["score"] = int(scores.get(str(peer_id), 0))
	rpc("sync_players", players)


func publish_local_state() -> void:
	if not connection_ready():
		return
	var pos := Vector2.ZERO
	var rot := 0.0
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		var main := tree.current_scene
		var ship_obj = main.get("ship")
		if ship_obj != null and is_instance_valid(ship_obj):
			pos = ship_obj.global_position
			rot = ship_obj.rotation
	if is_host and not is_server:
		_apply_remote_state(1, pos, rot, Game.current_system, Game.credits)
		rpc("apply_remote_state", 1, pos, rot, Game.current_system, Game.credits)
	elif not is_host:
		rpc_id(1, "submit_state", pos, rot, Game.current_system, Game.credits)


# ---------------------------------------------------------------- runtime mods

func activate_runtime_mod(package: Dictionary) -> Dictionary:
	## Host/server-only runtime activation. Applies the package locally, asks
	## connected clients to apply it and reconnect, then clears the client
	## roster so their rejoin is not rejected as a duplicate connection.
	if not (is_host or is_server):
		return { "ok": false, "error": "only the host or dedicated server can activate mods" }
	if not DB.activate_runtime_balance_mod(package):
		return { "ok": false, "error": "invalid runtime mod package" }
	var clients := 0
	for peer_id in players.keys():
		var pid := int(peer_id)
		if pid == 1:
			continue
		rpc_id(pid, "mod_rejoin", package)
		clients += 1
	var host_record = players.get(1, {})
	players.clear()
	peer_addresses.clear()
	scores.clear()
	if host_record is Dictionary and not host_record.is_empty() and not is_server:
		players[1] = host_record
		peer_addresses["1"] = ""
		scores["1"] = 0
	players_changed.emit(players)
	rpc("sync_players", players)
	mod_activated.emit(package)
	var id := String(package.get("id", ""))
	notice.emit("Server mod activated: %s. %d pilot(s) reconnecting." % [id, clients])
	if ServerLog.enabled:
		ServerLog.info("Runtime mod activated: %s (%d clients reconnecting)" % [id, clients])
	return {
		"ok": true, "id": id, "clients": clients,
		"content_hash": DB.content_hash,
	}


func deactivate_runtime_mod(id: String = "") -> Dictionary:
	## Host/server-only. Restores the base content set, asks clients to do the
	## same and reconnect, and clears their roster entries so rejoin succeeds.
	if not (is_host or is_server):
		return { "ok": false, "error": "only the host or dedicated server can deactivate mods" }
	if not DB.has_runtime_mod():
		return { "ok": false, "error": "no runtime mod is active" }
	var active_id := String(DB.runtime_mod_package.get("id", ""))
	if not id.is_empty() and id != active_id:
		return { "ok": false, "error": "mod is not active" }
	if not DB.deactivate_runtime_balance_mod(active_id):
		return { "ok": false, "error": "mod could not be deactivated" }
	var clients := 0
	for peer_id in players.keys():
		var pid := int(peer_id)
		if pid == 1:
			continue
		rpc_id(pid, "mod_deactivate", active_id)
		clients += 1
	var host_record = players.get(1, {})
	players.clear()
	peer_addresses.clear()
	scores.clear()
	if host_record is Dictionary and not host_record.is_empty() and not is_server:
		players[1] = host_record
		peer_addresses["1"] = ""
		scores["1"] = 0
	players_changed.emit(players)
	rpc("sync_players", players)
	mod_deactivated.emit(active_id)
	notice.emit("Server mod deactivated: %s. %d pilot(s) reconnecting." % [active_id, clients])
	if ServerLog.enabled:
		ServerLog.info("Runtime mod deactivated: %s (%d clients reconnecting)" % [active_id, clients])
	return {
		"ok": true, "id": active_id, "clients": clients,
		"content_hash": DB.content_hash,
	}


func _perform_rejoin() -> void:
	var code := _rejoin_code
	var join_name := _rejoin_name
	var avatar := _rejoin_avatar
	_rejoin_timer = -1.0
	if code.is_empty() or join_name.is_empty():
		notice.emit("Server mod applied. Return to the menu and join again.")
		disconnected.emit()
		return
	_rejoining = true
	close()
	var ok := join_game(code, join_name, avatar)
	_rejoining = false
	if not ok:
		notice.emit("Rejoin after mod activation failed: %s" % last_error)
		disconnected.emit()


@rpc("authority", "call_remote", "reliable")
func apply_runtime_mod(package: Dictionary) -> void:
	if DB.activate_runtime_balance_mod(package):
		mod_activated.emit(package)
		notice.emit("Server mod applied: %s" % String(package.get("name", package.get("id", "mod"))))


@rpc("authority", "call_remote", "reliable")
func mod_rejoin(package: Dictionary) -> void:
	if not DB.activate_runtime_balance_mod(package):
		notice.emit("Server mod could not be applied locally")
		return
	mod_activated.emit(package)
	_rejoin_code = invite_code
	_rejoin_name = _pending_name
	_rejoin_avatar = _pending_avatar
	_rejoin_timer = 2.0
	notice.emit("Server activated %s. Reconnecting to receive the new mod set…" % String(package.get("name", package.get("id", "mod"))))


@rpc("authority", "call_remote", "reliable")
func mod_deactivate(id: String) -> void:
	if not DB.deactivate_runtime_balance_mod(id):
		notice.emit("Server mod could not be deactivated locally")
		return
	mod_deactivated.emit(id)
	_rejoin_code = invite_code
	_rejoin_name = _pending_name
	_rejoin_avatar = _pending_avatar
	_rejoin_timer = 2.0
	notice.emit("Server deactivated %s. Reconnecting with base content..." % id)


# ---------------------------------------------------------------- chat / social

func sanitize_chat(value: String) -> String:
	var clean := value.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	clean = clean.strip_edges()
	if clean.length() > CHAT_MAX_LEN:
		clean = clean.substr(0, CHAT_MAX_LEN)
	return clean


func send_chat(text: String, channel: String = "local") -> bool:
	var clean := sanitize_chat(text)
	if clean.is_empty():
		return false
	if is_client:
		if not connection_ready():
			return false
		rpc_id(1, "relay_chat", clean, channel)
	elif is_host:
		_handle_chat(1, clean, channel)
	else:
		_append_chat("SYSTEM", clean, "system")
	return true


func leaderboard(limit: int = 8) -> Array:
	var out: Array = []
	for peer_id in players.keys():
		var p: Dictionary = players[peer_id]
		var score := int(scores.get(str(peer_id), p.get("score", 0)))
		out.append({
			"peer_id": int(peer_id),
			"name": String(p.get("name", "Pilot")),
			"score": score,
			"system": String(p.get("system", "")),
			"host": bool(p.get("host", false)),
		})
	out.sort_custom(func(a, b):
		if int(a["score"]) == int(b["score"]):
			return String(a["name"]) < String(b["name"])
		return int(a["score"]) > int(b["score"])
	)
	if limit > 0:
		out = out.slice(0, limit)
	return out


func chat_lines(limit: int = 8) -> Array:
	var out: Array = []
	var start := maxi(0, chat_log.size() - limit)
	for entry in chat_log.slice(start):
		var line := "[%s] %s: %s" % [
			String(entry.get("time", "")), String(entry.get("from", "")), String(entry.get("text", "")),
		]
		if String(entry.get("channel", "")) == "system":
			if String(entry.get("from", "")) == "SYSTEM":
				line = "[%s] %s" % [String(entry.get("time", "")), String(entry.get("text", ""))]
			else:
				line = "[%s] %s %s" % [
					String(entry.get("time", "")), String(entry.get("from", "")), String(entry.get("text", "")),
				]
		elif String(entry.get("channel", "")) == "emote":
			line = "[%s] * %s %s" % [
				String(entry.get("time", "")), String(entry.get("from", "")), String(entry.get("text", "")),
			]
		out.append(line)
	return out


@rpc("any_peer", "call_remote", "reliable")
func relay_chat(text: String, channel: String) -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not players.has(peer_id):
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - float(_chat_times.get(peer_id, 0.0)) < CHAT_COOLDOWN:
		return
	_chat_times[peer_id] = now
	if channel not in ["local", "emote"]:
		channel = "local"
	_handle_chat(peer_id, sanitize_chat(text), channel)


@rpc("authority", "call_remote", "reliable")
func receive_chat(from_name: String, text: String, channel: String) -> void:
	_append_chat(sanitize_name(from_name), sanitize_chat(text), channel)


func _handle_chat(sender_id: int, text: String, channel: String) -> void:
	var clean := sanitize_chat(text)
	if clean.is_empty():
		return
	var sender_name := String(players.get(sender_id, {}).get("name", "Pilot"))
	var body := clean
	var cmd := ""
	var rest := ""
	if body.begins_with("/"):
		body = body.substr(1)
		var parts := body.split(" ", false, 1)
		cmd = String(parts[0]).to_lower()
		rest = String(parts[1]) if parts.size() > 1 else ""
	match cmd:
		"help":
			_send_system(sender_id, "chat: /who  /leaderboard  /w <pilot> <text>  /me <action>  //  T opens chat, Esc cancels")
		"who":
			var names := PackedStringArray()
			for p in players.values():
				names.append("%s (%s)" % [String(p.get("name", "Pilot")), String(p.get("system", "")).to_upper()])
			_send_system(sender_id, "online: " + "  //  ".join(names))
		"leaderboard", "top":
			var rows := PackedStringArray()
			var board := leaderboard(8)
			for i in range(board.size()):
				rows.append("%d. %s %d" % [i + 1, String(board[i]["name"]), int(board[i]["score"])])
			_send_system(sender_id, "leaderboard: " + ("  //  ".join(rows) if not rows.is_empty() else "no scores"))
		"w", "whisper", "dm":
			var target_parts := rest.split(" ", false, 1)
			if target_parts.size() < 2:
				_send_system(sender_id, "usage: /w <pilot> <text>")
			else:
				var target := String(target_parts[0])
				var message := sanitize_chat(String(target_parts[1]))
				var found := 0
				for peer_id in players.keys():
					if String(players[peer_id].get("name", "")).to_lower() == target.to_lower():
						found = int(peer_id)
						break
				if found == 0:
					_send_system(sender_id, "pilot not found: %s" % target)
				else:
					_last_dm[sender_id] = found
					_last_dm[found] = sender_id
					_send_to(found, sender_name, message, "dm")
					_send_to(sender_id, "DM -> %s" % String(players[found].get("name", target)), message, "dm")
		"me":
			if rest.is_empty():
				_send_system(sender_id, "usage: /me <action>")
			else:
				_broadcast_chat(sender_name, sanitize_chat(rest), "emote")
		"":
			_broadcast_chat(sender_name, clean, channel)
		_:
			_send_system(sender_id, "unknown chat command: /%s  (try /help)" % cmd)
			return
	if cmd.is_empty():
		return


func _append_chat(from_name: String, text: String, channel: String) -> void:
	var clean := sanitize_chat(text)
	if clean.is_empty():
		return
	chat_log.append({
		"from": from_name,
		"text": clean,
		"channel": channel,
		"time": Time.get_time_string_from_system().substr(0, 5),
	})
	while chat_log.size() > CHAT_MAX_LINES:
		chat_log.pop_front()
	chat_received.emit(from_name, clean, channel)
	print("[CHAT] %s: %s" % [from_name, clean])


func _broadcast_chat(from_name: String, text: String, channel: String) -> void:
	_append_chat(from_name, text, channel)
	if multiplayer.multiplayer_peer != null:
		rpc("receive_chat", from_name, text, channel)


func _send_to(peer_id: int, from_name: String, text: String, channel: String) -> void:
	if peer_id == 1:
		_append_chat(from_name, text, channel)
	else:
		rpc_id(peer_id, "receive_chat", from_name, text, channel)


func _send_system(peer_id: int, text: String) -> void:
	_send_to(peer_id, "SYSTEM", text, "system")


# ---------------------------------------------------------------- invite codes

func make_invite_code(ip: String, p_port: int, token: String) -> String:
	var raw := "%s|%d|%s" % [ip, p_port, token]
	var enc := Marshalls.utf8_to_base64(raw)
	enc = enc.replace("=", "").replace("+", "-").replace("/", "_")
	return "OB1-" + enc


func parse_invite_code(code: String) -> Dictionary:
	var trimmed := code.strip_edges()
	if trimmed.to_upper().begins_with("OB1-"):
		trimmed = trimmed.substr(4)
	if trimmed.is_empty():
		return {}
	var enc := trimmed.replace("-", "+").replace("_", "/")
	while enc.length() % 4 != 0:
		enc += "="
	var raw := Marshalls.base64_to_utf8(enc)
	var parts := raw.split("|")
	if parts.size() != 3:
		return {}
	var p := int(parts[1])
	if p <= 0 or p > 65535:
		return {}
	return {"ip": String(parts[0]), "port": p, "token": String(parts[2])}


func local_ip() -> String:
	for addr in IP.get_local_addresses():
		var a := String(addr)
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("10.") or a.begins_with("192.168.") or a.begins_with("172."):
			return a
	for addr in IP.get_local_addresses():
		var a := String(addr)
		if not a.contains(":") and not a.begins_with("127.") and not a.begins_with("169.254."):
			return a
	return "127.0.0.1"


func sanitize_name(value: String) -> String:
	var cleaned := value.strip_edges().replace("\n", " ").replace("\r", " ")
	if cleaned.is_empty():
		cleaned = "Pilot"
	return cleaned.substr(0, min(cleaned.length(), 20))


func _make_token() -> String:
	return "%08x%08x" % [randi(), randi()]


# ---------------------------------------------------------------- admin console

func server_snapshot() -> Dictionary:
	return {
		"game": "Orebound",
		"mode": mode,
		"hosting": is_host,
		"dedicated": is_server,
		"port": port,
		"max_players": MAX_PLAYERS,
		"online": players.size(),
		"galaxy_seed": Game.galaxy_seed,
		"mods": DB.mods.duplicate(true),
		"content_hash": DB.content_hash,
		"content_warnings": DB.content_warnings.size(),
		"log_path": ServerLog.absolute_path() if ServerLog.enabled else "",
		"invite_code": invite_code if is_host and not is_server else "",
		"uptime_seconds": int((Time.get_ticks_msec() - started_at) / 1000),
		"players": players_snapshot(),
	}


func players_snapshot() -> Array:
	var out: Array = []
	for peer_id in players.keys():
		if is_server and int(peer_id) == 1:
			continue
		var p: Dictionary = players[peer_id]
		out.append({
			"peer_id": int(peer_id),
			"name": String(p.get("name", "Pilot")),
			"avatar": String(p.get("avatar", "vey")),
			"system": String(p.get("system", "")),
			"credits": int(p.get("credits", 0)),
			"score": int(p.get("score", 0)),
			"host": bool(p.get("host", false)),
		})
	out.sort_custom(func(a, b): return int(a["peer_id"]) < int(b["peer_id"]))
	return out


func _admin_game_main():
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return null
	var scene = tree.current_scene
	if scene.has_method("admin_grant"):
		return scene
	return null


func _admin_main_has_world() -> bool:
	var main = _admin_game_main()
	if main == null:
		return false
	var ship = main.get("ship")
	return ship != null and is_instance_valid(ship)


func _admin_default_spawn_peer() -> int:
	if is_host and not is_server and _admin_main_has_world():
		return 1
	for peer_id in players.keys():
		if int(peer_id) != 1:
			return int(peer_id)
	return 1 if is_host and not is_server else 0


func _admin_dispatch(action: String, data: Dictionary, target_peer: int) -> String:
	if target_peer <= 0:
		return "no active player target"
	if target_peer == 1 and not is_server:
		return _admin_apply_action(action, data)
	if not players.has(target_peer):
		return "no active player #%d" % target_peer
	rpc_id(target_peer, "admin_action", action, data)
	var rec: Dictionary = players.get(target_peer, {})
	return "queued %s for #%d %s" % [action, target_peer, String(rec.get("name", "Pilot"))]


func _admin_apply_action(action: String, data: Dictionary) -> String:
	var main = _admin_game_main()
	if main == null:
		return "spawn/grant requires a live game world"
	match action:
		"spawn_ship":
			return String(main.admin_spawn_ship(String(data.get("kind", "pirate")), int(data.get("tier", -1))))
		"spawn_station":
			return String(main.admin_spawn_station(String(data.get("tier", "hub")), String(data.get("name", ""))))
		"spawn_pod":
			return String(main.admin_spawn_pod(String(data.get("item", "credits")),
				int(data.get("amount", 0)), int(data.get("credits", 0))))
		"grant":
			return String(main.admin_grant(String(data.get("item", "credits")), int(data.get("amount", 0))))
	return "unknown admin action"


@rpc("authority", "call_remote", "reliable")
func admin_action(action: String, data: Dictionary) -> void:
	var result := _admin_apply_action(action, data)
	notice.emit("[Server-Admin] %s" % result)
	print("[ADMIN] %s" % result)


func run_command(line: String) -> String:
	var trimmed := line.strip_edges()
	if trimmed.is_empty():
		return ""
	var bits := trimmed.split(" ", false)
	var cmd := String(bits[0]).to_lower()
	var args := bits.slice(1)
	var command_args := args.duplicate()
	var target_peer := 0
	for i in range(command_args.size() - 1):
		if String(command_args[i]).to_lower() == "peer" and String(command_args[i + 1]).is_valid_int():
			target_peer = int(command_args[i + 1])
			command_args.remove_at(i + 1)
			command_args.remove_at(i)
			break
	var out := ""
	match cmd:
		"help":
			out = "commands: help | status | players | mods | content | log | pvp | spawn <ship|station|pod> [peer <id>] | give <item|credits> <n> [peer <id>] | seed <n> | kick <peer> | say <text> | save | stop"
		"status":
			var snap := server_snapshot()
			out = "mode=%s online=%d/%d seed=%d port=%d uptime=%ds" % [
				String(snap["mode"]), int(snap["online"]), int(snap["max_players"]),
				int(snap["galaxy_seed"]), int(snap["port"]), int(snap["uptime_seconds"]),
			]
		"players":
			var lines := PackedStringArray()
			for p in players_snapshot():
				lines.append("#%d %s  system=%s  credits=%d  score=%d%s" % [
					int(p["peer_id"]), String(p["name"]), String(p["system"]), int(p["credits"]),
					int(p["score"]), "  HOST" if bool(p["host"]) else "",
				])
			out = "\n".join(lines) if not lines.is_empty() else "no players"
		"mods":
			if DB.mods.is_empty():
				out = "no data mods loaded"
			else:
				var ml := PackedStringArray()
				for mod in DB.mods:
					ml.append("%s v%s (%s)" % [
						String(mod.get("name", mod.get("id", "mod"))),
						String(mod.get("version", "?")),
						String(mod.get("id", "")),
					])
				out = "\n".join(ml)
		"log":
			out = "log file: %s" % ServerLog.absolute_path() if ServerLog.enabled else "logging is not enabled"
		"content":
			var content_lines := PackedStringArray()
			content_lines.append("hash: %s" % DB.content_hash)
			content_lines.append("warnings: %d" % DB.content_warnings.size())
			for warning in DB.content_warnings.slice(0, 8):
				content_lines.append("  %s" % String(warning))
			out = "\n".join(content_lines)
		"mode":
			out = "sessions are unified; no co-op/versus split. PVP is allowed in tier %d+ systems only." % PVP_MIN_TIER
		"pvp":
			out = "PVP: allowed in tier %d+ systems only (system tiers gate player damage)." % PVP_MIN_TIER
		"spawn":
			if command_args.is_empty():
				out = "usage: spawn ship <kind> [tier] | spawn station [tier] [name] | spawn pod <item|credits> <amount> [credits] | add peer <id>"
			else:
				var spawn_target := target_peer if target_peer > 0 else _admin_default_spawn_peer()
				if spawn_target <= 0:
					out = "no active player to spawn near (connect a pilot or add peer <id>)"
				else:
					var what := String(command_args[0]).to_lower()
					var spawn_data := {}
					var action := ""
					if what == "ship":
						action = "spawn_ship"
						spawn_data = {
							"kind": String(command_args[1]) if command_args.size() > 1 else "pirate",
							"tier": int(command_args[2]) if command_args.size() > 2 and String(command_args[2]).is_valid_int() else -1,
						}
					elif what == "station":
						action = "spawn_station"
						spawn_data = {
							"tier": String(command_args[1]).to_lower() if command_args.size() > 1 else "hub",
							"name": " ".join(command_args.slice(2)) if command_args.size() > 2 else "",
						}
					elif what == "pod":
						action = "spawn_pod"
						spawn_data = {
							"item": String(command_args[1]) if command_args.size() > 1 else "credits",
							"amount": int(command_args[2]) if command_args.size() > 2 and String(command_args[2]).is_valid_int() else 0,
							"credits": int(command_args[3]) if command_args.size() > 3 and String(command_args[3]).is_valid_int() else 0,
						}
					else:
						out = "usage: spawn ship <kind> [tier] | spawn station [tier] [name] | spawn pod <item|credits> <amount> [credits] | add peer <id>"
					if not action.is_empty():
						out = String(_admin_dispatch(action, spawn_data, spawn_target))
		"give", "grant":
			if command_args.size() < 2 or not String(command_args[1]).is_valid_int():
				out = "usage: give <item|credits> <positive amount> [peer <id>]"
			else:
				var grant_target := target_peer if target_peer > 0 else _admin_default_spawn_peer()
				if grant_target <= 0:
					out = "no active player to grant to (connect a pilot or add peer <id>)"
				else:
					out = String(_admin_dispatch("grant", {
						"item": String(command_args[0]),
						"amount": int(command_args[1]),
					}, grant_target))
		"seed":
			if args.is_empty() or not String(args[0]).is_valid_int():
				out = "usage: seed <number>"
			else:
				Game.new_galaxy(int(args[0]))
				out = "galaxy regenerated with seed %d" % Game.galaxy_seed
		"kick":
			if args.is_empty() or not String(args[0]).is_valid_int():
				out = "usage: kick <peer_id>"
			else:
				var pid := int(args[0])
				if players.has(pid):
					rpc_id(pid, "kicked", "Kicked by admin")
					players.erase(pid)
					players_changed.emit(players)
					out = "kicked peer %d" % pid
				else:
					out = "no such peer"
		"say":
			var text := " ".join(args)
			if text.is_empty():
				out = "usage: say <text>"
			else:
				if active():
					rpc("server_message", "[Server-Admin] %s" % text)
				_broadcast_chat("[Server-Admin]", text, "system")
				out = "broadcast: %s" % text
		"save":
			out = "save ok" if Game.save_game() else "save failed"
		"stop", "quit", "exit":
			out = "stopping server"
			if ServerLog.enabled:
				ServerLog.info("Server stopping via admin console")
			DebugLog.mark_clean_exit("admin_quit")
			get_tree().quit()
		_:
			out = "unknown command: %s (type help)" % cmd
	_console_log.append(trimmed)
	if _console_log.size() > 100:
		_console_log.pop_front()
	if ServerLog.enabled:
		ServerLog.admin(trimmed, out)
	print("[ADMIN] %s" % out)
	return out


func _start_admin_console() -> void:
	var err := _admin_server.listen(ADMIN_PORT, "127.0.0.1")
	if err == OK:
		print("[NET] admin console listening on 127.0.0.1:%d" % ADMIN_PORT)
	else:
		push_warning("[NET] admin console listen failed: %s" % err)


func stop_admin_console() -> void:
	_admin_server.stop()
	for client in _admin_clients:
		client.disconnect_from_host()
	_admin_clients.clear()
	_admin_buffers.clear()


func _poll_admin() -> void:
	if not _admin_enabled:
		return
	while _admin_server.is_connection_available():
		var client: StreamPeerTCP = _admin_server.take_connection()
		_admin_clients.append(client)
		_admin_buffers[client] = ""
		client.put_data(("Orebound admin. type help\n> ").to_utf8_buffer())
	for client in _admin_clients.duplicate():
		var peer: StreamPeerTCP = client
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_admin_clients.erase(client)
			_admin_buffers.erase(client)
			continue
		if peer.get_available_bytes() <= 0:
			continue
		var buf := String(_admin_buffers.get(client, "")) + peer.get_utf8_string(peer.get_available_bytes())
		while buf.contains("\n"):
			var idx := buf.find("\n")
			var line := buf.substr(0, idx).strip_edges()
			buf = buf.substr(idx + 1)
			if not line.is_empty():
				var result := run_command(line)
				peer.put_data((result + "\n> ").to_utf8_buffer())
		_admin_buffers[client] = buf

