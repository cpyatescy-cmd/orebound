extends CharacterBody2D
class_name Ship
## The player's mining vessel. Stats and silhouette come from data/ships.json,
## so buying a new hull changes how the ship flies and looks. Each hull is drawn
## as layered top-down spaceship art: wings, hull plates, cockpit, greebles and
## engine nozzles.

const DRAG := 0.5
const MINING_RANGE := 210.0
const SCAN_RANGE := 420.0
const IMPACT_MIN_SPEED := 120.0

var mining_target: Asteroid = null
var is_mining := false
var thrusting := false

var ship_id := "kestrel"
var ship_data: Dictionary = {}
var shape := "dart"
var hull_color := Color("#dbe7f3")
var accent := Color("#4fd1ff")
var turn_rate := 3.2
var thrust_power := 430.0
var max_speed := 560.0
var mining_rate := 9.0

var _beam: Line2D
var _mine_acc := 0.0
var _full_warn := 0.0
var _t := 0.0
var _fire_cd := 0.0
var _drone_cd := 0.0
var _shot_target := Vector2.ZERO
var _shot_time := 0.0
var _shot_hit := true
var _shot_class := "gun"
var _projectiles: Array = []
var _font: Font
var _engine_particles: CPUParticles2D
var _impact_cooldown := 0.0


func configure(id: String) -> void:
	ship_id = id
	ship_data = DB.ship_data(id)
	shape = String(ship_data.get("shape", "dart"))
	hull_color = Color(String(ship_data.get("hull_color", "#dbe7f3")))
	accent = Color(String(ship_data.get("accent", "#4fd1ff")))
	var draw_scale := float(ship_data.get("scale", 1.0))
	scale = Vector2(draw_scale, draw_scale)
	turn_rate = float(ship_data.get("turn", 3.2))
	max_speed = float(ship_data.get("speed", 560.0))
	mining_rate = float(ship_data.get("mining", 9.0))
	thrust_power = 430.0 * (max_speed / 560.0)
	if _beam != null:
		_beam.default_color = Color(accent.r, accent.g, accent.b, 0.95)
	queue_redraw()


func _ready() -> void:
	add_to_group("ship")
	z_index = 5
	_font = ThemeDB.fallback_font
	if ship_data.is_empty():
		configure(Game.current_ship)

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 15.0 if shape in ["hauler", "cruiser"] else 12.5
	shape_node.shape = circle
	add_child(shape_node)

	_beam = Line2D.new()
	_beam.width = 3.0
	_beam.default_color = Color(accent.r, accent.g, accent.b, 0.95)
	_beam.visible = false
	_beam.z_index = -1
	add_child(_beam)

	_engine_particles = CPUParticles2D.new()
	_engine_particles.amount = 26
	_engine_particles.lifetime = 0.55
	_engine_particles.emitting = false
	_engine_particles.direction = Vector2.LEFT
	_engine_particles.spread = 18.0
	_engine_particles.gravity = Vector2.ZERO
	_engine_particles.initial_velocity_min = 24.0
	_engine_particles.initial_velocity_max = 90.0
	_engine_particles.scale_amount_min = 0.8
	_engine_particles.scale_amount_max = 2.4
	_engine_particles.color = Color(0.45, 0.78, 1.0, 0.7)
	_engine_particles.position = Vector2(-20, 0)
	_engine_particles.z_index = -1
	add_child(_engine_particles)

	queue_redraw()


