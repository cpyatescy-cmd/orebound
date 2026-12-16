extends Node2D
## Lightweight combat ship used for pirate raiders and player escorts. The AI is
## deliberately simple: raiders close and fire on the player, escorts screen the
## player and engage the nearest hostile. Damage is applied through Game so
## shields, hull and bounty bookkeeping stay in one place.

const ACCENT := Color("#4fd1ff")
const RED := Color("#ff6b6b")

var main
var role := "hostile"
var faction_id := ""
var system_id := "sol"
var display_name := "Raider"
var color := RED
var _base_color := RED
var hp := 60.0
var hp_max := 60.0
var damage := 7.0
var speed := 190.0
var fire_timer := 1.2
var orbit_angle := 0.0
var patrol_route: Array = []
var patrol_waypoint := 0
var archetype := ""
var special := ""
var shield := 0.0
var shield_max := 0.0
var size_id := "m"
var power := 1.0
var accuracy := 0.72
var _beam_miss := false
var _target = null

var pilot_id := ""
var assigned_ship := ""
var combat_style := ""
var retreating := false
var retreat_timer := 0.0
var retreat_threshold := 0.30

var _t := 0.0
var _flash := 0.0
var _beam_target := Vector2.ZERO
var _beam_timer := 0.0
var _label: Label


func configure(p_main, p_role: String, p_faction: String, p_system: String, tier: int = 0, p_archetype: String = "", p_size: String = "m", p_power: float = 1.0) -> void:
	main = p_main
	role = p_role
	faction_id = p_faction
	system_id = p_system
	archetype = p_archetype
	size_id = p_size if p_size in Game.SIZE_ORDER else "m"
	power = p_power
	var size_rank := maxi(0, Game.SIZE_ORDER.find(size_id))
	var size_mult: float = [0.70, 1.0, 1.7, 2.6][size_rank]
	orbit_angle = randf() * TAU
	if role == "hostile":
		color = RED
		display_name = "Cinder Raider" if faction_id == "syndicate" else "Pirate Raider"
		hp_max = (56.0 + float(tier) * 22.0) * size_mult
		damage = (6.0 + float(tier) * 2.5) * size_mult
		speed = (178.0 + float(tier) * 12.0) * (0.9 + 0.1 * float(size_rank))
		fire_timer = randf_range(0.8, 1.8)
		add_to_group("hostiles")
	elif role == "patrol":
		color = DB.faction_color(faction_id) if not faction_id.is_empty() else Color("#4fd1ff")
		display_name = "%s Patrol" % (String(DB.faction_data(faction_id).get("short", "Faction")).capitalize())
		hp_max = 90.0 + float(tier) * 18.0
		damage = 7.0 + float(tier) * 2.0
		speed = 205.0
		fire_timer = randf_range(0.6, 1.4)
		add_to_group("patrols")
	else:
		color = ACCENT
		display_name = "Wing Escort"
		hp_max = 70.0
		damage = 6.0
		speed = 230.0
		fire_timer = randf_range(0.5, 1.2)
		add_to_group("escorts")
	var enemy := DB.enemy_data(archetype)
	if not enemy.is_empty():
		display_name = String(enemy.get("name", display_name))
		color = Color(String(enemy.get("color", "#ff6b6b")))
		hp_max = float(enemy.get("hp", hp_max)) + float(enemy.get("hp_per_tier", 0.0)) * float(tier)
		damage = float(enemy.get("damage", damage)) + float(enemy.get("damage_per_tier", 0.0)) * float(tier)
		speed = float(enemy.get("speed", speed))
		shield_max = float(enemy.get("shield", 0.0))
		shield = shield_max
		special = String(enemy.get("special", ""))
		var fire_range: Array = enemy.get("fire_timer", [0.8, 1.6])
		fire_timer = randf_range(float(fire_range[0]), float(fire_range[1]))
	accuracy = clampf(0.66 + float(tier) * 0.02 + float(size_rank) * 0.035, 0.45, 0.92)
	if role == "hostile" and size_id != "m":
		display_name += "  [%s]" % size_id.to_upper()
	hp_max *= DB.balance_mult("combat", "enemy_hp")
	damage *= DB.balance_mult("combat", "enemy_damage")
	_base_color = color
	var npc_tint := String(DB.balance.get("npc_ship_color", ""))
	if not npc_tint.is_empty():
		color = Color(npc_tint)
	hp = hp_max


