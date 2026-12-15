extends Control
## Dedicated mining view. The world is paused while this overlay is open.
##
## The asteroid is drawn as a rotating body with separate ore patches. The mouse
## (or touch) aims the mining laser; holding fire drains the patch under the
## crosshair. Volatile patches build pressure while fired and vent when the beam
## is released, so careful pulses avoid the burst.

const EXTRACT_RATE := 11.0
const BURST_LIMIT := 1.0
const PANEL_W := 320.0

var main
var asteroid: Asteroid

var _spin := 0.0
var _aim := Vector2.ZERO
var _mouse_firing := false
var _touch_firing := false
var _touch_index := -1
var _mine_touch_index := -1
var _last_firing := false
var _beam_cutoff := false
var _heat := 0.0
var _burst_flash := 0.0
var _beam_glow := 0.0
var _beam_pulse := 0.0
var _press_flash := 0.0
var _impact_flash := 0.0
var _extract_pulse := 0.0
var _elapsed := 0.0
var _extract_acc := 0.0
var _full_warn := 0.0
var _imploding := false
var _implode_t := 0.0
var _closing := false
var _enter_guard := 0.22
var _stone_carved := 0
var _orbiting := false
var _hover_patch := -1
var _hover_hit: Dictionary = {}
var _active_mining := false
var _active_ore := ""
var _active_patch := -1
var _active_volatile := false
var _fx_particles: Array = []
var _mini_explosions: Array = []
var _fx_emit_accum := 0.0
var _fx_explosion_timer := 0.0
var _body_points := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _fx_rng := RandomNumberGenerator.new()
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = get_theme_default_font()
	_rng.seed = asteroid.asteroid_id if asteroid != null else 17
	_fx_rng.seed = (asteroid.asteroid_id if asteroid != null else 17) * 37 + 911
	_build_body()
	_aim = get_viewport().get_visible_rect().size * 0.5 + Vector2(160, 0)
	grab_focus()
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.set_mining_focus(asteroid, _asteroid_center(), _asteroid_radius())
	set_process(true)


func _build_body() -> void:
	_body_points = PackedVector2Array()
	var verts := _rng.randi_range(12, 17)
	for i in range(verts):
		var a := TAU * float(i) / float(verts) + _rng.randf_range(-0.10, 0.10)
		var r := _rng.randf_range(0.82, 1.08)
		_body_points.append(Vector2(cos(a), sin(a)) * r)


func _process(delta: float) -> void:
	_elapsed += delta
	_spin += delta * 0.16
	_enter_guard = maxf(0.0, _enter_guard - delta)
	_burst_flash = maxf(0.0, _burst_flash - delta * 2.2)
	_full_warn = maxf(0.0, _full_warn - delta)
	_beam_pulse += delta * (6.0 + 18.0 * _beam_glow)
	_press_flash = maxf(0.0, _press_flash - delta * 2.6)
	_impact_flash = maxf(0.0, _impact_flash - delta * 3.2)
	_extract_pulse = maxf(0.0, _extract_pulse - delta * 4.0)
	if _imploding:
		_implode_t += delta
		if _implode_t >= 1.25:
			_close()
		queue_redraw()
		return
	if asteroid == null or not is_instance_valid(asteroid):
		_close()
		return
	_refresh_hover()
	var firing := _is_firing()
	_update_mining_activity(firing)
	_sync_mining_drone_progress()
	var was_firing := _last_firing
	if firing and not _last_firing:
		_press_flash = 1.0
		_impact_flash = 1.0
		_beam_glow = maxf(_beam_glow, 0.55)
		if is_instance_valid(Audio):
			Audio.start_loop("mining")
	if not firing and was_firing and is_instance_valid(Audio):
		Audio.stop_loop("mining")
	_last_firing = firing
	if firing:
		_beam_glow = move_toward(_beam_glow, 1.0, delta * 10.0)
		if _enter_guard <= 0.0:
			_update_mining(delta)
		else:
			_heat = move_toward(_heat, 0.0, delta * 0.62)
			_extract_acc = 0.0
	else:
		_beam_glow = move_toward(_beam_glow, 0.0, delta * 6.0)
		_heat = move_toward(_heat, 0.0, delta * 0.62)
		_extract_acc = 0.0
	_update_mining_fx(delta)
	queue_redraw()


func _update_mining_activity(firing: bool) -> void:
	_active_mining = firing and _enter_guard <= 0.0 and not _beam_cutoff
	_active_ore = ""
	_active_patch = -1
	if not _active_mining or asteroid == null or not is_instance_valid(asteroid):
		_active_mining = false
		_active_volatile = false
		return
	if _voxel_mining_active():
		if _hover_hit.is_empty():
			_active_mining = false
		else:
			var patch_index := int(_hover_hit.get("patch", -1))
			if patch_index >= 0 and patch_index < asteroid.patches.size() \
					and float(asteroid.patches[patch_index].get("remaining", 0.0)) > 0.0:
				_active_patch = patch_index
				_active_ore = String(asteroid.patches[patch_index].get("ore", ""))
	else:
		var patch_index := _patch_at(_aim)
		if patch_index >= 0 and patch_index < asteroid.patches.size() \
				and float(asteroid.patches[patch_index].get("remaining", 0.0)) > 0.0:
			_active_patch = patch_index
			_active_ore = String(asteroid.patches[patch_index].get("ore", ""))
		elif not _inside_asteroid(_aim):
			_active_mining = false
	_active_volatile = _active_mining and not DB.item_volatile(_active_ore).is_empty()


func _mining_impact_point() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var target := _aim
	var from := Vector2(vp.x * 0.5, vp.y - 34.0)
	if _voxel_mining_active():
		if not _hover_hit.is_empty():
			return _hover_hit.get("center", target)
		return target
	if _patch_at(target) >= 0:
		return target
	return _beam_impact(from, target)