func _physics_process(delta: float) -> void:
	_t += delta
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if Game.ui_capture_text or Game.ui_menu_open:
		thrusting = false
		is_mining = false
		_beam.visible = false
		if _engine_particles != null:
			_engine_particles.emitting = false
		velocity *= maxf(0.0, 1.0 - DRAG * delta)
		move_and_slide()
		queue_redraw()
		return
	if Input.is_action_just_pressed("autopilot"):
		Game.toggle_autopilot()
	var route_auto := Game.autopilot_enabled and Game.autopilot_available() \
		and Game.jump_route_active() and Game.autopilot_route_target_valid
	var auto := route_auto
	var auto_target := Game.autopilot_route_target
	if not auto and Game.autopilot_enabled and Game.autopilot_available() \
			and mining_target != null and is_instance_valid(mining_target):
		auto = true
		auto_target = mining_target.global_position
	var turn_in := Input.get_axis("turn_left", "turn_right")
	if auto:
		var to_target := auto_target - global_position
		rotation = lerp_angle(rotation, to_target.angle(), clampf(delta * 3.0, 0.0, 1.0))
	else:
		rotation += turn_in * turn_rate * delta

	var forward := Vector2.RIGHT.rotated(rotation)
	var engine := Game.engine_multiplier()
	var emergency := Game.emergency_ion_active()
	var thrust_scale := Game.emergency_ion_speed_fraction() if emergency else 1.0

	thrusting = Input.is_action_pressed("thrust")
	if auto:
		var reach := 170.0 if route_auto else MINING_RANGE + mining_target.radius * mining_target.scale.x
		var dist := global_position.distance_to(auto_target)
		thrusting = dist > reach + 70.0
		if dist < reach + 20.0 and velocity.length() > 40.0:
			velocity -= forward * 120.0 * delta
	if thrusting:
		velocity += forward * thrust_power * engine * thrust_scale * delta
		if not emergency:
			Game.consume_fuel(0.85 * Game.fuel_multiplier() * delta)
	if Input.is_action_pressed("brake"):
		velocity -= forward * (190.0 * maxf(0.7, thrust_power / 430.0)) * delta
	if _engine_particles != null:
		_engine_particles.emitting = thrusting
		_engine_particles.position = Vector2(_engine_back() - 5.0, 0)

	velocity *= maxf(0.0, 1.0 - DRAG * delta)
	var speed_cap := max_speed * engine * Game.speed_multiplier()
	if emergency:
		speed_cap *= Game.emergency_ion_speed_fraction()
	velocity = velocity.limit_length(speed_cap)
	var approach := velocity
	move_and_slide()
	_apply_asteroid_impact(approach)

	_update_mining(delta)
	_update_weapons(delta)
	queue_redraw()


func _apply_asteroid_impact(approach: Vector2) -> void:
	if _impact_cooldown > 0.0:
		return
	if approach.length() < IMPACT_MIN_SPEED:
		return
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)
		var body = collision.get_collider()
		if body == null or not is_instance_valid(body):
			continue
		if not (body.is_in_group("asteroids") or body.is_in_group("large_asteroids")):
			continue
		var normal_speed := absf(approach.dot(collision.get_normal()))
		var damage := impact_damage_for_speed(normal_speed)
		if damage <= 0.0:
			continue
		_impact_cooldown = 0.7
		Game.impact_damage(damage)
		Game.toast.emit("ASTEROID IMPACT  //  -%d" % int(ceil(damage)), Color("#ff8a5c"))
		if is_instance_valid(Audio):
			Audio.play("hit")
		return


static func impact_damage_for_speed(speed: float) -> float:
	## Impact damage scales with the speed driven into the rock.
	if speed <= IMPACT_MIN_SPEED:
		return 0.0
	return clampf((speed - IMPACT_MIN_SPEED) * 0.18, 0.0, 120.0)


