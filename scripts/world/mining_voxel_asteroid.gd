extends Node3D
class_name MiningVoxelAsteroid
## Destructible 3D-pixel asteroid rendered only inside the 3D mining view.
## Rendered from a deterministic cube grid with smaller voxels, ore patches placed
## across the whole 3D surface, localized hit-block destruction, and glowing
## fissures that spread as the asteroid's structural instability rises.

const PropModelLibraryScript := preload("res://scripts/services/prop_model_library.gd")
const GRID := 55
const FLATTEN := 1.15
const ROCK_DARK_FALLBACK := Color("#463f38")
const ROCK_MID_FALLBACK := Color("#6f665c")
const ROCK_LIGHT_FALLBACK := Color("#948a7d")
const CRACK_CHAINS := 32
const CRACK_STEPS := 12

var _asteroid
var _rock_dark := ROCK_DARK_FALLBACK
var _rock_mid := ROCK_MID_FALLBACK
var _rock_light := ROCK_LIGHT_FALLBACK
var _ore_blend := ROCK_MID_FALLBACK
var _instance: MultiMeshInstance3D
var _multimesh: MultiMesh
var _voxels: Array = []
var _alive := PackedByteArray()
var _exposed_flag := PackedByteArray()
var _exposed_list: Array = []
var _visible_indices: Array = []
var _solid_indices: Array = []
var _rock_indices: Array = []
var _patch_groups: Dictionary = {}
var _patch_dirs: Dictionary = {}
var _patch_cos: Dictionary = {}
var _patch_centers: Dictionary = {}
var _radius_world := 1.0
var _voxel_step := 0.0
var _hover_patch := -1
var _scanned_cache := false
var _dirty := true
var _imploded := false
var _crack_instance: MultiMeshInstance3D
var _crack_multimesh: MultiMesh
var _crack_material: StandardMaterial3D
var _crack_segments: Array = []


func build(asteroid) -> void:
	_asteroid = asteroid
	if _asteroid == null:
		return
	_radius_world = maxf(0.7, float(_asteroid.radius) * 0.035)
	_voxel_step = 2.0 * _radius_world / float(GRID)
	var total_cells := GRID * GRID * GRID
	_voxels.resize(total_cells)
	_alive.resize(total_cells)
	_alive.fill(0)
	_exposed_flag.resize(total_cells)
	_exposed_flag.fill(0)
	var seed_value := int(_asteroid.asteroid_id)
	if seed_value == 0:
		seed_value = hash("voxel:%s" % str(_asteroid.radius))
	var palette: Dictionary = PropModelLibraryScript.asteroid_palette(
		String(_asteroid.ore_id), str(_asteroid.get_instance_id()))
	if not palette.is_empty():
		_rock_dark = palette.get("dark", _rock_dark)
		_rock_mid = palette.get("mid", _rock_mid)
		_rock_light = palette.get("light", _rock_light)
		var accent: Color = palette.get("accent", _rock_mid)
		_ore_blend = _rock_mid.lerp(accent, 0.45)
	var phase := float(absi(seed_value) % 6283) * 0.001
	var patches: Array = _asteroid.patches
	for i in range(patches.size()):
		_patch_groups[i] = []
	# 1. Solid voxel body with a smooth low-frequency shape field.
	for cz in range(GRID):
		for cy in range(GRID):
			for cx in range(GRID):
				var nx := (float(cx) + 0.5 - float(GRID) * 0.5) / (float(GRID) * 0.5)
				var ny := (float(cy) + 0.5 - float(GRID) * 0.5) / (float(GRID) * 0.5)
				var nz := (float(cz) + 0.5 - float(GRID) * 0.5) / (float(GRID) * 0.5)
				var ellipsoid := nx * nx + ny * ny + nz * nz * FLATTEN
				var limit := _surface_limit(nx, ny, nz, phase)
				if ellipsoid > limit:
					continue
				var index := _cell_index(cx, cy, cz)
				var pos := Vector3(nx, ny, nz) * _radius_world
				var smooth := _surface_tone(nx, ny, nz, phase)
				var cell_grain := _noise(cx, cy, cz, seed_value)
				var shade := clampf(smooth * 0.88 + cell_grain * 0.12, 0.0, 1.0)
				_voxels[index] = {
					"pos": pos,
					"patch": -1,
					"shade": shade,
					"rad": ellipsoid,
					"nx": nx, "ny": ny, "nz": nz,
				}
				_alive[index] = 1
				_solid_indices.append(index)
	# 2. Exposed surface list for the initial body.
	for index in _solid_indices:
		if _is_exposed(index):
			_exposed_flag[index] = 1
			_exposed_list.append(index)
	# 3. Random ore patch directions spread over the whole surface.
	_assign_patches(seed_value)
	# 4. Fissure geometry generated once, revealed by instability at runtime.
	_build_cracks(seed_value)
	# 5. MultiMesh renderer + fissure renderer.
	var box := BoxMesh.new()
	box.size = Vector3(_voxel_step * 0.985, _voxel_step * 0.985, _voxel_step * 0.985)
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = clampf(float(palette.get("roughness", 0.82)), 0.45, 1.0)
	material.metallic = clampf(float(palette.get("metallic", 0.10)), 0.0, 0.45)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_instance = MultiMeshInstance3D.new()
	_instance.name = "VoxelInstances"
	_instance.multimesh = _multimesh
	_instance.material_override = material
	add_child(_instance)
	_scanned_cache = bool(_asteroid.scanned)
	_dirty = true
	_rebuild_visible()


