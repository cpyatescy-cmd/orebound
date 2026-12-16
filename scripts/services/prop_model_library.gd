extends RefCounted
class_name PropModelLibrary
## Loads individual station, structure, anomaly, asteroid, prop and debris
## models from assets/art3d. The older merged environment pack stays available
## as a fallback for missing files.

const ART_DIR := "res://assets/art3d/"
const PACK_PATH := "res://assets/art3d/environment/env_pack.glb"
const FEROUS_PATH := "res://assets/art3d/asteroids/%s.glb"
const NAV_BUOY_PATH := "res://assets/art3d/props/nav_buoy.glb"

const ASTEROID_FAMILIES := ["ferrous", "silicate", "carbonaceous", "icy", "crystalline", "exotic"]
const FEROUS_ORES := ["hematite", "iron", "chromite"]
const ORE_FAMILY := {
	"hematite": "ferrous", "iron": "ferrous", "chromite": "ferrous",
	"pentlandite": "ferrous", "chalcopyrite": "ferrous", "ilmenite": "ferrous",
	"cobalt": "ferrous",
	"quartz": "silicate", "bauxite": "silicate", "limestone": "silicate",
	"rutile": "silicate",
	"coal": "carbonaceous", "rare_earth": "carbonaceous",
	"ice": "icy", "methane_ice": "icy", "lithium": "icy", "water": "icy",
	"resonance_crystal": "crystalline", "industrial_diamonds": "crystalline",
	"platinum": "exotic", "iridium": "exotic", "titanium": "exotic",
}

const STATION_FILES := {
	"transit": "stations/station_transit.glb",
	"commerce": "stations/station_transit.glb",
	"hub": "stations/station_transit.glb",
	"mining": "stations/station_refinery.glb",
	"refinery": "stations/station_refinery.glb",
	"habitat": "stations/station_habitat.glb",
	"research": "stations/station_research.glb",
	"bastion": "stations/station_bastion.glb",
	"shipyard": "stations/station_shipyard.glb",
	"outpost": "structures/outpost.glb",
}

const ANOMALY_MODELS := {
	"derelict_freighter": "anomaly_derelict_wreck",
	"unstable_wreck": "anomaly_ion_storm",
	"xenolith": "anomaly_crystal_bloom",
	"ghost_beacon": "anomaly_signal_source",
	"hulk_cluster": "anomaly_derelict_wreck",
	"planetary_research": "anomaly_dust_nebula",
	"micro_jump": "anomaly_spatial_rift",
	"wreck_field": "anomaly_derelict_wreck",
	"abandoned_station": "anomaly_gravity_well",
	"rich_ore_cache": "anomaly_crystal_bloom",
	"derelict_wreck": "anomaly_derelict_wreck",
	"ion_storm": "anomaly_ion_storm",
	"gravity_well": "anomaly_gravity_well",
	"dust_nebula": "anomaly_dust_nebula",
	"signal_source": "anomaly_signal_source",
	"crystal_bloom": "anomaly_crystal_bloom",
	"spatial_rift": "anomaly_spatial_rift",
}

const CARGO_FILES := {
	"s": "props/cargo_pod_s.glb",
	"l": "props/cargo_pod_l.glb",
	"sealed": "props/cargo_pod_sealed.glb",
}
const CARGO_LENGTH := { "s": 1.25, "l": 2.05, "sealed": 1.55 }

const DEBRIS_FILES := {
	"chunk": "debris/debris_chunk.glb",
	"panel": "debris/debris_panel.glb",
	"plate": "debris/debris_plate.glb",
	"strut": "debris/debris_strut.glb",
	"tank": "debris/debris_tank.glb",
}

const STATION_MODELS := {
	"transit": "env_prop_12", "commerce": "env_prop_06", "refinery": "env_prop_05",
	"mining": "env_prop_05", "research": "env_prop_10", "habitat": "env_prop_06",
	"bastion": "env_prop_12", "shipyard": "env_prop_12", "outpost": "env_prop_01",
}
const ASTEROID_MODELS := [
	"env_prop_02", "env_prop_09", "env_prop_11",
	"env_prop_13", "env_prop_14", "env_prop_15", "env_prop_16",
]
const HAULER_MODELS := ["env_prop_03", "env_prop_04", "env_prop_07"]
const BUOY_MODELS := ["env_prop_08"]
const ANOMALY_MODEL := "env_prop_01"