func _update_weapons(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_drone_cd = maxf(0.0, _drone_cd - delta)
	_shot_time = maxf(0.0, _shot_time - delta)
	_update_projectiles(delta)
	var parent := get_parent()
	if parent == null or not parent.has_method("nearest_hostile"):
		return
	var range := Game.weapon_range()
	var hostile = parent.nearest_hostile(range)
	if hostile == null and parent.has_method("nearest_pvp_target"):
		hostile = parent.nearest_pvp_target(range)
	# Combat drones engage on their own; the fire trigger only adds direct fire.
	if hostile != null and is_instance_valid(hostile) and Game.combat_drone_count() > 0 and _drone_cd <= 0.0:
		_drone_cd = maxf(0.55, Game.fire_interval())
		_fire_weapon(hostile, true)
	if hostile == null or not is_instance_valid(hostile):
		return
	if Input.is_action_pressed("fire") and _fire_cd <= 0.0:
		_fire_cd = Game.fire_interval()
		_fire_weapon(hostile, false)


func _fire_weapon(hostile, autonomous: bool) -> void:
	var cls := Game.weapon_class()
	var dist := global_position.distance_to(hostile.global_position)
	var accuracy := Game.targeting_accuracy()
	match cls:
		"missile":
			accuracy += 0.08
		"plasma":
			accuracy -= 0.05
		"drone":
			accuracy += 0.10
	accuracy = clampf(accuracy, 0.20, 0.98)
	var target_speed := float(hostile.get("speed")) if hostile.get("speed") != null else 0.0
	var roll := Game.attack_roll(accuracy, target_speed, dist, Game.weapon_range())
	var hit := bool(roll.get("hit", true))
	var damage := Game.weapon_damage() * float(roll.get("impact", 1.0))
	if autonomous:
		damage *= 0.55
	_shot_class = cls
	_shot_hit = hit
	_shot_target = hostile.global_position
	if not hit:
		_shot_target += Vector2(randf_range(-70.0, 70.0), randf_range(-70.0, 70.0))
	match cls:
		"missile":
			_shot_time = 0.18
			_launch_missile(hostile, damage, hit)
		"plasma":
			_shot_time = 0.24
			if hit:
				hostile.take_damage(damage)
				_apply_splash(hostile.global_position, Game.weapon_splash(), damage, hostile)
		"drone":
			_shot_time = 0.16
			if hit:
				hostile.take_damage(damage)
		_:
			_shot_time = 0.10
			if hit:
				hostile.take_damage(damage)
	Game.enter_combat("weapon fire")
	if is_instance_valid(Audio):
		var sound := "pulse"
		match cls:
			"missile":
				sound = "missile"
			"plasma":
				sound = "plasma"
			"drone":
				sound = "drone"
		Audio.play_at(sound, global_position, 900.0)
		if hit:
			Audio.play_at("hit", hostile.global_position, 750.0)


func _launch_missile(hostile, damage: float, hit: bool) -> void:
	_projectiles.append({
		"pos": global_position + Vector2(16, 0).rotated(rotation),
		"aim": hostile.global_position,
		"target": hostile,
		"damage": damage,
		"hit": hit,
		"speed": Game.weapon_projectile_speed(),
		"life": 3.0,
		"salvo": Game.weapon_salvo(),
	})


func _update_projectiles(delta: float) -> void:
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		p["life"] = float(p["life"]) - delta
		var target = p.get("target")
		var aim: Vector2 = p.get("aim", Vector2.ZERO)
		if target != null and is_instance_valid(target):
			aim = target.global_position
			p["aim"] = aim
		var pos: Vector2 = p.get("pos", Vector2.ZERO)
		var step := float(p.get("speed", 800.0)) * delta
		if pos.distance_to(aim) <= step:
			pos = aim
			p["pos"] = pos
			if bool(p.get("hit", false)) and target != null and is_instance_valid(target):
				target.take_damage(float(p.get("damage", 0.0)))
				_apply_splash(pos, Game.weapon_splash() * 0.5, float(p.get("damage", 0.0)) * 0.35, target)
				if is_instance_valid(Audio):
					Audio.play_at("hit", pos, 750.0)
			_projectiles.remove_at(i)
		elif float(p.get("life", 0.0)) <= 0.0:
			_projectiles.remove_at(i)
		else:
			p["pos"] = pos.move_toward(aim, step)


func _apply_splash(point: Vector2, radius: float, damage: float, exclude) -> void:
	if radius <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("hostiles"):
		if node == exclude or not is_instance_valid(node):
			continue
		if node.global_position.distance_to(point) > radius:
			continue
		node.take_damage(damage * 0.45)


func _update_mining(delta: float) -> void:
	# Mining now happens inside the dedicated Mining View. Keep the world ship's
	# beam hidden; the mining view owns targeting and extraction.
	is_mining = false
	_beam.visible = false
	_full_warn = maxf(0.0, _full_warn - delta)
	if mining_target == null or not is_instance_valid(mining_target):
		mining_target = null


# ------------------------------------------------------------------ models

func _draw() -> void:
	_draw_engine_aura()
	_draw_shield()
	_draw_shadow()
	_draw_wings()
	_draw_main_hull()
	_draw_panels()
	_draw_panel_seams()
	_draw_greebles()
	_draw_cockpit()
	_draw_engines()
	_draw_hardpoints()
	_draw_nav_lights()
	_draw_beam_sparks()
	_draw_weapon()
	_draw_projectiles()


func _draw_engine_aura() -> void:
	if not thrusting:
		return
	var back := _engine_back()
	for n in _engine_layout():
		var y := float(n.y)
		draw_circle(Vector2(back - 5.0, y), 9.0 + randf() * 3.0, Color(accent.r, accent.g, accent.b, 0.12))
		draw_circle(Vector2(back - 6.0, y), 4.0 + randf() * 2.0, Color(1.0, 0.62, 0.24, 0.22))


func _engine_back() -> float:
	match shape:
		"hauler":
			return -23.0
		"cruiser":
			return -29.0
		"drill", "arrow":
			return -19.0
		_:
			return -18.0


func _draw_panel_seams() -> void:
	var seam := hull_color.darkened(0.38)
	var lit := hull_color.lightened(0.14)
	match shape:
		"cruiser":
			for x in [-22.0, -12.0, -2.0, 8.0, 18.0]:
				draw_line(Vector2(x, -11.0), Vector2(x, 11.0), Color(seam.r, seam.g, seam.b, 0.75), 0.8)
			draw_line(Vector2(2, 0), Vector2(30, 0), Color(lit.r, lit.g, lit.b, 0.8), 1.1)
			draw_line(Vector2(-18, -7), Vector2(10, -7), Color(seam.r, seam.g, seam.b, 0.55), 0.7)
			draw_line(Vector2(-18, 7), Vector2(10, 7), Color(seam.r, seam.g, seam.b, 0.55), 0.7)
		"hauler":
			for x in [-18.0, -8.0, 2.0, 12.0]:
				draw_line(Vector2(x, -9.0), Vector2(x, 9.0), Color(seam.r, seam.g, seam.b, 0.7), 0.8)
			draw_line(Vector2(-20, 0), Vector2(18, 0), Color(lit.r, lit.g, lit.b, 0.55), 1.0)
		"drill":
			for x in [-14.0, -6.0, 2.0, 10.0]:
				draw_line(Vector2(x, -10.0), Vector2(x, 10.0), Color(seam.r, seam.g, seam.b, 0.6), 0.7)
			draw_line(Vector2(0, -10), Vector2(0, 10), Color(lit.r, lit.g, lit.b, 0.5), 0.9)
		"arrow":
			draw_line(Vector2(-14, 0), Vector2(25, 0), Color(lit.r, lit.g, lit.b, 0.7), 1.0)
			draw_line(Vector2(2, -4), Vector2(2, 4), Color(seam.r, seam.g, seam.b, 0.6), 0.8)
		_:
			draw_line(Vector2(-12, 0), Vector2(20, 0), Color(lit.r, lit.g, lit.b, 0.6), 0.9)
			draw_line(Vector2(2, -5), Vector2(2, 5), Color(seam.r, seam.g, seam.b, 0.55), 0.7)


func _draw_greebles() -> void:
	var light := hull_color.lightened(0.16)
	var dark := hull_color.darkened(0.42)
	var pts := [
		Vector2(-9, -4), Vector2(-4, -6), Vector2(3, -7), Vector2(8, -3),
		Vector2(-9, 4), Vector2(-4, 6), Vector2(3, 7), Vector2(8, 3),
	]
	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		var s := 1.2 + float(i % 3) * 0.5
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), light if i % 2 == 0 else dark)
	if shape == "cruiser":
		for y in [-9.0, 9.0]:
			draw_circle(Vector2(-16, y), 2.6, dark)
			draw_circle(Vector2(-16, y), 1.0, accent)
			draw_line(Vector2(-24, y), Vector2(-20, y), light, 0.8)
	elif shape == "hauler":
		for i in range(3):
			draw_circle(Vector2(-8 + i * 5, 12), 1.2, Color("#ffcf6b"))
	elif shape == "drill":
		for i in range(2):
			draw_circle(Vector2(-12 + i * 8, -13), 1.2, Color("#ffcf6b"))
	# sensor domes
	draw_circle(Vector2(8, -4), 1.8, dark)
	draw_circle(Vector2(8, -4), 0.8, accent)