func _update_mining_fx(delta: float) -> void:
	if _imploding:
		_fx_particles.clear()
		_mini_explosions.clear()
		return
	var impact := _mining_impact_point()
	if _active_mining:
		var rate := 100.0 if _active_volatile else 82.0
		_fx_emit_accum += rate * delta
		var emit_count := int(_fx_emit_accum)
		_fx_emit_accum -= float(emit_count)
		var chip_color := _impact_chip_color()
		for _i in range(emit_count):
			_spawn_impact_particle(impact, chip_color)
		if _active_volatile:
			_fx_explosion_timer -= delta
			if _fx_explosion_timer <= 0.0:
				_fx_explosion_timer = _fx_rng.randf_range(0.07, 0.15)
				_spawn_mini_explosion(impact)
	else:
		_fx_emit_accum = 0.0
		_fx_explosion_timer = 0.0
	var i := _fx_particles.size() - 1
	while i >= 0:
		var particle: Dictionary = _fx_particles[i]
		var life := float(particle["life"]) - delta
		if life <= 0.0:
			_fx_particles.remove_at(i)
			i -= 1
			continue
		var vel: Vector2 = particle["vel"]
		if bool(particle.get("spark", false)):
			vel *= maxf(0.0, 1.0 - delta * 1.15)
		else:
			vel = vel * maxf(0.0, 1.0 - delta * 1.35) \
				+ Vector2(0.0, 185.0 * delta * float(particle.get("gravity", 0.45)))
		particle["vel"] = vel
		particle["pos"] = (particle["pos"] as Vector2) + vel * delta
		particle["rot"] = float(particle.get("rot", 0.0)) \
			+ float(particle.get("spin", 0.0)) * delta
		particle["life"] = life
		_fx_particles[i] = particle
		i -= 1
	var j := _mini_explosions.size() - 1
	while j >= 0:
		var explosion: Dictionary = _mini_explosions[j]
		var age := float(explosion["age"]) + delta
		if age >= float(explosion["dur"]):
			_mini_explosions.remove_at(j)
		else:
			explosion["age"] = age
			_mini_explosions[j] = explosion
		j -= 1


func _impact_chip_color() -> Color:
	if _active_patch >= 0 and asteroid != null and is_instance_valid(asteroid) \
			and _active_patch < asteroid.patches.size():
		var ore := String(asteroid.patches[_active_patch].get("ore", "hematite"))
		return DB.item_color(ore).lerp(Color("#b7ada0"), 0.35)
	return Color("#9a9084")


func _spawn_impact_particle(impact: Vector2, chip_color: Color) -> void:
	var spark := _fx_rng.randf() < (0.52 if _active_volatile else 0.44)
	if _fx_rng.randf() < 0.68:
		var angle := _fx_rng.randf_range(-PI * 0.98, -PI * 0.02)
		var speed := _fx_rng.randf_range(110.0, 310.0) if spark \
			else _fx_rng.randf_range(75.0, 240.0)
		var vel := Vector2(cos(angle), sin(angle)) * speed
		var origin := impact + Vector2(_fx_rng.randf_range(-6.0, 6.0),
			_fx_rng.randf_range(-6.0, 6.0))
		var color := chip_color
		if spark:
			color = Color("#d4f3ff").lerp(Color("#ffe4a8"), _fx_rng.randf_range(0.0, 0.60))
		else:
			color = chip_color.lerp(Color("#d8cdbc"), _fx_rng.randf_range(0.10, 0.45))
			var shade := _fx_rng.randf_range(0.85, 1.32)
			color = Color(color.r * shade, color.g * shade, color.b * shade, 1.0)
		var life := _fx_rng.randf_range(0.32, 0.62) if spark \
			else _fx_rng.randf_range(0.50, 0.95)
		_fx_particles.append({
			"pos": origin,
			"vel": vel,
			"life": life,
			"max_life": life,
			"size": _fx_rng.randf_range(2.2, 3.8) if spark \
				else _fx_rng.randf_range(3.5, 7.2),
			"color": color,
			"spark": spark,
			"rot": _fx_rng.randf_range(0.0, TAU),
			"spin": _fx_rng.randf_range(-9.0, 9.0),
			"gravity": 0.35 if spark else 0.72,
		})


func _spawn_mini_explosion(impact: Vector2) -> void:
	## Cosmetic only: volatile ore pops and sparks while the beam is active.
	## Gameplay damage/heat is still handled solely by the existing burst rules.
	var pos := impact + Vector2(_fx_rng.randf_range(-1.0, 1.0),
		_fx_rng.randf_range(-1.0, 1.0)) * 18.0
	if _voxel_mining_active() and _active_patch >= 0 and _fx_rng.randf() < 0.45:
		var info: Dictionary = main.flight3d.mining_patch_screen(_active_patch)
		if not info.is_empty():
			var center: Vector2 = info.get("center", impact)
			var radius: float = float(info.get("radius", 28.0))
			var pick_angle := _fx_rng.randf_range(0.0, TAU)
			var pick_radius := sqrt(_fx_rng.randf()) * radius * 0.72
			pos = center + Vector2(cos(pick_angle), sin(pick_angle)) * pick_radius
	var life := _fx_rng.randf_range(0.40, 0.64)
	_mini_explosions.append({
		"pos": pos,
		"age": 0.0,
		"dur": life,
		"radius": _fx_rng.randf_range(16.0, 28.0),
		"seed": _fx_rng.randf_range(0.0, TAU),
	})
	var burst_count := _fx_rng.randi_range(12, 18)
	for _i in range(burst_count):
		var angle := _fx_rng.randf_range(-PI, PI)
		var speed := _fx_rng.randf_range(60.0, 230.0)
		var color := Color("#ffc24d").lerp(Color("#ff4a20"),
			_fx_rng.randf_range(0.0, 0.8))
		var particle_life := _fx_rng.randf_range(0.24, 0.50)
		_fx_particles.append({
			"pos": pos,
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"life": particle_life,
			"max_life": particle_life,
			"size": _fx_rng.randf_range(1.8, 3.4),
			"color": color,
			"spark": true,
			"rot": 0.0,
			"spin": 0.0,
			"gravity": 0.25,
		})


