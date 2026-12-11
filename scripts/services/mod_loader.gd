extends RefCounted
## Data-mod loader. Each mod is a folder containing mod.json plus JSON files
## named like the base data files (items.json, recipes.json, systems.json, ...).
## Later mods override earlier ones; arrays with ids merge by id, dictionaries
## merge recursively.

const DATA_FILES := {
	"items": "items.json",
	"recipes": "recipes.json",
	"objectives": "objectives.json",
	"systems": "systems.json",
	"ships": "ships.json",
	"skills": "skills.json",
	"contracts": "contracts.json",
	"npc_requests": "npc_requests.json",
	"hull_upgrades": "hull_upgrades.json",
	"factions": "factions.json",
	"events": "events.json",
	"modules": "modules.json",
	"blueprints": "blueprints.json",
	"haulers": "haulers.json",
	"officers": "officers.json",
	"anomalies": "anomalies.json",
	"contraband": "contraband.json",
	"salvage": "salvage.json",
	"campaign": "campaign.json",
	"locale": "locale.json",
	"factory_modules": "factory_modules.json",
	"market": "market.json",
	"balance": "balance.json",
}

var mods: Array = []
var warnings: Array = []
var loaded_paths: Array = []


func roots() -> Array:
	var out: Array = ["res://mods", "user://mods"]
	var exe := OS.get_executable_path().get_base_dir()
	if not exe.is_empty():
		out.append(exe.path_join("mods"))
	return out


func apply(base: Dictionary, extra_roots: Array = []) -> Dictionary:
	mods = []
	warnings = []
	loaded_paths = []
	var candidates: Array = []
	for root in roots() + extra_roots:
		var root_path := String(root)
		if DirAccess.open(root_path) == null:
			continue
		for folder in DirAccess.get_directories_at(root_path):
			var mod_path := root_path.path_join(String(folder))
			var manifest := _read_manifest(mod_path)
			if manifest.is_empty():
				continue
			if not bool(manifest.get("enabled", true)):
				continue
			if bool(manifest.get("server_only", false)) and not ("--server" in OS.get_cmdline_user_args()):
				continue
			if String(manifest.get("id", "")).is_empty():
				manifest["id"] = String(folder)
			manifest["path"] = mod_path
			manifest["load_order"] = int(manifest.get("load_order", 0))
			candidates.append(manifest)
	candidates.sort_custom(func(a, b):
		var oa := int(a.get("load_order", 0))
		var ob := int(b.get("load_order", 0))
		if oa == ob:
			return String(a.get("id", "")) < String(b.get("id", ""))
		return oa < ob
	)
	for manifest in candidates:
		var mod_path := String(manifest.get("path", ""))
		var data_dir := mod_path.path_join(String(manifest.get("data_dir", "data")))
		if DirAccess.open(data_dir) == null:
			data_dir = mod_path
		var mod_data: Dictionary = {}
		for key in DATA_FILES.keys():
			var file_path := data_dir.path_join(String(DATA_FILES[key]))
			if not FileAccess.file_exists(file_path):
				continue
			var incoming = _read_json(file_path)
			if incoming == null:
				warnings.append("%s: could not parse %s" % [String(manifest.get("id", mod_path)), file_path])
				continue
			base[key] = _merge_value(base.get(key, _empty_for(incoming)), incoming)
			mod_data[key] = true
		mods.append({
			"id": String(manifest.get("id", mod_path)),
			"name": String(manifest.get("name", manifest.get("id", mod_path))),
			"version": String(manifest.get("version", "1.0")),
			"author": String(manifest.get("author", "Unknown")),
			"description": String(manifest.get("description", "")),
			"load_order": int(manifest.get("load_order", 0)),
			"server_only": bool(manifest.get("server_only", false)),
			"path": mod_path,
			"data_files": mod_data.keys(),
		})
		loaded_paths.append(mod_path)
		print("[MOD] %s v%s loaded from %s" % [
			String(manifest.get("name", manifest.get("id", mod_path))),
			String(manifest.get("version", "1.0")), mod_path,
		])
	for warning in warnings:
		push_warning("[MOD] %s" % warning)
		print("[MOD] WARNING: %s" % warning)
	return { "data": base, "mods": mods, "warnings": warnings }


func mod_by_id(id: String) -> Dictionary:
	for mod in mods:
		if String(mod.get("id", "")) == id:
			return mod
	return {}


func _read_manifest(mod_path: String) -> Dictionary:
	var file_path := mod_path.path_join("mod.json")
	if not FileAccess.file_exists(file_path):
		file_path = mod_path.path_join("manifest.json")
	if not FileAccess.file_exists(file_path):
		return {}
	var data = _read_json(file_path)
	if data is Dictionary:
		return data
	warnings.append("%s: manifest is not an object" % mod_path)
	return {}


func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		warnings.append("%s: JSON error at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data


func _empty_for(value):
	if value is Dictionary:
		return {}
	if value is Array:
		return []
	return null


func _merge_value(base, incoming):
	if base is Dictionary and incoming is Dictionary:
		return _merge_dict(base, incoming)
	if base is Array and incoming is Array:
		return _merge_array(base, incoming)
	return incoming


func _merge_dict(base: Dictionary, incoming: Dictionary) -> Dictionary:
	for key in incoming.keys():
		if base.has(key):
			base[key] = _merge_value(base[key], incoming[key])
		else:
			base[key] = incoming[key]
	return base


func _merge_array(base: Array, incoming: Array) -> Array:
	var out: Array = base.duplicate(true)
	for item in incoming:
		if item is Dictionary and item.has("id"):
			var id := String(item.get("id", ""))
			var found := -1
			for i in range(out.size()):
				if out[i] is Dictionary and String(out[i].get("id", "")) == id:
					found = i
					break
			if found >= 0:
				out[found] = _merge_dict(out[found].duplicate(true), item)
				continue
		out.append(item)
	return out