func _draw_hardpoints() -> void:
	var mount := hull_color.darkened(0.58)
	match shape:
		"cruiser":
			for y in [-11.0, 11.0]:
				draw_rect(Rect2(Vector2(-4, y - 1.7), Vector2(10, 3.4)), mount)
				draw_line(Vector2(6, y), Vector2(15, y), Color("#ffcf6b"), 1.2)
		"arrow":
			for y in [-7.0, 7.0]:
				draw_circle(Vector2(5, y), 2.0, mount)
				draw_circle(Vector2(5, y), 0.8, Color("#ff8a5c"))
		_:
			for y in [-4.0, 4.0]:
				draw_rect(Rect2(Vector2(2, y - 1.2), Vector2(6, 2.4)), mount)


func _draw_shield() -> void:
	if Game.shield_max <= 0.0 or Game.shield <= 0.0:
		return
	var frac := clampf(Game.shield / Game.shield_max, 0.0, 1.0)
	var col := Color(0.31, 0.82, 1.0, 0.14 + 0.18 * frac)
	draw_circle(Vector2.ZERO, 26.0, col)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(0.31, 0.82, 1.0, 0.55), 1.2)


func _draw_weapon() -> void:
	if _shot_time <= 0.0:
		return
	var end := to_local(_shot_target)
	var color := Color(1.0, 0.78, 0.4, 0.9)
	var width := 2.4
	match _shot_class:
		"missile":
			color = Color(1.0, 0.62, 0.30, 0.85)
			width = 1.8
		"plasma":
			color = Color(0.55, 1.0, 0.72, 0.92)
			width = 3.4
		"drone":
			color = Color(0.45, 0.92, 1.0, 0.85)
			width = 1.6
	if _shot_hit:
		draw_line(Vector2(16, 0), end, color, width)
		draw_circle(end, 3.2 if _shot_class != "plasma" else 5.0,
			Color(color.r, color.g, color.b, 0.95))
		if _shot_class == "drone":
			for i in range(3):
				var offset := Vector2(cos(_t * 6.0 + float(i) * TAU / 3.0),
					sin(_t * 6.0 + float(i) * TAU / 3.0)) * 7.0
				draw_circle(to_local(_shot_target) + offset, 1.4, color)
	else:
		draw_line(Vector2(16, 0), end, Color(0.7, 0.8, 0.9, 0.35), 1.4)
		draw_line(end + Vector2(-7, -7), end + Vector2(7, 7), Color(1.0, 0.45, 0.40, 0.8), 1.4)
		draw_line(end + Vector2(-7, 7), end + Vector2(7, -7), Color(1.0, 0.45, 0.40, 0.8), 1.4)
		if _font != null:
			draw_string(_font, end + Vector2(-16, -12), "MISS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
				Color(1.0, 0.55, 0.55, 0.9))