func _draw_mining_fx() -> void:
	for raw_explosion in _mini_explosions:
		var explosion: Dictionary = raw_explosion
		var duration := maxf(0.01, float(explosion["dur"]))
		var t := clampf(float(explosion["age"]) / duration, 0.0, 1.0)
		var pos: Vector2 = explosion["pos"]
		var radius := float(explosion["radius"])
		var seed_angle := float(explosion["seed"])
		var fade := 1.0 - t
		draw_circle(pos, radius * (0.42 + 0.70 * t), Color(1.0, 0.45, 0.12, fade * 0.40))
		draw_circle(pos, radius * (0.22 + 0.36 * t), Color(1.0, 0.82, 0.42, fade * 0.68))
		draw_circle(pos, radius * (0.10 + 0.16 * t), Color(1.0, 0.96, 0.78, fade * 0.85))
		draw_arc(pos, radius * (0.35 + 0.95 * t), 0.0, TAU, 22,
			Color(1.0, 0.70, 0.28, fade * 0.95), 2.4)
		for k in range(8):
			var angle := seed_angle + float(k) * TAU / 8.0 + t * 0.6
			var dir := Vector2(cos(angle), sin(angle))
			draw_line(pos + dir * radius * 0.40, pos + dir * radius * (0.85 + 1.05 * t),
				Color(1.0, 0.78, 0.36, fade * 0.82), 1.9)
	for raw_particle in _fx_particles:
		var particle: Dictionary = raw_particle
		var max_life := maxf(0.01, float(particle["max_life"]))
		var life_frac := clampf(float(particle["life"]) / max_life, 0.0, 1.0)
		var pos: Vector2 = particle["pos"]
		var color: Color = particle["color"]
		var alpha := minf(1.0, life_frac * 1.45)
		if bool(particle.get("spark", false)):
			var vel: Vector2 = particle["vel"]
			draw_line(pos, pos - vel * 0.036, Color(color.r, color.g, color.b, alpha),
				float(particle["size"]))
		else:
			var size := float(particle["size"]) * (0.60 + 0.40 * life_frac)
			draw_set_transform(pos, float(particle.get("rot", 0.0)), Vector2.ONE)
			draw_rect(Rect2(Vector2(-size, -size) * 0.5, Vector2(size, size)),
				Color(color.r, color.g, color.b, alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _refresh_hover() -> void:
	if asteroid == null or not is_instance_valid(asteroid):
		_hover_patch = -1
		_hover_hit = {}
		return
	if _voxel_mining_active():
		var info: Dictionary = main.flight3d.mining_voxel_hit(_aim)
		_hover_hit = info
		var hit_patch := -1
		if not info.is_empty():
			var raw_patch := int(info.get("patch", -1))
			if raw_patch >= 0 and raw_patch < asteroid.patches.size() \
					and float(asteroid.patches[raw_patch].get("remaining", 0.0)) > 0.0:
				hit_patch = raw_patch
		_hover_patch = hit_patch
		main.flight3d.set_mining_hover_patch(hit_patch)
	else:
		_hover_hit = {}
		_hover_patch = _patch_at(_aim)


func _is_firing() -> bool:
	var held := _mouse_firing or _touch_firing or Input.is_action_pressed("fire")
	if _beam_cutoff:
		if not held:
			_beam_cutoff = false
		return false
	return held


func _refresh_touch_firing() -> void:
	_touch_firing = _touch_index >= 0 or _mine_touch_index >= 0


func _update_mining(delta: float) -> void:
	if Game.free_capacity() <= 0:
		_cut_beam_for_full_cargo()
		return
	var hit := -1
	var stone := false
	var voxel_hit: Dictionary = {}
	if _voxel_mining_active():
		voxel_hit = main.flight3d.mining_voxel_hit(_aim)
		_hover_hit = voxel_hit
		if voxel_hit.is_empty():
			_extract_acc = 0.0
			_heat = move_toward(_heat, 0.0, delta * 0.55)
			return
		hit = int(voxel_hit.get("patch", -1))
		if hit >= 0 and (hit >= asteroid.patches.size()
				or float(asteroid.patches[hit].get("remaining", 0.0)) <= 0.0):
			hit = -1
		if hit < 0:
			stone = true
	else:
		hit = _patch_at(_aim)
		if hit < 0:
			if not _inside_asteroid(_aim):
				_extract_acc = 0.0
				_heat = move_toward(_heat, 0.0, delta * 0.55)
				return
			stone = true
	var ore := ""
	var patch: Dictionary = {}
	if not stone:
		patch = asteroid.patches[hit]
		ore = String(patch.get("ore", "hematite"))
		var remaining := float(patch.get("remaining", 0.0))
		if remaining <= 0.0:
			return
	var rate := EXTRACT_RATE * Game.mining_multiplier() / maxf(0.5, asteroid.hardness)
	rate *= DB.balance_mult("mining", "extract_rate", 1.0)
	rate *= 1.0 + 0.10 * float(Game.mining_drone_count())
	if main != null and is_instance_valid(main.ship):
		rate *= maxf(0.5, float(main.ship.mining_rate) / 9.0)
	_extract_acc += rate * delta
	if _extract_acc >= 1.0:
		var want := int(_extract_acc)
		var free := Game.free_capacity()
		if free <= 0:
			_cut_beam_for_full_cargo()
			return
		elif stone:
			var result := asteroid.mine_stone(mini(want, free))
			var got := int(result.get("mined", 0))
			if got > 0:
				Game.add_item("stone", got)
				_extract_acc -= float(got)
				_stone_carved += got * 2
				if _voxel_mining_active():
					main.flight3d.mining_carve_rock(int(voxel_hit.get("index", -1)), got)
				elif Visuals.flight3d and main != null and main.flight3d != null:
					main.flight3d.set_mining_stone_carved(_stone_carved)
				_extract_pulse = 1.0
				_impact_flash = maxf(_impact_flash, 0.7)
				if bool(result.get("warning", false)):
					Game.toast.emit("WARNING: asteroid instability 75%  //  stop cutting stone",
						Color("#ffcf6b"))
				if bool(result.get("collapsed", false)):
					Game.toast.emit("CORE COLLAPSE IMMINENT  //  the rock is breaking up",
						Color("#ff6b6b"))
					_start_implode()
			_heat = move_toward(_heat, 0.0, delta * 0.75)
			return
		else:
			var got := asteroid.mine_patch(hit, mini(want, free), false)
			if got > 0:
				var added := Game.add_item(ore, got)
				Game.record_mined(ore, added)
				_extract_acc -= float(got)
				if _voxel_mining_active():
					main.flight3d.mining_carve_ore(hit, int(voxel_hit.get("index", -1)), got)
				_extract_pulse = 1.0
				_impact_flash = maxf(_impact_flash, 0.7)
	if not DB.item_volatile(ore).is_empty():
		_heat = minf(BURST_LIMIT, _heat + delta * (0.30 + rate * 0.018)
			* DB.balance_mult("mining", "volatile_heat", 1.0))
		if _heat >= BURST_LIMIT:
			_trigger_burst(ore)
	else:
		_heat = move_toward(_heat, 0.0, delta * 0.75)
	if asteroid.is_exhausted():
		_start_implode()


func _cut_beam_for_full_cargo() -> void:
	_extract_acc = 0.0
	_beam_cutoff = true
	_beam_glow = 0.0
	_mouse_firing = false
	_touch_firing = false
	_mine_touch_index = -1
	_touch_index = -1
	if _full_warn <= 0.0:
		_full_warn = 1.5
		Game.toast.emit("Cargo hold is full  //  mining laser shut down", Color("#ff6b6b"))


func _trigger_burst(ore: String) -> void:
	var v := DB.item_volatile(ore)
	if v.is_empty():
		return
	_heat = 0.22
	_burst_flash = 1.0
	_press_flash = 1.0
	_impact_flash = 1.0
	var dmg := float(v.get("burst_damage", 0.0)) * 0.58
	Game.damage_hull(dmg)
	var burst_item := String(v.get("burst_item", ""))
	var burst_amount := int(v.get("burst_amount", 0))
	if not burst_item.is_empty() and burst_amount > 0 and DB.has_item(burst_item):
		Game.add_item(burst_item, burst_amount)
	Game.toast.emit("VOLATILE OUTGASSING!  hull -%d  //  release the beam sooner" % int(dmg),
		Color("#ff9f43"))


func _start_implode() -> void:
	if _imploding:
		return
	_imploding = true
	_implode_t = 0.0
	_beam_glow = 0.0
	_orbiting = false
	_active_mining = false
	_fx_particles.clear()
	_mini_explosions.clear()
	_mouse_firing = false
	_touch_firing = false
	_touch_index = -1
	_mine_touch_index = -1
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.implode_mining_voxels()
	if is_instance_valid(Audio):
		Audio.stop_loop("mining")
		Audio.play("collapse")
	if asteroid != null and is_instance_valid(asteroid):
		asteroid.implode()


func _close() -> void:
	if _closing:
		return
	_closing = true
	_orbiting = false
	if is_instance_valid(Audio):
		Audio.stop_loop("mining")
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.clear_mining_focus()
	if main != null and main.has_method("exit_mining_mode"):
		main.exit_mining_mode()


func _exit_tree() -> void:
	if is_instance_valid(Audio):
		Audio.stop_loop("mining")
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.clear_mining_focus()


func _voxel_mining_active() -> bool:
	return Visuals.flight3d and main != null and main.flight3d != null \
		and main.flight3d.is_mining_active()


func _patch_at(pos: Vector2) -> int:
	if asteroid == null or not is_instance_valid(asteroid):
		return -1
	if _voxel_mining_active():
		var hit: Dictionary = main.flight3d.mining_voxel_hit(pos)
		if hit.is_empty():
			return -1
		var patch_index := int(hit.get("patch", -1))
		if patch_index >= 0 and patch_index < asteroid.patches.size() \
				and float(asteroid.patches[patch_index].get("remaining", 0.0)) > 0.0:
			return patch_index
		return -1
	var center := _asteroid_center()
	var radius := _asteroid_radius()
	var local := (pos - center).rotated(-_spin) / maxf(1.0, radius)
	for i in range(asteroid.patches.size()):
		var patch: Dictionary = asteroid.patches[i]
		if float(patch.get("remaining", 0.0)) <= 0.0:
			continue
		var p: Vector2 = patch.get("pos", Vector2.ZERO)
		if local.distance_to(p) <= float(patch.get("radius", 0.3)) + 0.07:
			return i
	return -1


func _inside_asteroid(pos: Vector2) -> bool:
	if asteroid == null or not is_instance_valid(asteroid):
		return false
	if _voxel_mining_active():
		return not main.flight3d.mining_voxel_hit(pos).is_empty()
	return pos.distance_to(_asteroid_center()) <= _asteroid_radius() * 0.98


func _beam_impact(from: Vector2, target: Vector2) -> Vector2:
	## Stop the mining beam on the near surface of the rock instead of letting
	## it draw through the body to the cursor.
	if asteroid == null or not is_instance_valid(asteroid):
		return target
	if _voxel_mining_active():
		return target
	var center := _asteroid_center()
	var radius := _asteroid_radius()
	var dir := target - from
	var a := dir.dot(dir)
	if a < 0.0001:
		return target
	var offset := from - center
	var b := 2.0 * offset.dot(dir)
	var c := offset.dot(offset) - radius * radius
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return target
	var t := (-b - sqrt(disc)) / (2.0 * a)
	if t < 0.0:
		t = (-b + sqrt(disc)) / (2.0 * a)
	if t < 0.0 or t > 1.0:
		return target
	return from + dir * t


func _asteroid_center() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5 + Vector2(40, 24)


func _asteroid_radius() -> float:
	var vp := get_viewport().get_visible_rect().size
	var base := minf(vp.x, vp.y) * (0.36 if Visuals.flight3d else 0.32)
	if asteroid != null and is_instance_valid(asteroid):
		base *= clampf(asteroid.radius / 86.0, 0.62, 1.0)
	if Visuals.flight3d and main != null and main.flight3d != null:
		base /= maxf(0.1, float(main.flight3d.mining_zoom()))
	return base


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if asteroid == null or not is_instance_valid(asteroid):
		_close()
		return
	if event is InputEventMouseMotion:
		if _orbiting:
			if Visuals.flight3d and main != null and main.flight3d != null:
				main.flight3d.rotate_mining_view(event.relative)
			_aim = event.position
			get_viewport().set_input_as_handled()
			return
		if not (_mouse_firing and _mine_rect().has_point(event.position)):
			_aim = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_orbiting = event.pressed
		if event.pressed:
			_aim = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		if Visuals.flight3d and main != null and main.flight3d != null:
			main.flight3d.zoom_step(0.88)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if Visuals.flight3d and main != null and main.flight3d != null:
			main.flight3d.zoom_step(1.14)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _close_rect().has_point(event.position):
			_close()
		elif event.pressed and _scan_rect().has_point(event.position):
			_scan_here()
		elif event.pressed and _mine_rect().has_point(event.position):
			_mouse_firing = true
		else:
			if event.pressed:
				_aim = event.position
			_orbiting = false
			_mouse_firing = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _close_rect().has_point(event.position):
				_close()
			elif _scan_rect().has_point(event.position):
				_scan_here()
			elif _mine_rect().has_point(event.position):
				_mine_touch_index = event.index
				_refresh_touch_firing()
			else:
				_aim = event.position
				if _touch_index < 0:
					_touch_index = event.index
					_refresh_touch_firing()
		else:
			if event.index == _touch_index:
				_touch_index = -1
			if event.index == _mine_touch_index:
				_mine_touch_index = -1
			_refresh_touch_firing()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_aim = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_close()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("scan"):
			_scan_here()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _scan_here() -> void:
	if main != null and main.has_method("scan_special_priority"):
		if main.scan_special_priority():
			return
	if asteroid == null or not is_instance_valid(asteroid):
		return
	if asteroid.scanned:
		return
	asteroid.mark_scanned()
	Game.mark_asteroid_scanned(Game.current_system, asteroid.asteroid_id, asteroid.scan_snapshot())
	Game.toast.emit("SCAN COMPLETE  //  %s" % asteroid.patch_summary(), Color("#4fd1ff"))
	if is_instance_valid(Audio):
		Audio.play("scan")


func _mine_center() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	return Vector2(vp.x - 96.0 - safe.z, vp.y - 96.0 - safe.w)


func _mine_rect() -> Rect2:
	var c := _mine_center()
	return Rect2(c - Vector2(62, 62), Vector2(124, 124))


func _close_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	return Rect2(vp.x - 170.0 - safe.z, 24.0 + safe.y, 140.0, 36.0)


func _scan_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	return Rect2(vp.x - 170.0 - safe.z, 68.0 + safe.y, 140.0, 34.0)


func _draw() -> void:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	draw_rect(Rect2(Vector2.ZERO, vp),
		Color(0.008, 0.015, 0.028, 0.28 if Visuals.flight3d else 0.985))
	# Scanline grid
	for i in range(1, 8):
		var y := vp.y * float(i) / 8.0
		draw_line(Vector2(0, y), Vector2(vp.x, y), Color(0.12, 0.28, 0.38, 0.10), 1.0)
	draw_string(_font, Vector2(24 + safe.x, 42 + safe.y), "MINING VIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#4fd1ff"))
	draw_string(_font, Vector2(24 + safe.x, 64 + safe.y), "TARGET LOCK  //  %s" % String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7f90a8"))
	_draw_asteroid(vp)
	_draw_mining_fx()
	_draw_drones(vp)
	_draw_patch_list(vp)
	_draw_status(vp)
	_draw_close(vp)
	_draw_mine_button(vp)
	if _burst_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.55, 0.2, 0.18 * _burst_flash))
	if _imploding:
		_draw_implosion(vp)