const STATION_SIZE := {
	"transit": 12.4, "hub": 12.4, "commerce": 11.2, "refinery": 11.0, "mining": 10.8,
	"research": 10.0, "habitat": 10.4, "bastion": 11.2, "shipyard": 12.0,
	"outpost": 6.0,
}
const STATION_RADIUS_PX_PER_M := 28.5714

static func station_collision_radius(visual: String, tier: String = "") -> float:
	var key := visual if STATION_FILES.has(visual) else tier
	if not STATION_FILES.has(key):
		key = "transit"
	return float(STATION_SIZE.get(key, 12.0)) * 0.55 * STATION_RADIUS_PX_PER_M

static var _template: Node3D
static var _templates: Dictionary = {}
static var _available := false
static var _checked := false
static var _palette_cache: Dictionary = {}


static func station(visual: String, tier: String = "", seed_text: String = "") -> Node3D:
	var key := visual if STATION_FILES.has(visual) else tier
	if not STATION_FILES.has(key):
		key = "transit"
	var target := float(STATION_SIZE.get(key, 14.0))
	if key == "outpost":
		return outpost(target)
	var model := _instantiate_file(String(STATION_FILES[key]), target)
	if model != null:
		return model
	var legacy_key := visual if STATION_MODELS.has(visual) else tier
	return _legacy_instantiate(String(STATION_MODELS.get(legacy_key, "env_prop_12")), target)


static func outpost(target_length: float = 8.0) -> Node3D:
	var model := _instantiate_file("structures/outpost.glb", target_length)
	if model != null:
		return model
	return _legacy_instantiate("env_prop_01", target_length)


static func mining_platform(target_length: float = 6.4) -> Node3D:
	var model := _instantiate_file("structures/mining_platform.glb", target_length)
	if model != null:
		return model
	return _legacy_instantiate("env_prop_01", target_length)


static func jump_gate(target_length: float = 11.0) -> Node3D:
	var model := _instantiate_file("structures/jump_gate.glb", target_length)
	if model != null:
		return model
	return station("transit", "hub")


static func asteroid(ore_id: String, diameter: float, seed_text: String = "") -> Node3D:
	var family := String(ORE_FAMILY.get(ore_id, "exotic"))
	var model_name := asteroid_model_name(ore_id, seed_text)
	var model := _instantiate_file("asteroids/%s.glb" % model_name, maxf(0.7, diameter))
	if model != null:
		return model
	if family == "ferrous" or ore_id in FEROUS_ORES:
		var legacy_variant := _pick(["ferrous_a", "ferrous_b", "ferrous_c"], "%s:%s" % [ore_id, seed_text])
		var legacy := _instantiate_file("asteroids/%s.glb" % legacy_variant, maxf(0.7, diameter))
		if legacy != null:
			return legacy
	return _legacy_instantiate(_pick(ASTEROID_MODELS, "%s:%s" % [ore_id, seed_text]),
		maxf(0.7, diameter))


static func asteroid_model_name(ore_id: String, seed_text: String = "") -> String:
	var family := String(ORE_FAMILY.get(ore_id, "exotic"))
	var choices := ["%s_a" % family, "%s_b" % family, "%s_c" % family]
	return _pick(choices, "%s:%s" % [ore_id, seed_text])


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
	var model := _get_template("asteroids/%s.glb" % model_name)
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
	if model_name.begins_with("ferrous"):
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
	var model := _instantiate_file("ships/logistics_hauler.glb", 5.2)
	if model != null:
		return model
	return _legacy_instantiate(_pick(HAULER_MODELS, seed_text), 6.0)


static func anomaly(model_key: String = "", diameter: float = 4.2) -> Node3D:
	var file_key := String(ANOMALY_MODELS.get(model_key, ""))
	if file_key.is_empty():
		if model_key.begins_with("anomaly_"):
			file_key = model_key
		else:
			file_key = "anomaly_derelict_wreck"
	var model := _instantiate_file("anomalies/%s.glb" % file_key, maxf(1.0, diameter))
	if model != null:
		return model
	return _legacy_instantiate(ANOMALY_MODEL, maxf(1.0, diameter))


static func buoy(seed_text: String = "") -> Node3D:
	var model := _instantiate_file("props/nav_buoy.glb", 2.0)
	if model != null:
		return model
	return _legacy_instantiate(_pick(BUOY_MODELS, seed_text), 2.0)


