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
const COLLISION_RADIUS := { "s": 22.0, "m": 29.0, "l": 40.0, "xl": 52.0 }
## Manual turning is geared down and ramped through angular inertia so keyboard
## input eases in and out instead of snapping to the old full rotation rate.
const TURN_RATE_SCALE := 0.52
const TURN_ACCEL_FACTOR := 2.2
const TURN_BRAKE_FACTOR := 2.8
const TURN_AUTO_GAIN := 2.4

var mining_target: Asteroid = null
var is_mining := false
var thrusting := false

var ship_id := "kestrel"
var ship_data: Dictionary = {}
var shape := "dart"
var visual := ""
var hull_color := Color("#dbe7f3")
var accent := Color("#4fd1ff")
var turn_rate := 3.2
var _turn_velocity := 0.0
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
var _engine_particles: CPUParticles2D
var engine_light: PointLight2D
var _impact_cooldown := 0.0


func configure(id: String) -> void:
	ship_id = id
	ship_data = DB.ship_data(id)
	shape = String(ship_data.get("shape", "dart"))
	visual = String(ship_data.get("visual", ""))
	hull_color = Color(String(ship_data.get("hull_color", "#dbe7f3")))
	accent = Color(String(ship_data.get("accent", "#4fd1ff")))
	var draw_scale := float(ship_data.get("scale", 1.0))
	scale = Vector2(draw_scale, draw_scale)
	turn_rate = float(ship_data.get("turn", 3.2))
	_turn_velocity = 0.0
	max_speed = float(ship_data.get("speed", 560.0))
	mining_rate = float(ship_data.get("mining", 9.0))
	thrust_power = 430.0 * (max_speed / 560.0)
	if _beam != null:
		_beam.default_color = Color(accent.r, accent.g, accent.b, 0.95)
	_push_view()


func _ready() -> void:
	add_to_group("ship")
	z_index = 5
	if ship_data.is_empty():
		configure(Game.current_ship)

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	var size_id := String(ship_data.get("size", "s"))
	circle.radius = float(COLLISION_RADIUS.get(size_id, 22.0))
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

	_ensure_view()
	_push_view()


func _physics_process(delta: float) -> void:
	_t += delta
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	if Game.ui_capture_text or Game.ui_menu_open:
		thrusting = false
		is_mining = false
		_turn_velocity = 0.0
		_beam.visible = false
		if _engine_particles != null:
			_engine_particles.emitting = false
		if engine_light != null:
			engine_light.enabled = false
		velocity *= maxf(0.0, 1.0 - DRAG * delta)
		move_and_slide()
		_push_view()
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
	var effective_turn := turn_rate * TURN_RATE_SCALE
	var turn_target := 0.0
	if auto:
		var to_target := auto_target - global_position
		if to_target.length_squared() > 0.0001:
			var angle_diff := wrapf(to_target.angle() - rotation, -PI, PI)
			turn_target = clampf(angle_diff * TURN_AUTO_GAIN, -effective_turn, effective_turn)
	else:
		var turn_in := Input.get_axis("turn_left", "turn_right")
		turn_target = turn_in * effective_turn
	_step_turn(turn_target, effective_turn, delta)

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
	if engine_light != null:
		engine_light.enabled = thrusting
		engine_light.position = Vector2(_engine_back() - 6.0, 0.0)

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
	_push_view()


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
	# Enter combat before applying damage so killing the final hostile can clear
	# the combat lock immediately instead of re-locking it after death.
	Game.enter_combat("weapon fire")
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


func _step_turn(target_velocity: float, effective_turn: float, delta: float) -> void:
	## Eases angular velocity toward `target_velocity`, with faster braking than
	## acceleration so releasing the key settles instead of snapping.
	var reversing := absf(_turn_velocity) > 0.001 \
		and signf(target_velocity) != signf(_turn_velocity)
	var slowing := reversing or (absf(_turn_velocity) > 0.001
		and absf(target_velocity) < absf(_turn_velocity))
	var factor := TURN_BRAKE_FACTOR if slowing else TURN_ACCEL_FACTOR
	var accel := maxf(0.01, effective_turn) * factor
	_turn_velocity = move_toward(_turn_velocity, target_velocity, accel * delta)
	rotation += _turn_velocity * delta


var _view: ShipView


func _ensure_view() -> void:
	if _view != null:
		return
	_view = ShipView.new()
	add_child(_view)


func visual_state() -> Dictionary:
	return {
		"ship_id": ship_id,
		"shape": shape,
		"visual": visual,
		"hull_color": hull_color,
		"accent": accent,
		"thrusting": thrusting,
		"shield": Game.shield,
		"shield_max": Game.shield_max,
		"shot_time": _shot_time,
		"shot_target": to_local(_shot_target),
		"shot_hit": _shot_hit,
		"shot_class": _shot_class,
		"projectiles": _projectile_visuals(),
		"t": _t,
	}


func _projectile_visuals() -> Array:
	var out: Array = []
	for p in _projectiles:
		out.append({
			"pos": to_local(p.get("pos", Vector2.ZERO)),
			"aim": to_local(p.get("aim", Vector2.ZERO)),
			"salvo": int(p.get("salvo", 1)),
		})
	return out


func _push_view() -> void:
	if _view == null:
		return
	_view.apply_state(visual_state())


func _engine_back() -> float:
	match visual:
		"scout":
			return -17.0
		"corvette":
			return -20.0
		"survey":
			return -23.0
		"destroyer":
			return -29.0
		"freighter":
			return -25.0
		"frigate":
			return -24.0
	match shape:
		"hauler":
			return -23.0
		"cruiser":
			return -29.0
		"drill", "arrow":
			return -19.0
		_:
			return -18.0