func _draw_asteroid(vp: Vector2) -> void:
	var center := _asteroid_center()
	var radius := _asteroid_radius()
	if not Visuals.flight3d:
		var body := Color(0.46, 0.44, 0.41)
		if asteroid != null and is_instance_valid(asteroid) and asteroid.scanned:
			body = body.lerp(DB.item_color(asteroid.ore_id), 0.35)
		var pts := PackedVector2Array()
		for p in _body_points:
			pts.append(center + p.rotated(_spin) * radius)
		draw_colored_polygon(pts, body.darkened(0.20))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, body.lightened(0.38), 2.0, true)
		# craters
		for i in range(5):
			var a := _spin * 0.7 + float(i) * 1.9
			var d := (0.18 + 0.10 * float(i % 3)) * radius
			var cp := center + Vector2(cos(a), sin(a)) * d
			draw_circle(cp, radius * (0.06 + 0.02 * float(i % 2)), body.darkened(0.36))
		# fractures from cutting barren stone
		if asteroid != null and is_instance_valid(asteroid) and asteroid.instability > 0.0:
			var cracks := maxi(1, int(ceil(asteroid.instability * 8.0)))
			var crack_alpha := 0.22 + 0.55 * asteroid.instability
			if asteroid.instability >= 0.75:
				crack_alpha *= 0.72 + 0.28 * (0.5 + 0.5 * sin(_elapsed * 7.0))
			for i in range(cracks):
				var a := _spin * 0.5 + float(i) * 2.399
				var from := center + Vector2(cos(a), sin(a)) * radius * 0.18
				var to := center + Vector2(cos(a + 0.18), sin(a + 0.18)) * radius * 0.94
				draw_line(from, to, Color(1.0, 0.55, 0.28, crack_alpha), 1.6)
	# patches
	if asteroid != null and is_instance_valid(asteroid):
		var active_hit := _hover_patch if _voxel_mining_active() else _patch_at(_aim)
		for i in range(asteroid.patches.size()):
			var patch: Dictionary = asteroid.patches[i]
			var remaining := float(patch.get("remaining", 0.0))
			if remaining <= 0.0:
				continue
			var p: Vector2 = patch.get("pos", Vector2.ZERO)
			var pp := center + (p * radius * 0.74).rotated(_spin)
			var pr := maxf(10.0, float(patch.get("radius", 0.3)) * radius * 0.52)
			var ore := String(patch.get("ore", "hematite"))
			if _voxel_mining_active():
				if i == active_hit:
					var info: Dictionary = main.flight3d.mining_patch_screen(i)
					if not info.is_empty():
						var ring_center: Vector2 = info.get("center", pp)
						var ring_radius: float = float(info.get("radius", pr))
						var highlight: Color = DB.item_color(ore) if asteroid.scanned else Color("#d7e2ee")
						var pulse_alpha := 0.64 + 0.22 * _beam_glow + 0.08 * sin(_elapsed * 5.0)
						draw_arc(ring_center, ring_radius + 4.0, 0.0, TAU, 32,
							Color(highlight.r, highlight.g, highlight.b, pulse_alpha), 2.2)
						draw_arc(ring_center, ring_radius + 9.0, 0.0, TAU, 32,
							Color(highlight.r, highlight.g, highlight.b, 0.26 + 0.20 * _beam_glow), 1.4)
						if _beam_glow > 0.01:
							draw_arc(ring_center, ring_radius + 13.0 + 5.0 * _beam_glow, 0.0, TAU, 32,
								Color(1.0, 0.90, 0.60, 0.35 * _beam_glow), 1.6)
						var label_text := DB.item_name(ore).to_upper() if asteroid.scanned else "UNSCANNED PATCH"
						var label_col := Color(highlight.r, highlight.g, highlight.b, 0.95)
						var label_pos := ring_center + Vector2(-80, -ring_radius - 11)
						draw_string(_font, label_pos + Vector2(1, 1), label_text,
							HORIZONTAL_ALIGNMENT_CENTER, 160, 11, Color(0, 0, 0, 0.75))
						draw_string(_font, label_pos, label_text,
							HORIZONTAL_ALIGNMENT_CENTER, 160, 11, label_col)
				continue
			if i == active_hit and _beam_glow > 0.01:
				var glow := 0.35 + 0.65 * _beam_glow
				draw_circle(pp, pr + 7.0 + 5.0 * _beam_glow, Color(1.0, 0.78, 0.38, 0.14 * glow))
				draw_arc(pp, pr + 3.0, 0.0, TAU, 32, Color(1.0, 0.88, 0.52, 0.85 * glow), 2.0)
			if asteroid.scanned:
				var pc := DB.item_color(ore)
				draw_circle(pp, pr, Color(pc.r, pc.g, pc.b, 0.56))
				draw_circle(pp + Vector2(-pr * 0.18, -pr * 0.18), pr * 0.62, Color(pc.r, pc.g, pc.b, 0.86))
				draw_arc(pp, pr, 0.0, TAU, 30, Color(pc.r, pc.g, pc.b, 0.95), 1.6)
			else:
				draw_circle(pp, pr, Color(0.13, 0.13, 0.14, 0.72))
				draw_arc(pp, pr, 0.0, TAU, 30, Color(0.55, 0.56, 0.58, 0.35), 1.2)
	# crosshair / mining laser
	var target := _aim
	var from := Vector2(vp.x * 0.5, vp.y - 34.0)
	var impact := _mining_impact_point()
	var glow := clampf(_beam_glow, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_beam_pulse)
	# Idle targeting line stays faint; firing replaces it with a layered beam.
	draw_line(from, impact, Color(0.32, 0.85, 1.0, 0.18 + 0.22 * glow), 1.2)
	if glow > 0.01:
		var flare := glow * (0.70 + 0.30 * pulse)
		draw_line(from, impact, Color(0.18, 0.60, 1.0, 0.10 * glow), 14.0 * glow + 5.0)
		draw_line(from, impact, Color(0.35, 0.85, 1.0, 0.30 * glow), 6.0 * glow + 2.0)
		draw_line(from, impact, Color(0.88, 0.98, 1.0, 0.90 * glow), 1.4 + 1.6 * glow)
		# Muzzle bloom.
		draw_circle(from, 10.0 + 10.0 * glow, Color(0.30, 0.78, 1.0, 0.18 * glow))
		draw_arc(from, 13.0 + 9.0 * glow, 0.0, TAU, 28, Color(0.70, 0.95, 1.0, 0.80 * glow), 2.0)
		# Impact flare and rotating sparks, clamped to the rock surface.
		draw_circle(impact, 9.0 + 10.0 * glow + 9.0 * _impact_flash, Color(1.0, 0.72, 0.32, 0.16 * glow))
		draw_arc(impact, 15.0 + 10.0 * glow + 12.0 * _impact_flash, 0.0, TAU, 36,
			Color(1.0, 0.88, 0.55, 0.85 * flare), 2.0)
		for i in range(10):
			var ang := _beam_pulse * 0.8 + float(i) * TAU / 10.0
			var inner := 12.0 + 6.0 * sin(_beam_pulse * 1.7 + float(i))
			var outer := inner + 6.0 + 14.0 * glow * (0.35 + 0.65 * absf(sin(_beam_pulse * 2.1 + float(i))))
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(impact + dir * inner, impact + dir * outer, Color(1.0, 0.80, 0.45, 0.75 * glow), 1.6)
		if _extract_pulse > 0.01:
			draw_arc(impact, 18.0 + (1.0 - _extract_pulse) * 36.0, 0.0, TAU, 36,
				Color(1.0, 0.90, 0.50, _extract_pulse * 0.85), 2.2)
	# Crosshair reticle.
	draw_circle(target, 10.0, Color(0.32, 0.85, 1.0, 0.25))
	draw_arc(target, 13.0, 0.0, TAU, 28, Color(0.55, 0.95, 1.0, 0.95), 1.6)
	draw_line(target + Vector2(-20, 0), target + Vector2(-8, 0), Color(1, 1, 1, 0.8), 1.2)
	draw_line(target + Vector2(8, 0), target + Vector2(20, 0), Color(1, 1, 1, 0.8), 1.2)
	draw_line(target + Vector2(0, -20), target + Vector2(0, -8), Color(1, 1, 1, 0.8), 1.2)
	draw_line(target + Vector2(0, 8), target + Vector2(0, 20), Color(1, 1, 1, 0.8), 1.2)


