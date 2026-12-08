extends CharacterBody2D
class_name Ship
## The player's mining vessel. Stats and silhouette come from data/ships.json,
## so buying a new hull changes how the ship flies and looks. Each hull is drawn
## as layered top-down spaceship art: wings, hull plates, cockpit, greebles and
## engine nozzles.

const DRAG := 0.5
const MINING_RANGE := 210.0
const SCAN_RANGE := 420.0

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
var thrust_power := 430.0
var max_speed := 560.0
var mining_rate := 9.0

var _beam: Line2D
var _mine_acc := 0.0
var _full_warn := 0.0
var _t := 0.0
var _fire_cd := 0.0
var _shot_target := Vector2.ZERO
var _shot_time := 0.0
var _shot_hit := true
var _engine_particles: CPUParticles2D
var engine_light: PointLight2D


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

	_ensure_view()
	_push_view()


func _physics_process(delta: float) -> void:
	_t += delta
	if Game.ui_capture_text or Game.ui_menu_open:
		thrusting = false
		is_mining = false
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
	var auto := Game.autopilot_enabled and Game.autopilot_available() \
		and mining_target != null and is_instance_valid(mining_target)
	var turn_in := Input.get_axis("turn_left", "turn_right")
	if auto:
		var to_target := mining_target.global_position - global_position
		rotation = lerp_angle(rotation, to_target.angle(), clampf(delta * 3.0, 0.0, 1.0))
	else:
		rotation += turn_in * turn_rate * delta

	var forward := Vector2.RIGHT.rotated(rotation)
	var engine := Game.engine_multiplier()
	var emergency := Game.emergency_ion_active()
	var thrust_scale := Game.emergency_ion_speed_fraction() if emergency else 1.0

	thrusting = Input.is_action_pressed("thrust")
	if auto:
		var reach := MINING_RANGE + mining_target.radius * mining_target.scale.x
		var dist := global_position.distance_to(mining_target.global_position)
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
	move_and_slide()

	_update_mining(delta)
	_update_weapons(delta)
	_push_view()


func _update_weapons(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_shot_time = maxf(0.0, _shot_time - delta)
	var parent := get_parent()
	if parent == null or not parent.has_method("nearest_hostile"):
		return
	var hostile = parent.nearest_hostile(Game.weapon_range())
	if hostile == null or not is_instance_valid(hostile):
		return
	if Input.is_action_pressed("fire") and _fire_cd <= 0.0:
		_fire_cd = Game.fire_interval()
		var dist := global_position.distance_to(hostile.global_position)
		var roll := Game.attack_roll(Game.targeting_accuracy(), float(hostile.speed), dist, Game.weapon_range())
		_shot_hit = bool(roll.get("hit", true))
		if _shot_hit:
			_shot_target = hostile.global_position
			hostile.take_damage(Game.weapon_damage() * float(roll.get("impact", 1.0)))
		else:
			_shot_target = hostile.global_position + Vector2(randf_range(-70.0, 70.0), randf_range(-70.0, 70.0))
		_shot_time = 0.10
		Game.enter_combat("weapon fire")
		if is_instance_valid(Audio):
			Audio.play("laser")


func _update_mining(delta: float) -> void:
	# Mining now happens inside the dedicated Mining View. Keep the world ship's
	# beam hidden; the mining view owns targeting and extraction.
	is_mining = false
	_beam.visible = false
	_full_warn = maxf(0.0, _full_warn - delta)
	if mining_target == null or not is_instance_valid(mining_target):
		mining_target = null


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
		"t": _t,
	}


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

