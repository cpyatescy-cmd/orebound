extends RefCounted
## Content registry validation and stable content hashing.
##
## Authored content keeps human-readable slug IDs. This service checks that the
## merged base + mod data set is internally consistent and produces a canonical
## hash so multiplayer peers can reject incompatible content before joining.

const ID_PATTERN := "^[a-z0-9_]+$"
const ITEM_CATEGORIES := ["ore", "refined", "component", "chemical", "commodity", "contraband"]
const GOAL_TYPES := ["mined", "item", "items", "credits_earned", "sales_credits", "outposts", "skills",
	"contracts", "systems", "kills", "modules", "anomalies", "system", "ships_built",
	"owned_ships", "licenses", "module", "skill"]
const ORE_ROLES := ["metal", "mineral", "catalyst", "special"]
const CONTRACT_TYPES := ["extraction", "processing", "delivery", "bounty"]
const FACTORY_CATEGORIES := ["port", "belt", "power", "processor", "storage", "defense", "upgrade"]
const FACTORY_MODES := ["delivery", "input", "store", "market", "ship", "refine", "fabricate"]

var _id_re: RegEx


func _init() -> void:
	_id_re = RegEx.new()
	_id_re.compile(ID_PATTERN)


func validate(data: Dictionary) -> Array:
	var warnings: Array = []
	var items := _dict(data.get("items", {}))
	var recipes := _array(data.get("recipes", []))
	var objectives := _array(data.get("objectives", []))
	var systems := _dict(data.get("systems", {}))
	var ships := _dict(data.get("ships", {}))
	var skills := _array(data.get("skills", []))
	var contracts := _array(data.get("contracts", []))
	var factions := _dict(data.get("factions", {}))
	var events := _array(data.get("events", []))
	var modules := _dict(data.get("modules", {}))
	var blueprints := _array(data.get("blueprints", []))
	var haulers := _dict(data.get("haulers", {}))
	var officers := _array(data.get("officers", []))
	var anomalies := _array(data.get("anomalies", []))
	var factory_modules := _dict(data.get("factory_modules", {}))
	var salvage := _dict(data.get("salvage", {}))
	var market := _dict(data.get("market", {}))
	var npc_requests := _dict(data.get("npc_requests", {}))
	var hull_upgrades := _array(data.get("hull_upgrades", []))
	var storylines := _array(data.get("storylines", []))
	var codex := _array(data.get("codex", []))
	var enemies := _dict(data.get("enemies", {}))
	var station_profiles := _dict(data.get("station_profiles", {}))
	var characters := _dict(data.get("characters", {}))
	var story_dialogue := _dict(data.get("story_dialogue", {}))

	_validate_dict_ids("item", items, warnings)
	var recipe_ids := _validate_array_ids("recipe", recipes, warnings)
	_validate_array_ids("objective", objectives, warnings)
	_validate_dict_ids("system", systems, warnings)
	_validate_dict_ids("ship", ships, warnings)
	var skill_ids := _validate_array_ids("skill", skills, warnings)
	_validate_array_ids("contract", contracts, warnings)
	_validate_dict_ids("faction", factions, warnings)
	_validate_array_ids("event", events, warnings)
	_validate_dict_ids("module", modules, warnings)
	var blueprint_ids := _validate_array_ids("blueprint", blueprints, warnings)
	_validate_dict_ids("hauler", haulers, warnings)
	_validate_array_ids("officer", officers, warnings)
	_validate_array_ids("anomaly", anomalies, warnings)
	_validate_dict_ids("factory module", factory_modules, warnings)
	_validate_dict_ids("salvage tier", salvage, warnings)
	_validate_array_ids("hull upgrade", hull_upgrades, warnings)
	_validate_array_ids("storyline", storylines, warnings)
	var codex_ids := _validate_array_ids("codex entry", codex, warnings)
	_validate_dict_ids("enemy", enemies, warnings)
	_validate_dict_ids("station profile", station_profiles, warnings)
	_validate_dict_ids("character", characters, warnings)

	for id in items.keys():
		var row := _dict(items[id])
		var owner := "item '%s'" % String(id)
		var cat := String(row.get("cat", ""))
		if cat not in ITEM_CATEGORIES:
			warnings.append("%s has unknown category '%s'" % [owner, cat])
		if row.has("tier") and not (row["tier"] is int or row["tier"] is float):
			warnings.append("%s tier must be numeric" % owner)
		_check_effects(owner, row.get("effects", {}), warnings)
		if bool(row.get("volatile", false)):
			for key in ["burst_chance", "burst_damage", "burst_radius"]:
				var value = row.get(key, null)
				if value != null and not (value is int or value is float):
					warnings.append("%s volatile field '%s' must be numeric" % [owner, key])
			_check_ref(String(row.get("burst_item", "")), items, owner, "burst_item", "item", warnings)

	for row in recipes:
		if not (row is Dictionary):
			continue
		var owner := _owner("recipe", row)
		if row.has("tier") and not (row["tier"] is int or row["tier"] is float):
			warnings.append("%s tier must be numeric" % owner)
		var inputs := _dict(row.get("inputs", {}))
		if inputs.size() > 4:
			warnings.append("%s has %d ingredients; the cap is 4" % [owner, inputs.size()])
		var used_roles: Dictionary = {}
		for iid in inputs.keys():
			_check_ref(String(iid), items, owner, "input", "item", warnings)
			var role := String(_dict(items.get(String(iid), {})).get("role", ""))
			if role.is_empty():
				warnings.append("%s ingredient '%s' has no ore role" % [owner, String(iid)])
				continue
			if role not in ORE_ROLES:
				warnings.append("%s ingredient '%s' has unknown role '%s'" % [owner, String(iid), role])
				continue
			if used_roles.has(role):
				warnings.append("%s uses more than one %s ingredient" % [owner, role])
			used_roles[role] = true
		for iid in _dict(row.get("outputs", {})).keys():
			_check_ref(String(iid), items, owner, "output", "item", warnings)
		_check_ref(String(row.get("requires_skill", "")), skill_ids, owner, "requires_skill", "skill", warnings)
		_check_ref(String(row.get("requires_blueprint", "")), blueprint_ids, owner, "requires_blueprint", "blueprint", warnings)

	for row in objectives:
		if not (row is Dictionary):
			continue
		var goal := _dict(row.get("goal", {}))
		var owner := _owner("objective", row)
		var gtype := String(goal.get("type", ""))
		if gtype not in GOAL_TYPES:
			warnings.append("%s uses unknown goal type '%s'" % [owner, gtype])
		if gtype == "item":
			_check_ref(String(goal.get("id", "")), items, owner, "goal.id", "item", warnings)
		elif gtype == "items":
			for req in _array(goal.get("items", [])):
				_check_ref(String(_dict(req).get("id", "")), items, owner, "goal.items.id", "item", warnings)
		elif gtype == "module":
			_check_ref(String(goal.get("id", "")), modules, owner, "goal.id", "module", warnings)
		elif gtype == "skill":
			_check_ref(String(goal.get("id", "")), skill_ids, owner, "goal.id", "skill", warnings)

	for row in skills:
		if not (row is Dictionary):
			continue
		var owner := _owner("skill", row)
		for req in _array(row.get("requires", [])):
			_check_ref(String(req), skill_ids, owner, "requires", "skill", warnings)
		_check_effects(owner, row.get("effects", {}), warnings)

	for row in blueprints:
		if not (row is Dictionary):
			continue
		var owner := _owner("blueprint", row)
		for req in _array(row.get("requires", [])):
			_check_ref(String(req), blueprint_ids, owner, "requires", "blueprint", warnings)
		_check_ref(String(row.get("unlocks_recipe", "")), recipe_ids, owner, "unlocks_recipe", "recipe", warnings)
		_check_ref(String(row.get("unlocks_module", "")), modules, owner, "unlocks_module", "module", warnings)
		_check_ref(String(row.get("unlocks_ship", "")), ships, owner, "unlocks_ship", "ship", warnings)

	for row in contracts:
		if not (row is Dictionary):
			continue
		var owner := _owner("contract", row)
		var ctype := String(row.get("type", ""))
		if ctype not in CONTRACT_TYPES:
			warnings.append("%s uses unknown contract type '%s'" % [owner, ctype])
		if ctype in ["extraction", "processing", "delivery"]:
			_check_ref(String(row.get("item", "")), items, owner, "item", "item", warnings)
		_check_ref(String(row.get("system", "")), systems, owner, "system", "system", warnings)
		for req in _array(row.get("requires", [])):
			_check_ref(String(req), skill_ids, owner, "requires", "skill", warnings)

	for row in events:
		if not (row is Dictionary):
			continue
		var owner := _owner("event", row)
		for key in _dict(row.get("price_mods", {})).keys():
			var k := String(key)
			if k.begins_with("cat:"):
				if k.substr(4) not in ITEM_CATEGORIES:
					warnings.append("%s price_mods references unknown category '%s'" % [owner, k.substr(4)])
			elif k.begins_with("item:"):
				_check_ref(k.substr(5), items, owner, "price_mods", "item", warnings)
			else:
				_check_ref(k, items, owner, "price_mods", "item", warnings)

	for sid in systems.keys():
		var sys := _dict(systems[sid])
		var owner := "system '%s'" % String(sid)
		_check_ref(String(sys.get("faction", "")), factions, owner, "faction", "faction", warnings)
		_check_ref(String(sys.get("unlocked_by", "")), skill_ids, owner, "unlocked_by", "skill", warnings)
		_check_ref(String(sys.get("unlocked_by_blueprint", "")), blueprint_ids, owner,
			"unlocked_by_blueprint", "blueprint", warnings)
		for belt in _array(sys.get("belts", [])):
			for iid in _dict(_dict(belt).get("weights", {})).keys():
				_check_ref(String(iid), items, owner, "belt weight", "item", warnings)
		for site in _array(sys.get("large_asteroids", [])):
			var site_data := _dict(site)
			_check_ref(String(site_data.get("ore", "")), items, owner, "large asteroid ore", "item", warnings)
			_check_ref(String(site_data.get("secondary", "")), items, owner,
				"large asteroid secondary", "item", warnings)
		for iid in _dict(sys.get("prices", {})).keys():
			_check_ref(String(iid), items, owner, "price", "item", warnings)

	for fid in factions.keys():
		var faction := _dict(factions[fid])
		_check_ref(String(faction.get("home", "")), systems, "faction '%s'" % String(fid),
			"home", "system", warnings)

	for mid in modules.keys():
		var mod := _dict(modules[mid])
		var owner := "module '%s'" % String(mid)
		for req in _array(mod.get("requires", [])):
			var req_id := String(req)
			if not skill_ids.has(req_id) and not blueprint_ids.has(req_id):
				warnings.append("%s requires unknown skill/blueprint '%s'" % [owner, req_id])
		_check_effects(owner, mod.get("effects", {}), warnings)

	for hid in haulers.keys():
		var hauler := _dict(haulers[hid])
		var owner := "hauler '%s'" % String(hid)
		for req in _array(hauler.get("requires", [])):
			_check_ref(String(req), skill_ids, owner, "requires", "skill", warnings)

	for row in officers:
		if row is Dictionary:
			_check_effects(_owner("officer", row), row.get("effects", {}), warnings)

	for row in anomalies:
		if not (row is Dictionary):
			continue
		var owner := _owner("anomaly", row)
		for entry in _array(row.get("loot", [])):
			_check_ref(String(_dict(entry).get("item", "")), items, owner, "loot", "item", warnings)

	for mid in factory_modules.keys():
		var mod := _dict(factory_modules[mid])
		var owner := "factory module '%s'" % String(mid)
		for iid in _dict(mod.get("materials", {})).keys():
			_check_ref(String(iid), items, owner, "material", "item", warnings)
		_check_effects(owner, mod.get("effects", {}), warnings)
		var cat := String(mod.get("category", ""))
		if not cat.is_empty() and cat not in FACTORY_CATEGORIES:
			warnings.append("%s has unknown category '%s'" % [owner, cat])
		var mode := String(mod.get("mode", ""))
		if not mode.is_empty() and mode not in FACTORY_MODES:
			warnings.append("%s has unknown mode '%s'" % [owner, mode])

	for entry in _array(market.get("buy", [])):
		_check_ref(String(_dict(entry).get("id", "")), items, "market.buy", "id", "item", warnings)

	for row in _array(npc_requests.get("trades", [])):
		var trade := _dict(row)
		var owner := _owner("npc trade", trade)
		if String(trade.get("kind", "")) not in ["buy", "sell"]:
			warnings.append("%s uses unknown kind '%s'" % [owner, String(trade.get("kind", ""))])
		for iid in _array(trade.get("items", [])):
			_check_ref(String(iid), items, owner, "items", "item", warnings)

	for row in _array(npc_requests.get("contracts", [])):
		var contract_offer := _dict(row)
		var owner := _owner("npc contract", contract_offer)
		var ctype := String(contract_offer.get("type", ""))
		if ctype not in CONTRACT_TYPES:
			warnings.append("%s uses unknown type '%s'" % [owner, ctype])
		for iid in _array(contract_offer.get("items", [])):
			_check_ref(String(iid), items, owner, "items", "item", warnings)
		if ctype != "bounty":
			_check_ref(String(contract_offer.get("item", "")), items, owner, "item", "item", warnings)

	for row in hull_upgrades:
		var upgrade := _dict(row)
		var owner := _owner("hull upgrade", upgrade)
		for req in _array(upgrade.get("requires", [])):
			var req_id := String(req)
			if not skill_ids.has(req_id) and not blueprint_ids.has(req_id):
				warnings.append("%s requires unknown skill/blueprint '%s'" % [owner, req_id])
		for req in _array(upgrade.get("requires_any", [])):
			var req_id := String(req)
			if not skill_ids.has(req_id) and not blueprint_ids.has(req_id):
				warnings.append("%s requires_any unknown skill/blueprint '%s'" % [owner, req_id])
		_check_effects(owner, upgrade.get("effects", {}), warnings)
		if upgrade.has("tier") and not (upgrade["tier"] is int or upgrade["tier"] is float):
			warnings.append("%s tier must be numeric" % owner)

	for size_id in salvage.keys():
		var tier := _dict(salvage[size_id])
		var owner := "salvage tier '%s'" % String(size_id)
		var table := _dict(tier.get("items", {}))
		for iid in table.keys():
			_check_ref(String(iid), items, owner, "item", "item", warnings)
			var amounts := _array(table[iid])
			if amounts.size() != 2:
				warnings.append("%s item '%s' range must have two values" % [owner, String(iid)])
			else:
				for amount in amounts:
					if not (amount is int or amount is float):
						warnings.append("%s item '%s' range must be numeric" % [owner, String(iid)])

	for sid in ships.keys():
		var ship := _dict(ships[sid])
		var owner := "ship '%s'" % String(sid)
		for req in _array(ship.get("requires", [])):
			_check_ref(String(req), skill_ids, owner, "requires", "skill", warnings)

	for story in storylines:
		if not (story is Dictionary):
			continue
		var story_data := _dict(story)
		var owner := _owner("storyline", story_data)
		var chapter_ids: Dictionary = {}
		for chapter in _array(story_data.get("chapters", [])):
			var chap := _dict(chapter)
			var cid := String(chap.get("id", ""))
			if cid.is_empty():
				warnings.append("%s has a chapter without an id" % owner)
			elif chapter_ids.has(cid):
				warnings.append("%s repeats chapter id '%s'" % [owner, cid])
			chapter_ids[cid] = true
			var objective := _dict(chap.get("objective", {}))
			var otype := String(objective.get("type", ""))
			if otype not in ["anomalies", "signal", "signal_total", "kills", "war_kills", "items",
					"system", "modules", "outposts", "station_supply", "flag", "choice"]:
				warnings.append("%s chapter '%s' uses unknown objective '%s'" % [owner, cid, otype])
			if otype in ["items"]:
				_check_ref(String(objective.get("item", "")), items, owner, "objective.item", "item", warnings)
			if otype in ["system"]:
				_check_ref(String(objective.get("id", "")), systems, owner, "objective.id", "system", warnings)
			_check_ref(String(chap.get("codex", "")), codex_ids, owner, "codex", "codex", warnings)
			var mission := _dict(chap.get("mission", {}))
			if not mission.is_empty():
				var sys := String(mission.get("system", ""))
				if not sys.is_empty():
					_check_ref(sys, systems, owner, "mission.system", "system", warnings)
			for choice in _array(chap.get("choices", [])):
				var pick := _dict(choice)
				_check_ref(String(pick.get("codex", "")), codex_ids, owner, "choice.codex", "codex", warnings)
		for site in _array(story_data.get("signal_sites", [])):
			_check_ref(String(_dict(site).get("system", "")), systems, owner, "signal site", "system", warnings)
		for front in _array(story_data.get("war_fronts", [])):
			_check_ref(String(_dict(front).get("system", "")), systems, owner, "war front", "system", warnings)

	for row in codex:
		if row is Dictionary:
			_check_ref(String(_dict(row).get("story", "")), _storyline_ids(storylines), "codex '%s'" % String(_dict(row).get("id", "")),
				"story", "storyline", warnings)

	for eid in enemies.keys():
		var enemy := _dict(enemies[eid])
		var owner := "enemy '%s'" % String(eid)
		for key in ["hp", "hp_per_tier", "shield", "damage", "damage_per_tier", "speed"]:
			if enemy.has(key) and not (enemy[key] is int or enemy[key] is float):
				warnings.append("%s field '%s' must be numeric" % [owner, key])

	for cid in characters.keys():
		var character := _dict(characters[cid])
		_check_asset_ref(String(character.get("portrait", "")), "character '%s'" % String(cid),
			"portrait", warnings)

	for sid in station_profiles.keys():
		var profile := _dict(station_profiles[sid])
		var owner := "station profile '%s'" % String(sid)
		_check_ref(String(sid), systems, owner, "system", "system", warnings)
		for key in _dict(profile.get("needs", {})).keys():
			var value = _dict(profile.get("needs", {}))[key]
			if not (value is int or value is float):
				warnings.append("%s need '%s' must be numeric" % [owner, String(key)])

	var chapter_ids: Dictionary = {}
	for story in storylines:
		if story is Dictionary:
			for chapter in _array(_dict(story).get("chapters", [])):
				chapter_ids[String(_dict(chapter).get("id", ""))] = true
	for key in story_dialogue.keys():
		var section := String(key)
		if section == "chapters":
			for chapter_id in _dict(story_dialogue.get("chapters", {})).keys():
				var cid := String(chapter_id)
				if not chapter_ids.has(cid):
					warnings.append("dialogue chapters references unknown chapter '%s'" % cid)
				_walk_dialogue(_dict(story_dialogue.get("chapters", {})).get(chapter_id, []),
					"dialogue chapter '%s'" % cid, characters, warnings)
		else:
			_walk_dialogue(story_dialogue.get(key, []), "dialogue '%s'" % section, characters, warnings)

	_validate_starter_refining(recipes, systems, market, warnings)
	return warnings