func _sync_mining_drone_progress() -> void:
	var progress := clampf(_extract_acc, 0.0, 1.0)
	if Visuals.flight3d and main != null and main.flight3d != null \
			and main.flight3d.has_method("set_mining_drone_progress"):
		main.flight3d.set_mining_drone_progress(progress, _active_mining)


func drone_ring_progress(index: int = 0) -> float:
	## Normalised extraction cycle for the orbiting mining drones. Each drone
	## shows the shared beam cycle with a small per-drone phase offset so the
	## rings read as individual machines feeding the same hold.
	var base := clampf(_extract_acc, 0.0, 1.0)
	if not _active_mining or base <= 0.0001:
		return base
	var count := maxi(1, Game.mining_drone_count())
	var phase_offset := 0.0
	if count > 1:
		phase_offset = (float(index) / float(count)) * 0.35
	return clampf(fposmod(base + phase_offset, 1.0), 0.0, 1.0)


func _draw_drones(_vp: Vector2) -> void:
	var count := Game.mining_drone_count()
	if count <= 0:
		return
	var center := _asteroid_center()
	var radius := _asteroid_radius() + 34.0
	for i in range(count):
		var angle := _elapsed * 0.9 + TAU * float(i) / float(count)
		var drone := center + Vector2(cos(angle), sin(angle)) * radius
		var toward := (center - drone).normalized()
		var side := toward.orthogonal() * 4.0
		var forward := toward * 7.0
		# Extraction-cycle progress ring around each drone.
		var ring_radius := 17.0
		var progress := drone_ring_progress(i)
		draw_arc(drone, ring_radius, 0.0, TAU, 28, Color(0.16, 0.34, 0.44, 0.55), 2.2, true)
		if progress > 0.001:
			var ring_color := Color("#ffcf6b") if _active_volatile else Color("#4fd1ff")
			var sweep := TAU * progress
			draw_arc(drone, ring_radius, -PI * 0.5, -PI * 0.5 + sweep, 28,
				Color(ring_color.r, ring_color.g, ring_color.b, 0.95), 2.2, true)
			var end_dir := Vector2(cos(-PI * 0.5 + sweep), sin(-PI * 0.5 + sweep))
			draw_circle(drone + end_dir * ring_radius, 2.1, Color(1.0, 1.0, 1.0, 0.92))
		# Drone body and mining beam.
		draw_colored_polygon(PackedVector2Array([
			drone + forward, drone + side - toward * 3.0, drone - side - toward * 3.0,
		]), Color(0.35, 0.85, 1.0, 0.85))
		draw_line(drone - toward * 4.0, drone - toward * 10.0, Color(1.0, 0.72, 0.35, 0.6), 1.4)
		draw_line(drone, center + toward.orthogonal() * 10.0,
			Color(0.45, 0.92, 1.0, 0.16), 1.0)


