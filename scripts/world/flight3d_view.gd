extends Node3D
## Desktop 3D presentation spike. Mirrors the existing planar Node2D world into a
## Forward+ Node3D scene without touching simulation, saves, combat or networking.
## Enabled with --flight3d or Game.settings["flight_3d"].

const ShipModelLibraryScript := preload("res://scripts/services/ship_model_library.gd")
const PropModelLibraryScript := preload("res://scripts/services/prop_model_library.gd")
const MiningVoxelAsteroidScript := preload("res://scripts/world/mining_voxel_asteroid.gd")
const PlanetAtmosphereShader := preload("res://assets/shaders/planet_atmosphere.gdshader")
const WORLD_SCALE := 0.035
const CAMERA_BACK := 40.0
const CAMERA_HEIGHT := 55.0
const CAMERA_LOOK_AHEAD := 18.0
const FLIGHT_MIN_ZOOM := 0.35
const FLIGHT_MAX_ZOOM := 3.25
const CAMERA_RETURN_SPEED := 2.6

var main
var camera: Camera3D

var _system_root: Node3D
var _mirrors: Dictionary = {}
var _player_mesh: Node3D
var _hull_mesh: Mesh
var _sphere_mesh: SphereMesh
var _planet_sphere_mesh: SphereMesh
var _materials: Dictionary = {}
var _star_light: DirectionalLight3D
var _environment: Environment
var _starfield: MultiMeshInstance3D
var _warp_effect := 0.0
var _backdrop_planets: Array = []
var _backdrop_star: MeshInstance3D
var _backdrop_star_scale := 1.0
var _detail_level := -1
var _elapsed := 0.0
var _camera_zoom := 0.5
var _camera_yaw := 0.0
var _camera_pitch := 0.0
var _camera_dragging := false
var _mining_active := false
var _mining_focus = null
var _mining_zoom := 1.0
var _mining_spin := 0.0
var _mining_orbit_yaw := 0.0
var _mining_orbit_pitch := 0.0
const HEALTH_BAR_W := 64
const HEALTH_BAR_H := 14
var _fx_root: Node3D
var _beam_pool: Array[MeshInstance3D] = []
var _flash_pool: Array[MeshInstance3D] = []
var _beam_player_material: StandardMaterial3D
var _beam_enemy_material: StandardMaterial3D
var _beam_index := 0
var _flash_index := 0
var _mining_light: OmniLight3D
var _mining_voxels: Node3D
var _mining_screen_center := Vector2.ZERO
var _mining_screen_radius := 0.0
var _mining_stone_carved := 0
var _mining_drone_root: Node3D
var _mining_drones: Array = []
var _mining_drone_progress := 0.0
var _mining_drone_active := false
var _mining_drone_spin := 0.0
var _nav_marker: Node3D
var _nav_marker_rings: Array = []
var _nav_marker_beam: MeshInstance3D
var _nav_marker_label: Label3D
var _player_plume_root: Node3D
var _player_plume_layers: Array = []
var _player_engine_glow: MeshInstance3D
var _player_engine_glow_size := 0.1
var _player_engine_light: OmniLight3D
var _player_thrust_amount := 0.0


func setup(p_main: Node) -> void:
	main = p_main
	name = "Flight3DView"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_environment()
	_build_camera()
	_build_weapon_fx()
	rebuild()
	_refresh_camera_detail()
	set_process(true)


func rebuild() -> void:
	## Called after a system change. Keeps the camera/light and replaces all
	## mirrored geometry for the new system.
	if main == null:
		return
	if is_instance_valid(_system_root):
		_system_root.queue_free()
	_system_root = Node3D.new()
	_system_root.name = "Flight3DSystem"
	add_child(_system_root)
	for key in _mirrors.keys():
		var node = _mirrors[key]
		if is_instance_valid(node):
			node.queue_free()
	_mirrors.clear()
	if is_instance_valid(_player_mesh):
		_player_mesh.queue_free()
	_player_mesh = null
	_build_system_backdrop()
	_sync_entities()
	_sync_player()


func _process(delta: float) -> void:
	if main == null:
		return
	_elapsed += delta
	if _mining_active:
		_mining_spin += delta * 0.16
		_mining_drone_spin += delta * 0.9
	if _mining_active and (_mining_focus == null or not is_instance_valid(_mining_focus)):
		clear_mining_focus()
	_sync_entities()
	_sync_player()
	_update_player_plume(delta)
	_update_nav_marker(delta)
	_apply_mining_visibility()
	if _mining_active and _mining_focus != null and is_instance_valid(_mining_focus) \
			and _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.sync(_mining_focus, _mining_stone_carved)
	_update_weapon_fx()
	_apply_warp_visual()
	for entry in _backdrop_planets:
		var planet_node = entry.get("node")
		if planet_node != null and is_instance_valid(planet_node):
			planet_node.rotate_y(delta * 0.022)
	_update_camera(delta)


func set_warp_effect(value: float) -> void:
	_warp_effect = clampf(value, 0.0, 1.0)


func _apply_warp_visual() -> void:
	if not _backdrop_planets.is_empty():
		for i in range(_backdrop_planets.size()):
			var entry: Dictionary = _backdrop_planets[i]
			var node = entry.get("node")
			if node == null or not is_instance_valid(node):
				continue
			var base_pos: Vector3 = entry["pos"]
			var base_scale: float = float(entry["scale"])
			var phase_value := float(entry.get("phase", float(i)))
			var pulse := 1.0 + _warp_effect * (0.80 + 0.14 * sin(_elapsed * 6.5 + phase_value))
			node.scale = Vector3.ONE * base_scale * pulse
			node.position = base_pos * (1.0 + _warp_effect * 0.55)
	if _backdrop_star != null and is_instance_valid(_backdrop_star):
		_backdrop_star.scale = Vector3.ONE * _backdrop_star_scale * (1.0 + _warp_effect * 0.35)


func _unhandled_input(event: InputEvent) -> void:
	if _mining_active:
		return
	if get_tree() != null and get_tree().paused:
		_camera_dragging = false
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_step(0.88)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_step(1.14)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_camera_dragging = event.pressed
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _camera_dragging:
		_camera_yaw = wrapf(_camera_yaw + event.relative.x * 0.006, -PI, PI)
		var base_elevation := atan2(CAMERA_HEIGHT, CAMERA_BACK)
		_camera_pitch = clampf(_camera_pitch + event.relative.y * 0.0043,
			0.10 - base_elevation, 1.46 - base_elevation)
		get_viewport().set_input_as_handled()


func zoom_step(factor: float) -> void:
	if _mining_active:
		_mining_zoom = clampf(_mining_zoom * factor, 0.35, 2.6)
		return
	if factor > 1.0 and _camera_zoom >= FLIGHT_MAX_ZOOM - 0.001:
		if main != null and main.has_method("open_local_map_view"):
			main.open_local_map_view()
		return
	_camera_zoom = clampf(_camera_zoom * factor, FLIGHT_MIN_ZOOM, FLIGHT_MAX_ZOOM)
	_refresh_camera_detail()


func on_local_map_closed() -> void:
	_camera_zoom = minf(_camera_zoom, FLIGHT_MAX_ZOOM * 0.90)
	_refresh_camera_detail()


func _refresh_camera_detail() -> void:
	var level := 2
	if _camera_zoom > 2.0:
		level = 0
	elif _camera_zoom > 1.0:
		level = 1
	if level == _detail_level:
		return
	_detail_level = level
	_apply_detail_level()


func _apply_detail_level() -> void:
	if _environment != null:
		_environment.ssao_enabled = _detail_level >= 2
		_environment.glow_enabled = _detail_level >= 1
		_environment.glow_intensity = 1.05 if _detail_level == 2 else 0.65
		_environment.glow_bloom = 0.04 if _detail_level == 2 else 0.02
	if _star_light != null:
		_star_light.shadow_enabled = _detail_level >= 2
		_star_light.directional_shadow_max_distance = 900.0 if _detail_level == 2 else 520.0
	var viewport := get_viewport()
	if viewport != null:
		if _detail_level >= 2:
			viewport.msaa_3d = Viewport.MSAA_4X
		elif _detail_level == 1:
			viewport.msaa_3d = Viewport.MSAA_2X
		else:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
	_apply_mining_visibility()


