extends Node3D
## Desktop 3D presentation spike. Mirrors the existing planar Node2D world into a
## Forward+ Node3D scene without touching simulation, saves, combat or networking.
## Enabled with --flight3d or Game.settings["flight_3d"].

const ShipModelLibraryScript := preload("res://scripts/services/ship_model_library.gd")
const PropModelLibraryScript := preload("res://scripts/services/prop_model_library.gd")
const MiningVoxelAsteroidScript := preload("res://scripts/world/mining_voxel_asteroid.gd")
const WORLD_SCALE := 0.035
const CAMERA_BACK := 40.0
const CAMERA_HEIGHT := 55.0
const CAMERA_LOOK_AHEAD := 18.0

var main
var camera: Camera3D

var _system_root: Node3D
var _mirrors: Dictionary = {}
var _player_mesh: Node3D
var _hull_mesh: Mesh
var _sphere_mesh: SphereMesh
var _materials: Dictionary = {}
var _star_light: DirectionalLight3D
var _elapsed := 0.0
var _camera_zoom := 0.5
var _mining_active := false
var _mining_focus = null
var _mining_zoom := 1.0
var _mining_spin := 0.0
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


func setup(p_main: Node) -> void:
	main = p_main
	name = "Flight3DView"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_environment()
	_build_camera()
	_build_weapon_fx()
	rebuild()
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
	if _mining_active and (_mining_focus == null or not is_instance_valid(_mining_focus)):
		clear_mining_focus()
	_sync_entities()
	_sync_player()
	_apply_mining_visibility()
	if _mining_active and _mining_focus != null and is_instance_valid(_mining_focus) \
			and _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.sync(_mining_focus, _mining_stone_carved)
	_update_weapon_fx()
	_update_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_step(0.88)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_step(1.14)
			get_viewport().set_input_as_handled()


func zoom_step(factor: float) -> void:
	if _mining_active:
		_mining_zoom = clampf(_mining_zoom * factor, 0.35, 2.6)
	else:
		_camera_zoom = clampf(_camera_zoom * factor, 0.35, 2.6)


func set_mining_focus(asteroid, screen_center: Vector2 = Vector2.ZERO,
		screen_radius: float = 0.0) -> void:
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.queue_free()
		_mining_voxels = null
	_mining_focus = asteroid
	_mining_active = asteroid != null and is_instance_valid(asteroid)
	_mining_zoom = 1.0
	_mining_spin = 0.0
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
	if _mining_active:
		_mining_voxels = MiningVoxelAsteroidScript.new()
		_mining_voxels.name = "MiningVoxelAsteroid"
		add_child(_mining_voxels)
		_mining_voxels.build(asteroid)
	_apply_mining_visibility()


func clear_mining_focus() -> void:
	_mining_active = false
	_mining_focus = null
	_mining_zoom = 1.0
	_mining_stone_carved = 0
	if _mining_voxels != null and is_instance_valid(_mining_voxels):
		_mining_voxels.queue_free()
		_mining_voxels = null
	if camera != null:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	if _mining_light != null and is_instance_valid(_mining_light):
		_mining_light.visible = false
	_apply_mining_visibility()


func mining_zoom() -> float:
	return _mining_zoom if _mining_active else 1.0


func is_mining_active() -> bool:
	return _mining_active


