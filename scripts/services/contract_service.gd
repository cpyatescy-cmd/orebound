extends RefCounted
## Contracts domain: timed extraction, processing, delivery and bounty jobs.

func contract_slots() -> int:
	return 1 + int(Game.skill_effects().get("contract_slots", 0))


func contract_progress(c: Dictionary) -> Dictionary:
	var item_id := String(c.get("item", ""))
	var need := maxi(1, int(c.get("amount", 1)))
	var have := 0
	match String(c.get("type", "")):
		"extraction":
			# A quota can be met from the hold or current-system station
			# storage; the ore is handed over on turn-in.
			have = Game.item_count(item_id) + Game.storage_count(item_id)
		"processing":
			var proc_meta := contract_meta_for(String(c.get("id", "")))
			var crafted_base := int(proc_meta.get("crafted_base", 0))
			var produced := maxi(0, int(Game.crafted_by_item.get(item_id, 0)) - crafted_base)
			var owned := Game.item_count(item_id) + Game.storage_count(item_id)
			have = mini(produced, owned)
		"delivery":
			have = Game.item_count(item_id)
		"bounty":
			var bounty_meta := contract_meta_for(String(c.get("id", "")))
			if bounty_meta.has("kills_progress"):
				have = maxi(0, int(bounty_meta.get("kills_progress", 0)))
			else:
				have = maxi(0, Game.kills - int(bounty_meta.get("kills_base", 0)))
		"story":
			return Game.story_contract_progress(c)
	return { "have": mini(have, need), "need": need, "done": have >= need }