func sync(asteroid, _stone_carved: int = 0) -> void:
	if asteroid == null or asteroid != _asteroid:
		return
	var scanned := bool(asteroid.scanned)
	if scanned != _scanned_cache:
		_scanned_cache = scanned
		_dirty = true
	if _dirty:
		_rebuild_visible()
	_update_cracks(float(asteroid.instability))


func implode() -> void:
	_imploded = true
	if _instance != null and is_instance_valid(_instance):
		_instance.visible = false
	if _crack_instance != null and is_instance_valid(_crack_instance):
		_crack_instance.visible = false


func set_hover_patch(patch_index: int) -> void:
	if patch_index == _hover_patch:
		return
	_hover_patch = patch_index
	_dirty = true


func radius_world() -> float:
	return _radius_world


func voxel_step() -> float:
	return _voxel_step


func solid_voxel_count() -> int:
	return _solid_indices.size()


func exposed_voxel_count() -> int:
	return _visible_indices.size()


func patch_direction(patch_index: int) -> Vector3:
	return _patch_dirs.get(patch_index, Vector3.ZERO)


func is_voxel_alive(index: int) -> bool:
	return index >= 0 and index < _alive.size() and _alive[index] == 1


func hit_test_screen(screen_pos: Vector2, cam: Camera3D) -> Dictionary:
	## Exact orthographic ray/voxel-grid hit test through the rotated body.
	if _imploded or cam == null or _solid_indices.is_empty():
		return {}
	var ray_origin: Vector3 = cam.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(screen_pos)
	var inv := transform.affine_inverse()
	var local_origin := inv * ray_origin
	var local_dir := (inv.basis * ray_dir).normalized()
	var index := _raycast_local(local_origin, local_dir)
	if index < 0:
		return {}
	var voxel: Dictionary = _voxels[index]
	var patch_index := int(voxel.get("patch", -1))
	if patch_index >= 0:
		var patch: Dictionary = _asteroid.patches[patch_index]
		if float(patch.get("remaining", 0.0)) <= 0.0:
			patch_index = -1
	var world: Vector3 = transform * voxel["pos"]
	return {
		"index": index,
		"patch": patch_index,
		"raw_patch": int(voxel.get("patch", -1)),
		"center": cam.unproject_position(world),
		"world": world,
	}