func mining_patch_screen(patch_index: int) -> Dictionary:
	if not _mining_active or _mining_focus == null or not is_instance_valid(_mining_focus) \
			or _mining_voxels == null or not is_instance_valid(_mining_voxels) or camera == null:
		return {}
	var patches: Array = _mining_focus.patches
	if patch_index < 0 or patch_index >= patches.size():
		return {}
	var patch: Dictionary = patches[patch_index]
	var local: Vector3 = _mining_voxels.patch_center_local(patch_index)
	var world: Vector3 = _mining_voxels.transform * local
	var center := camera.unproject_position(world)
	var radius_world := maxf(0.7, float(_mining_focus.radius) * WORLD_SCALE)
	var viewport_size := get_viewport().get_visible_rect().size
	var world_per_pixel := camera.size / maxf(1.0, viewport_size.y)
	var radius_px := float(patch.get("radius", 0.35)) * 0.52 * radius_world \
		/ maxf(0.0001, world_per_pixel)
	return { "center": center, "radius": maxf(10.0, radius_px) }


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
	for key in _mirrors.keys():
		var mirror = _mirrors[key]
		if is_instance_valid(mirror):
			mirror.visible = not _mining_active
			for child in mirror.get_children():
				if child is Label3D:
					child.visible = not _mining_active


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
	var data := DB.system_data(Game.current_system)
	var star_color := Color(String(data.get("star_color", "#fff0c0")))
	var star_radius := float(data.get("star_radius", 340.0)) * 1.35 * WORLD_SCALE
	var star := MeshInstance3D.new()
	star.mesh = _sphere()
	star.material_override = _material(star_color, 4.0, 0.0, 0.35)
	var star_size: float = maxf(3.0, star_radius * 2.0)
	star.scale = Vector3.ONE * star_size
	star.position = Vector3(0.0, -star_size * 0.5 - 6.0, 0.0)
	_system_root.add_child(star)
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
		planet.mesh = _sphere()
		planet.material_override = _material(Color(String(planet_data.get("base", "#2c5478"))),
			0.0, 0.1, 0.85)
		var planet_size: float = maxf(4.0, float(planet_data.get("radius", 380.0)) * 1.45 * WORLD_SCALE * 2.0)
		planet.scale = Vector3.ONE * planet_size
		var p2: Vector2 = Vector2(main._vec(planet_data.get("pos", [1700, -1000]))) * float(main.world_scale) * WORLD_SCALE
		planet.position = Vector3(p2.x, -planet_size * 0.5 - 4.0, p2.y)
		_system_root.add_child(planet)

	_build_starfield()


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


func _sync_entities() -> void:
	_sync_category(main.asteroids, "asteroid", Callable(self, "_build_asteroid"))
	_sync_category(main.large_asteroids, "large", Callable(self, "_build_large_asteroid"))
	_sync_category(main.stations, "station", Callable(self, "_build_station"))
	_sync_category(main.combat_ships, "combat", Callable(self, "_build_combat"))
	_sync_category(main.npcs, "npc", Callable(self, "_build_npc"))
	_sync_category(main.anomalies, "anomaly", Callable(self, "_build_anomaly"))
	_sync_category(main.cargo_drops, "cargo", Callable(self, "_build_cargo"))
	_sync_category(main.logistics_ships, "logistics", Callable(self, "_build_logistics"))
	_sync_category(main.signal_nodes, "signal", Callable(self, "_build_signal"))
	_sync_category(main._jump_portals, "portal", Callable(self, "_build_portal"))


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
			add_child(mirror)
		var p := _to3d(node.global_position)
		var lift := float(mirror.get_meta("lift", 0.0))
		mirror.position = p + Vector3(0.0, lift, 0.0)
		mirror.rotation.y = -float(node.global_rotation)
		if category == "asteroid" or category == "large":
			_refresh_asteroid_tag(mirror, node)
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
			_mining_voxels.position = center + Vector3(offset_px.x * world_per_pixel,
				-offset_px.y * world_per_pixel, 0.0)
			var spin_basis := Basis(Vector3(0.0, 0.0, 1.0), -_mining_spin)
			var tilt_basis := Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(11.0)) \
				* Basis(Vector3(0.0, 1.0, 0.0), deg_to_rad(16.0))
			_mining_voxels.transform.basis = spin_basis * tilt_basis
		if _mining_light != null:
			_mining_light.position = center + Vector3(0.0, radius * 1.6, radius * 3.2)
		return
	var target := _to3d(main.ship.global_position)
	var forward := Vector3(cos(float(main.ship.global_rotation)), 0.0,
		sin(float(main.ship.global_rotation)))
	var desired := target - forward * CAMERA_BACK * _camera_zoom \
		+ Vector3.UP * CAMERA_HEIGHT * _camera_zoom
	if camera.global_position.length_squared() < 0.01:
		camera.global_position = desired
	else:
		camera.global_position = camera.global_position.lerp(desired, clampf(delta * 4.0, 0.0, 1.0))
	var look := target + forward * CAMERA_LOOK_AHEAD * _camera_zoom + Vector3.UP * 0.8
	camera.look_at(look, Vector3.UP)


func _calculate_forward(rot: float) -> Vector3:
	return Vector3(cos(rot), 0.0, sin(rot))


func _to3d(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y) * WORLD_SCALE