func _draw_projectiles() -> void:
	if _projectiles.is_empty():
		return
	for p in _projectiles:
		var pos: Vector2 = p.get("pos", Vector2.ZERO)
		var aim: Vector2 = p.get("aim", pos)
		var dir := (aim - pos).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		var salvo := int(p.get("salvo", 1))
		for i in range(salvo):
			var side := dir.orthogonal() * (float(i) - float(salvo - 1) * 0.5) * 4.0
			var from := to_local(pos + side - dir * 9.0)
			var to := to_local(pos + side)
			draw_line(from, to, Color(1.0, 0.70, 0.35, 0.9), 2.0)
			draw_circle(to, 1.8, Color(1.0, 0.86, 0.55, 0.95))


func _hull_points() -> PackedVector2Array:
	match shape:
		"drill":
			return PackedVector2Array([
				Vector2(22, 0), Vector2(20, -7), Vector2(12, -11),
				Vector2(-8, -12), Vector2(-17, -9), Vector2(-20, -4),
				Vector2(-20, 4), Vector2(-17, 9), Vector2(-8, 12),
				Vector2(12, 11), Vector2(20, 7),
			])
		"hauler":
			return PackedVector2Array([
				Vector2(24, 0), Vector2(22, -6), Vector2(17, -9),
				Vector2(10, -10), Vector2(-14, -12), Vector2(-22, -8),
				Vector2(-24, -3), Vector2(-24, 3), Vector2(-22, 8),
				Vector2(-14, 12), Vector2(10, 10), Vector2(17, 9),
				Vector2(22, 6),
			])
		"arrow":
			return PackedVector2Array([
				Vector2(31, 0), Vector2(16, -3), Vector2(8, -5),
				Vector2(0, -5), Vector2(-9, -6), Vector2(-18, -9),
				Vector2(-21, -4), Vector2(-14, 0), Vector2(-21, 4),
				Vector2(-18, 9), Vector2(-9, 6), Vector2(0, 5),
				Vector2(8, 5), Vector2(16, 3),
			])
		"cruiser":
			return PackedVector2Array([
				Vector2(33, 0), Vector2(27, -5), Vector2(18, -8),
				Vector2(8, -10), Vector2(0, -11), Vector2(-12, -13),
				Vector2(-22, -11), Vector2(-28, -7), Vector2(-31, -3),
				Vector2(-26, 0), Vector2(-31, 3), Vector2(-28, 7),
				Vector2(-22, 11), Vector2(-12, 13), Vector2(0, 11),
				Vector2(8, 10), Vector2(18, 8), Vector2(27, 5),
			])
		_:
			return PackedVector2Array([
				Vector2(26, 0), Vector2(15, -4), Vector2(7, -6),
				Vector2(1, -6.5), Vector2(-6, -7), Vector2(-14, -5),
				Vector2(-18, -2), Vector2(-18, 2), Vector2(-14, 5),
				Vector2(-6, 7), Vector2(1, 6.5), Vector2(7, 6),
				Vector2(15, 4),
			])


func _draw_shadow() -> void:
	var pts := _hull_points()
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(-1.8, 2.4))
	draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.45))