func _validate_starter_refining(recipes: Array, systems: Dictionary, market: Dictionary, warnings: Array) -> void:
	## Every tier 0 refinery recipe must be reachable from starter-system ore,
	## starter large asteroids and the starter market, using only tier 0 refining.
	var starter_id := ""
	for sid in systems.keys():
		var sys := _dict(systems[sid])
		if bool(sys.get("starter", false)):
			starter_id = String(sid)
			break
	if starter_id.is_empty():
		return
	var available: Dictionary = {}
	for entry in _array(market.get("buy", [])):
		var iid := String(_dict(entry).get("id", ""))
		if not iid.is_empty():
			available[iid] = true
	var starter := _dict(systems[starter_id])
	for belt in _array(starter.get("belts", [])):
		for iid in _dict(_dict(belt).get("weights", {})).keys():
			available[String(iid)] = true
	for site in _array(starter.get("large_asteroids", [])):
		for key in ["ore", "secondary"]:
			var iid := String(_dict(site).get(key, ""))
			if not iid.is_empty():
				available[iid] = true
	# Every asteroid body yields stone outside its ore patches, so it is always
	# available in the starter system even though it has no belt weight.
	available["stone"] = true

	var tier_zero: Array = []
	for row in recipes:
		var recipe := _dict(row)
		if String(recipe.get("category", "")) == "refine" and int(recipe.get("tier", 0)) == 0:
			tier_zero.append(recipe)

	var changed := true
	while changed:
		changed = false
		for recipe in tier_zero:
			var reachable := true
			for iid in _dict(recipe.get("inputs", {})).keys():
				if not available.has(String(iid)):
					reachable = false
					break
			if not reachable:
				continue
			for oid in _dict(recipe.get("outputs", {})).keys():
				if not available.has(String(oid)):
					available[String(oid)] = true
					changed = true

	for recipe in tier_zero:
		var missing := PackedStringArray()
		for iid in _dict(recipe.get("inputs", {})).keys():
			if not available.has(String(iid)):
				missing.append(String(iid))
		if not missing.is_empty():
			warnings.append("tier 0 refinery recipe '%s' is not reachable in starter system '%s': missing %s" % [
				String(recipe.get("id", "")), starter_id, ", ".join(missing),
			])


