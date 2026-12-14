extends RefCounted
class_name ShipModelLibrary
## Loads the processed AI ship pack and hands out one ship model per call.
## The pack is split from a single AI-generated lineup into 17 named nodes by
## tools guidance in assets/art3d/ships/README.md.

const PACK_PATH := "res://assets/art3d/ships/ship_pack.glb"
const PACK_PREFIX := "pack_ship_"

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
static var _available := false
static var _checked := false


static func available() -> bool:
	_ensure_template()
	return _available


static func player_model(ship_id: String, size_id: String = "s") -> Node3D:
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


static func ship_model(size_id: String, seed_text: String = "") -> Node3D:
	return _instantiate(_pick_for_size(size_id, seed_text.hash()), size_id)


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
	fit_length(model, float(SIZE_LENGTH.get(size_id, 2.4)))
	return model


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