func _draw_wings() -> void:
	var wing := hull_color.darkened(0.30)
	var wing_edge := accent.darkened(0.35)
	match shape:
		"drill":
			_draw_mirrored(PackedVector2Array([
				Vector2(5, -9), Vector2(-5, -20), Vector2(-17, -19), Vector2(-14, -9),
			]), wing, wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(-11, -9), Vector2(-18, -15), Vector2(-21, -13), Vector2(-16, -7),
			]), hull_color.darkened(0.45), wing_edge, 1.0)
		"hauler":
			_draw_mirrored(PackedVector2Array([
				Vector2(1, -9), Vector2(-4, -19), Vector2(-14, -21), Vector2(-18, -17), Vector2(-10, -9),
			]), wing, wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(12, -8), Vector2(8, -15), Vector2(2, -15), Vector2(4, -8),
			]), hull_color.darkened(0.42), wing_edge, 1.0)
		"arrow":
			_draw_mirrored(PackedVector2Array([
				Vector2(7, -4), Vector2(-1, -17), Vector2(-12, -24), Vector2(-15, -21), Vector2(-8, -4),
			]), wing, wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(-15, -5), Vector2(-26, -14), Vector2(-29, -11), Vector2(-19, -3),
			]), hull_color.darkened(0.45), wing_edge, 1.0)
		"cruiser":
			_draw_mirrored(PackedVector2Array([
				Vector2(9, -8), Vector2(1, -20), Vector2(-12, -24), Vector2(-23, -21), Vector2(-24, -13), Vector2(-13, -8),
			]), wing, wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(-21, -9), Vector2(-30, -17), Vector2(-34, -14), Vector2(-27, -5),
			]), hull_color.darkened(0.45), wing_edge, 1.0)
		_:
			_draw_mirrored(PackedVector2Array([
				Vector2(6, -5), Vector2(0, -16), Vector2(-9, -22), Vector2(-15, -20), Vector2(-11, -7), Vector2(-5, -5),
			]), wing, wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(-11, -6), Vector2(-20, -15), Vector2(-24, -13), Vector2(-17, -4),
			]), hull_color.darkened(0.45), wing_edge, 1.0)
			_draw_mirrored(PackedVector2Array([
				Vector2(14, -3), Vector2(19, -9), Vector2(22, -8), Vector2(18, -2),
			]), hull_color.darkened(0.18), wing_edge, 0.8)


func _draw_main_hull() -> void:
	var pts := _hull_points()

	var under := PackedVector2Array()
	for p in pts:
		under.append(p + Vector2(-1.2, 1.8))
	draw_colored_polygon(under, hull_color.darkened(0.55))

	draw_colored_polygon(pts, hull_color.darkened(0.10))

	# lit upper plate catches the star
	var upper := PackedVector2Array()
	for p in pts:
		upper.append(Vector2(p.x, p.y * 0.58))
	draw_colored_polygon(upper, hull_color.lightened(0.04))

	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, accent, 1.8, true)