func _walk_dialogue(value, owner: String, characters: Dictionary, warnings: Array) -> void:
	if value is Array:
		for item in value:
			_walk_dialogue(item, owner, characters, warnings)
		return
	if not (value is Dictionary):
		return
	var row := _dict(value)
	if row.has("speaker"):
		_check_ref(String(row.get("speaker", "")), characters, owner, "speaker", "character", warnings)
	if row.has("scene"):
		_check_asset_ref(String(row.get("scene", "")), owner, "scene", warnings)
	if row.has("text") and not (row["text"] is String):
		warnings.append("%s dialogue text must be a string" % owner)
	for key in row.keys():
		var child = row[key]
		if child is Array or child is Dictionary:
			_walk_dialogue(child, owner, characters, warnings)


func _storyline_ids(storylines: Array) -> Dictionary:
	var out: Dictionary = {}
	for story in storylines:
		if story is Dictionary:
			out[String(_dict(story).get("id", ""))] = true
	return out


func content_hash(data: Dictionary) -> String:
	return canonical(data).sha256_text()


func canonical(value) -> String:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(a, b): return String(a) < String(b))
		var parts: Array = []
		for key in keys:
			parts.append(JSON.stringify(String(key)) + ":" + canonical(value[key]))
		return "{" + ",".join(parts) + "}"
	if value is Array:
		var parts2: Array = []
		for entry in value:
			parts2.append(canonical(entry))
		return "[" + ",".join(parts2) + "]"
	return JSON.stringify(value)


