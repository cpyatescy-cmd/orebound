extends RefCounted
class_name ShipModelLibrary
## Loads the processed AI ship pack and hands out one ship model per call.
## The pack is split from a single AI-generated lineup into 17 named nodes by
## tools guidance in assets/art3d/ships/README.md.

const PACK_PATH := "res://assets/art3d/ships/ship_pack.glb"
const FACTION_PACK_PATH := "res://assets/art3d/ships/faction_pack.glb"
const HULL_DIR := "res://assets/art3d/hulls/"
const PACK_PREFIX := "pack_ship_"

const PIRATE_MODELS := {
	"s": "faction_ship_01",
	"m": "faction_ship_06",
	"l": "faction_ship_13",
	"xl": "faction_ship_14",
}

const PATROL_MODELS := {
	"concord": { "patrol": "faction_ship_04", "escort": "faction_ship_10" },
	"freeholders": { "patrol": "faction_ship_15", "escort": "faction_ship_05" },
	"syndicate": { "patrol": "faction_ship_18", "escort": "faction_ship_08" },
}

const PLAYER_MODELS := {
	"kestrel": "pack_ship_04",
	"wraith": "pack_ship_12",
	"mule": "pack_ship_15",
	"prospector_scout": "pack_ship_08",
	"wayfarer": "pack_ship_10",
	"vanguard": "pack_ship_09",
	"hauler": "pack_ship_01",
	"prospector": "pack_ship_14",
	"odyssey": "pack_ship_16",
	"bastion": "pack_ship_06",
	"freighter": "pack_ship_11",
	"excavator": "pack_ship_07",
	"sovereign": "pack_ship_05",
	"dreadnought": "pack_ship_03",
	"leviathan": "pack_ship_02",
	"motherlode": "pack_ship_13",
}

const SIZE_MODELS := {
	"s": ["pack_ship_01", "pack_ship_04", "pack_ship_15"],
	"m": ["pack_ship_08", "pack_ship_10", "pack_ship_16"],
	"l": ["pack_ship_05", "pack_ship_06", "pack_ship_07", "pack_ship_09"],
	"xl": ["pack_ship_02", "pack_ship_03", "pack_ship_13", "pack_ship_14"],
}

const SIZE_LENGTH := { "s": 3.2, "m": 4.8, "l": 7.0, "xl": 10.0 }

static var _template: Node3D
static var _faction_template: Node3D
static var _hull_templates: Dictionary = {}
static var _available := false
static var _faction_available := false
static var _checked := false
static var _faction_checked := false


static func available() -> bool:
	_ensure_template()
	return _available


static func player_model(ship_id: String, size_id: String = "s") -> Node3D:
	var hull := _instantiate_hull(ship_id, size_id)
	if hull != null:
		return hull
	var node_name := String(PLAYER_MODELS.get(ship_id, ""))
	if node_name.is_empty():
		node_name = _pick_for_size(size_id, ship_id.hash())
	return _instantiate(node_name, size_id)


static func release() -> void:
	if _template != null and is_instance_valid(_template):
		_template.free()
	_template = null
	_available = false
	_checked = false
	if _faction_template != null and is_instance_valid(_faction_template):
		_faction_template.free()
	_faction_template = null
	_faction_available = false
	_faction_checked = false
	for hull_template in _hull_templates.values():
		if hull_template != null and is_instance_valid(hull_template):
			hull_template.free()
	_hull_templates.clear()


static func ship_model(size_id: String, seed_text: String = "") -> Node3D:
	return _instantiate(_pick_for_size(size_id, seed_text.hash()), size_id)


static func hostile_model(size_id: String, seed_text: String = "") -> Node3D:
	var key := size_id if size_id in PIRATE_MODELS else "s"
	var model := _instantiate_faction(String(PIRATE_MODELS[key]), key)
	if model != null:
		return model
	return ship_model(size_id, seed_text)


static func faction_model(faction_id: String, role: String, size_id: String,
		seed_text: String = "") -> Node3D:
	var faction_key := faction_id if faction_id in PATROL_MODELS else "concord"
	var role_key := role if role in ["patrol", "escort"] else "patrol"
	var entries: Dictionary = PATROL_MODELS[faction_key]
	var model := _instantiate_faction(String(entries.get(role_key, entries["patrol"])), size_id)
	if model != null:
		return model
	return ship_model(size_id, seed_text)


static func _instantiate_hull(ship_id: String, size_id: String) -> Node3D:
	var template := _get_hull_template(ship_id)
	if template == null:
		return null
	var model := template.duplicate() as Node3D
	if model == null:
		return null
	fit_length(model, float(SIZE_LENGTH.get(size_id, 2.4)))
	return model