func _draw_panels() -> void:
	match shape:
		"drill":
			# drill cone and carbide teeth
			draw_colored_polygon(PackedVector2Array([
				Vector2(21, -5.5), Vector2(33, 0), Vector2(21, 5.5),
			]), hull_color.lightened(0.18))
			draw_polyline(PackedVector2Array([
				Vector2(21, -5.5), Vector2(33, 0), Vector2(21, 5.5), Vector2(21, -5.5),
			]), accent.darkened(0.25), 1.3, true)
			for i in range(3):
				var x := 23.0 + float(i) * 2.8
				draw_line(Vector2(x, -3.4 + float(i) * 0.5), Vector2(x, 3.4 - float(i) * 0.5),
					accent.lightened(0.12), 1.0)
			# cargo pods and struts
			draw_rect(Rect2(Vector2(-13, -10), Vector2(9, 5)), hull_color.darkened(0.35))
			draw_rect(Rect2(Vector2(-13, 5), Vector2(9, 5)), hull_color.darkened(0.35))
			draw_line(Vector2(-2, -11), Vector2(7, -11), accent, 1.1)
			draw_line(Vector2(-2, 11), Vector2(7, 11), accent, 1.1)
			draw_rect(Rect2(Vector2(-6, -7), Vector2(4, 14)), accent.darkened(0.45), false, 1.0)
			draw_line(Vector2(-17, -6), Vector2(-17, 6), Color("#ffcf6b"), 2.0)
		"hauler":
			# stacked container pods
			for i in range(3):
				var x := -15.0 + float(i) * 10.0
				var r := Rect2(Vector2(x, -9.0), Vector2(8.5, 18.0))
				draw_rect(r, hull_color.darkened(0.28))
				draw_rect(r, accent.darkened(0.42), false, 1.1)
				draw_line(Vector2(x + 1.5, -5), Vector2(x + 7.0, -5), accent, 0.9)
				draw_line(Vector2(x + 1.5, 5), Vector2(x + 7.0, 5), accent, 0.9)
			draw_line(Vector2(12, -10), Vector2(12, 10), hull_color.lightened(0.24), 1.8)
			# loading crane arm
			draw_line(Vector2(4, -10), Vector2(6, -17), accent.darkened(0.2), 1.4)
			draw_line(Vector2(6, -17), Vector2(14, -17), accent, 1.4)
			draw_circle(Vector2(4, -10), 1.4, accent.lightened(0.2))
			# docking clamps
			draw_rect(Rect2(Vector2(-23, -4), Vector2(3, 8)), hull_color.darkened(0.45))
		"arrow":
			# blade spine and weapon rails
			draw_line(Vector2(27, 0), Vector2(2, 0), accent.darkened(0.10), 1.3)
			draw_line(Vector2(8, -4), Vector2(-9, -5), hull_color.lightened(0.30), 1.0)
			draw_line(Vector2(8, 4), Vector2(-9, 5), hull_color.lightened(0.30), 1.0)
			for y in [-1.0, 1.0]:
				draw_rect(Rect2(Vector2(3, y * 7.0 - 1), Vector2(13, 2)), hull_color.darkened(0.4))
				draw_circle(Vector2(17, y * 7.0), 1.2, Color("#ff8a5c"))
			draw_line(Vector2(-8, -4), Vector2(-14, 0), accent, 1.0)
			draw_line(Vector2(-8, 4), Vector2(-14, 0), accent, 1.0)
		"cruiser":
			# layered armour and command bridge
			draw_rect(Rect2(Vector2(2, -5), Vector2(12, 10)), hull_color.lightened(0.20))
			draw_rect(Rect2(Vector2(3, -4), Vector2(10, 8)), accent.darkened(0.45), false, 1.0)
			draw_line(Vector2(14, -7), Vector2(-18, -9), accent.darkened(0.15), 1.2)
			draw_line(Vector2(14, 7), Vector2(-18, 9), accent.darkened(0.15), 1.2)
			draw_line(Vector2(-6, -12), Vector2(-6, 12), hull_color.darkened(0.35), 1.0)
			draw_line(Vector2(18, -7), Vector2(18, 7), hull_color.lightened(0.25), 1.4)
			for y in [-8.0, 8.0]:
				draw_rect(Rect2(Vector2(-10, y - 2.2), Vector2(13, 4.4)), hull_color.darkened(0.38))
				draw_rect(Rect2(Vector2(-2, y - 2.2), Vector2(5, 4.4)), hull_color.darkened(0.15))
				draw_circle(Vector2(4, y), 1.5, Color("#ffcf6b"))
			# running-light strips
			draw_line(Vector2(24, -4.5), Vector2(28, -3.5), Color("#6ee7a8"), 1.2)
			draw_line(Vector2(24, 4.5), Vector2(28, 3.5), Color("#ff6b6b"), 1.2)
			# twin forward mandibles, mothership-style
			for side in [-1.0, 1.0]:
				var s := float(side)
				var prong := PackedVector2Array([
					Vector2(18, s * 7), Vector2(43, s * 5), Vector2(46, s * 14),
					Vector2(23, s * 13),
				])
				draw_colored_polygon(prong, hull_color.darkened(0.26))
				var loop := prong.duplicate()
				loop.append(prong[0])
				draw_polyline(loop, accent.darkened(0.18), 1.3)
				draw_line(Vector2(24, s * 9), Vector2(42, s * 8), hull_color.lightened(0.20), 1.0)
				draw_circle(Vector2(43, s * 6), 1.4, Color("#ffcf6b"))
				draw_line(Vector2(30, s * 12), Vector2(38, s * 12), accent, 1.0)
			# forward spinal cannon
			draw_rect(Rect2(Vector2(30, -1.6), Vector2(18, 3.2)), hull_color.darkened(0.52))
			draw_line(Vector2(47, 0), Vector2(51, 0), Color("#ffcf6b"), 1.7)
		_:
			# interceptor spine, canards and intake stripes
			draw_line(Vector2(21, 0), Vector2(-11, 0), accent.darkened(0.15), 1.0)
			draw_line(Vector2(16, -4), Vector2(9, -4), hull_color.lightened(0.30), 0.9)
			draw_line(Vector2(16, 4), Vector2(9, 4), hull_color.lightened(0.30), 0.9)
			for y in [-1.0, 1.0]:
				draw_line(Vector2(5, y * 4.2), Vector2(-10, y * 4.8), accent.darkened(0.25), 1.0)
				draw_circle(Vector2(-5, y * 5.2), 1.0, accent)
			draw_rect(Rect2(Vector2(-8, -5.5), Vector2(9, 11)), hull_color.darkened(0.18), false, 1.0)