func _draw_patch_list(vp: Vector2) -> void:
	var safe := Game.display_safe_insets(vp)
	var x := 24.0 + safe.x
	var y := 104.0 + safe.y
	var w := PANEL_W
	draw_rect(Rect2(x, y, w, 292), Color(0.02, 0.05, 0.08, 0.86))
	draw_rect(Rect2(x, y, w, 292), Color(0.18, 0.42, 0.55, 0.55), false, 1.0)
	draw_string(_font, Vector2(x + 14, y + 24), "ORE PATCHES", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffcf6b"))
	if asteroid == null or not is_instance_valid(asteroid):
		return
	if not asteroid.scanned:
		draw_string(_font, Vector2(x + 14, y + 52), "UNSCANNED", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ff9f43"))
		draw_string(_font, Vector2(x + 14, y + 76), "Press R to analyse composition.", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7f90a8"))
		draw_string(_font, Vector2(x + 14, y + 96), "Blind mining still extracts ore,", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7f90a8"))
		draw_string(_font, Vector2(x + 14, y + 114), "but volatile pockets are hidden.", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ff8a5c"))
		return
	var row_y := y + 52.0
	for patch_index in range(asteroid.patches.size()):
		var patch: Dictionary = asteroid.patches[patch_index]
		var remaining := int(ceil(float(patch.get("remaining", 0.0))))
		var total := maxf(1.0, float(patch.get("amount", 1.0)))
		var ore := String(patch.get("ore", "hematite"))
		var color := DB.item_color(ore)
		if patch_index == _hover_patch:
			draw_rect(Rect2(x + 6, row_y - 23, w - 12, 38),
				Color(color.r, color.g, color.b, 0.12), true)
			draw_rect(Rect2(x + 6, row_y - 23, w - 12, 38),
				Color(color.r, color.g, color.b, 0.62), false, 1.2)
		draw_circle(Vector2(x + 20, row_y - 5), 5.0, color if remaining > 0 else Color(0.25, 0.25, 0.25))
		draw_string(_font, Vector2(x + 34, row_y), DB.item_name(ore).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color("#e0e8f0") if remaining > 0 else Color("#5d6b78"))
		draw_string(_font, Vector2(x + 34, row_y + 14), "%d / %d" % [remaining, int(ceil(total))],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#7f90a8"))
		draw_rect(Rect2(x + 184, row_y - 12, 112, 7), Color(0.06, 0.10, 0.14, 0.9))
		draw_rect(Rect2(x + 184, row_y - 12, 112.0 * clampf(float(remaining) / total, 0.0, 1.0), 7), color)
		var volatile := not DB.item_volatile(ore).is_empty()
		if volatile:
			draw_string(_font, Vector2(x + w - 78, row_y), "VOLATILE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ff8a5c"))
		row_y += 44.0


func _draw_status(vp: Vector2) -> void:
	var safe := Game.display_safe_insets(vp)
	var cargo := "%d / %d" % [Game.cargo_capacity - Game.free_capacity(), Game.cargo_capacity]
	draw_string(_font, Vector2(24 + safe.x, vp.y - 96 - safe.w), "CARGO  %s" % cargo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7f90a8"))
	if Game.drone_count() > 0:
		draw_string(_font, Vector2(24 + safe.x, vp.y - 120 - safe.w),
			"DRONES  %d combat / %d mining" % [Game.combat_drone_count(), Game.mining_drone_count()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#4fd1ff"))
	draw_string(_font, Vector2(24 + safe.x, vp.y - 72 - safe.w),
		"MINE: hold SPACE / MINE  •  RMB drag: rotate  •  R: scan  •  ESC: leave",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7f90a8"))
	if asteroid != null and is_instance_valid(asteroid) and asteroid.instability > 0.0:
		var x := 24.0 + safe.x
		var y := vp.y - 172.0 - safe.w
		draw_rect(Rect2(x, y, 300, 14), Color(0.08, 0.08, 0.10, 0.95))
		var crack_color := Color("#ffcf6b").lerp(Color("#ff6b6b"),
			clampf(asteroid.instability / 0.75, 0.0, 1.0))
		draw_rect(Rect2(x, y, 300.0 * clampf(asteroid.instability, 0.0, 1.0), 14), crack_color)
		draw_string(_font, Vector2(x, y - 8),
			"STRUCTURAL INSTABILITY  %d%%  //  STONE CUT %d" % [
				int(round(asteroid.instability * 100.0)), int(asteroid.stone_mined)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Color("#ff6b6b") if asteroid.instability >= 0.75 else Color("#ffcf6b"))
	if asteroid != null and is_instance_valid(asteroid) and asteroid.instability >= 0.75:
		draw_string(_font, Vector2(vp.x * 0.5 - 220, 120), "!! COLLAPSE WARNING  //  STOP CUTTING STONE !!",
			HORIZONTAL_ALIGNMENT_CENTER, 440, 16, Color("#ff6b6b"))
	if asteroid != null and is_instance_valid(asteroid) and asteroid.has_volatile():
		var x := 24.0 + safe.x
		var y := vp.y - 148.0 - safe.w
		draw_rect(Rect2(x, y, 300, 14), Color(0.08, 0.08, 0.10, 0.95))
		var heat_color := Color("#6ee7a8").lerp(Color("#ff6b6b"), clampf(_heat, 0.0, 1.0))
		draw_rect(Rect2(x, y, 300.0 * clampf(_heat, 0.0, 1.0), 14), heat_color)
		draw_string(_font, Vector2(x, y - 8), "VOLATILE PRESSURE  //  RELEASE THE BEAM TO VENT",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffcf6b") if _heat < 0.75 else Color("#ff6b6b"))
	if _heat > 0.75:
		draw_string(_font, Vector2(vp.x * 0.5 - 180, 92), "!! OUTGASSING IMMINENT !!", HORIZONTAL_ALIGNMENT_CENTER, 360, 16, Color("#ff6b6b"))


func _draw_close(vp: Vector2) -> void:
	var r := _close_rect()
	draw_rect(r, Color(0.05, 0.09, 0.13, 0.92))
	draw_rect(r, Color(0.35, 0.65, 0.78, 0.7), false, 1.0)
	draw_string(_font, Vector2(r.position.x, r.position.y + 24), "LEAVE  ESC", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color("#cfe8f5"))
	if asteroid != null and is_instance_valid(asteroid) and not asteroid.scanned:
		var s := _scan_rect()
		draw_rect(s, Color(0.05, 0.09, 0.13, 0.92))
		draw_rect(s, Color(0.35, 0.65, 0.78, 0.7), false, 1.0)
		draw_string(_font, Vector2(s.position.x, s.position.y + 23), "SCAN  R", HORIZONTAL_ALIGNMENT_CENTER, s.size.x, 12, Color("#cfe8f5"))


func _draw_mine_button(vp: Vector2) -> void:
	var c := _mine_center()
	var glow := clampf(_beam_glow, 0.0, 1.0)
	var press := _press_flash
	var active := glow > 0.05
	var radius := 52.0 + 5.0 * press
	draw_circle(c, radius + 7.0, Color(0.03, 0.07, 0.11, 0.94))
	draw_circle(c, radius, Color(0.08, 0.22, 0.30, 0.65 + 0.25 * glow))
	draw_arc(c, radius, 0.0, TAU, 48, Color(0.35, 0.78, 1.0, 0.55 + 0.40 * glow), 2.0 + 1.0 * glow)
	if press > 0.01:
		draw_arc(c, radius + 10.0 + (1.0 - press) * 20.0, 0.0, TAU, 40,
			Color(0.60, 0.92, 1.0, 0.55 * press), 2.0)
	if active:
		draw_arc(c, radius + 8.0 + 6.0 * sin(_beam_pulse), 0.0, TAU, 40,
			Color(0.45, 0.90, 1.0, 0.28 * glow), 2.0)
		draw_arc(c, radius + 4.0, -PI * 0.5, -PI * 0.5 + TAU * glow, 40,
			Color(0.55, 0.95, 1.0, 0.90), 3.0)
	draw_string(_font, c + Vector2(-radius, 7.0), "MINE", HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0, 18, Color(1, 1, 1, 0.95))
	draw_string(_font, c + Vector2(-radius, radius + 18.0), "BEAM ACTIVE" if active else "HOLD",
		HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 10,
		Color(0.55, 0.95, 1.0, 0.95) if active else Color("#7f90a8"))


func _draw_implosion(vp: Vector2) -> void:
	var center := _asteroid_center()
	var p := clampf(_implode_t / 1.25, 0.0, 1.0)
	for i in range(4):
		var rr := _asteroid_radius() * (0.9 - p * 0.7) + float(i) * 18.0 * p
		draw_arc(center, maxf(2.0, rr), 0.0, TAU, 48, Color(1.0, 0.62, 0.25, (1.0 - p) * 0.9), 2.0)
	draw_string(_font, center + Vector2(-180, 8), "CORE COLLAPSE", HORIZONTAL_ALIGNMENT_CENTER, 360, 20,
		Color(1.0, 0.78, 0.45, 1.0 - p))
