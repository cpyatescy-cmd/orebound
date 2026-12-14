extends Node2D
## A lightweight faction ship that lives in the system: miners cut rocks,
## traders buy and sell commodities, and fabricators turn stock into components.
## Their actions feed the same supply/demand model as the player's trades.

const SPEED := 145.0

var main
var faction_id := "concord"
var role := "miner"
var system_id := "sol"
var color := Color("#4fd1ff")
var _base_color := Color("#4fd1ff")
var display_name := "Faction Ship"
var state := "seek"
var timer := 0.0
var cargo: Dictionary = {}
var cargo_total := 0
var capacity := 14
var target = null
var hp := 40.0
var hp_max := 40.0
var _flash := 0.0

var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _beam := false
var _orbit_target := Vector2.ZERO
var _tag: Label
var _fab_recipe := "hull_plate"


func configure(p_main, p_faction: String, p_role: String, p_system: String) -> void:
	main = p_main
	faction_id = p_faction
	role = p_role
	system_id = p_system
	color = DB.faction_color(faction_id)
	display_name = "%s %s" % [
		String(DB.faction_data(faction_id).get("short", faction_id.to_upper())).capitalize(),
		role.capitalize(),
	]
	_rng.seed = hash("%s:%s:%s" % [p_system, p_faction, p_role])
	capacity = _rng.randi_range(10, 20)
	hp_max = 36.0 + float(capacity)
	hp = hp_max
	if role == "fabricator":
		timer = _rng.randf_range(3.0, 7.0)
	elif role == "trader":
		timer = _rng.randf_range(2.0, 6.0)
	else:
		state = "seek"
	var npc_tint := String(DB.balance.get("npc_ship_color", ""))
	_base_color = color
	if not npc_tint.is_empty():
		color = Color(npc_tint)


func set_npc_color(npc_color: Color) -> void:
	color = npc_color
	if _tag != null and is_instance_valid(_tag):
		_tag.add_theme_color_override("font_color", color)
	queue_redraw()


func reset_npc_color() -> void:
	set_npc_color(_base_color)


func _ready() -> void:
	add_to_group("npc_ships")
	_tag = Label.new()
	_tag.text = display_name.to_upper()
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.position = Vector2(-70, -36)
	_tag.size = Vector2(140, 16)
	_tag.add_theme_font_size_override("font_size", 9)
	_tag.add_theme_color_override("font_color", color)
	_tag.add_theme_constant_override("outline_size", 3)
	_tag.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tag)


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	if main == null:
		return
	if role == "miner":
		_mine_ai(delta)
	elif role == "trader":
		_trade_ai(delta)
	else:
		_fabricate_ai(delta)
	if _tag != null and is_instance_valid(_tag):
		_tag.position = Vector2(-70, -36).rotated(-rotation)
		_tag.rotation = -rotation
	queue_redraw()


func _station_pos() -> Vector2:
	if main != null and main.has_method("hub_station"):
		var hub = main.hub_station()
		if hub != null and is_instance_valid(hub):
			return hub.global_position
	return Vector2.ZERO


func _move_to(point: Vector2, delta: float, arrive: float = 28.0) -> bool:
	var wobble := Vector2(cos(_t * 0.65 + float(get_instance_id() % 17)),
		sin(_t * 0.51 + float(get_instance_id() % 11))) * 22.0
	var to := point + wobble - global_position
	var dist := to.length()
	if dist <= arrive:
		return true
	var step := minf(SPEED * delta, dist)
	var avoid := _separation()
	if avoid.length_squared() > 0.0001:
		global_position += (to.normalized() + avoid).normalized() * step
	else:
		global_position += to / dist * step
	rotation = lerp_angle(rotation, to.angle(), clampf(delta * 3.0, 0.0, 1.0))
	return false


func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("npc_ships"):
		if other == self or not is_instance_valid(other):
			continue
		var diff: Vector2 = global_position - other.global_position
		var distance := diff.length()
		if distance > 0.001 and distance < 95.0:
			push += diff.normalized() * ((95.0 - distance) / 95.0)
	return push.limit_length(1.2)


func _orbit_point() -> Vector2:
	if _orbit_target == Vector2.ZERO or global_position.distance_to(_orbit_target) < 36.0:
		var a := _t * 0.22 + float(_rng.randi() % 7)
		_orbit_target = _station_pos() + Vector2(cos(a), sin(a)) * _rng.randf_range(170.0, 310.0)
	return _orbit_target