func _detail_allows_mirror(category: String) -> bool:
	if _detail_level >= 2:
		return true
	if _detail_level == 1:
		return category != "cargo"
	return category != "cargo" and category != "signal" and category != "logistics" \
		and category != "corpminer"


func _detail_allows_label(category: String) -> bool:
	if _detail_level <= 0:
		return false
	if _detail_level == 1 and (category == "asteroid" or category == "large"):
		return false
	return true


func _apply_detail_to_mirror(mirror) -> void:
	if mirror == null or not is_instance_valid(mirror):
		return
	var category := String(mirror.get_meta("category", ""))
	var shown := not _mining_active and _detail_allows_mirror(category)
	mirror.visible = shown
	for child in mirror.get_children():
		if child is Label3D:
			child.visible = shown and _detail_allows_label(category)


func set_mining_focus(asteroid, screen_center: Vector2 = Vector2.ZERO,
		screen_radius: float = 0.0) -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.queue_free()
		_mining_voxels = null
	_mining_focus = asteroid
	_mining_active = asteroid != null and is_instance_valid(asteroid)
	_mining_zoom = 1.0
	_mining_spin = 0.0
	_mining_orbit_yaw = 0.0
	_mining_orbit_pitch = 0.0
	_camera_dragging = false
	_mining_stone_carved = 0
	_mining_screen_center = screen_center
	_mining_screen_radius = screen_radius
	if camera != null:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	if _mining_light == null:
		_mining_light = OmniLight3D.new()
		_mining_light.light_color = Color("#fff1dc")
		_mining_light.light_energy = 1.35
		_mining_light.omni_range = 40.0
		add_child(_mining_light)
	_mining_light.visible = true
	_mining_drone_spin = 0.0
	_mining_drone_progress = 0.0
	_mining_drone_active = false
	if _mining_active:
		_mining_voxels = MiningVoxelAsteroidScript.new()
		_mining_voxels.name = "MiningVoxelAsteroid"
		add_child(_mining_voxels)
		_mining_voxels.build(asteroid)
		_rebuild_mining_drones()
	else:
		_clear_mining_drones()
	_apply_mining_visibility()


func clear_mining_focus() -> void:
	_mining_active = false
	_mining_focus = null
	_mining_zoom = 1.0
	_mining_orbit_yaw = 0.0
	_mining_orbit_pitch = 0.0
	_mining_stone_carved = 0
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.queue_free()
		_mining_voxels = null
	_clear_mining_drones()
	if _mining_drone_root != null and is_instance_valid(_mining_drone_root):
		_mining_drone_root.visible = false
	if camera != null:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	if _mining_light != null and is_instance_valid(_mining_light):
		_mining_light.visible = false
	_apply_mining_visibility()


func set_mining_drone_progress(progress: float, active: bool) -> void:
	## Called by the mining overlay each frame. Drives the arc length of the 3D
	## progress rings orbiting the voxel asteroid alongside each drone.
	_mining_drone_progress = clampf(progress, 0.0, 1.0)
	_mining_drone_active = active
	_update_mining_drone_ring_segments()


func _clear_mining_drones() -> void:
	for entry in _mining_drones:
		var node = entry.get("node")
		if node != null and is_instance_valid(node):
			node.queue_free()
	_mining_drones.clear()


func _rebuild_mining_drones() -> void:
	_clear_mining_drones()
	if _mining_drone_root == null or not is_instance_valid(_mining_drone_root):
		_mining_drone_root = Node3D.new()
		_mining_drone_root.name = "MiningDroneRings"
		_mining_drone_root.top_level = true
		add_child(_mining_drone_root)
	_mining_drone_root.visible = false
	var count := clampi(Game.mining_drone_count(), 0, 6)
	if count <= 0:
		return
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.0
	body_mesh.bottom_radius = 3.6
	body_mesh.height = 10.0
	body_mesh.radial_segments = 6
	body_mesh.rings = 1
	var segment_mesh := BoxMesh.new()
	segment_mesh.size = Vector3(6.0, 1.7, 1.0)
	var torus_mesh := TorusMesh.new()
	torus_mesh.inner_radius = 14.2
	torus_mesh.outer_radius = 16.2
	torus_mesh.rings = 28
	torus_mesh.ring_segments = 6
	var ring_radius := 16.0
	var seg_count := 14
	var body_mat := _material(Color("#58d8ff"), 2.6, 0.2, 0.4)
	var ring_mat := _material(Color("#4fd1ff"), 2.4, 0.1, 0.4)
	var bg_mat := _material(Color(0.16, 0.34, 0.44), 0.4, 0.0, 0.8)
	for i in range(count):
		var unit := Node3D.new()
		unit.name = "MiningDrone%d" % i
		_mining_drone_root.add_child(unit)
		var body := MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = body_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		unit.add_child(body)
		var bg_ring := MeshInstance3D.new()
		bg_ring.mesh = torus_mesh
		bg_ring.material_override = bg_mat
		bg_ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		bg_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		unit.add_child(bg_ring)
		var segments: Array = []
		for s in range(seg_count):
			var seg_angle := TAU * float(s) / float(seg_count)
			var seg := MeshInstance3D.new()
			seg.mesh = segment_mesh
			seg.material_override = ring_mat
			seg.position = Vector3(cos(seg_angle), sin(seg_angle), 0.0) * ring_radius
			seg.rotation = Vector3(0.0, 0.0, seg_angle + PI * 0.5)
			seg.visible = false
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			unit.add_child(seg)
			segments.append(seg)
		_mining_drones.append({"node": unit, "segments": segments})


func _update_mining_drone_ring_segments() -> void:
	if _mining_drones.is_empty():
		return
	for entry in _mining_drones:
		var segments: Array = entry.get("segments", [])
		var total := segments.size()
		var lit := 0
		if _mining_drone_active and _mining_drone_progress > 0.002:
			lit = clampi(int(ceil(_mining_drone_progress * float(total))), 1, total)
		for s in range(total):
			var seg = segments[s]
			if seg != null and is_instance_valid(seg):
				seg.visible = s < lit


func mining_zoom() -> float:
	return _mining_zoom if _mining_active else 1.0


func is_mining_active() -> bool:
	return _mining_active


func rotate_mining_view(delta: Vector2) -> void:
	if not _mining_active:
		return
	_mining_orbit_yaw = wrapf(_mining_orbit_yaw + delta.x * 0.008, -PI, PI)
	_mining_orbit_pitch = wrapf(_mining_orbit_pitch + delta.y * 0.008, -PI, PI)


func mining_voxel_hit(screen_pos: Vector2) -> Dictionary:
	if not _mining_active or _mining_focus == null or not is_instance_valid(_mining_focus) \
			or _mining_voxels == null or not is_instance_valid(_mining_voxels) or camera == null:
		return {}
	return _mining_voxels.hit_test_screen(screen_pos, camera)


func mining_carve_ore(patch_index: int, hit_index: int, units_got: int) -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.carve_ore(patch_index, hit_index, units_got)


func mining_carve_rock(hit_index: int, units: int) -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.carve_rock(hit_index, units)


func set_mining_hover_patch(patch_index: int) -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.set_hover_patch(patch_index)


func mining_patch_screen(patch_index: int) -> Dictionary:
	if not _mining_active or _mining_focus == null or not is_instance_valid(_mining_focus) \
			or _mining_voxels == null or not is_instance_valid(_mining_voxels) or camera == null:
		return {}
	var patches: Array = _mining_focus.patches
	if patch_index < 0 or patch_index >= patches.size():
		return {}
	var info: Dictionary = _mining_voxels.patch_screen(patch_index, camera)
	if not info.is_empty():
		return info
	return {}


func set_mining_stone_carved(count: int) -> void:
	_mining_stone_carved = maxi(0, count)


func implode_mining_voxels() -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.implode()