func carve_ore(patch_index: int, hit_index: int, units_got: int) -> void:
	## Destroy the ore blocks actually struck by the laser (plus nearby blocks
	## of the same patch when several units are extracted in one tick).
	if _imploded or _asteroid == null or patch_index < 0 or patch_index >= _asteroid.patches.size():
		return
	if units_got <= 0:
		return
	var anchor := Vector3.ZERO
	var have_anchor := false
	if is_voxel_alive(hit_index) and int(_voxels[hit_index].get("patch", -1)) == patch_index:
		anchor = _voxels[hit_index]["pos"]
		have_anchor = true
		_kill_voxel(hit_index)
		units_got -= 1
	var group: Array = _patch_groups.get(patch_index, [])
	if units_got > 0:
		if not have_anchor:
			for candidate in group:
				if int(_voxels[candidate].get("patch", -1)) == patch_index and _alive[candidate] == 1:
					anchor = _voxels[candidate]["pos"]
					have_anchor = true
					break
		if have_anchor:
			for _i in range(units_got):
				var best := _nearest_alive(group, anchor, patch_index, true)
				if best < 0:
					break
				_kill_voxel(best)
	if not have_anchor:
		# Guarantee the struck block is removed even if the patch was exhausted.
		if is_voxel_alive(hit_index):
			_kill_voxel(hit_index)
	_dirty = true


func carve_rock(hit_index: int, units: int) -> void:
	## Destroy only the rock blocks at the impact point. The asteroid's overall
	## size is never scaled down or globally eroded.
	if _imploded or _asteroid == null or units <= 0:
		return
	var anchor := Vector3.ZERO
	var have_anchor := false
	if is_voxel_alive(hit_index):
		anchor = _voxels[hit_index]["pos"]
		have_anchor = true
		_kill_voxel(hit_index)
		units -= 1
	if not have_anchor:
		for candidate in _rock_indices:
			if _alive[candidate] == 1:
				anchor = _voxels[candidate]["pos"]
				have_anchor = true
				break
	if have_anchor:
		for _i in range(maxi(0, units)):
			var best := _nearest_alive(_rock_indices, anchor, -1, false)
			if best < 0:
				break
			_kill_voxel(best)
	_dirty = true


func patch_center_local(patch_index: int) -> Vector3:
	if _patch_centers.has(patch_index):
		return _patch_centers[patch_index]
	var direction: Vector3 = _patch_dirs.get(patch_index, Vector3.ZERO)
	if direction.length_squared() > 0.001:
		return Vector3(direction.x, direction.y, direction.z / sqrt(FLATTEN)) * _radius_world * 0.82
	return Vector3.ZERO


func patch_screen(patch_index: int, cam: Camera3D) -> Dictionary:
	## Project the currently visible front-facing voxels of a patch so highlight
	## rings and hover tests track the rotated body.
	if _imploded or cam == null or _asteroid == null:
		return {}
	var patches: Array = _asteroid.patches
	if patch_index < 0 or patch_index >= patches.size():
		return {}
	if float(patches[patch_index].get("remaining", 0.0)) <= 0.0:
		return {}
	var toward_camera: Vector3 = cam.global_transform.basis.z.normalized()
	var screen_points: Array = []
	var accum := Vector2.ZERO
	for index in _visible_indices:
		var voxel: Dictionary = _voxels[index]
		if int(voxel.get("patch", -1)) != patch_index:
			continue
		var local_pos: Vector3 = voxel["pos"]
		var world: Vector3 = transform * local_pos
		var world_normal: Vector3 = (transform.basis * local_pos.normalized()).normalized()
		if world_normal.dot(toward_camera) < -0.08:
			continue
		var screen: Vector2 = cam.unproject_position(world)
		screen_points.append(screen)
		accum += screen
	if screen_points.is_empty():
		return {}
	var center := accum / float(screen_points.size())
	var max_radius := 0.0
	for point in screen_points:
		max_radius = maxf(max_radius, (point as Vector2).distance_to(center))
	var vp := get_viewport().get_visible_rect().size
	var pixel_radius := _voxel_step * vp.y / maxf(0.0001, cam.size) * 0.5
	return {
		"center": center,
		"radius": maxf(max_radius + pixel_radius, 8.0),
		"count": screen_points.size(),
	}


