extends Node
## DB - static game data.
## Loads res://data/*.json once at startup, applies enabled mods from the mods
## folders, then builds lookup indexes. Adding content is a JSON edit.

const ModLoaderScript := preload("res://scripts/services/mod_loader.gd")
const ContentValidatorScript := preload("res://scripts/services/content_validator.gd")

var items: Dictionary = {}
var recipes: Array = []
var objectives: Array = []
var systems: Dictionary = {}
var ships: Dictionary = {}
var skills: Array = []
var contracts: Array = []
var factions: Dictionary = {}
var events: Array = []
var modules: Dictionary = {}
var blueprints: Array = []
var haulers: Dictionary = {}
var officers: Array = []
var anomalies: Array = []
var contraband: Dictionary = {}
var salvage: Dictionary = {}
var campaign: Array = []
var locale: Dictionary = {}
var factory_modules: Dictionary = {}
var npc_requests: Dictionary = {}
var hull_upgrades: Array = []
var hull_licenses: Dictionary = {}
var storylines: Array = []
var codex: Array = []
var enemies: Dictionary = {}
var station_profiles: Dictionary = {}
var characters: Dictionary = {}
var story_dialogue: Dictionary = {}
var buy_prices: Dictionary = {}
var fuel_price: int = 2
var balance: Dictionary = {}
var mods: Array = []
var mod_warnings: Array = []
var content_warnings: Array = []
var content_hash: String = ""
var base_content_hash: String = ""
var runtime_mod_package: Dictionary = {}
var _runtime_mod_active := false
var _content_base: Dictionary = {}
var _pristine_base: Dictionary = {}
var _mod_loader = ModLoaderScript.new()
var _validator = ContentValidatorScript.new()

var _recipe_index: Dictionary = {}
var _skill_index: Dictionary = {}
var _contract_index: Dictionary = {}
var _event_index: Dictionary = {}
var _blueprint_index: Dictionary = {}
var _hull_upgrade_index: Dictionary = {}
var _officer_index: Dictionary = {}
var _anomaly_index: Dictionary = {}
var _storyline_index: Dictionary = {}
var _codex_index: Dictionary = {}
var _enemy_index: Dictionary = {}
var _character_index: Dictionary = {}


