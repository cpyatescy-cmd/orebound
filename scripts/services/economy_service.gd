extends RefCounted
## Economy domain: regional prices, factions, events, price history, trade
## planning, contraband enforcement and shortage pressure.

# ---------------------------------------------------------------- factions / prices

func market_pressure_for(system_id: String, item_id: String) -> float:
	var m: Dictionary = Game.market_pressure.get(system_id, {})
	return float(m.get(item_id, 0.0))


func market_stock_for(system_id: String, item_id: String) -> int:
	var key := system_id
	if system_id == Game.current_system and not Game.current_station_key.is_empty():
		key = Game.current_station_key
	var m: Dictionary = Game.market_stock.get(key, {})
	var stock := int(m.get(item_id, 80))
	stock = clampi(stock + Game.npc_outpost_stock_bonus(system_id, item_id), 0, 140)
	return stock


func _market_key(system_id: String) -> String:
	return Game.current_station_key if not Game.current_station_key.is_empty() else system_id


func _market_stock_add(system_id: String, item_id: String, amount: int) -> void:
	var key := _market_key(system_id)
	_market_stock_add_key(key, item_id, amount)
	if key != system_id:
		_market_stock_add_key(system_id, item_id, amount)


func _market_stock_add_key(key: String, item_id: String, amount: int) -> void:
	if not Game.market_stock.has(key):
		Game.market_stock[key] = {}
	var m: Dictionary = Game.market_stock[key]
	m[item_id] = clampi(int(m.get(item_id, 80)) + amount, 0, 140)
	Game.market_stock[key] = m


func adjust_market_stock(system_id: String, item_id: String, amount: int) -> void:
	_market_stock_add(system_id, item_id, amount)


func local_price_modifier(system_id: String, item_id: String, pressure_bonus: float = 0.0) -> float:
	var mod := DB.price_modifier(system_id, item_id)
	mod *= 1.0 + clampf(market_pressure_for(system_id, item_id) + pressure_bonus, -0.6, 0.95)
	mod *= 1.0 + event_price_modifier(system_id, item_id)
	mod *= 1.0 + Game.station_need_modifier(system_id, item_id)
	mod *= 1.0 + Game.station_charter_modifier(system_id, item_id)
	mod *= 1.0 + Game.war_price_modifier(system_id, item_id)
	mod *= 1.0 + Game.npc_outpost_price_modifier(system_id, item_id)
	return maxf(0.2, mod)


func faction_buy_modifier(system_id: String) -> float:
	var rep := faction_rep(DB.system_faction(system_id))
	return 1.0 - clampf(float(rep) * 0.0006, -0.04, 0.06)


func faction_sell_modifier(system_id: String) -> float:
	var rep := faction_rep(DB.system_faction(system_id))
	return 1.0 + clampf(float(rep) * 0.0015, -0.08, 0.12)


func faction_rep(id: String) -> int:
	return int(Game.faction_reputation.get(id, 0))


func add_faction_rep(id: String, amount: int) -> void:
	if id.is_empty() or amount == 0:
		return
	Game.faction_reputation[id] = clampi(faction_rep(id) + amount, -100, 100)


func faction_funds(id: String) -> int:
	return int(Game.faction_wealth.get(id, 0))


func record_market_action(system_id: String, item_id: String, amount: int,
		bought: bool, source: String = "player") -> void:
	if amount <= 0:
		return
	var m: Dictionary = Game.market_pressure.get(system_id, {})
	var weight := 0.004 if source == "player" or source == "order" else (0.0025 if source == "factory" else 0.0011)
	var delta := weight * float(amount) * (1.0 if bought else -1.0)
	m[item_id] = clampf(float(m.get(item_id, 0.0)) + delta, -0.6, 0.95)
	Game.market_pressure[system_id] = m
	if source == "player" or source == "order":
		var fid := DB.system_faction(system_id)
		if not fid.is_empty():
			add_faction_rep(fid, maxi(1, int(ceil(float(amount) * (0.25 if bought else 0.12)))))


func log_economy(text: String) -> void:
	if text.is_empty():
		return
	Game.economy_feed.push_front(text)
	while Game.economy_feed.size() > 8:
		Game.economy_feed.pop_back()


