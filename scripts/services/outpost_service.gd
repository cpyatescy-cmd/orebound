extends RefCounted
## NPC mining outposts: a 5-10 delivery construction project that players can
## start at a large asteroid in a tier-0 system after the intro campaign.
## Completed outposts add local market stock, lower ore prices and produce ore
## over time.


func project_for(system_id: String) -> Dictionary:
	return Game.npc_outpost_projects.get(system_id, {})


func available(system_id: String) -> bool:
	var data := DB.system_data(system_id)
	if data.is_empty() or int(data.get("tier", 99)) != 0:
		return false
	if not Game.intro_campaign_done():
		return false
	return project_for(system_id).is_empty()


func built(system_id: String) -> bool:
	var project := project_for(system_id)
	return not project.is_empty() and bool(project.get("built", false))


func start(system_id: String, site_id: String, site_name: String,
		ore: String, secondary: String) -> Dictionary:
	if not available(system_id):
		return {}
	if Game.is_asteroid_claimed(system_id, site_id):
		return {}
	var project := {
		"site_id": site_id,
		"site_name": site_name,
		"ore": ore,
		"secondary": secondary,
		"goal": 5 + absi(hash("%s:%s" % [system_id, site_id])) % 6,
		"delivered": 0,
		"item": "",
		"amount": 0,
		"built": false,
	}
	_roll_request(system_id, project)
	Game.npc_outpost_projects[system_id] = project
	Game.bump()
	return project.duplicate(true)


func prompt(system_id: String, site_id: String, site_name: String) -> String:
	if int(DB.system_data(system_id).get("tier", 99)) != 0 or not Game.intro_campaign_done():
		return ""
	var project := project_for(system_id)
	if project.is_empty():
		if not available(system_id) or Game.is_asteroid_claimed(system_id, site_id):
			return ""
		return "E   FOUND NPC MINING OUTPOST   -   %s" % site_name.to_upper()
	if bool(project.get("built", false)) or String(project.get("site_id", "")) != site_id:
		return ""
	var item := String(project.get("item", ""))
	var need := maxi(1, int(project.get("amount", 1)))
	var have := Game.item_count(item)
	var verb := "E   DELIVER" if have >= need else "NEED"
	return "%s %s  %d/%d   //   OUTPOST %d/%d" % [
		verb, DB.item_name(item).to_upper(), mini(have, need), need,
		int(project.get("delivered", 0)), int(project.get("goal", 0)),
	]


func deliver(system_id: String, site_id: String) -> Dictionary:
	var project := project_for(system_id)
	if project.is_empty():
		return { "ok": false, "reason": "No NPC outpost project here" }
	if bool(project.get("built", false)):
		return { "ok": false, "reason": "" }
	if String(project.get("site_id", "")) != site_id:
		return { "ok": false, "reason": "The outpost project is at %s" % String(project.get("site_name", "another rock")) }
	var item := String(project.get("item", ""))
	var need := maxi(1, int(project.get("amount", 1)))
	var have := Game.item_count(item)
	if have < need:
		return { "ok": false, "reason": "OUTPOST NEEDS %d MORE %s" % [need - have, DB.item_name(item).to_upper()] }
	Game.remove_item(item, need)
	var delivered := int(project.get("delivered", 0))
	var reward := maxi(50, DB.item_value(item) * need + 20 + delivered * 15)
	Game.credits += reward
	Game.credits_earned += reward
	delivered += 1
	project["delivered"] = delivered
	var completed := delivered >= int(project.get("goal", 0))
	var bonus := 0
	if completed:
		project["built"] = true
		bonus = 400
		Game.credits += bonus
		Game.credits_earned += bonus
		Game.research_points += 1
		Game.add_faction_rep(DB.system_faction(system_id), 6)
		_seed_supply(system_id, project)
	Game.npc_outpost_projects[system_id] = project
	Game.bump()
	var result := {
		"ok": true,
		"reward": reward,
		"bonus": bonus,
		"delivered": delivered,
		"goal": int(project.get("goal", 0)),
		"completed": completed,
		"item": item,
		"amount": need,
	}
	if not completed:
		_roll_request(system_id, project)
		Game.npc_outpost_projects[system_id] = project
		result["next_item"] = String(project.get("item", ""))
		result["next_amount"] = int(project.get("amount", 0))
	return result