func _apply_mining_visibility() -> void:
	if _system_root != null and is_instance_valid(_system_root):
		_system_root.visible = not _mining_active
	if _player_mesh != null and is_instance_valid(_player_mesh):
		_player_mesh.visible = not _mining_active
	if _fx_root != null and is_instance_valid(_fx_root):
		_fx_root.visible = not _mining_active
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.visible = _mining_active
	if _starfield != null and is_instance_valid(_starfield):
		_starfield.visible = not _mining_active and _detail_level >= 1
	for key in _mirrors.keys():
		_apply_detail_to_mirror(_mirrors[key])


func _exit_tree() -> void:
	## Release the cached unpacked templates when the 3D view is disabled so no
	## off-tree mesh instances survive the scene change.
	ShipModelLibraryScript.release()
	PropModelLibraryScript.release()


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "Flight3DEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#02040a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.42, 0.55)
	env.ambient_light_energy = 0.42
	env.glow_enabled = true
	env.glow_intensity = 1.05
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.ssao_radius = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.12
	_environment = env
	we.environment = env
	add_child(we)

	_star_light = DirectionalLight3D.new()
	_star_light.name = "StarLight"
	_star_light.rotation_degrees = Vector3(-58.0, -32.0, 0.0)
	_star_light.light_color = Color("#fff0d2")
	_star_light.light_energy = 1.35
	_star_light.shadow_enabled = true
	_star_light.directional_shadow_max_distance = 900.0
	add_child(_star_light)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Flight3DCamera"
	camera.fov = 62.0
	camera.near = 0.2
	camera.far = 4000.0
	camera.current = true
	add_child(camera)


func _build_weapon_fx() -> void:
	_fx_root = Node3D.new()
	_fx_root.name = "Flight3DWeaponFX"
	add_child(_fx_root)
	_beam_player_material = _weapon_beam_material(Color("#73e7ff"))
	_beam_enemy_material = _weapon_beam_material(Color("#ff8a4d"))
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var flash_mesh := _sphere()
	for i in range(28):
		var beam := MeshInstance3D.new()
		beam.mesh = box
		beam.material_override = _beam_player_material
		beam.visible = false
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_root.add_child(beam)
		_beam_pool.append(beam)
	for i in range(16):
		var flash := MeshInstance3D.new()
		flash.mesh = flash_mesh
		flash.material_override = _beam_player_material
		flash.visible = false
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_root.add_child(flash)
		_flash_pool.append(flash)


func _weapon_beam_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color.r, color.g, color.b, 0.82)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 6.0
	return material


func explosion_at(pos_2d: Vector2) -> void:
	## 3D burst at the mirrored ship position. The 2D CPUParticles burst is
	## hidden by the 3D view, so this is what the player sees when a ship dies.
	if DisplayServer.get_name() == "headless":
		return
	var root := Node3D.new()
	root.name = "Flight3DExplosion"
	root.position = _to3d(pos_2d)
	add_child(root)
	var flash := MeshInstance3D.new()
	flash.mesh = _sphere()
	flash.material_override = _weapon_beam_material(Color("#ffb066"))
	flash.scale = Vector3.ONE * 0.45
	root.add_child(flash)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff9a55")
	light.light_energy = 5.0
	light.omni_range = 7.0
	root.add_child(light)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(flash, "scale", Vector3.ONE * 2.6, 0.5)
	tween.parallel().tween_property(flash, "transparency", 1.0, 0.5)
	tween.parallel().tween_property(light, "light_energy", 0.0, 0.5)
	var particles := GPUParticles3D.new()
	particles.amount = 44
	particles.lifetime = 0.9
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = true
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(1.0, 0.0, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 1.5
	process.initial_velocity_max = 7.0
	process.gravity = Vector3.ZERO
	process.scale_min = 0.4
	process.scale_max = 1.6
	process.color = Color("#ff9a55")
	particles.process_material = process
	var spark := SphereMesh.new()
	spark.radius = 0.06
	spark.height = 0.12
	spark.radial_segments = 6
	spark.rings = 3
	spark.surface_set_material(0, _weapon_beam_material(Color("#ffb066")))
	particles.draw_pass_1 = spark
	root.add_child(particles)
	get_tree().create_timer(1.25).timeout.connect(root.queue_free)


func _update_weapon_fx() -> void:
	if _fx_root == null:
		return
	for beam in _beam_pool:
		beam.visible = false
	for flash in _flash_pool:
		flash.visible = false
	_beam_index = 0
	_flash_index = 0
	if _mining_active or main == null or not is_instance_valid(main.ship):
		return
	var shot_value = main.ship.get("_shot_time")
	if shot_value != null and float(shot_value) > 0.0:
		var target = main.ship.get("_shot_target")
		var start := _to3d(main.ship.global_position) + Vector3(0.0, 0.55, 0.0)
		if target is Vector2:
			_draw_weapon_beam(start, _to3d(target), true)
			_draw_weapon_flash(start, true)
	for key in _mirrors.keys():
		if not String(key).begins_with("combat:"):
			continue
		var mirror = _mirrors[key]
		if not is_instance_valid(mirror):
			continue
		var source = mirror.get_meta("source", null)
		if not is_instance_valid(source):
			continue
		var timer = source.get("_beam_timer")
		if timer == null or float(timer) <= 0.0:
			continue
		var target = source.get("_beam_target")
		if target is Vector2:
			_draw_weapon_beam(mirror.position + Vector3(0.0, 0.15, 0.0),
				_to3d(target), false)
			_draw_weapon_flash(mirror.position, false)


func _draw_weapon_beam(start: Vector3, finish: Vector3, player: bool) -> void:
	if _beam_index >= _beam_pool.size():
		return
	var length := start.distance_to(finish)
	if length < 0.02:
		return
	var beam := _beam_pool[_beam_index]
	_beam_index += 1
	beam.visible = true
	beam.material_override = _beam_player_material if player else _beam_enemy_material
	beam.position = (start + finish) * 0.5
	var width := 0.15 if player else 0.11
	beam.scale = Vector3(width, width, length)
	beam.look_at(finish, Vector3.UP)


func _draw_weapon_flash(at: Vector3, player: bool) -> void:
	if _flash_index >= _flash_pool.size():
		return
	var flash := _flash_pool[_flash_index]
	_flash_index += 1
	flash.visible = true
	flash.position = at
	flash.material_override = _beam_player_material if player else _beam_enemy_material
	flash.scale = Vector3.ONE * (0.22 if player else 0.30)


func _build_system_backdrop() -> void:
	_backdrop_planets.clear()
	_backdrop_star = null
	var data := DB.system_data(Game.current_system)
	var star_color := Color(String(data.get("star_color", "#fff0c0")))
	var star_radius := float(data.get("star_radius", 340.0)) * 1.35 * WORLD_SCALE
	var star := MeshInstance3D.new()
	star.mesh = _planet_sphere()
	star.material_override = _material(star_color, 4.0, 0.0, 0.35)
	var star_size: float = maxf(3.0, star_radius * 2.0)
	star.scale = Vector3.ONE * star_size
	star.position = Vector3(0.0, -star_size * 0.5 - 6.0, 0.0)
	_system_root.add_child(star)
	_backdrop_star = star
	_backdrop_star_scale = star_size
	var light := OmniLight3D.new()
	light.light_color = star_color
	light.light_energy = 2.0
	light.omni_range = 160.0
	light.omni_attenuation = 1.4
	_system_root.add_child(light)

	var planets: Array = data.get("planets", [])
	if planets.is_empty() and not data.get("planet", {}).is_empty():
		planets = [data.get("planet")]
	for planet_data in planets:
		var planet := MeshInstance3D.new()
		planet.mesh = _planet_sphere()
		planet.material_override = _planet_material(str(Game.current_system),
			str(planet_data.get("name", "")), planet_data)
		var planet_size: float = maxf(4.0, float(planet_data.get("radius", 380.0)) * 1.45 * WORLD_SCALE * 2.0)
		planet.scale = Vector3.ONE * planet_size
		var p2: Vector2 = Vector2(main._vec(planet_data.get("pos", [1700, -1000]))) * float(main.world_scale) * WORLD_SCALE
		planet.position = Vector3(p2.x, -planet_size * 0.5 - 4.0, p2.y)
		_system_root.add_child(planet)
		# Thin additive atmosphere shell so planets read with a lit limb.
		var atmo := MeshInstance3D.new()
		atmo.mesh = _planet_sphere()
		var atmo_mat := ShaderMaterial.new()
		atmo_mat.shader = PlanetAtmosphereShader
		var accent := Color(String(planet_data.get("accent", "#4f89b8")))
		var base_col := Color(String(planet_data.get("base", "#2c5478")))
		atmo_mat.set_shader_parameter("atmosphere_color",
			Color(accent.r, accent.g, accent.b, 0.55).lerp(Color(0.45, 0.72, 1.0, 0.5), 0.3))
		atmo_mat.set_shader_parameter("rim_power", 3.4)
		atmo.material_override = atmo_mat
		atmo.scale = Vector3.ONE * 1.045
		atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		planet.add_child(atmo)
		_backdrop_planets.append({
			"node": planet,
			"pos": planet.position,
			"scale": planet_size,
			"phase": float(_backdrop_planets.size()) * 1.7,
		})

	_build_starfield()


func _planet_sphere() -> SphereMesh:
	if _planet_sphere_mesh != null:
		return _planet_sphere_mesh
	_planet_sphere_mesh = SphereMesh.new()
	_planet_sphere_mesh.radius = 0.5
	_planet_sphere_mesh.height = 1.0
	_planet_sphere_mesh.radial_segments = 48
	_planet_sphere_mesh.rings = 24
	return _planet_sphere_mesh


func _planet_material(system_id: String, planet_name: String, planet_data: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.metallic_specular = 0.18
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var base_col := Color(String(planet_data.get("base", "#2c5478")))
	var slug := Cosmetics.planet_slug(system_id, planet_name)
	var albedo_path := "res://assets/art3d/planets/%s_albedo.png" % slug
	var normal_path := "res://assets/art3d/planets/%s_normal.png" % slug
	var rough_path := "res://assets/art3d/planets/%s_rough.png" % slug
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path) as Texture2D
	else:
		mat.albedo_color = base_col
		mat.roughness = 0.88
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 1.15
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


func _build_starfield() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.galaxy_seed
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = 700
	for i in range(multimesh.instance_count):
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.55, 0.55),
			rng.randf_range(-1.0, 1.0)).normalized()
		var dist := rng.randf_range(900.0, 1800.0)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.6, 2.4))
		multimesh.set_instance_transform(i, Transform3D(basis, dir * dist))
		var tint := Color(0.65 + rng.randf() * 0.35, 0.72 + rng.randf() * 0.28,
			0.85 + rng.randf() * 0.15, 0.7 + rng.randf() * 0.3)
		multimesh.set_instance_color(i, tint)
	var star_mesh := _sphere()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mesh.surface_set_material(0, material)
	multimesh.mesh = star_mesh
	var inst := MultiMeshInstance3D.new()
	inst.name = "Flight3DStars"
	inst.multimesh = multimesh
	_system_root.add_child(inst)
	_starfield = inst
	inst.visible = _detail_level >= 1


