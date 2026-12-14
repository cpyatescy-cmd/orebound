extends RefCounted
class_name PropModelLibrary
## Loads the processed asteroid/station/hauler/anomaly/buoy pack and hands out
## one model per call. The pack is split from a single AI scene into 16 nodes.

const PACK_PATH := "res://assets/art3d/environment/env_pack.glb"

const STATION_MODELS := {
	"transit": "env_prop_12",
	"commerce": "env_prop_06",
	"refinery": "env_prop_05",
	"mining": "env_prop_05",
	"research": "env_prop_10",
	"habitat": "env_prop_06",
	"bastion": "env_prop_12",
	"shipyard": "env_prop_12",
	"outpost": "env_prop_01",
}

const ASTEROID_MODELS := [
	"env_prop_02", "env_prop_09", "env_prop_11",
	"env_prop_13", "env_prop_14", "env_prop_15", "env_prop_16",
]
const HAULER_MODELS := ["env_prop_03", "env_prop_04", "env_prop_07"]
const BUOY_MODELS := ["env_prop_08"]
const ANOMALY_MODEL := "env_prop_01"

const STATION_SIZE := {
	"transit": 20.0, "commerce": 16.0, "refinery": 15.0, "mining": 15.0,
	"research": 13.0, "habitat": 14.0, "bastion": 16.0, "shipyard": 20.0,
	"outpost": 8.0,
}

static var _template: Node3D
static var _available := false
static var _checked := false


static func station(visual: String, tier: String = "", seed_text: String = "") -> Node3D:
	var key := visual if visual in STATION_MODELS else tier
	if not key in STATION_MODELS:
		key = "transit"
	return _instantiate(String(STATION_MODELS[key]), float(STATION_SIZE.get(key, 14.0)))


static func asteroid(ore_id: String, diameter: float, seed_text: String = "") -> Node3D:
	var model := _pick(ASTEROID_MODELS, "%s:%s" % [ore_id, seed_text])
	return _instantiate(model, maxf(0.7, diameter))


static func hauler(seed_text: String = "") -> Node3D:
	return _instantiate(_pick(HAULER_MODELS, seed_text), 6.0)


static func anomaly(seed_text: String = "", diameter: float = 4.2) -> Node3D:
	return _instantiate(ANOMALY_MODEL, maxf(1.0, diameter))


static func buoy(seed_text: String = "") -> Node3D:
	return _instantiate(_pick(BUOY_MODELS, seed_text), 2.0)


static func release() -> void:
	if _template != null and is_instance_valid(_template):
		_template.free()
	_template = null
	_available = false
	_checked = false


static func _pick(choices: Array, seed_text: String) -> String:
	return String(choices[absi(seed_text.hash()) % choices.size()])


static func _instantiate(node_name: String, target_length: float) -> Node3D:
	_ensure_template()
	if not _available or _template == null:
		return null
	var source: Node3D = _template.get_node_or_null(node_name)
	if source == null:
		return null
	var model: Node3D = source.duplicate()
	_apply_material_filtering(model)
	var aabb := _aabb(model)
	var longest: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if longest > 0.0001:
		model.scale = Vector3.ONE * (target_length / longest)
	return model


static func _apply_material_filtering(model: Node3D) -> void:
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