func npc_trade(system_id: String, item_id: String, amount: int, faction_id: String,
		npc_sells: bool) -> void:
	if amount <= 0 or not DB.has_item(item_id):
		return
	var value := DB.item_value(item_id) * amount
	var fid := faction_id if not faction_id.is_empty() else DB.system_faction(system_id)
	record_market_action(system_id, item_id, amount, not npc_sells, "npc")
	if npc_sells:
		Game.faction_wealth[fid] = faction_funds(fid) + int(float(value) * 0.7)
	else:
		Game.faction_wealth[fid] = faction_funds(fid) - int(float(value) * 0.6)
	log_economy("%s %s %d %s in %s" % [
		DB.faction_data(fid).get("short", fid.to_upper()),
		"SOLD" if npc_sells else "BOUGHT", amount,
		DB.item_name(item_id), String(DB.system_data(system_id).get("name", system_id)).to_upper(),
	])


func npc_fabricate(system_id: String, recipe_id: String, faction_id: String) -> void:
	var recipe := DB.recipe_by_id(recipe_id)
	if recipe.is_empty():
		return
	for id in recipe.get("inputs", {}):
		record_market_action(system_id, String(id), int(recipe["inputs"][id]), true, "npc")
	for id in recipe.get("outputs", {}):
		record_market_action(system_id, String(id), int(recipe["outputs"][id]), false, "npc")
	var fid := faction_id if not faction_id.is_empty() else DB.system_faction(system_id)
	var value := 0
	for id in recipe.get("outputs", {}):
		value += DB.item_value(String(id)) * int(recipe["outputs"][id])
	Game.faction_wealth[fid] = faction_funds(fid) + int(float(value) * 0.5)
	log_economy("%s FABRICATED %s in %s" % [
		DB.faction_data(fid).get("short", fid.to_upper()),
		String(recipe.get("name", recipe_id)).to_upper(),
		String(DB.system_data(system_id).get("name", system_id)).to_upper(),
	])


func tick_economy(delta: float) -> void:
	for sys_id in Game.market_pressure.keys():
		var m: Dictionary = Game.market_pressure[sys_id]
		for id in m.keys():
			var next := move_toward(float(m[id]), 0.0, 0.006 * delta)
			if absf(next) < 0.0005:
				m.erase(id)
			else:
				m[id] = next
		if m.is_empty():
			Game.market_pressure.erase(sys_id)
	Game._history_timer -= delta
	if Game._history_timer <= 0.0:
		Game._history_timer = 20.0
		record_price_snapshot()
		for key in Game.market_stock.keys():
			for id in DB.buy_prices.keys():
				_market_stock_add_key(String(key), String(id), 3)


# ---------------------------------------------------------------- events

func event_price_modifier(system_id: String, item_id: String) -> float:
	var total := 0.0
	var category := DB.item_category(item_id)
	for e in Game.active_events:
		if String(e.get("system_id", "")) != system_id:
			continue
		var mods: Dictionary = e.get("price_mods", {})
		for key in mods:
			var k := String(key)
			if k.begins_with("cat:") and category == k.substr(4):
				total += float(mods[key])
			elif k.begins_with("item:") and item_id == k.substr(5):
				total += float(mods[key])
			elif k == item_id:
				total += float(mods[key])
	return clampf(total, -0.7, 0.8)


func active_events_for(system_id: String) -> Array:
	return Game.active_events.filter(func(e): return String(e.get("system_id", "")) == system_id)


func event_summary(system_id: String = "") -> String:
	if system_id.is_empty():
		system_id = Game.current_system
	var es := active_events_for(system_id)
	if es.is_empty():
		return "NO ACTIVE SYSTEM EVENTS"
	var parts := PackedStringArray()
	for e in es:
		parts.append("%s (%s)" % [String(e.get("name", "")), Game.format_time(float(e.get("remaining", 0.0)))])
	return "   //   ".join(parts)


func event_effect_summary(e: Dictionary) -> String:
	var parts := PackedStringArray()
	var mods: Dictionary = e.get("price_mods", {})
	for key in mods:
		var k := String(key)
		var label := k
		if k.begins_with("cat:"):
			label = k.substr(4).capitalize()
		elif k.begins_with("item:"):
			label = DB.item_name(k.substr(5))
		else:
			label = DB.item_name(k)
		var pct := float(mods[key]) * 100.0
		parts.append("%s %s%.0f%%" % [label, "+" if pct >= 0.0 else "", pct])
	if float(e.get("blockade", 0.0)) > 0.0:
		parts.append("jump risk +%.0f%%" % (float(e["blockade"]) * 14.0))
	if parts.is_empty():
		return "no market effect"
	return ", ".join(parts)