func contract_danger(c: Dictionary) -> Dictionary:
	if c.is_empty():
		return { "rating": 1, "label": "LOW", "color": "#6ee7a8", "score": 0.0,
			"threat": 0.0, "readiness": 0.0, "detail": "unknown contract", "missing": [], "missing_text": "" }
	var type := String(c.get("type", ""))
	var tier := int(c.get("tier", 0))
	var item_id := String(c.get("item", ""))
	var amount := maxi(1, int(c.get("amount", 1)))
	var system_id := String(c.get("system", ""))
	if system_id.is_empty():
		system_id = Game.current_system
	var risk := Game.system_risk(system_id)
	var item_tier := tier if item_id == "kills" else DB.item_tier(item_id)
	var threat := 1.2 + float(tier) * 0.85 + risk * 3.0
	var readiness := minf(1.5, Game.hull_max / 300.0) + minf(1.0, Game.shield_max / 200.0)
	readiness += minf(0.8, float(_fitted_module_count()) * 0.12)
	readiness += minf(0.5, float(Game.officers.size()) * 0.1)
	match type:
		"extraction":
			threat += minf(2.5, float(amount) / 60.0) + float(item_tier) * 0.15
			readiness += minf(1.8, (Game.mining_multiplier() - 1.0) * 1.2)
			readiness += minf(1.0, Game.cargo_capacity / 150.0)
			readiness += minf(0.6, Game.scan_range_bonus() / 500.0)
			readiness += float(_skill_branch_count("mining")) * 0.15
		"processing":
			threat += minf(2.5, float(amount) / 12.0) + float(item_tier) * 0.3
			readiness += minf(1.0, float(_unlocked_recipe_count()) / 25.0)
			readiness += minf(0.8, Game.cargo_capacity / 200.0)
			readiness += float(_skill_branch_count("metallurgy")
				+ _skill_branch_count("chemistry") + _skill_branch_count("fabrication")) * 0.12
		"delivery":
			threat += minf(2.0, float(amount) / 20.0)
			if system_id != Game.current_system:
				threat += 0.8
				if system_id not in Game.discovered_systems:
					threat += 1.5
				elif not Game.jump_gate(system_id).is_empty():
					threat += 1.2
			readiness += minf(1.2, (Game.engine_multiplier() - 1.0) * 1.5)
			readiness += minf(1.0, Game.cargo_capacity / 150.0)
			readiness += minf(0.7, Game.fuel_max / 300.0)
			readiness += float(_skill_branch_count("astrogation") + _skill_branch_count("pilot")) * 0.15
		"bounty":
			threat += minf(2.5, float(amount) * 0.45) + float(tier) * 0.2
			readiness += minf(1.4, Game.weapon_damage() / 8.0)
			readiness += minf(0.8, Game.weapon_range() / 600.0)
			readiness += minf(0.8, Game.shield_max / 160.0)
			readiness += minf(0.8, Game.hull_max / 250.0)
			readiness += float(_skill_branch_count("pilot") + _skill_branch_count("command")) * 0.12
		"story":
			var objective: Dictionary = c.get("objective", {})
			var otype := String(objective.get("type", ""))
			threat += float(tier) * 0.35
			match otype:
				"kills", "war_kills":
					threat += minf(2.5, float(amount) * 0.35)
					readiness += minf(1.4, Game.weapon_damage() / 8.0)
					readiness += minf(0.8, Game.shield_max / 160.0)
					readiness += minf(0.8, Game.hull_max / 250.0)
				"system":
					threat += 1.2
					readiness += minf(1.2, (Game.engine_multiplier() - 1.0) * 1.5)
					readiness += minf(0.7, Game.fuel_max / 300.0)
				"anomalies", "signal", "signal_total":
					readiness += minf(1.2, Game.scan_range_bonus() / 600.0)
					readiness += minf(0.8, Game.cargo_capacity / 150.0)
				"items", "station_supply":
					readiness += minf(1.0, Game.cargo_capacity / 150.0)
					readiness += minf(0.6, Game.trade_multiplier() - 0.5)
			readiness += minf(0.8, float(_fitted_module_count()) * 0.1)
	var missing: Array = []
	var missing_names := PackedStringArray()
	for req in c.get("requires", []):
		var rid := String(req)
		if not Game.requirement_met(rid):
			missing.append(rid)
			missing_names.append(_requirement_name(rid))
			threat += 1.0
	var rating := clampi(int(round(1.5 + (threat - readiness) * 0.8)), 1, 5)
	var labels := ["LOW", "GUARDED", "MODERATE", "HIGH", "EXTREME"]
	var colors := ["#6ee7a8", "#9fe8b8", "#ffcf6b", "#ff8a5c", "#ff6b6b"]
	return {
		"rating": rating,
		"label": String(labels[rating - 1]),
		"color": String(colors[rating - 1]),
		"score": snappedf(threat - readiness, 0.1),
		"threat": snappedf(threat, 0.1),
		"readiness": snappedf(readiness, 0.1),
		"detail": "threat %.1f vs readiness %.1f" % [threat, readiness],
		"missing": missing,
		"missing_text": " / ".join(missing_names),
	}


func _fitted_module_count() -> int:
	var total := 0
	for slot in Game.loadout:
		total += (Game.loadout[slot] as Array).size()
	return total


func _skill_branch_count(prefix: String) -> int:
	var total := 0
	for id in Game.skills:
		if String(id).begins_with(prefix):
			total += 1
	return total


func _unlocked_recipe_count() -> int:
	var total := 0
	for recipe in DB.recipes:
		if Game.recipe_unlocked(recipe):
			total += 1
	return total


func _requirement_name(id: String) -> String:
	var skill := DB.skill_by_id(id)
	if not skill.is_empty():
		return String(skill.get("name", id))
	var blueprint := DB.blueprint_by_id(id)
	if not blueprint.is_empty():
		return String(blueprint.get("name", id))
	return id


func contract_time_limit(c: Dictionary) -> float:
	var limit := float(c.get("time_limit", 0.0))
	if limit <= 0.0:
		limit = Game.DEFAULT_CONTRACT_TIME + 180.0 * float(c.get("tier", 0))
	return maxf(Game.MIN_CONTRACT_TIME, limit * DB.balance_mult("economy", "contract_time"))