func _sync_entities() -> void:
	_sync_category(main.asteroids, "asteroid", Callable(self, "_build_asteroid"))
	_sync_category(main.large_asteroids, "large", Callable(self, "_build_large_asteroid"))
	_sync_category(main.stations, "station", Callable(self, "_build_station"))
	_sync_category(main.combat_ships, "combat", Callable(self, "_build_combat"))
	_sync_category(main.npcs, "npc", Callable(self, "_build_npc"))
	_sync_category(main.anomalies, "anomaly", Callable(self, "_build_anomaly"))
	_sync_category(main.cargo_drops, "cargo", Callable(self, "_build_cargo"))
	_sync_category(main.logistics_ships, "logistics", Callable(self, "_build_logistics"))
	_sync_category(main.corp_miner_nodes.values(), "corpminer", Callable(self, "_build_corp_miner"))
	_sync_category(main.signal_nodes, "signal", Callable(self, "_build_signal"))
	_sync_category(main.debris_nodes, "debris", Callable(self, "_build_debris"))
	if main.claim_beacon != null and is_instance_valid(main.claim_beacon):
		_sync_category([main.claim_beacon], "claim", Callable(self, "_build_claim_beacon"))
	else:
		_sync_category([], "claim", Callable(self, "_build_claim_beacon"))
	_sync_category(main._jump_portals, "portal", Callable(self, "_build_portal"))
	_refresh_mining_platforms()


func _refresh_mining_platforms() -> void:
	for key in _mirrors.keys():
		if not String(key).begins_with("large:"):
			continue
		var mirror = _mirrors[key]
		if mirror == null or not is_instance_valid(mirror):
			continue
		var source = mirror.get_meta("source", null)
		var platform = mirror.get_meta("mining_platform", null)
		if platform == null or not is_instance_valid(platform) or source == null \
				or not is_instance_valid(source):
			continue
		platform.visible = Game.platform_deployed(String(source.system_id), String(source.site_id))


func _sync_category(nodes: Array, category: String, builder: Callable) -> void:
	var prefix := category + ":"
	var seen: Dictionary = {}
	for node in nodes:
		if not is_instance_valid(node):
			continue
		var key := prefix + str(node.get_instance_id())
		seen[key] = true
		var mirror = _mirrors.get(key)
		if mirror == null or not is_instance_valid(mirror):
			mirror = builder.call(node)
			if mirror == null:
				continue
			_mirrors[key] = mirror
			mirror.set_meta("source", node)
			mirror.set_meta("category", category)
			add_child(mirror)
		var p := _to3d(node.global_position)
		var lift := float(mirror.get_meta("lift", 0.0))
		mirror.position = p + Vector3(0.0, lift, 0.0)
		mirror.rotation.y = -float(node.global_rotation)
		if category == "asteroid" or category == "large":
			_refresh_asteroid_tag(mirror, node)
		elif category == "combat":
			_refresh_enemy_health_bar(mirror, node)
		_apply_detail_to_mirror(mirror)
	for key in _mirrors.keys():
		if String(key).begins_with(prefix) and not seen.has(key):
			var old = _mirrors[key]
			if is_instance_valid(old):
				old.queue_free()
			_mirrors.erase(key)


func _sync_player() -> void:
	if main == null or not is_instance_valid(main.ship):
		if is_instance_valid(_player_mesh):
			_player_mesh.visible = false
		return
	if not is_instance_valid(_player_mesh):
		_player_mesh = _build_player(main.ship)
		add_child(_player_mesh)
	_player_mesh.visible = not _mining_active
	_player_mesh.position = _to3d(main.ship.global_position) + Vector3(0.0, 0.55, 0.0)
	_player_mesh.rotation.y = -float(main.ship.global_rotation)