func event_ticker_text(system_id: String = "") -> String:
	if system_id.is_empty():
		system_id = Game.current_system
	var sys_name := String(DB.system_data(system_id).get("name", system_id)).to_upper()
	var es := active_events_for(system_id)
	if es.is_empty():
		return "SYSTEM NEWS  //  %s  //  NO ACTIVE SYSTEM EVENTS  //  JUMP ROUTES STABLE  //  LOCAL MARKETS NOMINAL  //  " % sys_name
	var lines := PackedStringArray()
	for e in es:
		lines.append("* %s  //  %s  //  %s  //  %s LEFT" % [
			String(e.get("name", "SYSTEM EVENT")).to_upper(),
			String(e.get("desc", "")),
			event_effect_summary(e),
			Game.format_time(float(e.get("remaining", 0.0))),
		])
	return ("   //   ".join(lines) + "   //   ") if not lines.is_empty() else ""


func force_event(event_id: String, system_id: String = "", duration: float = 90.0) -> bool:
	var e := DB.event_by_id(event_id)
	if e.is_empty():
		return false
	if system_id.is_empty():
		system_id = Game.current_system
	_activate_event(e, system_id, duration)
	Game._notify()
	return true


func clear_events() -> void:
	Game.active_events.clear()
	Game._notify()


func tick_events(delta: float) -> void:
	_tick_events(delta)


func _event_active(system_id: String, event_id: String) -> bool:
	for e in Game.active_events:
		if String(e.get("system_id", "")) == system_id and String(e.get("id", "")) == event_id:
			return true
	return false


func _activate_event(e: Dictionary, system_id: String, duration: float = 0.0) -> void:
	var length := duration
	if length <= 0.0:
		var durations: Array = e.get("duration", [120, 200])
		length = randf_range(float(durations[0]), float(durations[durations.size() - 1]))
	for i in range(Game.active_events.size() - 1, -1, -1):
		if String(Game.active_events[i].get("system_id", "")) == system_id \
				and String(Game.active_events[i].get("id", "")) == String(e.get("id", "")):
			Game.active_events.remove_at(i)
	Game.active_events.append({
		"id": String(e.get("id", "")),
		"system_id": system_id,
		"name": String(e.get("name", "System Event")),
		"desc": String(e.get("desc", "")),
		"remaining": length,
		"price_mods": e.get("price_mods", {}).duplicate(true),
		"blockade": float(e.get("blockade", 0.0)),
	})
	Game.toast.emit("SYSTEM EVENT: %s" % String(e.get("name", "Event")), Color("#c79cff"))


func _spawn_random_event() -> void:
	if DB.events.is_empty():
		return
	var sid := Game.current_system
	if randf() > 0.6 and Game.discovered_systems.size() > 1:
		sid = String(Game.discovered_systems[randi() % Game.discovered_systems.size()])
	var tier := int(DB.system_data(sid).get("tier", 0))
	var pool: Array = []
	for e in DB.events:
		if int(e.get("min_tier", 0)) > tier:
			continue
		if _event_active(sid, String(e.get("id", ""))):
			continue
		pool.append(e)
	if pool.is_empty():
		return
	var total := 0.0
	for e in pool:
		total += float(e.get("weight", 1))
	var roll := randf() * total
	for e in pool:
		roll -= float(e.get("weight", 1))
		if roll <= 0.0:
			_activate_event(e, sid)
			return
	_activate_event(pool[0], sid)


func _tick_events(delta: float) -> void:
	var changed := false
	for i in range(Game.active_events.size() - 1, -1, -1):
		var e: Dictionary = Game.active_events[i]
		e["remaining"] = float(e.get("remaining", 0.0)) - delta
		if float(e["remaining"]) <= 0.0:
			Game.active_events.remove_at(i)
			changed = true
			Game.toast.emit("System event ended: %s" % String(e.get("name", "")), Color("#7f90a8"))
	Game._event_timer -= delta
	if Game._event_timer <= 0.0:
		Game._event_timer = randf_range(120.0, 220.0)
		_spawn_random_event()
		changed = true
	if changed:
		Game._notify()


# ---------------------------------------------------------------- market