static func cargo_pod(kind: String = "s") -> Node3D:
	var key := kind if CARGO_FILES.has(kind) else "s"
	var model := _instantiate_file(String(CARGO_FILES[key]), float(CARGO_LENGTH.get(key, 1.25)))
	if model != null:
		return model
	return null


static func claim_beacon(target_length: float = 2.4) -> Node3D:
	return _instantiate_file("props/claim_beacon.glb", maxf(0.5, target_length))


static func debris(kind: String = "chunk", target_length: float = 1.2) -> Node3D:
	var key := kind if DEBRIS_FILES.has(kind) else "chunk"
	var model := _instantiate_file(String(DEBRIS_FILES[key]), maxf(0.2, target_length))
	if model != null:
		return model
	return null


static func release() -> void:
	if _template != null and is_instance_valid(_template):
		_template.free()
	_template = null
	_available = false
	_checked = false
	for template in _templates.values():
		if template != null and is_instance_valid(template):
			template.free()
	_templates.clear()
	_palette_cache.clear()


static func _instantiate_file(relative_path: String, target_length: float) -> Node3D:
	var template := _get_template(relative_path)
	if template == null:
		return null
	var model := template.duplicate() as Node3D
	if model == null:
		return null
	_fit_length(model, target_length)
	return model


static func _get_template(relative_path: String) -> Node3D:
	if _templates.has(relative_path):
		var cached = _templates[relative_path]
		if cached != null and is_instance_valid(cached):
			return cached
	var full_path := ART_DIR + relative_path
	if not ResourceLoader.exists(full_path):
		return null
	var scene = load(full_path)
	if not scene is PackedScene:
		return null
	var template := (scene as PackedScene).instantiate() as Node3D
	if template == null:
		return null
	_prepare_model_template(template)
	_templates[relative_path] = template
	return template


static func _prepare_model_template(template: Node3D) -> void:
	for mesh_node in template.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		var extras = mesh_instance.get_meta("extras") if mesh_instance.has_meta("extras") else null
		if extras is Dictionary and (extras as Dictionary).has("visibility_range_end"):
			mesh_instance.visibility_range_begin = float((extras as Dictionary).get("visibility_range_begin", 0.0))
			mesh_instance.visibility_range_end = float((extras as Dictionary).get("visibility_range_end", 1200.0))
			mesh_instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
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
	for mesh_node in template.find_children("*", "MeshInstance3D", true, false):
		if is_instance_valid(mesh_node) and String((mesh_node as Node).name).contains("-convcolonly"):
			var parent := mesh_node.get_parent()
			if parent != null:
				parent.remove_child(mesh_node)
			mesh_node.free()
	_apply_material_filtering(template)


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


static func _fit_length(model: Node3D, target_length: float) -> void:
	var bounds := _aabb_relative(model, Transform3D.IDENTITY)
	var longest: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if longest <= 0.0001:
		return
	model.scale = Vector3.ONE * (target_length / longest)


static func _legacy_instantiate(node_name: String, target_length: float) -> Node3D:
	_ensure_template()
	if not _available or _template == null:
		return null
	var source: Node3D = _template.get_node_or_null(node_name)
	if source == null:
		return null
	var model: Node3D = source.duplicate()
	_apply_material_filtering(model)
	_fit_length(model, target_length)
	return model


static func _ensure_template() -> void:
	if _checked:
		return
	_checked = true
	if not ResourceLoader.exists(PACK_PATH):
		return
	var scene = load(PACK_PATH)
	if scene is PackedScene:
		_template = (scene as PackedScene).instantiate() as Node3D
		_available = _template != null and _template.get_child_count() > 0


static func _pick(choices: Array, seed_text: String) -> String:
	return String(choices[absi(seed_text.hash()) % choices.size()])


static func _aabb_relative(node: Node, parent_xform: Transform3D) -> AABB:
	var local_xform := parent_xform
	if node is Node3D:
		local_xform = parent_xform * (node as Node3D).transform
	var out := AABB()
	var first := true
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = local_xform * (node as MeshInstance3D).mesh.get_aabb()
		first = false
	for child in node.get_children():
		var child_aabb := _aabb_relative(child, local_xform)
		if child_aabb.size != Vector3.ZERO:
			out = child_aabb if first else out.merge(child_aabb)
			first = false
	return out