static func _get_hull_template(ship_id: String) -> Node3D:
	if ship_id.is_empty():
		return null
	if _hull_templates.has(ship_id):
		var cached = _hull_templates[ship_id]
		if cached != null and is_instance_valid(cached):
			return cached
	var path := HULL_DIR + ship_id + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene = load(path)
	if not scene is PackedScene:
		return null
	var template := (scene as PackedScene).instantiate() as Node3D
	if template == null:
		return null
	_prepare_hull_template(template)
	_hull_templates[ship_id] = template
	return template


static func _prepare_hull_template(template: Node3D) -> void:
	for mesh_node in template.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		var extras = mesh_instance.get_meta("extras", null)
		if extras is Dictionary and (extras as Dictionary).has("visibility_range_end"):
			mesh_instance.visibility_range_begin = float(extras.get("visibility_range_begin", 0.0))
			mesh_instance.visibility_range_end = float(extras.get("visibility_range_end", 1200.0))
			mesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	# The hull GLBs carry convex collision bodies for future physics; this is a
	# presentation model, so drop them to keep per-instance trees light.
	for body in template.find_children("*", "StaticBody3D", true, false):
		if is_instance_valid(body):
			var parent := body.get_parent()
			if parent != null:
				parent.remove_child(body)
			body.free()
	for shape in template.find_children("*", "CollisionShape3D", true, false):
		if is_instance_valid(shape):
			var parent := shape.get_parent()
			if parent != null:
				parent.remove_child(shape)
			shape.free()
	_apply_material_filtering(template)


static func _pick_for_size(size_id: String, hash_value: int) -> String:
	var key := size_id if size_id in SIZE_MODELS else "s"
	var choices: Array = SIZE_MODELS[key]
	return String(choices[absi(hash_value) % choices.size()])


static func _instantiate(node_name: String, size_id: String) -> Node3D:
	_ensure_template()
	if not _available or _template == null:
		return null
	var source: Node3D = _template.get_node_or_null(node_name)
	if source == null:
		return null
	var model: Node3D = source.duplicate()
	_apply_material_filtering(model)
	fit_length(model, float(SIZE_LENGTH.get(size_id, 2.4)))
	return model


static func _instantiate_faction(node_name: String, size_id: String) -> Node3D:
	_ensure_faction_template()
	if not _faction_available or _faction_template == null:
		return null
	var source: Node3D = _faction_template.get_node_or_null(node_name)
	if source == null:
		return null
	var model: Node3D = source.duplicate()
	_apply_material_filtering(model)
	fit_length(model, float(SIZE_LENGTH.get(size_id, 3.2)))
	return model


static func _apply_material_filtering(model: Node3D) -> void:
	## The pack texture is a dense 2048 atlas. Force trilinear/anisotropic
	## sampling on the per-instance copies so hulls stay crisp at close zoom.
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var mesh: Mesh = instance.mesh.duplicate()
		for surface in range(mesh.get_surface_count()):
			var material = mesh.surface_get_material(surface)
			if material is BaseMaterial3D:
				var copy := (material as BaseMaterial3D).duplicate() as BaseMaterial3D
				copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mesh.surface_set_material(surface, copy)
		instance.mesh = mesh
		if instance.material_override is BaseMaterial3D:
			var override := (instance.material_override as BaseMaterial3D).duplicate() as BaseMaterial3D
			override.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			instance.material_override = override


static func fit_length(model: Node3D, target_length: float) -> void:
	## The processed pack is centered at the origin and faces +X. Normalise it
	## to the gameplay size class instead of trusting source units.
	var aabb := _aabb(model)
	var longest: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if longest <= 0.0001:
		return
	model.scale = Vector3.ONE * (target_length / longest)


static func _ensure_template() -> void:
	if _checked:
		return
	_checked = true
	if not ResourceLoader.exists(PACK_PATH):
		return
	var scene := load(PACK_PATH)
	if scene is PackedScene:
		_template = (scene as PackedScene).instantiate() as Node3D
		_available = _template != null and _template.get_child_count() > 0


static func _ensure_faction_template() -> void:
	if _faction_checked:
		return
	_faction_checked = true
	if not ResourceLoader.exists(FACTION_PACK_PATH):
		return
	var scene := load(FACTION_PACK_PATH)
	if scene is PackedScene:
		_faction_template = (scene as PackedScene).instantiate() as Node3D
		_faction_available = _faction_template != null and _faction_template.get_child_count() > 0


static func _aabb(node: Node) -> AABB:
	var out := AABB()
	var first := true
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = (node as MeshInstance3D).mesh.get_aabb()
		first = false
	for child in node.get_children():
		var a := _aabb(child)
		if a.size != Vector3.ZERO:
			out = a if first else out.merge(a)
			first = false
	return out