func _ready() -> void:
	var base: Dictionary = {
		"items": _load_json("res://data/items.json", {}),
		"recipes": _load_json("res://data/recipes.json", []),
		"objectives": _load_json("res://data/objectives.json", []),
		"systems": _load_json("res://data/systems.json", {}),
		"ships": _load_json("res://data/ships.json", {}),
		"skills": _load_json("res://data/skills.json", []),
		"contracts": _load_json("res://data/contracts.json", []),
		"factions": _load_json("res://data/factions.json", {}),
		"events": _load_json("res://data/events.json", []),
		"modules": _load_json("res://data/modules.json", {}),
		"blueprints": _load_json("res://data/blueprints.json", []),
		"haulers": _load_json("res://data/haulers.json", {}),
		"officers": _load_json("res://data/officers.json", []),
		"anomalies": _load_json("res://data/anomalies.json", []),
		"contraband": _load_json("res://data/contraband.json", {}),
		"salvage": _load_json("res://data/salvage.json", {}),
		"campaign": _load_json("res://data/campaign.json", []),
		"locale": _load_json("res://data/locale.json", {}),
		"factory_modules": _load_json("res://data/factory_modules.json", {}),
		"npc_requests": _load_json("res://data/npc_requests.json", {}),
		"hull_upgrades": _load_json("res://data/hull_upgrades.json", []),
		"hull_licenses": _load_json("res://data/hull_licenses.json", {}),
		"storylines": _load_json("res://data/storylines.json", []),
		"codex": _load_json("res://data/codex.json", []),
		"enemies": _load_json("res://data/enemies.json", {}),
		"station_profiles": _load_json("res://data/station_profiles.json", {}),
		"characters": _load_json("res://data/characters.json", {}),
		"story_dialogue": _load_json("res://data/story_dialogue.json", {}),
		"market": _load_json("res://data/market.json", {}),
		"balance": _load_json("res://data/balance.json", {}),
	}
	var mod_result: Dictionary = _mod_loader.apply(base)
	base = mod_result.get("data", base)
	mods = mod_result.get("mods", [])
	mod_warnings = mod_result.get("warnings", [])
	content_warnings = mod_warnings.duplicate()
	for warning in _validator.validate(base):
		content_warnings.append(String(warning))
	content_hash = _validator.content_hash(base)
	_content_base = base.duplicate(true)
	_pristine_base = base.duplicate(true)
	base_content_hash = content_hash

	items = base.get("items", {})
	recipes = base.get("recipes", [])
	objectives = base.get("objectives", [])
	systems = base.get("systems", {})
	ships = base.get("ships", {})
	skills = base.get("skills", [])
	contracts = base.get("contracts", [])
	factions = base.get("factions", {})
	events = base.get("events", [])
	modules = base.get("modules", {})
	blueprints = base.get("blueprints", [])
	haulers = base.get("haulers", {})
	officers = base.get("officers", [])
	anomalies = base.get("anomalies", [])
	contraband = base.get("contraband", {})
	salvage = base.get("salvage", {})
	campaign = base.get("campaign", [])
	locale = base.get("locale", {})
	factory_modules = base.get("factory_modules", {})
	npc_requests = base.get("npc_requests", {})
	hull_upgrades = base.get("hull_upgrades", [])
	hull_licenses = base.get("hull_licenses", {})
	storylines = base.get("storylines", [])
	codex = base.get("codex", [])
	enemies = base.get("enemies", {})
	station_profiles = base.get("station_profiles", {})
	characters = base.get("characters", {})
	story_dialogue = base.get("story_dialogue", {})
	var market: Dictionary = base.get("market", {})
	balance = base.get("balance", {})

	for entry in market.get("buy", []):
		buy_prices[String(entry["id"])] = int(entry["price"])
	fuel_price = int(market.get("fuel_price", 2))

	for r in recipes:
		_recipe_index[String(r["id"])] = r
	for s in skills:
		_skill_index[String(s["id"])] = s
	for c in contracts:
		_contract_index[String(c["id"])] = c
	for e in events:
		_event_index[String(e["id"])] = e
	for b in blueprints:
		_blueprint_index[String(b["id"])] = b
	for h in hull_upgrades:
		_hull_upgrade_index[String(h["id"])] = h
	for o in officers:
		_officer_index[String(o["id"])] = o
	for a in anomalies:
		_anomaly_index[String(a["id"])] = a
	for s in storylines:
		_storyline_index[String(s["id"])] = s
	for c in codex:
		_codex_index[String(c["id"])] = c
	for e in enemies.keys():
		_enemy_index[String(e)] = enemies[e]
	for c in characters.keys():
		_character_index[String(c)] = characters[c]

	print("[DB] %d items, %d recipes, %d systems, %d ships, %d skills, %d contracts, %d objectives, %d factions, %d events" % [
		items.size(), recipes.size(), systems.size(), ships.size(), skills.size(), contracts.size(), objectives.size(),
		factions.size(), events.size(),
	])
	var lang_count := 0
	for key in locale.keys():
		if not String(key).ends_with("_text"):
			lang_count += 1
	print("[DB] %d modules, %d blueprints, %d haulers, %d officers, %d anomalies, %d campaign steps, %d locales" % [
		modules.size(), blueprints.size(), haulers.size(), officers.size(),
		anomalies.size(), campaign.size(), lang_count,
	])
	print("[DB] %d factory modules, %d NPC trade/contract templates, %d hull upgrades" % [factory_modules.size(), _npc_request_count(), hull_upgrades.size()])
	print("[DB] %d storylines, %d codex entries, %d enemy archetypes, %d station profiles" % [
		storylines.size(), codex.size(), enemies.size(), station_profiles.size(),
	])
	print("[DB] %d characters, %d dialogue tracks" % [characters.size(), story_dialogue.size()])
	print("[DB] content hash %s" % content_hash.substr(0, 12))
	for warning in content_warnings:
		push_warning("[CONTENT] %s" % warning)
		print("[CONTENT] WARNING: %s" % warning)
	if not mods.is_empty():
		var mod_names := PackedStringArray()
		for mod in mods:
			mod_names.append(String(mod.get("name", mod.get("id", "mod"))))
		print("[DB] %d data mod(s) loaded: %s" % [mods.size(), ", ".join(mod_names)])


