extends Node
## Host-authoritative social/economy ledger.
##
## Single-player and offline play use the same API locally. In a host/client or
## dedicated-server session the host owns the ledger, clients send requests and
## receive authoritative snapshots, so corporations, escrowed contracts and
## pilot trades cannot be edited independently by each peer.

signal changed
signal notice(text: String, color: Color)

const SAVE_PATH := "user://orebound_server_ledger.json"
const CONTRACT_TIMEOUT := 1800.0
const TRADE_TIMEOUT := 180.0
const MAX_CORP_NAME := 24
const MAX_CORP_TAG := 5

var corporations: Dictionary = {}
var peer_corp: Dictionary = {}
var invites: Dictionary = {}
var contracts: Array = []
var trades: Dictionary = {}
var corp_chat: Array = []
var _seq := 0
var _clock := 0.0
var _dirty := false
var _save_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _is_server():
		_load_file()


func _process(delta: float) -> void:
	_clock += delta
	if not authority():
		return
	_tick_contracts()
	_tick_trades()
	if _is_server():
		_save_timer += delta
		if _save_timer >= 5.0:
			_save_timer = 0.0
			if _dirty:
				_save_file()


# ---------------------------------------------------------------- status

func authority() -> bool:
	## The local machine may write the ledger. Clients only send requests.
	return not Net.active() or Net.is_host or Net.is_server


func networked() -> bool:
	return Net.active()


func mode_label() -> String:
	if not Net.active():
		return "LOCAL"
	if Net.is_server:
		return "DEDICATED SERVER"
	return "SERVER" if Net.is_host else "CLIENT"


func local_peer() -> int:
	if not Net.active():
		return 1
	return Net.local_peer_id()


func peer_name(peer: int) -> String:
	if not Net.active():
		return "You" if peer == 1 else "Pilot %d" % peer
	return String(Net.players.get(peer, {}).get("name", "Pilot %d" % peer))


func peer_system(peer: int) -> String:
	if not Net.active():
		return Game.current_system
	return String(Net.players.get(peer, {}).get("system", ""))


func same_system(peer_a: int, peer_b: int) -> bool:
	var a := peer_system(peer_a)
	var b := peer_system(peer_b)
	return a.is_empty() or b.is_empty() or a == b


func peer_credits(peer: int) -> int:
	if not Net.active() or peer == 1:
		return Game.credits
	return int(Net.players.get(peer, {}).get("credits", 0))


# ---------------------------------------------------------------- corporation

func corporation_for(peer: int) -> Dictionary:
	var cid := String(peer_corp.get(str(peer), ""))
	if cid.is_empty():
		return {}
	var corp = corporations.get(cid, {})
	return corp if corp is Dictionary else {}


func corporation_by_tag(tag: String) -> Dictionary:
	for cid in corporations:
		var corp: Dictionary = corporations[cid]
		if String(corp.get("tag", "")).to_upper() == tag.to_upper():
			return corp
	return {}


func corp_members() -> Array:
	var corp := corporation_for(local_peer())
	if corp.is_empty():
		return []
	var out: Array = []
	var members: Dictionary = corp.get("members", {})
	for peer in members:
		out.append({ "peer": int(peer), "name": peer_name(int(peer)), "role": String(members[peer]) })
	out.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))
	return out


func corp_bank() -> int:
	return int(corporation_for(local_peer()).get("bank", 0))


func corp_invites() -> Array:
	var out: Array = []
	for cid in invites:
		var corp: Dictionary = corporations.get(String(cid), {})
		if not corp.is_empty():
			out.append({ "id": String(cid), "name": String(corp.get("name", "")), "tag": String(corp.get("tag", "")) })
	return out


func create_corporation(name: String, tag: String) -> bool:
	var clean_name := name.strip_edges()
	var clean_tag := tag.strip_edges().to_upper()
	if clean_name.length() < 2 or clean_name.length() > MAX_CORP_NAME:
		_notice("Corporation name must be 2-%d characters" % MAX_CORP_NAME, Color("#ff6b6b"))
		return false
	if clean_tag.length() < 2 or clean_tag.length() > MAX_CORP_TAG:
		_notice("Corporation tag must be 2-%d characters" % MAX_CORP_TAG, Color("#ff6b6b"))
		return false
	if not Net.active() or authority():
		return _create_corporation(local_peer(), clean_name, clean_tag)
	rpc_id(1, "request_create_corporation", clean_name, clean_tag)
	return true