func _draw_cockpit() -> void:
	var cx := 13.0
	var r := 3.2
	match shape:
		"drill":
			cx = 14.0
			r = 3.6
		"hauler":
			cx = 15.5
			r = 3.4
		"arrow":
			cx = 18.0
			r = 2.8
		"cruiser":
			cx = 20.0
			r = 3.6
	draw_circle(Vector2(cx, 0), r + 1.0, hull_color.darkened(0.45))
	draw_circle(Vector2(cx, 0), r, accent.darkened(0.15))
	draw_circle(Vector2(cx + 0.8, -0.9), r * 0.38, Color(1, 1, 1, 0.92))
	draw_arc(Vector2(cx, 0), r + 0.8, -2.5, -0.6, 8, Color(1, 1, 1, 0.35), 1.0)


func _engine_layout() -> Array:
	match shape:
		"hauler":
			return [Vector2(-23, -6), Vector2(-23, -2), Vector2(-23, 2), Vector2(-23, 6)]
		"cruiser":
			return [Vector2(-29, -8), Vector2(-29, -3), Vector2(-29, 3), Vector2(-29, 8)]
		"drill":
			return [Vector2(-19, -4), Vector2(-19, 4)]
		"arrow":
			return [Vector2(-19, -5), Vector2(-19, 5)]
		_:
			return [Vector2(-18, -3), Vector2(-18, 3)]


func _draw_engines() -> void:
	var nozzles := _engine_layout()
	var back := -18.0
	if shape in ["hauler"]:
		back = -23.0
	elif shape in ["cruiser"]:
		back = -29.0
	elif shape in ["drill", "arrow"]:
		back = -19.0

	draw_rect(Rect2(Vector2(back - 2.5, -7), Vector2(5, 14)), hull_color.darkened(0.55))
	for n in nozzles:
		var y := float(n.y)
		draw_rect(Rect2(Vector2(back - 4.0, y - 2.4), Vector2(4.5, 4.8)), hull_color.darkened(0.72))
		draw_circle(Vector2(back - 3.6, y), 1.4, Color(accent.r, accent.g, accent.b, 0.55))
		if thrusting:
			var flicker := 9.0 + randf() * 9.0
			if shape in ["hauler", "cruiser"]:
				flicker *= 1.2
			var flame := PackedVector2Array([
				Vector2(back - 4.0, y - 2.6),
				Vector2(back - 4.0 - flicker, y),
				Vector2(back - 4.0, y + 2.6),
			])
			draw_colored_polygon(flame, Color(1.0, 0.58, 0.20, 0.82))
			draw_colored_polygon(PackedVector2Array([
				Vector2(back - 4.0, y - 1.2),
				Vector2(back - 4.0 - flicker * 0.52, y),
				Vector2(back - 4.0, y + 1.2),
			]), Color(1.0, 0.96, 0.75, 0.95))


func _draw_nav_lights() -> void:
	var port := Vector2(2, -7)
	var starboard := Vector2(2, 7)
	if shape == "hauler":
		port = Vector2(2, -11)
		starboard = Vector2(2, 11)
	elif shape == "cruiser":
		port = Vector2(1, -12)
		starboard = Vector2(1, 12)
	draw_circle(port, 1.3, Color("#6ee7a8"))
	draw_circle(starboard, 1.3, Color("#ff6b6b"))
	draw_circle(port, 2.6, Color(0.43, 0.9, 0.65, 0.18))
	draw_circle(starboard, 2.6, Color(1.0, 0.42, 0.42, 0.18))


func _draw_mirrored(points: PackedVector2Array, fill: Color, line: Color, width: float) -> void:
	draw_colored_polygon(points, fill)
	var mirror := PackedVector2Array()
	for p in points:
		mirror.append(Vector2(p.x, -p.y))
	draw_colored_polygon(mirror, fill)
	if width > 0.0 and line.a > 0.0:
		var loop := points.duplicate()
		loop.append(points[0])
		draw_polyline(loop, line, width, true)
		var loop2 := mirror.duplicate()
		loop2.append(mirror[0])
		draw_polyline(loop2, line, width, true)


func _draw_beam_sparks() -> void:
	if is_mining and _beam != null and _beam.visible and _beam.points.size() == 2:
		var hit := _beam.points[1]
		for i in range(3):
			var p := hit + Vector2(randf_range(-9, 9), randf_range(-9, 9))
			draw_circle(p, randf_range(1.0, 2.6), Color(accent.r, accent.g, accent.b, 0.9))