func _ensure_nav_marker() -> void:
	if _nav_marker != null and is_instance_valid(_nav_marker):
		return
	var gold := Color("#ffcf6b")
	_nav_marker = Node3D.new()
	_nav_marker.name = "NavDestinationMarker"
	add_child(_nav_marker)
	_nav_marker_rings.clear()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.15
	ring_mesh.outer_radius = 1.36
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	var ring_mat := _material(gold, 2.8, 0.1, 0.3)
	for i in range(2):
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = ring_mat
		ring.scale = Vector3.ONE * (1.0 + 0.46 * float(i))
		ring.position = Vector3(0.0, 0.03 * float(i), 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nav_marker.add_child(ring)
		_nav_marker_rings.append(ring)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.025
	beam_mesh.bottom_radius = 0.07
	beam_mesh.height = 6.2
	beam_mesh.radial_segments = 6
	beam_mesh.rings = 1
	_nav_marker_beam = MeshInstance3D.new()
	_nav_marker_beam.mesh = beam_mesh
	_nav_marker_beam.material_override = _material(gold, 2.2, 0.0, 0.45)
	_nav_marker_beam.position = Vector3(0.0, 3.1, 0.0)
	_nav_marker_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nav_marker.add_child(_nav_marker_beam)
	var core := MeshInstance3D.new()
	core.mesh = _sphere()
	core.material_override = _material(Color("#fff3c4"), 2.6, 0.0, 0.35)
	core.scale = Vector3.ONE * 0.30
	core.position = Vector3(0.0, 0.12, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nav_marker.add_child(core)
	_nav_marker_label = Label3D.new()
	_nav_marker_label.text = "DESTINATION"
	_nav_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nav_marker_label.no_depth_test = true
	_nav_marker_label.font_size = 64
	_nav_marker_label.outline_size = 12
	_nav_marker_label.modulate = gold.lightened(0.18)
	_nav_marker_label.position = Vector3(0.0, 3.6, 0.0)
	_nav_marker.add_child(_nav_marker_label)


func _update_nav_marker(delta: float) -> void:
	var active := Game.nav_destination_local() and main != null and not _mining_active
	if not active:
		if _nav_marker != null and is_instance_valid(_nav_marker):
			_nav_marker.visible = false
		return
	_ensure_nav_marker()
	if _nav_marker == null or not is_instance_valid(_nav_marker):
		return
	_nav_marker.visible = true
	_nav_marker.position = _to3d(Game.nav_destination_pos()) + Vector3(0.0, 0.06, 0.0)
	if _nav_marker_label != null and is_instance_valid(_nav_marker_label):
		_nav_marker_label.text = "DESTINATION  //  %s" % Game.nav_destination_name().to_upper()
		_nav_marker_label.position.y = 3.6 + 0.25 * sin(_elapsed * 2.6)
	var wave := 0.5 + 0.5 * sin(_elapsed * 3.4)
	for i in range(_nav_marker_rings.size()):
		var ring: MeshInstance3D = _nav_marker_rings[i]
		if ring == null or not is_instance_valid(ring):
			continue
		var base_scale := 1.0 + 0.46 * float(i)
		ring.scale = Vector3.ONE * base_scale * (1.0 + 0.10 * wave)
		ring.rotation.y = _elapsed * (0.55 + 0.25 * float(i))
	if _nav_marker_beam != null and is_instance_valid(_nav_marker_beam):
		_nav_marker_beam.scale = Vector3(1.0, 0.80 + 0.20 * wave, 1.0)


func _update_camera(delta: float) -> void:
	if main == null or not is_instance_valid(main.ship):
		return
	if _mining_active and _mining_focus != null and is_instance_valid(_mining_focus):
		var radius := maxf(0.7, float(_mining_focus.radius) * WORLD_SCALE)
		var center := _to3d(_mining_focus.global_position)
		var viewport_size := get_viewport().get_visible_rect().size
		var screen_radius := _mining_screen_radius
		if screen_radius <= 0.0:
			screen_radius = minf(viewport_size.x, viewport_size.y) * 0.32
		var screen_center := _mining_screen_center
		if screen_center == Vector2.ZERO:
			screen_center = viewport_size * 0.5
		var dist := maxf(6.0, radius * 8.0)
		camera.global_position = center + Vector3(0.0, 0.0, dist)
		camera.size = radius * viewport_size.y / maxf(1.0, screen_radius) * _mining_zoom
		camera.look_at(center, Vector3.UP)
		var offset_px := screen_center - viewport_size * 0.5
		var world_per_pixel := camera.size / maxf(1.0, viewport_size.y)
		if _mining_voxels != null and is_instance_valid(_mining_voxels):
			var voxel_xform := _mining_voxels.transform
			voxel_xform.origin = center + Vector3(offset_px.x * world_per_pixel,
				-offset_px.y * world_per_pixel, 0.0)
			var orbit_basis := Basis(Vector3.UP, _mining_orbit_yaw) \
				* Basis(Vector3.RIGHT, _mining_orbit_pitch)
			var spin_basis := Basis(Vector3(0.0, 0.0, 1.0), -_mining_spin)
			var tilt_basis := Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(11.0)) \
				* Basis(Vector3(0.0, 1.0, 0.0), deg_to_rad(16.0))
			voxel_xform.basis = orbit_basis * spin_basis * tilt_basis
			_mining_voxels.transform = voxel_xform
		if _mining_light != null:
			_mining_light.light_energy = 1.65
			_mining_light.omni_range = maxf(40.0, radius * 12.0)
			_mining_light.position = center + Vector3(0.0, radius * 0.7, radius * 4.4)
		_update_mining_drone_visuals(center, screen_center, offset_px, screen_radius,
			world_per_pixel, radius)
		return
	_refresh_camera_detail()
	var ship_thrusting = main.ship.get("thrusting")
	if ship_thrusting is bool and bool(ship_thrusting) and not _camera_dragging:
		_camera_yaw = move_toward(_camera_yaw, 0.0, delta * CAMERA_RETURN_SPEED)
		_camera_pitch = move_toward(_camera_pitch, 0.0, delta * CAMERA_RETURN_SPEED)
		if absf(_camera_yaw) < 0.002:
			_camera_yaw = 0.0
		if absf(_camera_pitch) < 0.002:
			_camera_pitch = 0.0
	var target := _to3d(main.ship.global_position)
	var forward := Vector3(cos(float(main.ship.global_rotation)), 0.0,
		sin(float(main.ship.global_rotation)))
	var base_elevation := atan2(CAMERA_HEIGHT, CAMERA_BACK)
	var elevation := clampf(base_elevation + _camera_pitch, 0.10, 1.46)
	var orbit_radius := sqrt(CAMERA_BACK * CAMERA_BACK + CAMERA_HEIGHT * CAMERA_HEIGHT) \
		* _camera_zoom
	var back_dir := (-forward).rotated(Vector3.UP, _camera_yaw)
	var desired := target + back_dir * orbit_radius * cos(elevation) \
		+ Vector3.UP * orbit_radius * sin(elevation)
	if camera.global_position.length_squared() < 0.01:
		camera.global_position = desired
	else:
		camera.global_position = camera.global_position.lerp(desired, clampf(delta * 4.0, 0.0, 1.0))
	var look_forward := forward.rotated(Vector3.UP, _camera_yaw)
	var look := target + look_forward * CAMERA_LOOK_AHEAD * _camera_zoom + Vector3.UP * 0.8
	camera.look_at(look, Vector3.UP)


func _update_mining_drone_visuals(center: Vector3, _screen_center: Vector2,
		offset_px: Vector2, screen_radius: float, world_per_pixel: float,
		asteroid_radius: float) -> void:
	if _mining_drone_root == null or not is_instance_valid(_mining_drone_root):
		return
	_mining_drone_root.visible = not _mining_drones.is_empty()
	if not _mining_drone_root.visible:
		return
	_mining_drone_root.scale = Vector3.ONE * world_per_pixel
	_mining_drone_root.global_position = center + Vector3(
		offset_px.x * world_per_pixel, -offset_px.y * world_per_pixel, asteroid_radius * 0.9)
	var orbit_px := maxf(24.0, screen_radius) + 34.0
	var count := _mining_drones.size()
	for i in range(count):
		var entry: Dictionary = _mining_drones[i]
		var unit = entry.get("node")
		if unit == null or not is_instance_valid(unit):
			continue
		var angle := _mining_drone_spin + TAU * float(i) / float(count)
		unit.position = Vector3(cos(angle) * orbit_px, -sin(angle) * orbit_px, 0.0)
		unit.rotation = Vector3(0.0, 0.0, PI * 0.5 - angle)


func _calculate_forward(rot: float) -> Vector3:
	return Vector3(cos(rot), 0.0, sin(rot))


func _to3d(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y) * WORLD_SCALE


func _plume_material(color: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.disable_receive_shadows = true
	return material


func _attach_player_engine(root: Node3D, engine_origin: Vector3, hull_length: float) -> void:
	## Idle engine glow plus a layered additive exhaust plume that only appears
	## while the ship's engine is under thrust.
	var engine_color := Color("#6fe7ff")
	_player_plume_root = null
	_player_plume_layers.clear()
	_player_engine_glow = null
	_player_engine_light = null
	_player_thrust_amount = 0.0
	var glow := MeshInstance3D.new()
	glow.mesh = _sphere()
	_player_engine_glow_size = maxf(0.06, hull_length * 0.09)
	glow.material_override = _material(engine_color, 3.2, 0.0, 0.25)
	glow.position = engine_origin + Vector3(-_player_engine_glow_size * 0.35, 0.0, 0.0)
	glow.scale = Vector3.ONE * _player_engine_glow_size * 0.7
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	_player_engine_glow = glow
	var light := OmniLight3D.new()
	light.light_color = engine_color
	light.light_energy = 0.30
	light.omni_range = maxf(1.0, hull_length * 0.9)
	light.position = engine_origin + Vector3(-_player_engine_glow_size, 0.0, 0.0)
	root.add_child(light)
	_player_engine_light = light
	var plume_root := Node3D.new()
	plume_root.name = "EnginePlume"
	plume_root.position = engine_origin
	plume_root.visible = false
	root.add_child(plume_root)
	_player_plume_root = plume_root
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.04
	cone_mesh.bottom_radius = 0.5
	cone_mesh.height = 1.0
	cone_mesh.radial_segments = 14
	cone_mesh.rings = 1
	var specs := [
		{"width": 0.22, "length": 0.80, "alpha": 0.30,
			"color": engine_color.lerp(Color("#2a7dff"), 0.32)},
		{"width": 0.125, "length": 0.56, "alpha": 0.55,
			"color": engine_color.lightened(0.18)},
		{"width": 0.058, "length": 0.34, "alpha": 0.84,
			"color": Color("#ecfeff")},
	]
	var index := 0
	for spec in specs:
		var layer_color: Color = spec["color"]
		var layer_alpha := float(spec["alpha"])
		var material := _plume_material(layer_color, layer_alpha)
		var layer := MeshInstance3D.new()
		layer.mesh = cone_mesh
		layer.material_override = material
		layer.rotation = Vector3(0.0, 0.0, PI * 0.5)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.visible = false
		plume_root.add_child(layer)
		_player_plume_layers.append({
			"node": layer,
			"width": hull_length * float(spec["width"]),
			"length": hull_length * float(spec["length"]),
			"color": layer_color,
			"alpha": layer_alpha,
			"material": material,
			"index": index,
		})
		index += 1


func _update_player_plume(delta: float) -> void:
	var thrusting := false
	if main != null and is_instance_valid(main.ship):
		var raw_thrust = main.ship.get("thrusting")
		if raw_thrust is bool:
			thrusting = bool(raw_thrust)
	_player_thrust_amount = move_toward(_player_thrust_amount,
		1.0 if thrusting else 0.0, delta * (8.0 if thrusting else 5.0))
	var wave := sin(_elapsed * 38.0)
	if _player_engine_light != null and is_instance_valid(_player_engine_light):
		_player_engine_light.light_energy = lerpf(0.30, 2.6, _player_thrust_amount) \
			* (0.92 + 0.08 * wave)
	if _player_engine_glow != null and is_instance_valid(_player_engine_glow):
		var pulse := 1.0 + 0.06 * sin(_elapsed * 22.0) * _player_thrust_amount
		var glow_scale := lerpf(0.7, 1.55, _player_thrust_amount) * pulse
		_player_engine_glow.scale = Vector3.ONE * _player_engine_glow_size * glow_scale
	if _player_plume_root == null or not is_instance_valid(_player_plume_root):
		return
	var visible := _player_thrust_amount > 0.015 and not _mining_active
	_player_plume_root.visible = visible
	if not visible:
		return
	var flicker := 0.86 + 0.14 * sin(_elapsed * 47.0) + 0.06 * sin(_elapsed * 23.0 + 1.7)
	for layer in _player_plume_layers:
		var node = layer.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var layer_index := int(layer.get("index", 0))
		var layer_fade := 1.0 - 0.12 * float(layer_index)
		var length := float(layer.get("length", 0.5)) * (0.35 + 0.65 * _player_thrust_amount) \
			* flicker * layer_fade
		var width := float(layer.get("width", 0.05)) * (0.78 + 0.30 * _player_thrust_amount) \
			* (0.94 + 0.06 * sin(_elapsed * 31.0 + float(layer_index)))
		node.visible = true
		node.position = Vector3(-length * 0.5, 0.0, 0.0)
		node.scale = Vector3(width, maxf(0.02, length), width)
		var material = layer.get("material")
		if material is StandardMaterial3D:
			var base_color: Color = layer.get("color", Color("#6fe7ff"))
			var base_alpha := float(layer.get("alpha", 0.4))
			(material as StandardMaterial3D).albedo_color = Color(
				base_color.r, base_color.g, base_color.b,
				base_alpha * (0.30 + 0.70 * _player_thrust_amount))


func _build_player(ship: Node) -> Node3D:
	var ship_id := String(ship.get("ship_id"))
	var size_id := String(DB.ship_data(ship_id).get("size", "s"))
	var imported: Node3D = ShipModelLibraryScript.player_model(ship_id, size_id)
	if imported != null:
		imported.name = "Player3D"
		imported.set_meta("lift", 0.0)
		var aabb := _aabb(imported)
		var hull_length := maxf(0.2, aabb.size.x)
		_attach_player_engine(imported, Vector3(aabb.position.x, 0.0, 0.0), hull_length)
		return imported
	var root := Node3D.new()
	root.name = "Player3D"
	var color = ship.get("accent")
	var hull := MeshInstance3D.new()
	hull.mesh = _hull()
	hull.material_override = _material(color if color is Color else Color("#4fd1ff"),
		0.15, 0.55, 0.35)
	root.add_child(hull)
	var cockpit := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.65, 0.18, 0.42)
	cockpit.mesh = box
	cockpit.position = Vector3(0.2, 0.22, 0.0)
	cockpit.material_override = _material(Color("#bff4ff"), 1.4, 0.2, 0.18)
	root.add_child(cockpit)
	_attach_player_engine(root, Vector3(-1.4, 0.0, 0.0), 3.8)
	return root


func _build_asteroid(node) -> Node3D:
	var radius := maxf(0.35, float(node.radius) * WORLD_SCALE)
	var ore := String(node.ore_id)
	## Normalize to the collision footprint (0.9 x radius) so the model does
	## not poke through the ship's physics circle.
	var imported: Node3D = PropModelLibraryScript.asteroid(ore, radius * 2.0 * 0.9,
		str(node.get_instance_id()))
	if imported != null:
		imported.set_meta("lift", radius * 0.5)
		_add_asteroid_tag(imported, node, ore, radius)
		return imported
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sphere()
	mesh.material_override = _material(DB.item_color(ore), 0.0, 0.08, 0.92)
	mesh.scale = Vector3(radius, radius * randf_range(0.62, 0.9), radius)
	root.add_child(mesh)
	root.set_meta("lift", radius * 0.5)
	_add_asteroid_tag(root, node, ore, radius)
	return root


func _build_large_asteroid(node) -> Node3D:
	var radius := maxf(1.0, float(node.radius) * WORLD_SCALE)
	var ore := String(node.ore_id)
	var root := Node3D.new()
	var imported: Node3D = PropModelLibraryScript.asteroid(ore, radius * 2.0 * 0.82,
		"large:" + str(node.get_instance_id()))
	if imported != null:
		root.add_child(imported)
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = _sphere()
		mesh.material_override = _material(DB.item_color(ore), 0.0, 0.05, 0.95)
		mesh.scale = Vector3(radius * 0.82, radius * 0.7, radius * 0.82)
		root.add_child(mesh)
	root.set_meta("lift", radius * 0.35)
	_add_asteroid_tag(root, node, ore, radius, true)
	var platform: Node3D = PropModelLibraryScript.mining_platform(
		clampf(radius * 0.95, 2.4, 7.5))
	if platform != null:
		platform.rotation = Vector3(0.0, -0.55, 0.0)
		platform.position = Vector3(-radius * 0.08, radius * 0.78, radius * 0.04)
		platform.visible = Game.platform_deployed(String(node.system_id), String(node.site_id))
		root.add_child(platform)
		root.set_meta("mining_platform", platform)
	return root


func _add_asteroid_tag(root: Node3D, node, ore: String, radius: float,
		large: bool = false) -> void:
	var inverse := 1.0 / maxf(0.001, root.scale.x)
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 80 if not large else 96
	label.outline_size = 14
	label.position = Vector3(0.0, (radius + (0.65 if large else 0.4)) * inverse, 0.0)
	label.scale = Vector3.ONE * inverse
	label.visibility_range_end = 140.0
	root.add_child(label)
	root.set_meta("asteroid_tag_label", label)
	root.set_meta("asteroid_tag_large", large)
	_refresh_asteroid_tag(root, node)


func _refresh_asteroid_tag(root: Node3D, node) -> void:
	var label = root.get_meta("asteroid_tag_label", null)
	if label == null or not is_instance_valid(label):
		return
	var large := bool(root.get_meta("asteroid_tag_large", false))
	var ore := String(node.get("ore_id"))
	var text := ""
	var scanned_value = node.get("scanned")
	var visible_scanned := false
	if scanned_value is bool:
		visible_scanned = scanned_value
	if large:
		var name_label = node.get("_label")
		if name_label is Label:
			text = String((name_label as Label).text)
		var status_label = node.get("_status")
		if status_label is Label and not String((status_label as Label).text).is_empty():
			text += "  //  " + String((status_label as Label).text)
	if text.is_empty() and node.has_method("_tag_text"):
		text = String(node.call("_tag_text"))
	if text.is_empty():
		text = "ASTEROID"
	var volatile_value = node.get("_volatile")
	var volatile := false
	if volatile_value is bool:
		volatile = volatile_value
	var tint := Color("#7f90a8")
	if volatile:
		tint = Color("#ff8a5c")
	elif visible_scanned:
		tint = DB.item_color(ore).lightened(0.25)
	label.text = text
	label.modulate = tint.lightened(0.18)


func _build_station(node) -> Node3D:
	var visual := String(node.get("visual"))
	var tier := String(node.get("tier"))
	var imported: Node3D = PropModelLibraryScript.station(visual, tier, String(node.station_name))
	if imported != null:
		_add_station_label(imported, String(node.station_name), node.get("accent"))
		imported.set_meta("lift", 0.0)
		return imported
	var root := Node3D.new()
	var accent = node.get("accent")
	var tint: Color = accent if accent is Color else Color("#4fd1ff")
	var hull := _material(Color("#354455"), 0.0, 0.5, 0.55)
	var glow := _material(tint, 1.6, 0.2, 0.3)
	var core := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 5.0
	cylinder.bottom_radius = 5.0
	cylinder.height = 2.4
	core.mesh = cylinder
	core.material_override = hull
	root.add_child(core)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 5.6
	torus.outer_radius = 6.6
	torus.rings = 32
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = glow
	root.add_child(ring)
	for i in range(3):
		var arm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.2, 1.2, 1.6)
		arm.mesh = box
		arm.material_override = hull
		var a := TAU * float(i) / 3.0
		arm.position = Vector3(cos(a) * 4.8, 0.0, sin(a) * 4.8)
		arm.rotation.y = -a
		root.add_child(arm)
		var light := MeshInstance3D.new()
		light.mesh = _sphere()
		light.scale = Vector3.ONE * 0.35
		light.position = arm.position + Vector3(0.0, 0.8, 0.0)
		light.material_override = glow
		root.add_child(light)
	var label := Label3D.new()
	label.text = String(node.station_name).to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96
	label.outline_size = 16
	label.modulate = tint.lightened(0.18)
	label.position = Vector3(0.0, 9.5, 0.0)
	root.add_child(label)
	root.set_meta("lift", 2.0)
	return root