func contract_meta_for(id: String) -> Dictionary:
	return Game.contract_meta.get(id, {})


func contract_time_left(id: String) -> float:
	var meta := contract_meta_for(id)
	if meta.is_empty():
		return -1.0
	return float(meta.get("deadline", 0.0)) - Game.playtime


func contract_quick_bonus(id: String) -> int:
	return int(contract_meta_for(id).get("bonus", 0))


func contract_quick_bonus_left(id: String) -> float:
	var meta := contract_meta_for(id)
	if meta.is_empty():
		return -1.0
	return float(meta.get("bonus_deadline", 0.0)) - Game.playtime


func can_accept_contract(c: Dictionary) -> bool:
	if c.is_empty():
		return false
	var id := String(c["id"])
	if id in Game.active_contracts or id in Game.completed_contracts or id in Game.failed_contracts:
		return false
	if Game.active_contracts.size() >= contract_slots():
		if not bool(c.get("story", false)):
			return false
	for req in c.get("requires", []):
		if not Game.has_skill(String(req)):
			return false
	return true


func accept_contract(id: String) -> bool:
	var c := DB.contract_by_id(id)
	if not can_accept_contract(c):
		Game.toast.emit("Contract slot unavailable", Color("#ff6b6b"))
		return false
	var limit := contract_time_limit(c)
	var bonus := int(round(float(c.get("reward", 0)) * randf_range(0.15, 0.45)))
	Game.contract_meta[id] = {
		"deadline": Game.playtime + limit,
		"bonus": bonus,
		"bonus_deadline": Game.playtime + limit * 0.5,
		"kills_base": Game.kills,
		"kills_progress": 0,
		"anomalies_base": Game.anomalies_scanned_count(),
		"signal_base": Game.signal_scanned_count(),
		"war_kills_base": Game.war_kills(),
		"supply_base": Game.station_supply_count(),
		"crafted_base": int(Game.crafted_by_item.get(String(c.get("item", "")), 0)),
	}
	Game.active_contracts.append(id)
	if String(c.get("type", "")) == "bounty":
		Game.pirate_clearance_requested.emit(id, Game.current_system, int(c.get("amount", 1)))
	Game.toast.emit("Contract accepted: %s  (%s)" % [String(c.get("title", id)), Game.format_time(limit)], Color("#4fd1ff"))
	if String(c.get("type", "")) == "story":
		Game.queue_story_briefing(c)
	Game._notify()
	return true


func can_turn_in_contract(c: Dictionary) -> bool:
	if c.is_empty():
		return false
	var id := String(c["id"])
	if id not in Game.active_contracts:
		return false
	var p := contract_progress(c)
	if not p["done"]:
		return false
	if String(c.get("type", "")) == "delivery":
		if String(c.get("system", "")) != Game.current_system:
			return false
		if Game.item_count(String(c.get("item", ""))) < int(c.get("amount", 1)):
			return false
		if bool(c.get("shortage", false)) and int(contract_meta_for(id).get("local_bought", 0)) > 0:
			return false
	return true


func turn_in_reason(c: Dictionary) -> String:
	if c.is_empty() or String(c["id"]) not in Game.active_contracts:
		return "Not accepted"
	var p := contract_progress(c)
	if not p["done"]:
		if String(c.get("type", "")) == "story":
			return Game.story_turn_in_reason(c)
		return "Incomplete: %d / %d" % [int(p["have"]), int(p["need"])]
	if String(c.get("type", "")) == "delivery":
		if String(c.get("system", "")) != Game.current_system:
			var sys := DB.system_data(String(c.get("system", "")))
			return "Deliver at %s" % String(sys.get("name", c.get("system", "")))
		if Game.item_count(String(c.get("item", ""))) < int(c.get("amount", 1)):
			return "Goods no longer aboard"
		if bool(c.get("shortage", false)) and int(contract_meta_for(String(c.get("id", ""))).get("local_bought", 0)) > 0:
			return "Shortage premium voided: goods were bought locally"
	return ""