func apply_pilot_record(record: Dictionary) -> void:
	pilot_id = String(record.get("id", ""))
	display_name = String(record.get("name", display_name))
	combat_style = String(record.get("combat_style", "gun"))
	assigned_ship = String(record.get("assigned_ship", ""))
	var stats: Dictionary = Game.corporation_pilot_stats(record)
	damage = float(stats.get("damage", damage))
	hp_max = float(stats.get("hp_max", hp_max))
	hp = hp_max
	accuracy = float(stats.get("accuracy", accuracy))
	speed = float(stats.get("speed", speed))
	retreat_threshold = float(stats.get("retreat_at", 0.30))
	if not assigned_ship.is_empty():
		var ship := DB.ship_data(assigned_ship)
		size_id = String(ship.get("size", size_id))
	if _label != null and is_instance_valid(_label):
		_label.text = display_name.to_upper()


func set_npc_color(npc_color: Color) -> void:
	color = npc_color
	if _label != null and is_instance_valid(_label):
		_label.add_theme_color_override("font_color", color)
	queue_redraw()


func reset_npc_color() -> void:
	set_npc_color(_base_color)


func _ready() -> void:
	z_index = 6
	_label = Label.new()
	_label.text = display_name.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-40, -34)
	_label.size = Vector2(80, 14)
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	_beam_timer = maxf(0.0, _beam_timer - delta)
	if main == null or not is_instance_valid(main.ship):
		queue_redraw()
		return
	if role == "hostile":
		_hostile_ai(delta)
	elif role == "patrol":
		_patrol_ai(delta)
	else:
		_escort_ai(delta)
	var face = _target if _target != null and is_instance_valid(_target) else main.ship
	rotation = lerp_angle(rotation, (face.global_position - global_position).angle(), clampf(delta * 2.4, 0.0, 1.0))
	if _label != null and is_instance_valid(_label):
		_label.position = Vector2(-40, -34).rotated(-rotation)
		_label.rotation = -rotation
	queue_redraw()


func _hostile_target():
	var best = null
	var best_d := INF
	if main != null and is_instance_valid(main.ship):
		best = main.ship
		best_d = global_position.distance_squared_to(main.ship.global_position)
	for group in ["npc_ships", "patrols", "escorts"]:
		for node in get_tree().get_nodes_in_group(group):
			if node == self or not is_instance_valid(node):
				continue
			var node_system = node.get("system_id")
			if node_system != null and String(node_system) != system_id:
				continue
			var d := global_position.distance_squared_to(node.global_position)
			if d < best_d:
				best = node
				best_d = d
	return best


func _hostile_ai(delta: float) -> void:
	var target = _hostile_target()
	_target = target
	if target == null or not is_instance_valid(target):
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist := to_target.length()
	if dist > 360.0:
		global_position += to_target / maxf(1.0, dist) * speed * delta
	else:
		orbit_angle += delta * 1.1
		var ring: Vector2 = target.global_position + Vector2(cos(orbit_angle), sin(orbit_angle)) * 300.0
		var to_ring := ring - global_position
		global_position += to_ring.normalized() * speed * 0.7 * delta
	fire_timer -= delta
	if fire_timer <= 0.0 and dist < 470.0:
		fire_timer = randf_range(1.3, 2.1)
		var target_speed := 0.0
		if target == main.ship:
			target_speed = main.ship.velocity.length() * Game.ship_evasion_factor()
		else:
			var vel = target.get("velocity")
			if vel is Vector2:
				target_speed = vel.length() * 0.7
		var roll := Game.attack_roll(accuracy, target_speed, dist, 470.0)
		_beam_miss = not bool(roll.get("hit", true))
		_beam_target = target.global_position
		if _beam_miss:
			_beam_target += Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0))
		_beam_timer = 0.12
		if not _beam_miss:
			if target == main.ship:
				Game.damage_player(damage * float(roll.get("impact", 1.0)))
				_apply_special()
			elif target.has_method("take_damage"):
				target.take_damage(damage * float(roll.get("impact", 1.0)))
		if is_instance_valid(Audio):
			Audio.play_at("pulse", global_position, 850.0)
			if not _beam_miss:
				Audio.play_at("hit", _beam_target, 700.0)