func _add_station_label(root: Node3D, text: String, accent) -> void:
	var tint: Color = accent if accent is Color else Color("#4fd1ff")
	var inverse := 1.0 / maxf(0.001, root.scale.x)
	var label := Label3D.new()
	label.text = text.to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96
	label.outline_size = 16
	label.modulate = tint.lightened(0.18)
	label.position = Vector3(0.0, 8.0 * inverse, 0.0)
	label.scale = Vector3.ONE * inverse
	root.add_child(label)


func _build_corp_miner(node) -> Node3D:
	var imported: Node3D = ShipModelLibraryScript.npc_model("miner",
		"corpminer:" + str(node.get_instance_id()))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	return _build_npc(node)


func _build_combat(node) -> Node3D:
	var size_id := String(node.get("size_id"))
	if not size_id in ["s", "m", "l", "xl"]:
		size_id = "m"
	var role := String(node.get("role"))
	var faction_id := String(node.get("faction_id"))
	var seed_text := String(node.get("display_name"))
	var visual: Node3D = null
	var assigned_ship := String(node.get("assigned_ship")) if node.get("assigned_ship") != null else ""
	if role == "escort" and not assigned_ship.is_empty():
		var assigned_size := String(DB.ship_data(assigned_ship).get("size", size_id))
		visual = ShipModelLibraryScript.player_model(assigned_ship, assigned_size)
	elif role == "hostile":
		visual = ShipModelLibraryScript.hostile_model(size_id, seed_text)
	else:
		visual = ShipModelLibraryScript.faction_model(faction_id, role, size_id, seed_text)
	if visual == null:
		visual = ShipModelLibraryScript.ship_model(size_id, seed_text)
	if visual == null:
		visual = _build_combat_fallback(node)
	var root := Node3D.new()
	root.add_child(visual)
	root.set_meta("lift", 0.0)
	if role == "hostile":
		_add_enemy_health_bar(root, node, visual)
	return root