func _assign_patches(seed_value: int) -> void:
	var patches: Array = _asteroid.patches
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed_value) * 92821 + 7919 + patches.size() * 131
	for patch_index in range(patches.size()):
		var patch: Dictionary = patches[patch_index]
		var angular := clampf(float(patch.get("radius", 0.30)) * 0.95, 0.16, 0.46)
		var cos_limit := cos(angular)
		var direction := _sample_patch_direction(rng, patch_index)
		_patch_dirs[patch_index] = direction
		_patch_cos[patch_index] = cos_limit
	for index in _solid_indices:
		var voxel: Dictionary = _voxels[index]
		var unit := Vector3(float(voxel["nx"]), float(voxel["ny"]),
			float(voxel["nz"]) * sqrt(FLATTEN))
		if unit.length_squared() < 0.0001:
			continue
		unit = unit.normalized()
		var best_patch := -1
		var best_dot := -2.0
		for patch_index in range(patches.size()):
			var direction: Vector3 = _patch_dirs[patch_index]
			var dot_value := unit.dot(direction)
			if dot_value >= float(_patch_cos[patch_index]) and dot_value > best_dot:
				best_dot = dot_value
				best_patch = patch_index
		if best_patch >= 0:
			voxel["patch"] = best_patch
			(_patch_groups[best_patch] as Array).append(index)
		else:
			_rock_indices.append(index)


func _sample_patch_direction(rng: RandomNumberGenerator, patch_index: int) -> Vector3:
	var patches: Array = _asteroid.patches
	for _attempt in range(48):
		var z := rng.randf_range(-1.0, 1.0)
		var phi := rng.randf_range(0.0, TAU)
		var horizontal := sqrt(maxf(0.0, 1.0 - z * z))
		var candidate := Vector3(horizontal * cos(phi), horizontal * sin(phi), z).normalized()
		var separated := true
		for other in range(patch_index):
			var other_dir: Vector3 = _patch_dirs.get(other, Vector3.ZERO)
			var other_angle := acos(clampf(float(_patch_cos.get(other, 0.9)), -1.0, 1.0))
			var this_angle := acos(clampf(
				float(patches[patch_index].get("radius", 0.30)) * 0.95, 0.16, 0.46))
			if candidate.dot(other_dir) > cos(minf(PI * 0.92, this_angle + other_angle + 0.10)):
				separated = false
				break
		if separated:
			return candidate
	var fallback_z := rng.randf_range(-1.0, 1.0)
	var fallback_phi := rng.randf_range(0.0, TAU)
	var fallback_h := sqrt(maxf(0.0, 1.0 - fallback_z * fallback_z))
	return Vector3(fallback_h * cos(fallback_phi), fallback_h * sin(fallback_phi),
		fallback_z).normalized()


