extends RefCounted
class_name PropModelLibrary
## Loads the processed asteroid/station/hauler/anomaly/buoy pack and hands out
## one model per call. The pack is split from a single AI scene into 16 nodes.

const PACK_PATH := "res://assets/art3d/environment/env_pack.glb"
const FEROUS_PATH := "res://assets/art3d/asteroids/%s.glb"
const NAV_BUOY_PATH := "res://assets/art3d/props/nav_buoy.glb"
const FEROUS_MODELS := ["ferrous_a", "ferrous_b", "ferrous_c"]
const FEROUS_ORES := ["hematite", "iron", "chromite"]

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
static var _ferrous_templates: Dictionary = {}
static var _buoy_template: Node3D
static var _buoy_checked := false
static var _available := false
static var _checked := false
static var _palette_cache: Dictionary = {}


static func station(visual: String, tier: String = "", seed_text: String = "") -> Node3D:
	var key := visual if visual in STATION_MODELS else tier
	if not key in STATION_MODELS:
		key = "transit"
	return _instantiate(String(STATION_MODELS[key]), float(STATION_SIZE.get(key, 14.0)))


static func asteroid(ore_id: String, diameter: float, seed_text: String = "") -> Node3D:
	if ore_id in FEROUS_ORES:
		var ferrous := _instantiate_ferrous(ore_id, seed_text, maxf(0.7, diameter))
		if ferrous != null:
			return ferrous
	var model := _pick(ASTEROID_MODELS, "%s:%s" % [ore_id, seed_text])
	return _instantiate(model, maxf(0.7, diameter))


static func asteroid_model_name(ore_id: String, seed_text: String = "") -> String:
	## Mirrors asteroid() so other views can match the model used in the main 3D view.
	if ore_id in FEROUS_ORES:
		return _pick(FEROUS_MODELS, "%s:%s" % [ore_id, seed_text])
	return _pick(ASTEROID_MODELS, "%s:%s" % [ore_id, seed_text])


static func asteroid_palette(ore_id: String, seed_text: String = "") -> Dictionary:
	## Samples the chosen main-view asteroid model's base-colour texture at its
	## mesh UVs and returns dark/mid/light rock tones plus an accent tone.
	var model_name := asteroid_model_name(ore_id, seed_text)
	if _palette_cache.has(model_name):
		return _palette_cache[model_name]
	var palette := _sample_model_palette(model_name)
	_palette_cache[model_name] = palette
	return palette


static func _sample_model_palette(model_name: String) -> Dictionary:
	var model: Node3D = null
	if model_name in FEROUS_MODELS:
		model = _get_ferrous_template(model_name)
	else:
		_ensure_template()
		if _template != null:
			model = _template.get_node_or_null(model_name) as Node3D
	if model == null:
		return {}
	var colors: Array = []
	var metallic_total := 0.0
	var roughness_total := 0.0
	var materials_sampled := 0
	var mesh_nodes: Array = []
	if model is MeshInstance3D:
		mesh_nodes.append(model)
	mesh_nodes.append_array(model.find_children("*", "MeshInstance3D", true, false))
	for child in mesh_nodes:
		var instance := child as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var mesh: Mesh = instance.mesh
		for surface in range(mesh.get_surface_count()):
			var material = mesh.surface_get_material(surface)
			if not material is BaseMaterial3D:
				continue
			var base_material := material as BaseMaterial3D
			var texture := base_material.albedo_texture
			if texture == null:
				continue
			var image: Image = texture.get_image()
			if image == null:
				continue
			if image.is_compressed():
				image.decompress()
			var width := image.get_width()
			var height := image.get_height()
			if width <= 0 or height <= 0:
				continue
			var arrays := mesh.surface_get_arrays(surface)
			if arrays.size() <= Mesh.ARRAY_TEX_UV:
				continue
			var uvs = arrays[Mesh.ARRAY_TEX_UV]
			if uvs == null:
				continue
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices is PackedInt32Array and (indices as PackedInt32Array).size() >= 3:
				var tri_count := (indices as PackedInt32Array).size() / 3
				var stride := maxi(1, tri_count / 160)
				for tri in range(0, tri_count, stride):
					var i0 := (indices as PackedInt32Array)[tri * 3]
					var i1 := (indices as PackedInt32Array)[tri * 3 + 1]
					var i2 := (indices as PackedInt32Array)[tri * 3 + 2]
					var uv: Vector2 = (Vector2(uvs[i0]) + Vector2(uvs[i1])
						+ Vector2(uvs[i2])) / 3.0
					var sample := _sample_texture(image, uv, width, height)
					if sample.r + sample.g + sample.b > 0.01:
						colors.append(sample)
			else:
				var stride := maxi(1, uvs.size() / 160)
				for i in range(0, uvs.size(), stride):
					var uv: Vector2 = uvs[i]
					var sample := _sample_texture(image, uv, width, height)
					if sample.r + sample.g + sample.b > 0.01:
						colors.append(sample)
			metallic_total += base_material.metallic
			roughness_total += base_material.roughness
			materials_sampled += 1
	if colors.is_empty():
		return {}
	colors.sort_custom(func(a: Color, b: Color) -> bool:
		return a.get_luminance() < b.get_luminance())
	var count := colors.size()
	var dark: Color = colors[clampi(int(float(count) * 0.15), 0, count - 1)]
	var mid: Color = colors[clampi(int(float(count) * 0.50), 0, count - 1)]
	var light: Color = colors[clampi(int(float(count) * 0.85), 0, count - 1)]
	var accent := mid
	var best_saturation := -1.0
	for index in range(count / 4, count):
		var c: Color = colors[index]
		var high: float = maxf(c.r, maxf(c.g, c.b))
		var low: float = minf(c.r, minf(c.g, c.b))
		var saturation: float = (high - low) / maxf(0.001, high)
		if saturation > best_saturation:
			best_saturation = saturation
			accent = c
	var metallic_avg := metallic_total / maxf(1.0, float(materials_sampled))
	var roughness_avg := roughness_total / maxf(1.0, float(materials_sampled))
	if model_name in FEROUS_MODELS:
		metallic_avg = 0.20
		roughness_avg = 0.70
	return {
		"model": model_name,
		"dark": dark,
		"mid": mid,
		"light": light,
		"accent": accent,
		"metallic": clampf(metallic_avg, 0.0, 0.45),
		"roughness": clampf(roughness_avg, 0.45, 1.0),
	}