func _build_combat_fallback(node) -> Node3D:
	var fallback := Node3D.new()
	var color = node.get("color")
	var hull := MeshInstance3D.new()
	hull.mesh = _hull()
	hull.material_override = _material(color if color is Color else Color("#ff6b6b"),
		0.1, 0.45, 0.4)
	var raw_size := String(node.get("size_id"))
	if not raw_size in ["s", "m", "l", "xl"]:
		raw_size = "m"
	var size_rank := ["s", "m", "l", "xl"].find(raw_size)
	fallback.scale = Vector3.ONE * float([0.7, 1.0, 1.45, 2.0][clampi(size_rank, 0, 3)])
	fallback.add_child(hull)
	return fallback


func _add_enemy_health_bar(root: Node3D, node, visual: Node3D) -> void:
	var bounds := _aabb_relative(visual, Transform3D.IDENTITY)
	var max_extent: float = maxf(bounds.size.x, bounds.size.z)
	if max_extent <= 0.001:
		max_extent = 3.2
	var width_world := clampf(max_extent * 0.38, 1.15, 2.2)
	var height_world := width_world * float(HEALTH_BAR_H) / float(HEALTH_BAR_W)
	var top := bounds.position.y + bounds.size.y * 0.5
	var sprite := Sprite3D.new()
	sprite.name = "EnemyHealthBar"
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.shaded = false
	sprite.double_sided = true
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 6
	sprite.fixed_size = false
	sprite.pixel_size = width_world / float(HEALTH_BAR_W)
	sprite.position = Vector3(0.0, top + height_world * 0.5
		+ maxf(0.24, bounds.size.y * 0.18), 0.0)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var image := Image.create(HEALTH_BAR_W, HEALTH_BAR_H, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(image)
	sprite.texture = texture
	root.add_child(sprite)
	root.set_meta("health_bar", sprite)
	root.set_meta("health_bar_texture", texture)
	root.set_meta("health_bar_image", image)
	root.set_meta("health_bar_key", "")
	_refresh_enemy_health_bar(root, node)


func _refresh_enemy_health_bar(root: Node3D, node) -> void:
	if not root.has_meta("health_bar"):
		return
	var sprite = root.get_meta("health_bar")
	if sprite == null or not is_instance_valid(sprite):
		return
	sprite.visible = bool(node.get_meta("identified", true))
	var hp_max := maxf(1.0, float(node.get("hp_max")))
	var hp := clampf(float(node.get("hp")), 0.0, hp_max)
	var shield_max := float(node.get("shield_max"))
	var shield := maxf(0.0, float(node.get("shield")))
	var has_shield := shield_max > 0.01
	var health_frac := clampf(hp / hp_max, 0.0, 1.0)
	var shield_frac := clampf(shield / shield_max, 0.0, 1.0) if has_shield else 0.0
	var inner_w := HEALTH_BAR_W - 2
	var health_pixels := int(round(health_frac * float(inner_w)))
	var shield_pixels := int(round(shield_frac * float(inner_w))) if has_shield else 0
	var key := "%d|%d|%d" % [health_pixels, shield_pixels, 1 if has_shield else 0]
	if key == String(root.get_meta("health_bar_key", "")):
		return
	root.set_meta("health_bar_key", key)
	var image: Image = root.get_meta("health_bar_image")
	var bg := Color(0.015, 0.03, 0.055, 0.94)
	for y in range(HEALTH_BAR_H):
		for x in range(HEALTH_BAR_W):
			image.set_pixel(x, y, bg)
	var border := Color(0.80, 0.90, 1.0, 0.96)
	for x in range(HEALTH_BAR_W):
		image.set_pixel(x, 0, border)
		image.set_pixel(x, HEALTH_BAR_H - 1, border)
	for y in range(HEALTH_BAR_H):
		image.set_pixel(0, y, border)
		image.set_pixel(HEALTH_BAR_W - 1, y, border)
	var health_top := 4 if has_shield else 1
	for y in range(health_top, HEALTH_BAR_H - 1):
		var shade := 1.0 if y > health_top else 0.76
		var row_color := Color(1.0 * shade, 0.38 * shade, 0.36 * shade, 1.0)
		for x in range(inner_w):
			if x < health_pixels:
				image.set_pixel(1 + x, y, row_color)
	if has_shield:
		var shield_color := Color(0.36, 0.80, 1.0, 1.0)
		for y in range(1, 4):
			for x in range(inner_w):
				if x < shield_pixels:
					image.set_pixel(1 + x, y, shield_color)
	var texture: ImageTexture = root.get_meta("health_bar_texture")
	texture.update(image)


func _aabb_relative(node: Node, parent_xform: Transform3D) -> AABB:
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


func _build_npc(node) -> Node3D:
	var role := String(node.get("role") if node.get("role") != null else "trader")
	var imported: Node3D = ShipModelLibraryScript.npc_model(role,
		String(node.get("display_name")))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	var root := Node3D.new()
	var color = node.get("color")
	var hull := MeshInstance3D.new()
	hull.mesh = _hull()
	hull.material_override = _material(color if color is Color else Color("#4fd1ff"),
		0.0, 0.35, 0.55)
	root.scale = Vector3.ONE * 0.8
	root.add_child(hull)
	root.set_meta("lift", 0.3)
	return root


func _build_anomaly(node) -> Node3D:
	var radius := maxf(0.8, float(node.radius) * WORLD_SCALE)
	var color = node.get("color")
	var tint: Color = color if color is Color else Color("#c79cff")
	var imported: Node3D = PropModelLibraryScript.anomaly(String(node.get("anomaly_id")),
		radius * 1.8)
	if imported != null:
		## Keep a small tinted beacon core readable around the detailed model.
		var root := Node3D.new()
		root.add_child(imported)
		var core := MeshInstance3D.new()
		core.mesh = _sphere()
		core.material_override = _material(tint, 1.8, 0.0, 0.35)
		core.scale = Vector3.ONE * radius * 0.20
		root.add_child(core)
		root.set_meta("lift", radius)
		return root
	var root := Node3D.new()
	var glow := MeshInstance3D.new()
	glow.mesh = _sphere()
	glow.material_override = _material(tint, 2.4, 0.0, 0.4)
	glow.scale = Vector3.ONE * radius
	root.add_child(glow)
	root.set_meta("lift", radius)
	return root


func _build_cargo(node) -> Node3D:
	var item_id := String(node.get("item_id") if node.get("item_id") != null else "")
	var amount := int(node.get("amount") if node.get("amount") != null else 0)
	var credits := int(node.get("credits") if node.get("credits") != null else 0)
	var sealed := false
	if not item_id.is_empty():
		sealed = not DB.item_volatile(item_id).is_empty() or DB.is_contraband(item_id)
	var pod_kind := "sealed" if sealed else ("l" if amount >= 20 or credits >= 500 else "s")
	var imported: Node3D = PropModelLibraryScript.cargo_pod(pod_kind)
	if imported != null:
		imported.set_meta("lift", 0.35)
		return imported
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	mesh.mesh = box
	mesh.material_override = _material(Color("#ffcf6b"), 0.8, 0.3, 0.4)
	root.add_child(mesh)
	root.set_meta("lift", 0.5)
	return root


func _build_logistics(node) -> Node3D:
	var imported: Node3D = ShipModelLibraryScript.logistics_model(str(node.get_instance_id()))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	return _build_npc(node)


func _build_debris(node) -> Node3D:
	var kind := String(node.get("kind") if node.get("kind") != null else "chunk")
	var radius := float(node.get("radius") if node.get("radius") != null else 28.0)
	var imported: Node3D = PropModelLibraryScript.debris(kind,
		maxf(0.35, radius * WORLD_SCALE * 1.8))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	return Node3D.new()


func _build_claim_beacon(node) -> Node3D:
	var imported: Node3D = PropModelLibraryScript.claim_beacon(2.4)
	if imported != null:
		imported.set_meta("lift", 1.0)
		return imported
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sphere()
	mesh.scale = Vector3.ONE * 0.55
	mesh.material_override = _material(Color("#6ee7a8"), 2.0, 0.1, 0.3)
	root.add_child(mesh)
	root.set_meta("lift", 1.0)
	return root


func _build_signal(node) -> Node3D:
	var imported: Node3D = PropModelLibraryScript.buoy(String(node.display_name))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sphere()
	mesh.scale = Vector3.ONE * 0.7
	mesh.material_override = _material(Color("#4fd1ff"), 2.0, 0.1, 0.3)
	root.add_child(mesh)
	return root


func _build_portal(node) -> Node3D:
	var imported: Node3D = PropModelLibraryScript.jump_gate(11.0)
	if imported != null:
		imported.set_meta("lift", 0.0)
		var portal_name := String(node.get("display_name") if node.get("display_name") != null \
			else "Jump Portal")
		_add_station_label(imported, portal_name, Color("#4fd1ff"))
		return imported
	return Node3D.new()


func _aabb(node: Node) -> AABB:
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


func _hull() -> Mesh:
	if _hull_mesh != null:
		return _hull_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.22, 0.0, 0.0)
	var points := [
		Vector3(2.4, top.y, 0.0),
		Vector3(-1.4, top.y, 1.2),
		Vector3(-1.4, top.y, -1.2),
	]
	var bottom := [
		Vector3(2.4, -top.y, 0.0),
		Vector3(-1.4, -top.y, 1.2),
		Vector3(-1.4, -top.y, -1.2),
	]
	for v in [points[0], points[1], points[2]]:
		st.add_vertex(v)
	for v in [bottom[0], bottom[2], bottom[1]]:
		st.add_vertex(v)
	for i in range(3):
		var j := (i + 1) % 3
		st.add_vertex(points[i])
		st.add_vertex(bottom[i])
		st.add_vertex(bottom[j])
		st.add_vertex(points[i])
		st.add_vertex(bottom[j])
		st.add_vertex(points[j])
	st.generate_normals()
	_hull_mesh = st.commit()
	return _hull_mesh


func _sphere() -> SphereMesh:
	if _sphere_mesh != null:
		return _sphere_mesh
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 12
	_sphere_mesh.rings = 6
	return _sphere_mesh


func _material(color: Color, emission: float = 0.0, metallic: float = 0.0,
		roughness: float = 0.8) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), emission, metallic, roughness]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_materials[key] = m
	return m