func has_runtime_mod() -> bool:
	return _runtime_mod_active


func activate_runtime_balance_mod(package: Dictionary) -> bool:
	## Apply a server-supplied balance patch at runtime. The patch is applied to
	## a pristine copy of the loaded content set, so activating another package
	## or deactivating restores the base data cleanly.
	if package.is_empty():
		return false
	var id := String(package.get("id", "")).strip_edges()
	if id.is_empty():
		return false
	var patch = package.get("balance", {})
	if not (patch is Dictionary) or (patch as Dictionary).is_empty():
		return false
	if not _runtime_patch_valid(patch):
		return false
	if _pristine_base.is_empty():
		return false
	_content_base = _pristine_base.duplicate(true)
	var base_balance: Dictionary = _content_base.get("balance", {})
	_content_base["balance"] = _mod_loader._merge_value(base_balance, patch)
	balance = (_content_base.get("balance", {}) as Dictionary).duplicate(true)
	content_hash = _validator.content_hash(_content_base)
	_runtime_mod_active = true
	runtime_mod_package = package.duplicate(true)
	_remove_runtime_mod_entries()
	mods.append({
		"id": id,
		"name": String(package.get("name", id)),
		"version": String(package.get("version", "1.0")),
		"author": String(package.get("author", "Server")),
		"description": String(package.get("description", "")),
		"load_order": 999,
		"path": "runtime://%s" % id,
		"data_files": ["balance"],
		"runtime": true,
	})
	return true


func deactivate_runtime_balance_mod(id: String = "") -> bool:
	if not _runtime_mod_active or _pristine_base.is_empty():
		return false
	if not id.is_empty() and String(runtime_mod_package.get("id", "")) != id:
		return false
	_content_base = _pristine_base.duplicate(true)
	balance = (_content_base.get("balance", {}) as Dictionary).duplicate(true)
	content_hash = _validator.content_hash(_content_base)
	_runtime_mod_active = false
	runtime_mod_package.clear()
	_remove_runtime_mod_entries()
	return true


func _remove_runtime_mod_entries() -> void:
	for i in range(mods.size() - 1, -1, -1):
		if bool(mods[i].get("runtime", false)):
			mods.remove_at(i)


func _runtime_patch_valid(patch: Dictionary) -> bool:
	var tint = patch.get("npc_ship_color", null)
	if tint != null and not Color.html_is_valid(String(tint)):
		return false
	if patch.has("support_repair_enabled") and not (patch["support_repair_enabled"] is bool):
		return false
	for key in ["support_repair_radius", "support_repair_amount", "support_repair_interval", "support_repair_credits"]:
		if patch.has(key) and not (patch[key] is float or patch[key] is int):
			return false
	if patch.has("allow_t0_construction") and not (patch["allow_t0_construction"] is bool):
		return false
	return true