func _apply_special() -> void:
	match special:
		"slow":
			Game.apply_ship_slow(2.6)
		"disrupt":
			Game.disrupt_sensors(4.0)
		"echo":
			Game.disrupt_sensors(1.4)
		"burst":
			Game.damage_player(damage * 0.45)
		"sabotage":
			Game.apply_ship_slow(1.2)
			Game.disrupt_sensors(1.2)


func _patrol_ai(delta: float) -> void:
	var hostile_rep := not faction_id.is_empty() and Game.faction_rep(faction_id) <= -30
	if hostile_rep:
		add_to_group("hostiles")
		var to_player: Vector2 = main.ship.global_position - global_position
		var dist := to_player.length()
		if dist > 380.0:
			global_position += to_player / maxf(1.0, dist) * speed * delta
		fire_timer -= delta
		if fire_timer <= 0.0 and dist < 520.0:
			fire_timer = randf_range(1.0, 1.8)
			var target_speed: float = main.ship.velocity.length() * Game.ship_evasion_factor()
			var roll := Game.attack_roll(accuracy, target_speed, dist, 520.0)
			_beam_miss = not bool(roll.get("hit", true))
			_beam_target = main.ship.global_position
			if _beam_miss:
				_beam_target += Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0))
			_beam_timer = 0.12
			if not _beam_miss:
				Game.damage_player(damage * float(roll.get("impact", 1.0)))
			if is_instance_valid(Audio):
				Audio.play_at("pulse", global_position, 850.0)
				if not _beam_miss:
					Audio.play_at("hit", _beam_target, 700.0)
		return
	remove_from_group("hostiles")
	var target = main.nearest_hostile(900.0)
	if target != null and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		var dist := to_target.length()
		if dist > 300.0:
			global_position += to_target / maxf(1.0, dist) * speed * delta
		fire_timer -= delta
		if fire_timer <= 0.0 and dist < 620.0:
			fire_timer = randf_range(0.9, 1.5)
			var roll := Game.attack_roll(accuracy, float(target.speed) * 0.7, dist, 620.0)
			_beam_miss = not bool(roll.get("hit", true))
			_beam_target = target.global_position
			if _beam_miss:
				_beam_target += Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0))
			_beam_timer = 0.10
			if not _beam_miss:
				target.take_damage(damage * float(roll.get("impact", 1.0)))
			if is_instance_valid(Audio):
				Audio.play_at("pulse", global_position, 850.0)
	else:
		if not patrol_route.is_empty():
			var waypoint := Vector2(patrol_route[patrol_waypoint % patrol_route.size()])
			var to_waypoint := waypoint - global_position
			if to_waypoint.length() < 110.0:
				patrol_waypoint = (patrol_waypoint + 1) % patrol_route.size()
				waypoint = Vector2(patrol_route[patrol_waypoint])
				to_waypoint = waypoint - global_position
			global_position += to_waypoint.normalized() * speed * 0.5 * delta
			return
		var hub = main.hub_station() if main.has_method("hub_station") else null
		if hub == null:
			return
		orbit_angle += delta * 0.35
		var ring: Vector2 = hub.global_position + Vector2(cos(orbit_angle), sin(orbit_angle)) * 520.0
		var to_ring := ring - global_position
		global_position += to_ring.normalized() * speed * 0.5 * delta


