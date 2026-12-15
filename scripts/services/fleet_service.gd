extends RefCounted
## Fleet domain: officers, escorts, logistics haulers and their upkeep. Operates
## on Game's aggregate state so the save schema and public facade stay stable.

func has_officer(id: String) -> bool:
	return id in Game.officers


func can_hire_officer(id: String) -> bool:
	var data := DB.officer_by_id(id)
	if data.is_empty() or has_officer(id):
		return false
	return Game.credits >= int(data.get("cost", 0))


func hire_officer(id: String) -> bool:
	if not can_hire_officer(id):
		Game.toast.emit("Officer unavailable", Color("#ff6b6b"))
		return false
	var data := DB.officer_by_id(id)
	Game.credits -= int(data.get("cost", 0))
	Game.officers.append(id)
	Game.remove_officer_from_rotation(id)
	Game.recalculate_stats(false)
	Game.toast.emit("Hired %s (%s)" % [String(data.get("name", id)), String(data.get("role", "Officer"))], Color("#6ee7a8"))
	Game._notify()
	return true


func fire_officer(id: String) -> bool:
	if id not in Game.officers:
		return false
	Game.officers.erase(id)
	Game.recalculate_stats(false)
	Game.toast.emit("Dismissed %s" % String(DB.officer_by_id(id).get("name", id)), Color("#7f90a8"))
	Game._notify()
	return true


func can_commission_escort() -> bool:
	return Game.has_skill("command1") and Game.credits >= Game.ESCORT_COST \
		and Game.escorts.size() < Game.corporation_fighter_cap()