func _load_json(path: String, fallback):
	if not FileAccess.file_exists(path):
		push_error("[DB] missing data file: %s" % path)
		return fallback
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_error("[DB] JSON error in %s at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return fallback
	return json.data


# ---------------------------------------------------------------- items

func has_item(id: String) -> bool:
	return items.has(id)


func item(id: String) -> Dictionary:
	return items.get(id, {})


func item_name(id: String) -> String:
	return String(items.get(id, {}).get("name", id.capitalize()))


func item_color(id: String) -> Color:
	return Color(String(items.get(id, {}).get("color", "#888888")))


func item_volume(id: String) -> int:
	return int(items.get(id, {}).get("volume", 1))


func item_value(id: String) -> int:
	return int(items.get(id, {}).get("value", 0))


func balance_mult(section: String, key: String, fallback: float = 1.0) -> float:
	var sec = balance.get(section, {})
	if not (sec is Dictionary):
		return fallback
	return float((sec as Dictionary).get(key, fallback))


func item_tier(id: String) -> int:
	return int(items.get(id, {}).get("tier", 0))


func item_category(id: String) -> String:
	return String(items.get(id, {}).get("cat", ""))


func item_role(id: String) -> String:
	return String(items.get(id, {}).get("role", ""))


func item_volatile(id: String) -> Dictionary:
	var d: Dictionary = items.get(id, {})
	if not bool(d.get("volatile", false)):
		return {}
	return d


func ore_ids_in_system(system_id: String) -> Array:
	var sys: Dictionary = systems.get(system_id, {})
	var out := {}
	for belt in sys.get("belts", []):
		for id in belt.get("weights", {}):
			out[id] = true
	return out.keys()


# ---------------------------------------------------------------- recipes / progression

func recipe_by_id(id: String) -> Dictionary:
	return _recipe_index.get(id, {})


func recipe_for_output(item_id: String) -> Dictionary:
	for recipe in recipes:
		if _dict_has(recipe.get("outputs", {}), item_id):
			return recipe
	return {}


func _dict_has(table, key: String) -> bool:
	return table is Dictionary and table.has(key)


func recipes_in(category: String) -> Array:
	return recipes.filter(func(r): return String(r.get("category", "")) == category)


func skill_by_id(id: String) -> Dictionary:
	return _skill_index.get(id, {})


func skills_in_tier(tier: int) -> Array:
	return skills.filter(func(s): return int(s.get("tier", 0)) == tier)


func max_skill_tier() -> int:
	var best := 0
	for s in skills:
		best = maxi(best, int(s.get("tier", 0)))
	return best


func contract_by_id(id: String) -> Dictionary:
	var out: Dictionary = _contract_index.get(id, {})
	if out.is_empty():
		return out
	out = out.duplicate(true)
	out["reward"] = int(round(float(out.get("reward", 0)) * balance_mult("economy", "contract_reward")))
	return out


# ---------------------------------------------------------------- factions / events

func faction_data(id: String) -> Dictionary:
	return factions.get(id, {})


func faction_ids() -> Array:
	return factions.keys()


func faction_name(id: String) -> String:
	return String(faction_data(id).get("name", id.capitalize()))


func faction_color(id: String) -> Color:
	return Color(String(faction_data(id).get("color", "#7f90a8")))


func faction_sales_tax(id: String) -> float:
	return clampf(float(faction_data(id).get("sales_tax", 0.05)), 0.0, 0.50)


func system_faction(system_id: String) -> String:
	var data := system_data(system_id)
	if data.has("faction"):
		return String(data["faction"])
	# Backwards-compatible fallback for systems without an explicit owner.
	var ids := faction_ids()
	return String(ids[0]) if not ids.is_empty() else ""


func event_by_id(id: String) -> Dictionary:
	return _event_index.get(id, {})


# ---------------------------------------------------------------- systems / ships

func system_data(id: String) -> Dictionary:
	return systems.get(id, {})


func system_ids() -> Array:
	return systems.keys()


func system_ids_sorted() -> Array:
	var ids := systems.keys()
	ids.sort_custom(func(a, b):
		var ta := int(system_data(a).get("tier", 99))
		var tb := int(system_data(b).get("tier", 99))
		if ta == tb:
			return String(a) < String(b)
		return ta < tb
	)
	return ids


func core_system_ids() -> Array:
	var out: Array = []
	for id in systems.keys():
		if bool(system_data(String(id)).get("core", false)):
			out.append(id)
	if out.is_empty():
		out = ["sol", "proxima", "vega", "tau_ceti", "outer_rim"]
	return out


func is_core_system(id: String) -> bool:
	return id in core_system_ids()


func register_generated_system(id: String, data: Dictionary) -> void:
	systems[id] = data


func unregister_generated_systems() -> void:
	for id in systems.keys().duplicate():
		if bool(system_data(String(id)).get("generated", false)):
			systems.erase(id)


func ship_data(id: String) -> Dictionary:
	var out: Dictionary = ships.get(id, {})
	if out.is_empty():
		return out
	out = out.duplicate(true)
	out["cost"] = int(round(float(out.get("cost", 0)) * balance_mult("progression", "ship_cost")))
	return out


func ship_name(id: String) -> String:
	var row := ship_data(id)
	return String(row.get("name", id.capitalize()))


func ship_ids() -> Array:
	return ships.keys()


func ship_ids_sorted() -> Array:
	var ids := ships.keys()
	ids.sort_custom(func(a, b): return int(ship_data(a).get("cost", 0)) < int(ship_data(b).get("cost", 0)))
	return ids


func price_modifier(system_id: String, item_id: String) -> float:
	var sys: Dictionary = systems.get(system_id, {})
	var table: Dictionary = sys.get("prices", {})
	return float(table.get(item_id, 1.0))


func buyable_ids() -> Array:
	var ids := buy_prices.keys()
	ids.sort_custom(func(a, b):
		var ca := item_category(a)
		var cb := item_category(b)
		if ca == cb:
			return item_name(a) < item_name(b)
		return ca == "commodity" or (ca == "chemical" and cb != "commodity")
	)
	return ids


# ---------------------------------------------------------------- modules / research

func module_data(id: String) -> Dictionary:
	var out: Dictionary = modules.get(id, {})
	if out.is_empty():
		return out
	out = out.duplicate(true)
	out["cost"] = int(round(float(out.get("cost", 0)) * balance_mult("progression", "module_cost")))
	return out


func module_ids() -> Array:
	return modules.keys()


func blueprint_by_id(id: String) -> Dictionary:
	return _blueprint_index.get(id, {})


func blueprint_ids() -> Array:
	return blueprints.map(func(b): return String(b["id"]))


func hull_upgrade_data(id: String) -> Dictionary:
	return _hull_upgrade_index.get(id, {})


func hull_upgrade_ids() -> Array:
	return hull_upgrades.map(func(h): return String(h["id"]))


func hull_upgrades_sorted() -> Array:
	var out := hull_upgrades.duplicate()
	out.sort_custom(func(a, b):
		var ta := int(a.get("tier", 0))
		var tb := int(b.get("tier", 0))
		if ta != tb:
			return ta < tb
		return String(a.get("name", "")).to_lower() < String(b.get("name", "")).to_lower()
	)
	return out


func hull_license_data(id: String) -> Dictionary:
	var out: Dictionary = hull_licenses.get(id, {})
	return out.duplicate(true) if not out.is_empty() else out


func hull_license_ids() -> Array:
	return hull_licenses.keys()


func _npc_request_count() -> int:
	return (npc_requests.get("trades", []) as Array).size() + (npc_requests.get("contracts", []) as Array).size()


func hauler_data(id: String) -> Dictionary:
	var out: Dictionary = haulers.get(id, {})
	if out.is_empty():
		return out
	out = out.duplicate(true)
	out["cost"] = int(round(float(out.get("cost", 0)) * balance_mult("progression", "hauler_cost", 1.0)))
	return out


func hauler_ids() -> Array:
	return haulers.keys()


func officer_by_id(id: String) -> Dictionary:
	return _officer_index.get(id, {})


func anomalies_for(_system_id: String) -> Array:
	return anomalies


func anomaly_by_id(id: String) -> Dictionary:
	return _anomaly_index.get(id, {})


func salvage_tier(size_id: String) -> Dictionary:
	return salvage.get(size_id, salvage.get("small", {}))


func salvage_size_for_hp(hp_max: float) -> String:
	var best := "small"
	var best_ceiling := INF
	for id in salvage.keys():
		var ceiling := float(salvage[id].get("hp_ceiling", INF))
		if hp_max <= ceiling and ceiling < best_ceiling:
			best = String(id)
			best_ceiling = ceiling
	return best


func factory_module_data(id: String) -> Dictionary:
	var out: Dictionary = factory_modules.get(id, {})
	if out.is_empty():
		return out
	out = out.duplicate(true)
	out["cost"] = int(round(float(out.get("cost", 0)) * balance_mult("progression", "factory_module_cost")))
	return out


func factory_module_ids() -> Array:
	return factory_modules.keys()


func contraband_ids() -> Array:
	return contraband.keys()


func contraband_data(id: String) -> Dictionary:
	return contraband.get(id, {})


func is_contraband(id: String) -> bool:
	return contraband.has(id)


# ---------------------------------------------------------------- storylines / codex / enemies

func storyline_by_id(id: String) -> Dictionary:
	return _storyline_index.get(id, {})


func storyline_ids() -> Array:
	var out: Array = []
	for row in storylines:
		out.append(String(row.get("id", "")))
	return out


func story_chapters(story_id: String) -> Array:
	var story := storyline_by_id(story_id)
	var chapters = story.get("chapters", [])
	return chapters if chapters is Array else []


func story_chapter(story_id: String, index: int) -> Dictionary:
	var chapters := story_chapters(story_id)
	if index < 0 or index >= chapters.size():
		return {}
	return chapters[index]


func codex_by_id(id: String) -> Dictionary:
	return _codex_index.get(id, {})


func enemy_data(id: String) -> Dictionary:
	return _enemy_index.get(id, {})


func enemy_ids() -> Array:
	return _enemy_index.keys()


func station_profile(system_id: String) -> Dictionary:
	var row = station_profiles.get(system_id, {})
	return row if row is Dictionary else {}


func character_by_id(id: String) -> Dictionary:
	return _character_index.get(id, {})


func character_ids() -> Array:
	return _character_index.keys()


func dialogue_section(key: String) -> Array:
	var row = story_dialogue.get(key, [])
	return row if row is Array else []


func dialogue_chapters() -> Dictionary:
	var row = story_dialogue.get("chapters", {})
	return row if row is Dictionary else {}


func dialogue_chapter(chapter_id: String) -> Dictionary:
	var row = dialogue_chapters().get(chapter_id, {})
	return row if row is Dictionary else {}


func dialogue_objectives() -> Dictionary:
	var row = story_dialogue.get("objectives", {})
	return row if row is Dictionary else {}


func dialogue_contracts() -> Dictionary:
	var row = story_dialogue.get("contracts", {})
	return row if row is Dictionary else {}


func dialogue_campaign() -> Dictionary:
	var row = story_dialogue.get("campaign", {})
	return row if row is Dictionary else {}


func dialogue_endings() -> Dictionary:
	var row = story_dialogue.get("endings", {})
	return row if row is Dictionary else {}


func campaign_step(index: int) -> Dictionary:
	if index < 0 or index >= campaign.size():
		return {}
	return campaign[index]


func locale_table(lang: String) -> Dictionary:
	return locale.get(lang, locale.get("en", {}))


func locale_text_table(lang: String) -> Dictionary:
	return locale.get("%s_text" % lang, {})


func mod_count() -> int:
	return mods.size()


func mod_by_id(id: String) -> Dictionary:
	for mod in mods:
		if String(mod.get("id", "")) == id:
			return mod
	return {}


func content_valid() -> bool:
	return content_warnings.is_empty()