func _create_corporation(peer: int, name: String, tag: String) -> bool:
	if not corporation_for(peer).is_empty():
		_notice("Leave your current corporation first", Color("#ff6b6b"))
		return false
	if not corporation_by_tag(tag).is_empty():
		_notice("That corporation tag is already registered", Color("#ff6b6b"))
		return false
	_seq += 1
	var cid := "corp_%d" % _seq
	corporations[cid] = {
		"id": cid, "name": name, "tag": tag, "leader": peer,
		"members": { str(peer): "leader" }, "bank": 0, "created": _clock,
	}
	peer_corp[str(peer)] = cid
	_broadcast()
	_notice("Corporation %s [%s] founded" % [name, tag], Color("#6ee7a8"))
	return true


func invite_pilot(peer: int) -> bool:
	var corp := corporation_for(local_peer())
	if corp.is_empty():
		return false
	if not Net.active():
		_notice("Invites need another pilot in the session", Color("#ff6b6b"))
		return false
	if authority():
		return _invite_pilot(peer, String(corp.get("id", "")))
	rpc_id(1, "request_invite_pilot", peer)
	return true


func _invite_pilot(peer: int, cid: String) -> bool:
	if cid.is_empty() or not corporations.has(cid):
		return false
	if not Net.players.has(peer) or peer == local_peer():
		return false
	if not corporation_for(peer).is_empty():
		_notice("%s is already in a corporation" % peer_name(peer), Color("#ff6b6b"))
		return false
	invites[str(peer)] = cid
	if peer == 1:
		_notice("Invited to %s" % String(corporations[cid].get("name", "")), Color("#4fd1ff"))
	else:
		rpc_id(peer, "receive_invite", cid)
	_broadcast()
	return true


func accept_invite(cid: String) -> bool:
	if not Net.active():
		return false
	if authority():
		return _accept_invite(local_peer(), cid)
	rpc_id(1, "request_accept_invite", cid)
	return true


func _accept_invite(peer: int, cid: String) -> bool:
	if String(invites.get(str(peer), "")) != cid or not corporations.has(cid):
		return false
	_leave_corporation(peer, true)
	var corp: Dictionary = corporations[cid]
	var members: Dictionary = corp.get("members", {})
	members[str(peer)] = "member"
	corp["members"] = members
	corporations[cid] = corp
	peer_corp[str(peer)] = cid
	invites.erase(str(peer))
	_broadcast()
	_notice("Joined %s [%s]" % [String(corp.get("name", "")), String(corp.get("tag", ""))], Color("#6ee7a8"))
	return true


func leave_corporation() -> bool:
	if not Net.active():
		_leave_corporation(local_peer(), true)
		_broadcast()
		return true
	if authority():
		return _leave_corporation(local_peer(), true)
	rpc_id(1, "request_leave_corporation")
	return true


func _leave_corporation(peer: int, broadcast: bool) -> bool:
	var cid := String(peer_corp.get(str(peer), ""))
	if cid.is_empty() or not corporations.has(cid):
		return false
	var corp: Dictionary = corporations[cid]
	var members: Dictionary = corp.get("members", {})
	members.erase(str(peer))
	peer_corp.erase(str(peer))
	if members.is_empty():
		corporations.erase(cid)
		for other in peer_corp.keys():
			if String(peer_corp[other]) == cid:
				peer_corp.erase(other)
	else:
		if int(corp.get("leader", 0)) == peer:
			corp["leader"] = int(String(members.keys()[0]))
			members[String(members.keys()[0])] = "leader"
		corp["members"] = members
		corporations[cid] = corp
	if broadcast:
		_broadcast()
		_notice("Left the corporation", Color("#7f90a8"))
	return true


func set_member_role(peer: int, role: String) -> bool:
	if role not in ["officer", "member"]:
		return false
	if authority():
		return _set_member_role(local_peer(), peer, role)
	rpc_id(1, "request_set_member_role", peer, role)
	return true


func _set_member_role(actor: int, peer: int, role: String) -> bool:
	var corp := corporation_for(actor)
	if corp.is_empty() or int(corp.get("leader", 0)) != actor:
		return false
	var cid := String(corp.get("id", ""))
	var members: Dictionary = corp.get("members", {})
	if not members.has(str(peer)) or peer == actor:
		return false
	members[str(peer)] = role
	corp["members"] = members
	corporations[cid] = corp
	_broadcast()
	return true