func _escort_ai(delta: float) -> void:
	if not retreating and hp_max > 0.0 and hp <= hp_max * retreat_threshold:
		retreating = true
		retreat_timer = 12.0
		if is_instance_valid(Audio):
			Audio.play_at("scan", global_position, 500.0)
		Game.toast.emit("%s RETREATING FOR REPAIRS" % display_name.to_upper(), Color("#ffcf6b"))
	if retreating:
		retreat_timer -= delta
		var home: Vector2 = main.hub_station().global_position \
			if main.has_method("hub_station") and main.hub_station() != null else Vector2.ZERO
		var to_home := home - global_position
		if to_home.length() > 8.0:
			global_position += to_home.normalized() * speed * 1.18 * delta
		if retreat_timer <= 0.0 or to_home.length() <= 120.0:
			retreating = false
			hp = hp_max
			Game.toast.emit("%s REJOINED THE WING" % display_name.to_upper(), Color("#4fd1ff"))
		return
	var pilot := Game.corporation_find_pilot(pilot_id) if not pilot_id.is_empty() else {}
	var assigned_miner := String(pilot.get("assigned_miner", "")) if not pilot.is_empty() else ""
	var order := Game.escort_order
	if not assigned_miner.is_empty() and order != "hold":
		order = "escort_miner"
	var search := 1600.0 if order == "attack" else (900.0 if order == "escort_miner" else 620.0)
	var anchor := global_position
	if order == "escort_miner" and not assigned_miner.is_empty() \
			and main.has_method("corp_miner_position"):
		anchor = main.corp_miner_position(assigned_miner)
	var hostile = null
	if order == "escort_miner" and main.has_method("nearest_hostile_near"):
		hostile = main.nearest_hostile_near(anchor, search)
	else:
		hostile = main.nearest_hostile(search)
	if hostile != null and is_instance_valid(hostile):
		var to_target: Vector2 = hostile.global_position - global_position
		var dist := to_target.length()
		if order != "hold":
			var standoff := 220.0 if order == "attack" else 260.0
			if dist > standoff:
				global_position += to_target / maxf(1.0, dist) * speed * delta
		fire_timer -= delta
		if fire_timer <= 0.0 and dist < 540.0:
			var style_cycle: float = 1.35
			match combat_style:
				"missile": style_cycle = 1.65
				"plasma": style_cycle = 1.80
				"drone": style_cycle = 1.05
			fire_timer = randf_range(style_cycle * 0.75, style_cycle * 1.2)
			var roll := Game.attack_roll(accuracy, float(hostile.speed) * 0.7, dist, 540.0)
			_beam_miss = not bool(roll.get("hit", true))
			_beam_target = hostile.global_position
			if _beam_miss:
				_beam_target += Vector2(randf_range(-50.0, 50.0), randf_range(-50.0, 50.0))
			_beam_timer = 0.10
			if not _beam_miss:
				var shot_damage := Game.corporation_pilot_damage(pilot_id) \
					if not pilot_id.is_empty() else damage
				var was_alive: bool = float(hostile.get("hp")) > 0.0
				hostile.take_damage(shot_damage * float(roll.get("impact", 1.0)))
				if not pilot_id.is_empty():
					Game.corporation_award_xp(pilot_id, 28.0 if was_alive and hostile.hp <= 0.0 else 4.0)
			if is_instance_valid(Audio):
				Audio.play_at("pulse", global_position, 850.0)
		return
	if order == "hold":
		return
	if order == "escort_miner" and not assigned_miner.is_empty() and anchor != global_position:
		var to_anchor := anchor - global_position
		if to_anchor.length() > 120.0:
			global_position += to_anchor.normalized() * speed * delta
		return
	var slot := _escort_slot()
	var to_slot: Vector2 = slot - global_position
	if to_slot.length() > 46.0:
		global_position += to_slot.normalized() * speed * delta


func _escort_slot() -> Vector2:
	if not is_instance_valid(main) or not is_instance_valid(main.ship):
		return global_position
	var forward: Vector2 = Vector2.RIGHT.rotated(main.ship.rotation)
	var side: Vector2 = Vector2.DOWN.rotated(main.ship.rotation)
	var idx := 0
	if is_instance_valid(main) and main.escorts is Array:
		idx = maxi(0, main.escorts.find(self) if main.escorts.has(self) else 0)
	var offset := Game.escort_slot_offset(idx)
	return main.ship.global_position + forward * offset.x + side * offset.y