func buy_price(id: String, amount: int = 1, system_id: String = "") -> int:
	if not DB.buy_prices.has(id):
		return 0
	if system_id.is_empty():
		system_id = Game.current_system
	var base := float(DB.buy_prices[id]) * DB.balance_mult("economy", "market_buy", 1.0)
	var impact := 0.002 * float(maxi(0, amount))
	var mod := local_price_modifier(system_id, id, impact) * faction_buy_modifier(system_id)
	return maxi(1, int(round(base * mod))) * amount


func sales_tax_rate(system_id: String = "") -> float:
	if system_id.is_empty():
		system_id = Game.current_system
	return DB.faction_sales_tax(DB.system_faction(system_id))


func sell_price_gross(id: String, amount: int = 1, system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = Game.current_system
	var base := DB.item_value(id)
	var impact := 0.002 * float(maxi(0, amount))
	var mod := local_price_modifier(system_id, id, -impact) * faction_sell_modifier(system_id)
	mod *= Game.trade_multiplier(system_id)
	return maxi(1, int(round(float(base) * mod))) * amount


func sell_tax_amount(id: String, amount: int = 1, system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = Game.current_system
	var gross := sell_price_gross(id, amount, system_id)
	return maxi(0, gross - sell_price(id, amount, system_id))


func sell_price(id: String, amount: int = 1, system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = Game.current_system
	var gross := sell_price_gross(id, amount, system_id)
	var rate := sales_tax_rate(system_id)
	var net := gross if rate <= 0.0 else int(floor(float(gross) * (1.0 - rate)))
	return maxi(1, net)


func sell(id: String, amount: int) -> int:
	if DB.is_contraband(id):
		Game.toast.emit("Contraband must be sold on the black market", Color("#ff6b6b"))
		return 0
	amount = mini(amount, Game.item_count(id))
	if amount <= 0:
		return 0
	var price := sell_price(id, amount)
	var tax := sell_tax_amount(id, amount)
	Game.remove_item(id, amount)
	Game.credits += price
	Game.credits_earned += price
	Game.sales_credits += price
	_market_stock_add(Game.current_system, id, amount)
	record_market_action(Game.current_system, id, amount, false, "player")
	record_price_snapshot()
	if tax > 0:
		Game.toast.emit("+%d cr  (%s x%d  //  territory tax %d cr)" % [
			price, DB.item_name(id), amount, tax], Color("#ffcf6b"))
	else:
		Game.toast.emit("+%d cr  (%s x%d)" % [price, DB.item_name(id), amount], Color("#ffcf6b"))
	Game._notify()
	return price


func _note_local_purchase(id: String, amount: int) -> void:
	for cid in Game.active_contracts:
		var c := DB.contract_by_id(String(cid))
		if not bool(c.get("shortage", false)):
			continue
		if String(c.get("system", "")) != Game.current_system or String(c.get("item", "")) != id:
			continue
		var meta: Dictionary = Game.contract_meta.get(String(cid), {})
		meta["local_bought"] = int(meta.get("local_bought", 0)) + amount
		Game.contract_meta[String(cid)] = meta
		Game.toast.emit("Shortage goods must be imported; local purchases void the premium", Color("#ffcf6b"))


func buy(id: String, amount: int) -> bool:
	if not DB.buy_prices.has(id):
		return false
	if market_stock_for(Game.current_system, id) < amount:
		Game.toast.emit("Local exchange is out of stock", Color("#ff6b6b"))
		return false
	var price := buy_price(id, amount)
	if Game.credits < price:
		Game.toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	var volume := maxi(1, DB.item_volume(id))
	if Game.free_capacity() < volume * amount:
		Game.toast.emit("Not enough cargo space", Color("#ff6b6b"))
		return false
	Game.credits -= price
	Game.add_item_force(id, amount)
	_market_stock_add(Game.current_system, id, -amount)
	_note_local_purchase(id, amount)
	record_market_action(Game.current_system, id, amount, true, "player")
	record_price_snapshot()
	Game._notify()
	return true


func refuel(amount: float) -> bool:
	amount = minf(amount, Game.fuel_max - Game.fuel)
	if amount <= 0.5:
		return false
	var price := int(ceil(amount * float(DB.fuel_price)))
	if Game.credits < price:
		Game.toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	Game.credits -= price
	Game.fuel = minf(Game.fuel_max, Game.fuel + amount)
	Game._notify()
	return true


# ---------------------------------------------------------------- price history / trade planner

func record_price_snapshot() -> void:
	for sys_id in Game.discovered_systems:
		var sid := String(sys_id)
		if not Game.price_history.has(sid):
			Game.price_history[sid] = {}
		var table: Dictionary = Game.price_history[sid]
		var ids: Array = DB.items.keys()
		for item in ids:
			var iid := String(item)
			var row: Array = table.get(iid, [])
			row.append(sell_price(iid, 1, sid))
			while row.size() > Game.MAX_PRICE_HISTORY:
				row.pop_front()
			table[iid] = row
		Game.price_history[sid] = table


func price_history_for(system_id: String, item_id: String) -> Array:
	var table: Dictionary = Game.price_history.get(system_id, {})
	return table.get(item_id, [])


func price_trend(system_id: String, item_id: String) -> String:
	var row := price_history_for(system_id, item_id)
	if row.size() < 2:
		return "FLAT"
	var last := int(row[row.size() - 1])
	var prev := int(row[row.size() - 2])
	if last > prev:
		return "UP"
	if last < prev:
		return "DOWN"
	return "FLAT"


func best_trade_routes(limit: int = 8) -> Array:
	var routes: Array = []
	var systems := Game.discovered_systems
	for item in DB.buyable_ids():
		var iid := String(item)
		for a in systems:
			var from_id := String(a)
			if not DB.buy_prices.has(iid):
				continue
			var buy_at := buy_price(iid, 1, from_id)
			for b in systems:
				var to_id := String(b)
				if to_id == from_id:
					continue
				var sell_at := sell_price(iid, 1, to_id)
				var margin := sell_at - buy_at
				if margin <= 0:
					continue
				routes.append({
					"item": iid, "from": from_id, "to": to_id,
					"buy": buy_at, "sell": sell_at, "margin": margin,
				})
	routes.sort_custom(func(a, b): return int(a["margin"]) > int(b["margin"]))
	if routes.size() > limit:
		routes.resize(limit)
	return routes


# ---------------------------------------------------------------- smuggling / black market

func contraband_count() -> int:
	var total := 0
	for id in DB.contraband_ids():
		total += Game.item_count(String(id))
	return total


func black_market_buy_price(id: String) -> int:
	var mult := DB.balance_mult("economy", "market_buy", 1.0)
	return maxi(1, int(round(float(DB.item_value(id)) * 1.35 * mult)))


func black_market_sell_price(id: String) -> int:
	var data := DB.contraband_data(id)
	var heat_penalty := clampf(heat_for(Game.current_system) / 80.0, 0.0, 0.7)
	return maxi(1, int(round(float(DB.item_value(id)) * float(data.get("multiplier", 1.5)) * (1.0 - heat_penalty))))


func buy_contraband(id: String, amount: int = 1) -> bool:
	if not DB.is_contraband(id):
		return false
	var price := black_market_buy_price(id) * amount
	if Game.credits < price:
		Game.toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	var volume := maxi(1, DB.item_volume(id))
	if Game.free_capacity() < volume * amount:
		Game.toast.emit("Not enough cargo space", Color("#ff6b6b"))
		return false
	Game.credits -= price
	Game.add_item_force(id, amount)
	Game.contraband_heat[Game.current_system] = minf(100.0, heat_for(Game.current_system) + 3.0 * float(amount))
	Game.toast.emit("Black market purchase: %s x%d" % [DB.item_name(id), amount], Color("#c79cff"))
	Game._notify()
	return true


func sell_contraband(id: String, amount: int = 1) -> int:
	amount = mini(amount, Game.item_count(id))
	if amount <= 0 or not DB.is_contraband(id):
		return 0
	var price := black_market_sell_price(id) * amount
	Game.remove_item(id, amount)
	Game.credits += price
	Game.credits_earned += price
	Game.sales_credits += price
	Game.contraband_heat[Game.current_system] = minf(100.0, heat_for(Game.current_system) + 6.0 * float(amount))
	Game.toast.emit("Black market sale  +%d cr  (heat rising)" % price, Color("#c79cff"))
	Game._notify()
	return price


func heat_for(system_id: String) -> float:
	return float(Game.contraband_heat.get(system_id, 0.0))


func enforcement_chance(system_id: String) -> float:
	if contraband_count() <= 0:
		return 0.0
	var defense := minf(0.35, Game.base_defense(system_id) * 0.012) \
		+ Game.factory_upgrade_effect(system_id, "defense")
	return clampf(0.18 + heat_for(system_id) * 0.008 - defense, 0.0, 0.92)


func enforcement_scan(system_id: String = "") -> bool:
	if system_id.is_empty():
		system_id = Game.current_system
	if contraband_count() <= 0:
		return false
	var chance := enforcement_chance(system_id)
	if randf() > chance:
		return false
	var fine := 0
	var seized := PackedStringArray()
	for id in DB.contraband_ids():
		var count := Game.item_count(String(id))
		if count <= 0:
			continue
		fine += int(DB.contraband_data(String(id)).get("fine", 100)) * count
		Game.remove_item(String(id), count)
		seized.append(DB.item_name(String(id)))
	Game.credits = maxi(0, Game.credits - fine)
	Game.enforcement_fines += fine
	Game.contraband_heat[system_id] = minf(100.0, heat_for(system_id) + 20.0)
	Game.toast.emit("CUSTOMS SEIZURE  //  %s confiscated  //  %d cr fine" % [
		", ".join(seized), fine,
	], Color("#ff6b6b"))
	Game._notify()
	return true


func tick_contraband(delta: float) -> void:
	if Game.contraband_heat.is_empty():
		return
	for sid in Game.contraband_heat.keys():
		var next := move_toward(float(Game.contraband_heat[sid]), 0.0, 0.12 * delta)
		if next <= 0.01:
			Game.contraband_heat.erase(sid)
		else:
			Game.contraband_heat[sid] = next


# ---------------------------------------------------------------- blockade / shortages

func blockade_level(system_id: String = "") -> float:
	if system_id.is_empty():
		system_id = Game.current_system
	var total := 0.0
	for e in Game.active_events:
		if String(e.get("system_id", "")) != system_id:
			continue
		total += float(e.get("blockade", 0.0))
	return total


func jump_risk(system_id: String) -> float:
	return clampf(blockade_level(system_id) * 0.14, 0.0, 0.62)


func tick_shortages(delta: float) -> void:
	Game._shortage_timer -= delta
	if Game._shortage_timer > 0.0:
		return
	Game._shortage_timer = 170.0
	_generate_shortage_contract()


func _generate_shortage_contract() -> void:
	for c in Game.dynamic_contracts.duplicate():
		var cid := String(c.get("id", ""))
		if bool(c.get("story", false)):
			continue
		if cid in Game.completed_contracts or cid in Game.failed_contracts:
			Game.dynamic_contracts.erase(c)
			DB.contracts.erase(c)
			DB._contract_index.erase(cid)
	var shortage_count := 0
	for existing in Game.dynamic_contracts:
		if not bool(existing.get("story", false)):
			shortage_count += 1
	if shortage_count >= 3:
		return
	var best := ""
	var best_score := 0.0
	for id in DB.buyable_ids():
		var iid := String(id)
		var score := market_pressure_for(Game.current_system, iid) + event_price_modifier(Game.current_system, iid)
		if score > best_score:
			best_score = score
			best = iid
	if best.is_empty() or best_score < 0.12:
		var ids := DB.buyable_ids()
		if ids.is_empty():
			return
		best = String(ids[randi() % ids.size()])
		best_score = 0.15
	var amount := randi_range(5, 12)
	var reward := int(round(float(DB.item_value(best)) * float(amount) * (1.35 + best_score)))
	var cid := Game.next_dynamic_contract_id(best)
	var c := {
		"id": cid, "type": "delivery", "tier": int(DB.system_data(Game.current_system).get("tier", 0)),
		"title": "Shortage: %s" % DB.item_name(best), "item": best, "amount": amount,
		"system": Game.current_system, "reward": reward, "rep": 1, "time_limit": 1200,
		"requires": [], "dynamic": true, "shortage": true,
		"desc": "Local stocks are tight. Bring %d %s to %s for a shortage premium." % [
			amount, DB.item_name(best), String(DB.system_data(Game.current_system).get("name", Game.current_system)),
		],
	}
	Game.dynamic_contracts.append(c)
	DB.contracts.append(c)
	DB._contract_index[cid] = c
	Game.toast.emit("SHORTAGE CONTRACT POSTED  //  %s" % c["title"], Color("#ffcf6b"))
	Game._notify()


func clear_dynamic_contracts() -> void:
	for c in Game.dynamic_contracts:
		var cid := String(c.get("id", ""))
		DB.contracts.erase(c)
		DB._contract_index.erase(cid)
	Game.dynamic_contracts = []


func register_dynamic_contracts() -> void:
	for c in Game.dynamic_contracts:
		if c is Dictionary:
			DB.contracts.append(c)
			DB._contract_index[String(c.get("id", ""))] = c