func turn_in_contract(id: String) -> bool:
	if id not in Game.active_contracts:
		Game.toast.emit("Contract is not active", Color("#ff6b6b"))
		return false
	var c := DB.contract_by_id(id)
	var reason := turn_in_reason(c)
	if not reason.is_empty():
		Game.toast.emit(reason, Color("#ff6b6b"))
		return false
	var quick := Game.playtime <= float(contract_meta_for(id).get("bonus_deadline", -1.0))
	var bonus := contract_quick_bonus(id) if quick else 0
	var reward := int(c.get("reward", 0))
	var rep := int(c.get("rep", 0))
	Game.credits += reward + bonus
	Game.credits_earned += reward + bonus
	Game.reputation += rep
	var fid := DB.system_faction(Game.current_system)
	if not fid.is_empty():
		Game.add_faction_rep(fid, maxi(1, rep))
	if not bool(c.get("dynamic", false)):
		Game.skill_points += maxi(1, int(ceil(float(rep) / 4.0)))
	if String(c.get("type", "")) == "delivery":
		Game.remove_item(String(c.get("item", "")), int(c.get("amount", 1)))
	elif String(c.get("type", "")) == "extraction":
		var item_id := String(c.get("item", ""))
		var need := int(c.get("amount", 1))
		var from_cargo := mini(need, Game.item_count(item_id))
		if from_cargo > 0:
			Game.remove_item(item_id, from_cargo)
		var from_storage := need - from_cargo
		if from_storage > 0:
			Game.remove_storage_item(item_id, from_storage)
	elif String(c.get("type", "")) == "processing":
		var item_id := String(c.get("item", ""))
		var need := int(c.get("amount", 1))
		var from_cargo := mini(need, Game.item_count(item_id))
		if from_cargo > 0:
			Game.remove_item(item_id, from_cargo)
		var from_storage := need - from_cargo
		if from_storage > 0:
			Game.remove_storage_item(item_id, from_storage)
	Game.active_contracts.erase(id)
	Game.contract_meta.erase(id)
	Game.completed_contracts.append(id)
	Game.clear_clearance_site(id)
	if String(c.get("type", "")) == "story":
		Game.story_complete_contract(c)
	Game.on_contract_completed(c)
	if bonus > 0:
		Game.toast.emit("Contract turned in: %s  (+%d cr, +%d quick bonus, +%d rep)" % [
			String(c.get("title", id)), reward, bonus, rep,
		], Color("#6ee7a8"))
	else:
		Game.toast.emit("Contract turned in: %s  (+%d cr, +%d rep)" % [
			String(c.get("title", id)), reward, rep,
		], Color("#6ee7a8"))
	Game._notify()
	return true


func contract_tick() -> void:
	if Game.active_contracts.is_empty():
		return
	var expired: Array = []
	for cid in Game.active_contracts:
		var meta := contract_meta_for(String(cid))
		if not meta.is_empty() and Game.playtime > float(meta.get("deadline", INF)):
			var c := DB.contract_by_id(String(cid))
			if String(c.get("type", "")) == "story":
				continue
			expired.append(String(cid))
	if expired.is_empty():
		return
	for cid in expired:
		var c := DB.contract_by_id(cid)
		Game.active_contracts.erase(cid)
		Game.contract_meta.erase(cid)
		Game.failed_contracts.append(cid)
		Game.clear_clearance_site(String(cid))
		var fid := DB.system_faction(Game.current_system)
		if not fid.is_empty():
			Game.add_faction_rep(fid, -maxi(1, int(ceil(float(c.get("rep", 0)) * 0.5))))
		Game.toast.emit("Contract expired: %s" % String(c.get("title", cid)), Color("#ff6b6b"))
	Game._notify()


func check_delivery_contracts() -> void:
	if not Game.active_contracts.is_empty():
		Game._notify()