func bank_deposit(amount: int) -> bool:
	if amount <= 0:
		return false
	var corp := corporation_for(local_peer())
	if corp.is_empty():
		return false
	if not Net.active() or authority():
		if Game.credits < amount:
			_notice("Not enough credits", Color("#ff6b6b"))
			return false
		return _bank_deposit(local_peer(), amount)
	if Game.credits < amount:
		_notice("Not enough credits", Color("#ff6b6b"))
		return false
	rpc_id(1, "request_bank_deposit", amount)
	return true


func _bank_deposit(peer: int, amount: int) -> bool:
	var corp := corporation_for(peer)
	if corp.is_empty() or amount <= 0:
		return false
	if peer == 1:
		if Game.credits < amount:
			return false
		Game.credits -= amount
	else:
		if int(Net.players.get(peer, {}).get("credits", 0)) < amount:
			return false
	var cid := String(corp.get("id", ""))
	corp["bank"] = int(corp.get("bank", 0)) + amount
	corporations[cid] = corp
	_broadcast()
	if peer != 1 and Net.active():
		rpc_id(peer, "receive_bank_deposit", amount)
	_notice("Corporation bank +%d cr" % amount, Color("#6ee7a8"))
	return true


func bank_withdraw(amount: int) -> bool:
	if amount <= 0:
		return false
	var corp := corporation_for(local_peer())
	if corp.is_empty():
		return false
	if not Net.active() or authority():
		return _bank_withdraw(local_peer(), amount)
	rpc_id(1, "request_bank_withdraw", amount)
	return true


func _bank_withdraw(peer: int, amount: int) -> bool:
	var corp := corporation_for(peer)
	if corp.is_empty() or amount <= 0:
		return false
	var bank := int(corp.get("bank", 0))
	if bank < amount:
		_notice("Corporation bank is short", Color("#ff6b6b"))
		return false
	var cid := String(corp.get("id", ""))
	corp["bank"] = bank - amount
	corporations[cid] = corp
	if peer == 1:
		Game.credits += amount
	else:
		rpc_id(peer, "receive_bank_withdraw", amount)
	_broadcast()
	return true


# ---------------------------------------------------------------- contracts

func open_contracts() -> Array:
	var out: Array = []
	for contract in contracts:
		var status := String(contract.get("status", ""))
		if status == "open" or status == "accepted":
			out.append(contract.duplicate(true))
	return out


func my_contracts() -> Array:
	var out: Array = []
	var me := local_peer()
	for contract in contracts:
		if int(contract.get("poster", 0)) == me or int(contract.get("acceptor", 0)) == me:
			out.append(contract.duplicate(true))
	return out


func post_supply_contract(item: String, qty: int, reward: int) -> bool:
	if qty <= 0 or reward <= 0 or not DB.has_item(item):
		_notice("Choose an item, quantity and reward", Color("#ff6b6b"))
		return false
	if Game.credits < reward:
		_notice("Not enough credits to escrow the reward", Color("#ff6b6b"))
		return false
	if not Net.active() or authority():
		return _post_contract(local_peer(), item, qty, reward)
	rpc_id(1, "request_post_contract", item, qty, reward)
	return true


func _post_contract(poster: int, item: String, qty: int, reward: int) -> bool:
	if qty <= 0 or reward <= 0 or not DB.has_item(item):
		return false
	if poster == 1:
		if Game.credits < reward:
			return false
		Game.credits -= reward
	elif int(Net.players.get(poster, {}).get("credits", 0)) < reward:
		return false
	else:
		rpc_id(poster, "receive_contract_escrow", reward)
	_seq += 1
	contracts.append({
		"id": "contract_%d" % _seq, "poster": poster, "item": item, "qty": qty,
		"reward": reward, "status": "open", "acceptor": 0, "system": peer_system(poster),
		"created": _clock,
	})
	_broadcast()
	_notice("Contract posted: %d x %s for %d cr" % [qty, DB.item_name(item), reward], Color("#4fd1ff"))
	return true