func commission_escort() -> bool:
	if not can_commission_escort():
		Game.toast.emit("Escort unavailable (command skill, credits or wing full)", Color("#ff6b6b"))
		return false
	Game.credits -= Game.ESCORT_COST
	var record := Game.corporation_create_commissioned_escort()
	if record.is_empty():
		return false
	if Game.escorts.size() < 3:
		record["salary"] = 45
	Game.escorts.append(record)
	Game.toast.emit("Escort %s joined your wing" % String(record.get("name", "Pilot")), Color("#4fd1ff"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func can_buy_hauler(id: String) -> bool:
	var data := DB.hauler_data(id)
	if data.is_empty():
		return false
	if Game.haulers.size() >= Game.MAX_HAULERS:
		return false
	if Game.credits < int(data.get("cost", 0)):
		return false
	for req in data.get("requires", []):
		if not Game.requirement_met(String(req)):
			return false
	return true


func buy_hauler(id: String) -> bool:
	if Game.haulers.size() >= Game.MAX_HAULERS:
		Game.toast.emit("Logistics fleet at capacity (%d)" % Game.MAX_HAULERS, Color("#ff6b6b"))
		return false
	if not can_buy_hauler(id):
		Game.toast.emit("Hauler unavailable", Color("#ff6b6b"))
		return false
	var data := DB.hauler_data(id)
	Game.credits -= int(data.get("cost", 0))
	Game._hauler_seq += 1
	var route := {}
	var routes := Game.best_trade_routes(1)
	if not routes.is_empty():
		route = routes[0]
	Game.haulers.append({
		"id": "h%d" % Game._hauler_seq,
		"hauler": id,
		"system_id": Game.current_system,
		"timer": 0.0,
		"earned": 0,
		"from": String(route.get("from", Game.current_system)),
		"to": String(route.get("to", Game.current_system)),
		"cargo_item": String(route.get("item", "")),
		"cargo_amount": int(data.get("capacity", 20)),
		"phase": "loading",
		"manifest": "",
	})
	Game.toast.emit("%s entered your logistics fleet" % String(data.get("name", id)), Color("#6ee7a8"))
	Game._notify()
	return true


func hauler_cycle_income(record: Dictionary) -> int:
	var data := DB.hauler_data(String(record.get("hauler", "")))
	var capacity := int(data.get("capacity", 20))
	var margin := 8.0
	var routes := Game.best_trade_routes(1)
	if not routes.is_empty():
		margin = maxf(6.0, float(routes[0].get("margin", 8.0)))
	return maxi(4, int(float(capacity) * margin * 0.05))


func _hauler_route(record: Dictionary) -> Dictionary:
	var routes := Game.best_trade_routes(1)
	if not routes.is_empty():
		return routes[0]
	return {}


func tick_haulers(delta: float) -> void:
	if Game.haulers.is_empty():
		return
	var dirty := false
	for rec in Game.haulers:
		var data := DB.hauler_data(String(rec.get("hauler", "")))
		var cycle := maxf(4.0, float(data.get("cycle", 20.0)))
		rec["timer"] = float(rec.get("timer", 0.0)) + delta
		if float(rec["timer"]) >= cycle:
			rec["timer"] = 0.0
			var route := _hauler_route(rec)
			var item := String(rec.get("cargo_item", ""))
			var amount := int(rec.get("cargo_amount", 0))
			if not route.is_empty():
				item = String(route.get("item", item))
				amount = int(data.get("capacity", 20))
				rec["from"] = String(route.get("from", rec.get("from", Game.current_system)))
				rec["to"] = String(route.get("to", rec.get("to", Game.current_system)))
			if item.is_empty():
				item = "food"
				amount = 6
			var from_id := String(rec.get("from", Game.current_system))
			var to_id := String(rec.get("to", Game.current_system))
			amount = mini(amount, Game.market_stock_for(from_id, item))
			if amount <= 0 or from_id == to_id:
				# Early runs only have one charted system. Keep the hauler useful
				# with a small local courier contract instead of idling forever.
				var local_income := maxi(8, int(float(data.get("capacity", 20)) * 0.9))
				Game.credits += local_income
				Game.credits_earned += local_income
				rec["earned"] = int(rec.get("earned", 0)) + local_income
				rec["phase"] = "delivered"
				rec["manifest"] = "local courier contract  //  %s" % String(DB.system_data(Game.current_system).get("name", Game.current_system))
				Game.log_economy("HAULER %s  //  %s  (+%d cr)" % [
					String(data.get("name", rec.get("hauler", "Freighter"))).to_upper(), rec["manifest"], local_income,
				])
				dirty = true
				continue
			var buy_at := Game.buy_price(item, amount, from_id)
			var sell_at := Game.sell_price(item, amount, to_id)
			var margin := maxf(0.0, float(sell_at - buy_at) / float(maxi(1, amount)))
			var income := maxi(4, int(float(amount) * margin * 0.05))
			Game.market_stock_add(from_id, item, -amount)
			Game.market_stock_add(to_id, item, amount)
			Game.record_market_action(from_id, item, amount, true, "hauler")
			Game.record_market_action(to_id, item, amount, false, "hauler")
			Game.credits += income
			Game.credits_earned += income
			rec["earned"] = int(rec.get("earned", 0)) + income
			rec["cargo_item"] = item
			rec["cargo_amount"] = amount
			rec["phase"] = "delivered"
			rec["manifest"] = "%s x%d  %s -> %s" % [
				DB.item_name(item), amount,
				String(DB.system_data(from_id).get("name", from_id)),
				String(DB.system_data(to_id).get("name", to_id)),
			]
			Game.log_economy("HAULER %s  //  %s  (+%d cr)" % [
				String(data.get("name", rec.get("hauler", "Freighter"))).to_upper(), rec["manifest"], income,
			])
			dirty = true
	if dirty:
		Game._notify()


func crew_upkeep() -> int:
	var total := Game.officers.size() * 35 + Game.corporation_payroll() + Game.haulers.size() * 30
	total += Game.outposts * 30
	for sid in Game.factory_state.keys():
		total += int(Game.factory_summary(String(sid)).get("modules", 0)) * 15
	for sid in Game.platform_state.keys():
		var sites: Dictionary = Game.platform_state[sid]
		for site_id in sites.keys():
			if bool(sites[site_id].get("deployed", false)):
				total += 10
	return int(round(float(total) * DB.balance_mult("economy", "upkeep", 1.0)))


func upkeep_penalty() -> float:
	return clampf(1.0 - 0.08 * float(Game.unpaid_wages), 0.55, 1.0)


func tick_upkeep(delta: float) -> void:
	Game.upkeep_timer -= delta
	if Game.upkeep_timer > 0.0:
		return
	Game.upkeep_timer = 60.0
	var due := crew_upkeep()
	if due <= 0:
		Game.unpaid_wages = 0
		return
	if Game.credits >= due:
		Game.credits -= due
		Game.unpaid_wages = maxi(0, Game.unpaid_wages - 1)
		Game.toast.emit("Operating upkeep paid  (-%d cr)" % due, Color("#7f90a8"))
	else:
		Game.credits = 0
		Game.unpaid_wages += 1
		Game.toast.emit("UPKEEP UNPAID  //  production efficiency falling", Color("#ff6b6b"))
	Game._notify()