func _pick_asteroid():
	if main == null:
		return null
	var candidates: Array = []
	for a in main.asteroids:
		if is_instance_valid(a) and a.richness > 0:
			candidates.append(a)
	if candidates.is_empty():
		return null
	candidates.sort_custom(func(a, b):
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	var pick := mini(candidates.size() - 1, _rng.randi_range(0, 3))
	return candidates[pick]


func _mine_ai(delta: float) -> void:
	match state:
		"seek":
			_beam = false
			target = _pick_asteroid()
			if target == null:
				_move_to(_orbit_point(), delta)
			else:
				state = "travel"
		"travel":
			if target == null or not is_instance_valid(target) or target.richness <= 0:
				state = "seek"
				return
			if _move_to(target.global_position, delta, target.radius * 0.9 + 64.0):
				state = "mine"
				timer = 0.0
		"mine":
			if target == null or not is_instance_valid(target) or target.richness <= 0:
				state = "return"
				_beam = false
				return
			_beam = true
			timer += delta
			if timer >= 0.55:
				timer = 0.0
				var got: int = target.mine(1, false)
				if got > 0:
					var got_ore := String(target.last_mined_ore)
					cargo[got_ore] = int(cargo.get(got_ore, 0)) + got
					cargo_total += got
			if cargo_total >= capacity:
				state = "return"
				_beam = false
		"return":
			_beam = false
			if _move_to(_orbit_point(), delta, 44.0):
				_sell_cargo()
				state = "wait"
				timer = _rng.randf_range(3.0, 7.0)
		"wait":
			_move_to(_orbit_point(), delta, 44.0)
			timer -= delta
			if timer <= 0.0:
				state = "seek"


func _trade_ai(delta: float) -> void:
	match state:
		"seek":
			_move_to(_orbit_point(), delta)
			timer -= delta
			if timer <= 0.0:
				_buy_random()
				state = "sell"
				timer = _rng.randf_range(5.0, 9.0)
		"sell":
			_move_to(_orbit_point(), delta)
			timer -= delta
			if timer <= 0.0:
				_sell_cargo()
				state = "seek"
				timer = _rng.randf_range(4.0, 9.0)


func _fabricate_ai(delta: float) -> void:
	_move_to(_orbit_point(), delta, 44.0)
	timer -= delta
	if timer <= 0.0:
		_fab_recipe = _pick_recipe()
		Game.npc_fabricate(system_id, _fab_recipe, faction_id)
		timer = _rng.randf_range(7.0, 13.0)
		_fab_pulse()


func _pick_recipe() -> String:
	var pool := ["coke", "iron", "steel", "glass", "hull_plate", "circuit", "thruster"]
	var valid: Array = []
	for id in pool:
		if not DB.recipe_by_id(String(id)).is_empty():
			valid.append(id)
	return String(valid[_rng.randi() % valid.size()]) if not valid.is_empty() else "coke"


func _buy_random() -> void:
	var ids := DB.buyable_ids()
	if ids.is_empty():
		return
	var item := String(ids[_rng.randi() % ids.size()])
	var amount := _rng.randi_range(3, 8)
	cargo[item] = amount
	cargo_total = amount
	Game.npc_trade(system_id, item, amount, faction_id, false)


func _sell_cargo() -> void:
	for id in cargo.keys():
		var amount := int(cargo[id])
		if amount > 0:
			Game.npc_trade(system_id, String(id), amount, faction_id, true)
	cargo.clear()
	cargo_total = 0


func _fab_pulse() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.35, 1.35), 0.16)
	tween.tween_property(self, "scale", Vector2.ONE, 0.32)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp -= amount
	_flash = 0.16
	if hp <= 0.0:
		if main != null and main is Node:
			var list = main.get("npcs")
			if list is Array:
				list.erase(self)
		Game.toast.emit("%s destroyed by raiders" % display_name, Color("#ff6b6b"))
		_burst()
		queue_free()


func _burst() -> void:
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.explosion_at(global_position)
		return
	var p := CPUParticles2D.new()
	p.amount = 22
	p.one_shot = true
	p.emitting = true
	p.lifetime = 0.7
	p.spread = 180.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 130.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	p.color = Color(1.0, 0.55, 0.25, 0.9)
	p.position = position
	if main != null and main is Node:
		main.add_child(p)
		p.finished.connect(p.queue_free)
	else:
		p.queue_free()


func _draw() -> void:
	var hull := Color(0.11, 0.16, 0.22, 0.98)
	if _flash > 0.0:
		hull = Color(1.0, 0.85, 0.85, 0.98)
	# engine glow
	draw_circle(Vector2(-13, 0), 5, Color(color.r, color.g, color.b, 0.28))
	# role-specific silhouette
	if role == "miner":
		draw_colored_polygon(PackedVector2Array([
			Vector2(15, 0), Vector2(-8, -9), Vector2(-4, 0), Vector2(-8, 9),
		]), hull)
		draw_line(Vector2(4, -5), Vector2(14, -5), color, 1.6)
		draw_line(Vector2(4, 5), Vector2(14, 5), color, 1.6)
	elif role == "trader":
		draw_colored_polygon(PackedVector2Array([
			Vector2(12, 0), Vector2(4, -8), Vector2(-12, -8), Vector2(-12, 8), Vector2(4, 8),
		]), hull)
		for i in range(3):
			draw_rect(Rect2(Vector2(-8 + i * 5, -5), Vector2(3, 10)), color.darkened(0.15))
	else:
		draw_circle(Vector2.ZERO, 9, hull)
		draw_arc(Vector2.ZERO, 12, _t * 1.5, _t * 1.5 + 4.4, 16, color, 2.0)
		draw_circle(Vector2.ZERO, 3, color)

	draw_line(Vector2(8, 0), Vector2(18, 0), color.lightened(0.2), 1.2)
	draw_arc(Vector2.ZERO, 17, 0.0, TAU, 20, Color(color.r, color.g, color.b, 0.18), 1.0)

	var frac := clampf(hp / maxf(1.0, hp_max), 0.0, 1.0)
	if frac < 0.999:
		draw_rect(Rect2(Vector2(-15, 20), Vector2(30, 3)), Color(0.05, 0.07, 0.10, 0.9))
		draw_rect(Rect2(Vector2(-15, 20), Vector2(30 * frac, 3)), Color("#ff6b6b"))

	if _beam and target != null and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		draw_line(Vector2.ZERO, to_target, Color(color.r, color.g, color.b, 0.55), 1.8)
		draw_circle(to_target, 3.0, color.lightened(0.35))