static func _sample_texture(image: Image, uv: Vector2, width: int, height: int) -> Color:
	var u := uv.x - floorf(uv.x)
	var v := uv.y - floorf(uv.y)
	var px := clampi(int(u * float(width - 1)), 0, width - 1)
	var py := clampi(int(v * float(height - 1)), 0, height - 1)
	return image.get_pixel(px, py)


static func hauler(seed_text: String = "") -> Node3D:
	return _instantiate(_pick(HAULER_MODELS, seed_text), 6.0)


static func anomaly(seed_text: String = "", diameter: float = 4.2) -> Node3D:
	return _instantiate(ANOMALY_MODEL, maxf(1.0, diameter))


static func buoy(seed_text: String = "") -> Node3D:
	var template := _get_buoy_template()
	if template != null:
		var model := template.duplicate() as Node3D
		if model != null:
			var aabb := _aabb(model)
			var longest: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
			if longest > 0.0001:
				model.scale = Vector3.ONE * (2.0 / longest)
			return model
	return _instantiate(_pick(BUOY_MODELS, seed_text), 2.0)


static func release() -> void:
	if _template != null and is_instance_valid(_template):
		_template.free()
	_template = null
	_available = false
	_checked = false
	for template in _ferrous_templates.values():
		if template != null and is_instance_valid(template):
			template.free()
	_ferrous_templates.clear()
	if _buoy_template != null and is_instance_valid(_buoy_template):
		_buoy_template.free()
	_buoy_template = null
	_buoy_checked = false
	_palette_cache.clear()


static func _instantiate_ferrous(ore_id: String, seed_text: String,
		target_length: float) -> Node3D:
	var variant := _pick(FEROUS_MODELS, "%s:%s" % [ore_id, seed_text])
	var template := _get_ferrous_template(variant)
	if template == null:
		return null
	var model := template.duplicate() as Node3D
	if model == null:
		return null
	var aabb := _aabb(model)
	var longest: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if longest > 0.0001:
		model.scale = Vector3.ONE * (target_length / longest)
	return model


static func _get_ferrous_template(variant: String) -> Node3D:
	if _ferrous_templates.has(variant):
		var cached = _ferrous_templates[variant]
		if cached != null and is_instance_valid(cached):
			return cached
	var path: String = FEROUS_PATH % variant
	if not ResourceLoader.exists(path):
		return null
	var scene = load(path)
	if not scene is PackedScene:
		return null
	var template := (scene as PackedScene).instantiate() as Node3D
	if template == null:
		return null
	_prepare_standalone_template(template)
	_ferrous_templates[variant] = template
	return template


static func _get_buoy_template() -> Node3D:
	if _buoy_checked:
		return _buoy_template
	_buoy_checked = true
	if not ResourceLoader.exists(NAV_BUOY_PATH):
		return null
	var scene = load(NAV_BUOY_PATH)
	if not scene is PackedScene:
		return null
	_buoy_template = (scene as PackedScene).instantiate() as Node3D
	if _buoy_template != null:
		_prepare_standalone_template(_buoy_template)
	return _buoy_template


static func _prepare_standalone_template(template: Node3D) -> void:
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