func accept_contract(id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty() or String(contract.get("status", "")) != "open":
		return false
	if int(contract.get("poster", 0)) == local_peer():
		_notice("You cannot accept your own contract", Color("#ff6b6b"))
		return false
	if authority():
		return _accept_contract(local_peer(), id)
	rpc_id(1, "request_accept_contract", id)
	return true


func _accept_contract(peer: int, id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty() or String(contract.get("status", "")) != "open":
		return false
	if peer == int(contract.get("poster", 0)):
		return false
	if not same_system(peer, int(contract.get("poster", 0))):
		_notice("The poster is in another system", Color("#ff6b6b"))
		return false
	contract["status"] = "accepted"
	contract["acceptor"] = peer
	_contract_replace(contract)
	_broadcast()
	_notice("Contract accepted: %d x %s" % [int(contract.get("qty", 0)), DB.item_name(String(contract.get("item", "")))], Color("#6ee7a8"))
	return true


func deliver_contract(id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty():
		return false
	if int(contract.get("acceptor", 0)) != local_peer() or String(contract.get("status", "")) != "accepted":
		return false
	var item := String(contract.get("item", ""))
	var qty := int(contract.get("qty", 0))
	if Game.item_count(item) < qty:
		_notice("You are short %d x %s" % [qty - Game.item_count(item), DB.item_name(item)], Color("#ff6b6b"))
		return false
	if authority():
		return _deliver_contract(local_peer(), id)
	Game.remove_item(item, qty)
	rpc_id(1, "request_deliver_contract", id)
	return true


func _deliver_contract(peer: int, id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty() or int(contract.get("acceptor", 0)) != peer:
		return false
	if peer != 1:
		# The client already reserved the cargo before sending the request.
		pass
	var poster := int(contract.get("poster", 0))
	var item := String(contract.get("item", ""))
	var qty := int(contract.get("qty", 0))
	var reward := int(contract.get("reward", 0))
	if qty <= 0 or reward < 0:
		return false
	# The host acts as the clearing house: deliver the cargo to the poster and
	# release the escrowed reward to the acceptor.
	if poster == 1:
		Game.add_item(item, qty)
	else:
		rpc_id(poster, "receive_contract_cargo", item, qty)
	if peer == 1:
		Game.credits += reward
	else:
		rpc_id(peer, "receive_contract_reward", reward)
	contract["status"] = "complete"
	_contract_replace(contract)
	_broadcast()
	_notice("Contract complete: %s +%d cr" % [DB.item_name(item), reward], Color("#6ee7a8"))
	return true


func cancel_contract(id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty() or int(contract.get("poster", 0)) != local_peer():
		return false
	if authority():
		return _cancel_contract(local_peer(), id)
	rpc_id(1, "request_cancel_contract", id)
	return true


func _cancel_contract(peer: int, id: String) -> bool:
	var contract := _contract(id)
	if contract.is_empty() or int(contract.get("poster", 0)) != peer:
		return false
	if String(contract.get("status", "")) == "complete":
		return false
	var reward := int(contract.get("reward", 0))
	if peer == 1:
		Game.credits += reward
	else:
		rpc_id(peer, "receive_contract_refund", reward)
	contract["status"] = "cancelled"
	_contract_replace(contract)
	_broadcast()
	return true


func _contract(id: String) -> Dictionary:
	for contract in contracts:
		if String(contract.get("id", "")) == id:
			return contract
	return {}


func _contract_replace(contract: Dictionary) -> void:
	for i in range(contracts.size()):
		if String(contracts[i].get("id", "")) == String(contract.get("id", "")):
			contracts[i] = contract
			return


# ---------------------------------------------------------------- secure trade

func incoming_trades() -> Array:
	var out: Array = []
	var me := local_peer()
	for id in trades:
		var trade: Dictionary = trades[id]
		if int(trade.get("target", 0)) == me and String(trade.get("status", "")) == "offered":
			out.append(trade.duplicate(true))
	return out


func my_outgoing_trades() -> Array:
	var out: Array = []
	var me := local_peer()
	for id in trades:
		var trade: Dictionary = trades[id]
		if int(trade.get("proposer", 0)) == me and String(trade.get("status", "")) in ["offered", "accepted"]:
			out.append(trade.duplicate(true))
	return out


func propose_trade(target: int, item: String, qty: int, price: int) -> bool:
	if qty <= 0 or price <= 0 or not DB.has_item(item):
		_notice("Choose an item, quantity and price", Color("#ff6b6b"))
		return false
	if target == local_peer() or not Net.active():
		_notice("Secure trade needs another pilot", Color("#ff6b6b"))
		return false
	if not same_system(local_peer(), target):
		_notice("Target pilot is in another system", Color("#ff6b6b"))
		return false
	if Game.credits < price:
		_notice("Not enough credits to escrow", Color("#ff6b6b"))
		return false
	if authority():
		return _propose_trade(local_peer(), target, item, qty, price)
	Game.credits -= price
	rpc_id(1, "request_propose_trade", target, item, qty, price)
	return true


func _propose_trade(proposer: int, target: int, item: String, qty: int, price: int) -> bool:
	if proposer == target or qty <= 0 or price <= 0:
		return false
	if not Net.players.has(target):
		return false
	if proposer == 1:
		if Game.credits < price:
			return false
		Game.credits -= price
	elif int(Net.players.get(proposer, {}).get("credits", 0)) < price:
		return false
	_seq += 1
	var id := "trade_%d" % _seq
	trades[id] = {
		"id": id, "proposer": proposer, "target": target, "item": item,
		"qty": qty, "price": price, "status": "offered", "created": _clock,
	}
	_broadcast()
	if target == 1:
		_notice("Trade offer from %s" % peer_name(proposer), Color("#4fd1ff"))
	else:
		rpc_id(target, "receive_trade_offer", id)
	return true


func respond_trade(id: String, accept: bool) -> bool:
	var trade: Dictionary = trades.get(id, {})
	if trade.is_empty() or int(trade.get("target", 0)) != local_peer():
		return false
	if String(trade.get("status", "")) != "offered":
		return false
	if authority():
		return _respond_trade(local_peer(), id, accept)
	if accept:
		var item := String(trade.get("item", ""))
		var qty := int(trade.get("qty", 0))
		if Game.item_count(item) < qty:
			_notice("You are short the offered cargo", Color("#ff6b6b"))
			return false
		Game.remove_item(item, qty)
	rpc_id(1, "request_respond_trade", id, accept)
	return true


func _respond_trade(peer: int, id: String, accept: bool) -> bool:
	var trade: Dictionary = trades.get(id, {})
	if trade.is_empty() or int(trade.get("target", 0)) != peer:
		return false
	if String(trade.get("status", "")) != "offered":
		return false
	var proposer := int(trade.get("proposer", 0))
	var item := String(trade.get("item", ""))
	var qty := int(trade.get("qty", 0))
	var price := int(trade.get("price", 0))
	if not accept:
		_refund_trade(trade)
		trade["status"] = "declined"
		trades[id] = trade
		_broadcast()
		return true
	if not same_system(proposer, peer):
		if peer != 1:
			rpc_id(peer, "receive_trade_return", item, qty)
		return false
	if peer == 1:
		if Game.item_count(item) < qty:
			_notice("You are short the offered cargo", Color("#ff6b6b"))
			return false
		Game.remove_item(item, qty)
	# Clients reserve the cargo before sending the accept request, so the host
	# can clear the swap without another round trip.
	if proposer == 1:
		Game.add_item(item, qty)
	else:
		rpc_id(proposer, "receive_trade_cargo", item, qty)
	if peer == 1:
		Game.credits += price
	else:
		rpc_id(peer, "receive_trade_credits", price)
	trade["status"] = "complete"
	trades[id] = trade
	_broadcast()
	_notice("Trade complete: %d x %s for %d cr" % [qty, DB.item_name(item), price], Color("#6ee7a8"))
	return true


func cancel_trade(id: String) -> bool:
	var trade: Dictionary = trades.get(id, {})
	if trade.is_empty() or int(trade.get("proposer", 0)) != local_peer():
		return false
	if not authority():
		rpc_id(1, "request_cancel_trade", id)
		return true
	return _cancel_trade(local_peer(), id)


func _cancel_trade(peer: int, id: String) -> bool:
	var trade: Dictionary = trades.get(id, {})
	if trade.is_empty() or int(trade.get("proposer", 0)) != peer:
		return false
	if String(trade.get("status", "")) != "offered":
		return false
	_refund_trade(trade)
	trade["status"] = "cancelled"
	trades[id] = trade
	_broadcast()
	return true


func _refund_trade(trade: Dictionary) -> void:
	var proposer := int(trade.get("proposer", 0))
	var price := int(trade.get("price", 0))
	if proposer == 1:
		Game.credits += price
	else:
		rpc_id(proposer, "receive_trade_refund", price)


# ---------------------------------------------------------------- chat

func send_corp_chat(text: String) -> bool:
	var clean := Net.sanitize_chat(text) if Net.active() else text.strip_edges()
	if clean.is_empty() or corporation_for(local_peer()).is_empty():
		return false
	if authority():
		_broadcast_corp_chat(local_peer(), clean)
	else:
		rpc_id(1, "request_corp_chat", clean)
	return true


func _broadcast_corp_chat(peer: int, text: String) -> void:
	var corp := corporation_for(peer)
	if corp.is_empty():
		return
	var entry := { "from": peer_name(peer), "text": text, "time": Time.get_time_string_from_system() }
	corp_chat.append(entry)
	if corp_chat.size() > 50:
		corp_chat = corp_chat.slice(corp_chat.size() - 50)
	var members: Dictionary = corp.get("members", {})
	for member in members.keys():
		var mid := int(member)
		if mid == 1:
			changed.emit()
		elif Net.active():
			rpc_id(mid, "receive_corp_chat", entry)
	changed.emit()


# ---------------------------------------------------------------- serialization

func send_snapshot(peer: int) -> void:
	if not authority() or not Net.active():
		return
	if peer == 1:
		changed.emit()
		return
	rpc_id(peer, "sync_state", serialize())


func serialize() -> Dictionary:
	return {
		"corporations": corporations.duplicate(true),
		"peer_corp": peer_corp.duplicate(true),
		"invites": invites.duplicate(true),
		"contracts": contracts.duplicate(true),
		"trades": trades.duplicate(true),
		"corp_chat": corp_chat.duplicate(true),
		"seq": _seq,
	}


func deserialize(data: Dictionary) -> void:
	corporations = data.get("corporations", {})
	if not (corporations is Dictionary):
		corporations = {}
	peer_corp = data.get("peer_corp", {})
	if not (peer_corp is Dictionary):
		peer_corp = {}
	invites = data.get("invites", {})
	if not (invites is Dictionary):
		invites = {}
	contracts = data.get("contracts", [])
	if not (contracts is Array):
		contracts = []
	trades = data.get("trades", {})
	if not (trades is Dictionary):
		trades = {}
	corp_chat = data.get("corp_chat", [])
	if not (corp_chat is Array):
		corp_chat = []
	_seq = int(data.get("seq", _seq))
	changed.emit()


func _tick_contracts() -> void:
	for contract in contracts:
		if String(contract.get("status", "")) not in ["open", "accepted"]:
			continue
		if _clock - float(contract.get("created", _clock)) < CONTRACT_TIMEOUT:
			continue
		var reward := int(contract.get("reward", 0))
		var poster := int(contract.get("poster", 0))
		if poster == 1:
			Game.credits += reward
		elif Net.active():
			rpc_id(poster, "receive_contract_refund", reward)
		contract["status"] = "expired"
		_broadcast()


func _tick_trades() -> void:
	for id in trades:
		var trade: Dictionary = trades[id]
		if String(trade.get("status", "")) != "offered":
			continue
		if _clock - float(trade.get("created", _clock)) < TRADE_TIMEOUT:
			continue
		_refund_trade(trade)
		trade["status"] = "expired"
		trades[id] = trade
		_broadcast()


# ---------------------------------------------------------------- persistence

func _save_file() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(serialize(), "\t"))
	f.close()
	_dirty = false


func load_server_state() -> void:
	if _is_server():
		_load_file()


func _load_file() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		deserialize(parsed)


func _is_server() -> bool:
	return Net.is_server


func _broadcast() -> void:
	_dirty = true
	if Net.active() and (Net.is_host or Net.is_server):
		rpc("sync_state", serialize())
	changed.emit()


func _notice(text: String, color: Color) -> void:
	notice.emit(text, color)


# ---------------------------------------------------------------- RPC

@rpc("authority", "call_remote", "reliable")
func sync_state(data: Dictionary) -> void:
	deserialize(data)


@rpc("any_peer", "call_remote", "reliable")
func request_create_corporation(name: String, tag: String) -> void:
	if not authority():
		return
	_create_corporation(multiplayer.get_remote_sender_id(), name, tag)


@rpc("any_peer", "call_remote", "reliable")
func request_invite_pilot(peer: int) -> void:
	if not authority():
		return
	var sender := multiplayer.get_remote_sender_id()
	var corp := corporation_for(sender)
	if corp.is_empty():
		return
	_invite_pilot(peer, String(corp.get("id", "")))


@rpc("authority", "call_remote", "reliable")
func receive_invite(cid: String) -> void:
	invites[str(local_peer())] = cid
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_accept_invite(cid: String) -> void:
	if not authority():
		return
	_accept_invite(multiplayer.get_remote_sender_id(), cid)


@rpc("any_peer", "call_remote", "reliable")
func request_leave_corporation() -> void:
	if not authority():
		return
	_leave_corporation(multiplayer.get_remote_sender_id(), true)


@rpc("any_peer", "call_remote", "reliable")
func request_set_member_role(peer: int, role: String) -> void:
	if not authority():
		return
	_set_member_role(multiplayer.get_remote_sender_id(), peer, role)


@rpc("any_peer", "call_remote", "reliable")
func request_bank_deposit(amount: int) -> void:
	if not authority():
		return
	_bank_deposit(multiplayer.get_remote_sender_id(), amount)


@rpc("authority", "call_remote", "reliable")
func receive_bank_deposit(amount: int) -> void:
	Game.credits -= amount
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_bank_withdraw(amount: int) -> void:
	if not authority():
		return
	_bank_withdraw(multiplayer.get_remote_sender_id(), amount)


@rpc("authority", "call_remote", "reliable")
func receive_bank_withdraw(amount: int) -> void:
	Game.credits += amount
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_post_contract(item: String, qty: int, reward: int) -> void:
	if not authority():
		return
	_post_contract(multiplayer.get_remote_sender_id(), item, qty, reward)


@rpc("any_peer", "call_remote", "reliable")
func request_accept_contract(id: String) -> void:
	if not authority():
		return
	_accept_contract(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func request_deliver_contract(id: String) -> void:
	if not authority():
		return
	_deliver_contract(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func request_cancel_contract(id: String) -> void:
	if not authority():
		return
	_cancel_contract(multiplayer.get_remote_sender_id(), id)


@rpc("authority", "call_remote", "reliable")
func receive_contract_cargo(item: String, qty: int) -> void:
	Game.add_item(item, qty)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_contract_reward(amount: int) -> void:
	Game.credits += amount
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_contract_escrow(amount: int) -> void:
	Game.credits -= amount
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_contract_refund(amount: int) -> void:
	Game.credits += amount
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_propose_trade(target: int, item: String, qty: int, price: int) -> void:
	if not authority():
		return
	_propose_trade(multiplayer.get_remote_sender_id(), target, item, qty, price)


@rpc("authority", "call_remote", "reliable")
func receive_trade_offer(id: String) -> void:
	var trade: Dictionary = trades.get(id, {})
	if not trade.is_empty():
		_notice("Trade offer from %s: %d x %s for %d cr" % [
			peer_name(int(trade.get("proposer", 0))), int(trade.get("qty", 0)),
			DB.item_name(String(trade.get("item", ""))), int(trade.get("price", 0)),
		], Color("#4fd1ff"))
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_respond_trade(id: String, accept: bool) -> void:
	if not authority():
		return
	_respond_trade(multiplayer.get_remote_sender_id(), id, accept)


@rpc("authority", "call_remote", "reliable")
func receive_trade_return(item: String, qty: int) -> void:
	Game.add_item(item, qty)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_trade_cargo(item: String, qty: int) -> void:
	Game.add_item(item, qty)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_trade_credits(amount: int) -> void:
	Game.credits += amount
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_trade_refund(amount: int) -> void:
	Game.credits += amount
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func request_cancel_trade(id: String) -> void:
	if not authority():
		return
	_cancel_trade(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func request_corp_chat(text: String) -> void:
	if not authority():
		return
	_broadcast_corp_chat(multiplayer.get_remote_sender_id(), text)


@rpc("authority", "call_remote", "reliable")
func receive_corp_chat(entry: Dictionary) -> void:
	corp_chat.append(entry)
	if corp_chat.size() > 50:
		corp_chat = corp_chat.slice(corp_chat.size() - 50)
	changed.emit()