func _build_cracks(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(seed_value) * 41131 + 9173
	var surface: Array = _exposed_list.duplicate()
	if surface.is_empty():
		return
	var anchors: Dictionary = {}
	var chains: Array = []
	for _chain_index in range(CRACK_CHAINS):
		var start: int = surface[rng.randi_range(0, surface.size() - 1)]
		var chain: Array = []
		var visited: Dictionary = { start: true }
		var current := start
		var current_pos: Vector3 = _voxels[current]["pos"]
		var radial := current_pos.normalized()
		var random_vec := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0),
			rng.randf_range(-1.0, 1.0))
		var heading := radial.cross(random_vec)
		if heading.length_squared() < 0.001:
			heading = radial.cross(Vector3.UP)
		if heading.length_squared() < 0.001:
			heading = Vector3.RIGHT
		heading = heading.normalized()
		for _step_index in range(CRACK_STEPS):
			var coords: Vector3i = _cell_coords(current)
			var best_candidate := -1
			var best_score := -99.0
			for dz in range(-1, 2):
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0 and dz == 0:
							continue
						var nx: int = coords.x + dx
						var ny: int = coords.y + dy
						var nz: int = coords.z + dz
						if nx < 0 or ny < 0 or nz < 0 or nx >= GRID or ny >= GRID or nz >= GRID:
							continue
						var nidx := _cell_index(nx, ny, nz)
						if _voxels[nidx] == null or _exposed_flag[nidx] != 1:
							continue
						if visited.has(nidx) or nidx == current:
							continue
						var next_pos: Vector3 = _voxels[nidx]["pos"]
						var step_dir := (next_pos - current_pos).normalized()
						var score := step_dir.dot(heading) + rng.randf_range(-0.22, 0.22)
						if score > best_score:
							best_score = score
							best_candidate = nidx
			if best_candidate < 0:
				break
			var next_voxel: Dictionary = _voxels[best_candidate]
			var next_pos: Vector3 = next_voxel["pos"]
			if not anchors.has(current):
				anchors[current] = _surface_anchor(current_pos)
			if not anchors.has(best_candidate):
				anchors[best_candidate] = _surface_anchor(next_pos)
			var a_pos: Vector3 = anchors[current]
			var b_pos: Vector3 = anchors[best_candidate]
			var mid := (a_pos + b_pos) * 0.5
			chain.append({
				"a_cell": current,
				"b_cell": best_candidate,
				"a": a_pos,
				"b": b_pos,
				"normal": mid.normalized(),
			})
			visited[best_candidate] = true
			heading = (b_pos - a_pos).normalized()
			current = best_candidate
			current_pos = next_pos
		if not chain.is_empty():
			chains.append(chain)
	# Interleave chains so fissures spread across the whole body together.
	for step_index in range(CRACK_STEPS):
		for chain in chains:
			if step_index < (chain as Array).size():
				_crack_segments.append((chain as Array)[step_index])
	if _crack_segments.is_empty():
		return
	var crack_box := BoxMesh.new()
	crack_box.size = Vector3.ONE
	_crack_multimesh = MultiMesh.new()
	_crack_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_crack_multimesh.mesh = crack_box
	_crack_material = StandardMaterial3D.new()
	_crack_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crack_material.albedo_color = Color(0.22, 0.10, 0.05, 0.8)
	_crack_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_crack_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_crack_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_crack_instance = MultiMeshInstance3D.new()
	_crack_instance.name = "FissureMarks"
	_crack_instance.multimesh = _crack_multimesh
	_crack_instance.material_override = _crack_material
	_crack_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack_instance.visible = false
	add_child(_crack_instance)


func _surface_anchor(center: Vector3) -> Vector3:
	var direction := center.normalized()
	if direction.length_squared() < 0.001:
		return center
	var max_component := maxf(absf(direction.x),
		maxf(absf(direction.y), absf(direction.z)))
	if max_component < 0.001:
		return center
	var clear := _voxel_step * 0.49 / max_component + _voxel_step * 0.10
	return center + direction * clear