func price_modifier(system_id: String, item_id: String) -> float:
	var project := project_for(system_id)
	if project.is_empty() or not bool(project.get("built", false)):
		return 0.0
	if item_id == String(project.get("ore", "")) or item_id == String(project.get("secondary", "")):
		return -0.12
	if DB.item_category(item_id) == "refined":
		return -0.03
	return 0.0


func stock_bonus(system_id: String, item_id: String) -> int:
	var project := project_for(system_id)
	if project.is_empty() or not bool(project.get("built", false)):
		return 0
	if item_id == String(project.get("ore", "")) or item_id == String(project.get("secondary", "")):
		return 24
	if item_id == "food":
		return 14
	if item_id == "medicine":
		return 8
	return 0


func summary(system_id: String) -> String:
	var project := project_for(system_id)
	if project.is_empty():
		return ""
	if bool(project.get("built", false)):
		return "ONLINE  //  %s SUPPLY" % DB.item_name(String(project.get("ore", ""))).to_upper()
	return "%d / %d  //  %s" % [
		int(project.get("delivered", 0)), int(project.get("goal", 0)),
		String(project.get("site_name", "")),
	]


func tick(delta: float) -> void:
	if Game.npc_outpost_projects.is_empty():
		return
	_production_timer -= delta
	if _production_timer > 0.0:
		return
	_production_timer = 45.0
	for system_id in Game.npc_outpost_projects.keys():
		var project: Dictionary = Game.npc_outpost_projects[system_id]
		if bool(project.get("built", false)):
			_add_stock(String(system_id), String(project.get("ore", "")), 2)
			_add_stock(String(system_id), String(project.get("secondary", "")), 1)


func normalize_loaded() -> void:
	## Repair save data written by older builds or partial mods.
	var clean: Dictionary = {}
	for system_id in Game.npc_outpost_projects.keys():
		var row = Game.npc_outpost_projects[system_id]
		if not (row is Dictionary):
			continue
		var project: Dictionary = row
		if String(project.get("site_id", "")).is_empty() or DB.system_data(String(system_id)).is_empty():
			continue
		project["delivered"] = clampi(int(project.get("delivered", 0)), 0, 99)
		project["goal"] = maxi(1, int(project.get("goal", 5)))
		project["built"] = bool(project.get("built", false))
		project["ore"] = String(project.get("ore", "hematite"))
		project["secondary"] = String(project.get("secondary", ""))
		if not project["built"] and String(project.get("item", "")).is_empty():
			_roll_request(String(system_id), project)
		clean[String(system_id)] = project
	Game.npc_outpost_projects = clean


var _production_timer := 45.0


func _roll_request(system_id: String, project: Dictionary) -> void:
	var delivered := int(project.get("delivered", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:%d" % [system_id, String(project.get("site_id", "")), delivered])
	var pool := _item_pool()
	if pool.is_empty():
		project["item"] = "hematite"
		project["amount"] = 10
		return
	var item := String(pool[rng.randi() % pool.size()])
	var category := DB.item_category(item)
	var amount := 0
	if category == "ore":
		amount = rng.randi_range(12, 24)
	elif category == "refined":
		amount = rng.randi_range(5, 10)
	else:
		amount = rng.randi_range(8, 16)
	project["item"] = item
	project["amount"] = amount


func _item_pool() -> Array:
	var pool: Array = []
	for id in DB.items.keys():
		var item_id := String(id)
		if item_id == "stone" or DB.item_tier(item_id) != 0:
			continue
		var category := DB.item_category(item_id)
		if category in ["ore", "refined", "commodity"]:
			pool.append(item_id)
	pool.sort()
	return pool


func _seed_supply(system_id: String, project: Dictionary) -> void:
	var adds := {
		String(project.get("ore", "")): 35,
		String(project.get("secondary", "")): 18,
		"food": 20,
		"medicine": 8,
	}
	for item_id in adds.keys():
		if String(item_id).is_empty():
			continue
		_add_stock(system_id, String(item_id), int(adds[item_id]))


func _add_stock(system_id: String, item_id: String, amount: int) -> void:
	if item_id.is_empty() or amount <= 0:
		return
	var keys: Array = [system_id]
	for key in Game.market_stock.keys():
		var text := String(key)
		if text != system_id and text.begins_with(system_id + ":") and text not in keys:
			keys.append(text)
	for key in keys:
		var m: Dictionary = Game.market_stock.get(key, {})
		m[item_id] = clampi(int(m.get(item_id, 80)) + amount, 0, 140)
		Game.market_stock[key] = m