func _build_player(ship: Node) -> Node3D:
	var ship_id := String(ship.get("ship_id"))
	var size_id := String(DB.ship_data(ship_id).get("size", "s"))
	var imported: Node3D = ShipModelLibraryScript.player_model(ship_id, size_id)
	if imported != null:
		imported.name = "Player3D"
		imported.set_meta("lift", 0.0)
		var aabb := _aabb(imported)
		var hull_length := maxf(0.2, aabb.size.x)
		var glow_size := maxf(0.06, hull_length * 0.09)
		var plume := MeshInstance3D.new()
		plume.mesh = _sphere()
		plume.scale = Vector3.ONE * glow_size * 1.25
		plume.position = Vector3(aabb.position.x - glow_size * 0.6, 0.0, 0.0)
		plume.material_override = _material(Color("#6fe7ff"), 3.2, 0.0, 0.25)
		imported.add_child(plume)
		var engine_light := OmniLight3D.new()
		engine_light.light_color = Color("#6fe7ff")
		engine_light.light_energy = 1.2
		engine_light.omni_range = maxf(1.0, hull_length * 0.6)
		engine_light.position = plume.position
		imported.add_child(engine_light)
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
	var engine := MeshInstance3D.new()
	engine.mesh = _sphere()
	engine.scale = Vector3.ONE * 0.25
	engine.position = Vector3(-1.4, 0.02, 0.0)
	engine.material_override = _material(Color("#ff9a4a"), 3.0, 0.0, 0.2)
	root.add_child(engine)
	var light := OmniLight3D.new()
	light.light_color = Color("#ffb05a")
	light.light_energy = 1.2
	light.omni_range = 9.0
	light.position = Vector3(-1.4, 0.0, 0.0)
	root.add_child(light)
	return root


func _build_asteroid(node) -> Node3D:
	var radius := maxf(0.35, float(node.radius) * WORLD_SCALE)
	var ore := String(node.ore_id)
	var imported: Node3D = PropModelLibraryScript.asteroid(ore, radius * 2.0,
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
	var imported: Node3D = PropModelLibraryScript.asteroid(ore, radius * 2.0,
		"large:" + str(node.get_instance_id()))
	if imported != null:
		imported.set_meta("lift", radius * 0.35)
		_add_asteroid_tag(imported, node, ore, radius, true)
		return imported
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sphere()
	mesh.material_override = _material(DB.item_color(ore), 0.0, 0.05, 0.95)
	mesh.scale = Vector3(radius, radius * 0.7, radius)
	root.add_child(mesh)
	root.set_meta("lift", radius * 0.45)
	_add_asteroid_tag(root, node, ore, radius, true)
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


func _build_combat(node) -> Node3D:
	var size_id := String(node.get("size_id"))
	if not size_id in ["s", "m", "l", "xl"]:
		size_id = "m"
	var role := String(node.get("role"))
	var faction_id := String(node.get("faction_id"))
	var seed_text := String(node.get("display_name"))
	var imported: Node3D
	if role == "hostile":
		imported = ShipModelLibraryScript.hostile_model(size_id, seed_text)
	else:
		imported = ShipModelLibraryScript.faction_model(faction_id, role, size_id, seed_text)
	if imported == null:
		imported = ShipModelLibraryScript.ship_model(size_id, seed_text)
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	var root := Node3D.new()
	var color = node.get("color")
	var hull := MeshInstance3D.new()
	hull.mesh = _hull()
	hull.material_override = _material(color if color is Color else Color("#ff6b6b"),
		0.1, 0.45, 0.4)
	var size_rank := ["s", "m", "l", "xl"].find(String(node.size_id) if String(node.size_id) in ["s", "m", "l", "xl"] else "m")
	root.scale = Vector3.ONE * float([0.7, 1.0, 1.45, 2.0][clampi(size_rank, 0, 3)])
	root.add_child(hull)
	root.set_meta("lift", 0.35)
	return root


func _build_npc(node) -> Node3D:
	var imported: Node3D = ShipModelLibraryScript.ship_model("m", String(node.get("display_name")))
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
		## Keep the 2D anomaly's purple glow readable around the imported hull.
		var root := Node3D.new()
		root.add_child(imported)
		var core := MeshInstance3D.new()
		core.mesh = _sphere()
		core.material_override = _material(tint, 3.2, 0.0, 0.35)
		core.scale = Vector3.ONE * radius * 0.55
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
	var imported: Node3D = PropModelLibraryScript.hauler(str(node.get_instance_id()))
	if imported != null:
		imported.set_meta("lift", 0.0)
		return imported
	return _build_npc(node)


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


func _build_portal(_node) -> Node3D:
	var imported: Node3D = PropModelLibraryScript.station("transit", "hub", "portal")
	if imported != null:
		imported.set_meta("lift", 0.0)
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