func take_damage(amount: float) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	if shield > 0.0:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
	hp -= amount
	_flash = 0.15
	if hp <= 0.0:
		if is_instance_valid(Audio):
			Audio.play_at("explosion", global_position, 1200.0)
		_burst()
		if role == "hostile":
			var salvage_result = Game.register_kill(system_id, "", hp_max)
			if salvage_result is Dictionary and main != null \
					and main.has_method("spawn_salvage_overflow"):
				var overflow = salvage_result.get("overflow", {})
				if overflow is Dictionary and not overflow.is_empty():
					main.spawn_salvage_overflow(overflow, global_position)
		elif role == "patrol":
			Game.toast.emit("Faction patrol destroyed", Color("#ff6b6b"))
		elif pilot_id.is_empty():
			Game.toast.emit("Escort %s destroyed" % display_name, Color("#ff6b6b"))
		if main != null and main.has_method("remove_combat_ship"):
			main.remove_combat_ship(self)
		queue_free()


func _burst() -> void:
	if Visuals.flight3d and main != null and main.flight3d != null:
		main.flight3d.explosion_at(global_position)
		return
	var p := CPUParticles2D.new()
	p.amount = 34
	p.one_shot = true
	p.emitting = true
	p.lifetime = 0.8
	p.spread = 180.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 160.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.5
	p.color = Color(1.0, 0.55, 0.25, 0.9)
	p.position = position
	if main != null and main is Node:
		main.add_child(p)
		p.finished.connect(p.queue_free)
	else:
		p.queue_free()


func _draw() -> void:
	var hull := Color(0.10, 0.12, 0.17, 0.98)
	if _flash > 0.0:
		hull = Color(1.0, 0.85, 0.85, 0.98)
	# engine
	draw_circle(Vector2(-11, 0), 4.5, Color(color.r, color.g, color.b, 0.28))
	draw_colored_polygon(PackedVector2Array([
		Vector2(17, 0), Vector2(-9, -10), Vector2(-2, 0), Vector2(-9, 10),
	]), hull)
	draw_line(Vector2(0, -7), Vector2(12, -3), color, 1.4)
	draw_line(Vector2(0, 7), Vector2(12, 3), color, 1.4)
	draw_circle(Vector2(5, 0), 2.0, color)
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 18, Color(color.r, color.g, color.b, 0.22), 1.0)
	if shield_max > 0.0 and shield > 0.0:
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24,
			Color(0.45, 0.75, 1.0, 0.55 * clampf(shield / maxf(1.0, shield_max), 0.0, 1.0)), 1.4)

	# health pip bar (hostiles hidden until their contact is identified)
	var show_bar := role != "hostile" or bool(get_meta("identified", true))
	if show_bar:
		var w := 30.0
		var frac := clampf(hp / maxf(1.0, hp_max), 0.0, 1.0)
		draw_rect(Rect2(Vector2(-w * 0.5, 17), Vector2(w, 3.5)), Color(0.05, 0.07, 0.10, 0.9))
		draw_rect(Rect2(Vector2(-w * 0.5, 17), Vector2(w * frac, 3.5)), RED if role == "hostile" else ACCENT)

	if _beam_timer > 0.0:
		var beam_col := Color(1.0, 0.70, 0.35, 0.85) if not _beam_miss else Color(0.70, 0.80, 0.95, 0.35)
		draw_line(Vector2(12, 0), to_local(_beam_target), beam_col, 2.0 if not _beam_miss else 1.2)
		if _beam_miss:
			var end := to_local(_beam_target)
			draw_line(end + Vector2(-5, -5), end + Vector2(5, 5), Color(1.0, 0.45, 0.40, 0.8), 1.2)
			draw_line(end + Vector2(-5, 5), end + Vector2(5, -5), Color(1.0, 0.45, 0.40, 0.8), 1.2)