func _update_cracks(instability: float) -> void:
	if _crack_instance == null or _crack_multimesh == null or _crack_material == null:
		return
	if _imploded or instability <= 0.001 or _crack_segments.is_empty():
		_crack_instance.visible = false
		return
	_crack_instance.visible = true
	var clamped := clampf(instability, 0.0, 1.0)
	var reveal := clampf(0.20 + clamped * 0.85, 0.0, 1.0)
	var limit := maxi(1, int(ceil(float(_crack_segments.size()) * reveal)))
	var thickness := _voxel_step * 0.17
	var transforms: Array = []
	for i in range(mini(limit, _crack_segments.size())):
		var segment: Dictionary = _crack_segments[i]
		if _alive[int(segment["a_cell"])] != 1 or _alive[int(segment["b_cell"])] != 1:
			continue
		var a_pos: Vector3 = segment["a"]
		var b_pos: Vector3 = segment["b"]
		var direction := b_pos - a_pos
		var length := direction.length()
		if length < _voxel_step * 0.04:
			continue
		var mid := (a_pos + b_pos) * 0.5
		var up: Vector3 = segment["normal"]
		if absf(direction.normalized().dot(up)) > 0.94:
			up = Vector3.UP if absf(direction.normalized().y) < 0.9 else Vector3.RIGHT
		var xform := Transform3D(Basis.IDENTITY, mid).looking_at(b_pos, up)
		xform.basis = xform.basis * Basis.from_scale(Vector3(thickness, thickness,
			length + thickness * 0.4))
		transforms.append(xform)
	var active_count := transforms.size()
	if active_count <= 0:
		_crack_instance.visible = false
		return
	_crack_multimesh.instance_count = active_count
	for i in range(active_count):
		_crack_multimesh.set_instance_transform(i, transforms[i])
	var pulse := 1.0
	if clamped >= 0.75:
		pulse = 0.84 + 0.16 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * 7.0))
	var brightness := (0.35 + clamped * 2.0) * pulse
	var crack_color := Color("#ff5a1e")
	_crack_material.albedo_color = Color(crack_color.r * brightness, crack_color.g * brightness,
		crack_color.b * brightness, lerpf(0.66, 1.0, clampf(clamped * 1.4, 0.0, 1.0)))


func _rebuild_visible() -> void:
	if _multimesh == null or _instance == null:
		return
	_dirty = false
	if _imploded or _asteroid == null:
		_instance.visible = false
		return
	_visible_indices.clear()
	for index in _exposed_list:
		if _alive[index] == 1 and _exposed_flag[index] == 1:
			_visible_indices.append(index)
	_instance.visible = true
	var count := _visible_indices.size()
	_multimesh.instance_count = count
	for out_index in range(count):
		var voxel: Dictionary = _voxels[_visible_indices[out_index]]
		_multimesh.set_instance_transform(out_index,
			Transform3D(Basis.IDENTITY, voxel["pos"]))
		_multimesh.set_instance_color(out_index, _voxel_color(voxel, _scanned_cache))


func _voxel_color(voxel: Dictionary, scanned: bool) -> Color:
	var shade := float(voxel["shade"])
	var tone := clampf(shade, 0.0, 1.0)
	var rock := _rock_mid
	if tone < 0.5:
		rock = _rock_dark.lerp(_rock_mid, tone * 2.0)
	else:
		rock = _rock_mid.lerp(_rock_light, (tone - 0.5) * 2.0)
	var patch_index := int(voxel.get("patch", -1))
	if patch_index >= 0:
		var patch_data: Dictionary = _asteroid.patches[patch_index]
		if float(patch_data.get("remaining", 0.0)) <= 0.0:
			patch_index = -1
	if patch_index >= 0 and scanned:
		var ore_patch: Dictionary = _asteroid.patches[patch_index]
		var ore := String(ore_patch.get("ore", "hematite"))
		var color: Color = DB.item_color(ore)
		if not DB.item_volatile(ore).is_empty():
			color = color.lerp(Color("#ffb36b"), 0.20)
		# Harmonise the identification colour with the main-view model palette.
		color = color.lerp(_ore_blend, 0.24)
		var palette_luma := _rock_mid.get_luminance()
		var value_scale := clampf(0.70 + palette_luma * 0.65, 0.70, 1.12)
		color = Color(color.r * value_scale, color.g * value_scale,
			color.b * value_scale, 1.0)
		var grain := (tone - 0.5) * 0.20
		if grain >= 0.0:
			color = color.lightened(grain)
		else:
			color = color.darkened(-grain)
		if patch_index == _hover_patch:
			color = color.lerp(Color.WHITE, 0.28).lightened(0.10)
		return color
	var grain := (tone - 0.5) * 0.18
	if grain >= 0.0:
		rock = rock.lightened(grain)
	else:
		rock = rock.darkened(-grain)
	if patch_index >= 0:
		if patch_index == _hover_patch:
			rock = rock.lightened(0.27)
		else:
			rock = rock.darkened(0.08)
	return rock