func _validate_dict_ids(label: String, table: Dictionary, warnings: Array) -> void:
	for id in table.keys():
		_check_id(label, String(id), warnings)
		if not (table[id] is Dictionary):
			warnings.append("%s '%s' is not an object" % [label, String(id)])


func _validate_array_ids(label: String, rows: Array, warnings: Array) -> Dictionary:
	var ids: Dictionary = {}
	for i in range(rows.size()):
		var row = rows[i]
		if not (row is Dictionary):
			warnings.append("%s[%d] is not an object" % [label, i])
			continue
		var id := String(row.get("id", ""))
		if id.is_empty():
			warnings.append("%s[%d] has no id" % [label, i])
			continue
		_check_id(label, id, warnings)
		if ids.has(id):
			warnings.append("%s duplicate id '%s'" % [label, id])
		else:
			ids[id] = true
	return ids


func _check_id(label: String, id: String, warnings: Array) -> void:
	if id.is_empty():
		warnings.append("%s has an empty id" % label)
		return
	if _id_re.search(id) == null:
		warnings.append("%s id '%s' should match %s" % [label, id, ID_PATTERN])


func _check_ref(id: String, lookup: Dictionary, owner: String, field: String, kind: String,
		warnings: Array) -> void:
	if id.is_empty():
		return
	if not lookup.has(id):
		warnings.append("%s: %s references missing %s '%s'" % [owner, field, kind, id])


func _check_asset_ref(path: String, owner: String, field: String, warnings: Array) -> void:
	if path.is_empty():
		return
	if not ResourceLoader.exists(path):
		warnings.append("%s: %s references missing asset '%s'" % [owner, field, path])


func _check_effects(owner: String, value, warnings: Array) -> void:
	if value == null:
		return
	if not (value is Dictionary):
		warnings.append("%s effects must be an object" % owner)
		return
	for key in value.keys():
		var effect = value[key]
		if not (effect is int or effect is float):
			warnings.append("%s effect '%s' must be numeric" % [owner, String(key)])


func _owner(label: String, row: Dictionary) -> String:
	var id := String(row.get("id", ""))
	return "%s '%s'" % [label, id] if not id.is_empty() else label


func _dict(value) -> Dictionary:
	return value if value is Dictionary else {}


func _array(value) -> Array:
	return value if value is Array else []