func _kill_voxel(index: int) -> void:
	if index < 0 or index >= _alive.size() or _alive[index] != 1:
		return
	_alive[index] = 0
	if _exposed_flag[index] == 1:
		_exposed_flag[index] = 0
	var coords: Vector3i = _cell_coords(index)
	var cx := coords.x
	var cy := coords.y
	var cz := coords.z
	if cx > 0:
		_expose_if_needed(index - 1)
	if cx < GRID - 1:
		_expose_if_needed(index + 1)
	if cy > 0:
		_expose_if_needed(index - GRID)
	if cy < GRID - 1:
		_expose_if_needed(index + GRID)
	if cz > 0:
		_expose_if_needed(index - GRID * GRID)
	if cz < GRID - 1:
		_expose_if_needed(index + GRID * GRID)


func _expose_if_needed(index: int) -> void:
	if _voxels[index] != null and _alive[index] == 1 and _exposed_flag[index] == 0:
		_exposed_flag[index] = 1
		_exposed_list.append(index)


func _nearest_alive(candidates: Array, anchor: Vector3, patch_filter: int,
		match_patch: bool) -> int:
	var best := -1
	var best_distance := INF
	for candidate in candidates:
		if _alive[candidate] != 1:
			continue
		if match_patch and int(_voxels[candidate].get("patch", -1)) != patch_filter:
			continue
		var distance: float = (Vector3(_voxels[candidate]["pos"]) - anchor).length_squared()
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func _is_exposed(index: int) -> bool:
	var coords: Vector3i = _cell_coords(index)
	if coords.x <= 0 or coords.y <= 0 or coords.z <= 0 \
			or coords.x >= GRID - 1 or coords.y >= GRID - 1 or coords.z >= GRID - 1:
		return true
	if _voxels[index - 1] == null or _voxels[index + 1] == null:
		return true
	if _voxels[index - GRID] == null or _voxels[index + GRID] == null:
		return true
	if _voxels[index - GRID * GRID] == null or _voxels[index + GRID * GRID] == null:
		return true
	return false


func _raycast_local(origin: Vector3, direction: Vector3) -> int:
	## Amanatides-Woo voxel traversal in the asteroid's local grid space.
	var size := 2.0 * _radius_world
	var shifted := origin + Vector3(_radius_world, _radius_world, _radius_world)
	var t_min := -INF
	var t_max := INF
	var origin_axes := [shifted.x, shifted.y, shifted.z]
	var dir_axes := [direction.x, direction.y, direction.z]
	for axis in range(3):
		var o: float = origin_axes[axis]
		var d: float = dir_axes[axis]
		if absf(d) < 0.000001:
			if o < 0.0 or o > size:
				return -1
			continue
		var t0 := (0.0 - o) / d
		var t1 := (size - o) / d
		if t0 > t1:
			var tmp := t0
			t0 = t1
			t1 = tmp
		t_min = maxf(t_min, t0)
		t_max = minf(t_max, t1)
		if t_min > t_max:
			return -1
	if t_max < 0.0:
		return -1
	var start_t := maxf(t_min, 0.0) + 0.0005
	var entry := shifted + direction * start_t
	var cell := Vector3i(
		clampi(int(floor(entry.x / _voxel_step)), 0, GRID - 1),
		clampi(int(floor(entry.y / _voxel_step)), 0, GRID - 1),
		clampi(int(floor(entry.z / _voxel_step)), 0, GRID - 1))
	var step := Vector3i(
		1 if direction.x >= 0.0 else -1,
		1 if direction.y >= 0.0 else -1,
		1 if direction.z >= 0.0 else -1)
	var t_delta := Vector3(INF, INF, INF)
	var t_next := Vector3(INF, INF, INF)
	if absf(direction.x) > 0.000001:
		t_delta.x = absf(_voxel_step / direction.x)
		var boundary_x := float(cell.x + (1 if step.x > 0 else 0)) * _voxel_step
		t_next.x = (boundary_x - shifted.x) / direction.x
	if absf(direction.y) > 0.000001:
		t_delta.y = absf(_voxel_step / direction.y)
		var boundary_y := float(cell.y + (1 if step.y > 0 else 0)) * _voxel_step
		t_next.y = (boundary_y - shifted.y) / direction.y
	if absf(direction.z) > 0.000001:
		t_delta.z = absf(_voxel_step / direction.z)
		var boundary_z := float(cell.z + (1 if step.z > 0 else 0)) * _voxel_step
		t_next.z = (boundary_z - shifted.z) / direction.z
	for _guard in range(GRID * 3 + 6):
		if cell.x < 0 or cell.y < 0 or cell.z < 0 \
				or cell.x >= GRID or cell.y >= GRID or cell.z >= GRID:
			return -1
		var index := _cell_index(cell.x, cell.y, cell.z)
		if _voxels[index] != null and _alive[index] == 1:
			return index
		if t_next.x <= t_next.y and t_next.x <= t_next.z:
			cell.x += step.x
			t_next.x += t_delta.x
		elif t_next.y <= t_next.z:
			cell.y += step.y
			t_next.y += t_delta.y
		else:
			cell.z += step.z
			t_next.z += t_delta.z
	return -1


func _surface_limit(nx: float, ny: float, nz: float, phase: float) -> float:
	## Low-frequency smooth outline variation so the body reads as a rounded rock
	## instead of a noisy per-voxel bump map.
	var lump := sin(nx * 2.15 + phase) * cos(ny * 1.85 - phase * 0.6) * 0.48
	lump += cos(ny * 2.45 + nz * 1.55 + phase * 1.2) * 0.30
	lump += sin(nz * 2.70 + nx * 1.25 - phase * 0.8) * 0.22
	var detail := sin(nx * 5.7 + ny * 4.9 + nz * 5.2 + phase * 1.7) * 0.016
	return 1.0 + lump * 0.095 + detail


func _surface_tone(nx: float, ny: float, nz: float, phase: float) -> float:
	## Smooth shading field for subtle contiguous mottling across voxels.
	var value := sin(nx * 5.1 + ny * 3.7 + phase * 1.9) \
		* cos(nz * 4.3 - phase * 0.7) * 0.55
	value += sin(nz * 7.2 - ny * 5.4 + phase * 2.3) * 0.30
	value += cos(nx * 9.1 + ny * 8.2 - nz * 4.6 - phase) * 0.15
	return clampf(0.5 + value * 0.5, 0.0, 1.0)


func _noise(cx: int, cy: int, cz: int, seed_value: int) -> float:
	var value := sin(float(cx) * 12.9898 + float(cy) * 78.233 + float(cz) * 37.719
		+ float(seed_value) * 0.137) * 43758.5453
	return value - floor(value)


func _cell_index(cx: int, cy: int, cz: int) -> int:
	return cx + cy * GRID + cz * GRID * GRID


func _cell_coords(index: int) -> Vector3i:
	var cx := index % GRID
	var cy := int(index / GRID) % GRID
	var cz := int(index / (GRID * GRID))
	return Vector3i(cx, cy, cz)
