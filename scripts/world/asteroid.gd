extends StaticBody2D
class_name Asteroid
## A single mineable rock. Ore type, richness and hardness are set by the world
## builder. The ore colour and ID tag make each resource readable at a glance;
## face shading is calculated from the system star and nearby station lights.

signal depleted(asteroid: Asteroid)

const VOLATILE_DEFAULT_RADIUS := 260.0
const VOLATILE_MIN_SCALE := 0.25

var ore_id := "hematite"
var asteroid_id: int = -1
var richness := 40.0
var max_richness := 40.0
var radius := 24.0
var hardness := 1.0

var _points := PackedVector2Array()
var _craters: Array = []
var _body := Color(0.6, 0.5, 0.4)
var _rng := RandomNumberGenerator.new()
var _vanishing := false
var _volatile := false
var _t := 0.0
var _burst_t := -1.0
var _label: Label


func configure(p_ore: String, p_richness: float, p_radius: float, p_seed: int, p_id: int = -1) -> void:
	ore_id = p_ore
	asteroid_id = p_id
	richness = p_richness
	max_richness = p_richness
	radius = p_radius
	_rng.seed = p_seed
	_volatile = not DB.item_volatile(ore_id).is_empty()
	if DB.has_item(p_ore):
		# Rarer (more valuable) ores are tougher to cut.
		hardness = 1.0 + clampf(float(DB.item_value(p_ore)) / 60.0, 0.0, 0.7)


func _ready() -> void:
	add_to_group("asteroids")
	_body = DB.item_color(ore_id)
	_build_shape()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius * 0.9
	shape.shape = circle
	add_child(shape)

	_label = Label.new()
	_label.text = _tag_text()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-52, -radius - 30)
	_label.size = Vector2(104, 22)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", _body.lightened(0.35))
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.9))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	set_process(_volatile)
	queue_redraw()


func _tag_text() -> String:
	return "%s %d%s" % [
		ore_id.substr(0, 4).to_upper(),
		int(ceil(richness)),
		"!" if _volatile else "",
	]


func _process(delta: float) -> void:
	_t += delta
	if _burst_t >= 0.0:
		_burst_t += delta
		if _burst_t > 0.6:
			_burst_t = -1.0
	queue_redraw()


func _build_shape() -> void:
	_points = PackedVector2Array()
	var verts := _rng.randi_range(9, 13)
	var offset := _rng.randf() * TAU
	for i in range(verts):
		var a := offset + TAU * float(i) / float(verts) + _rng.randf_range(-0.16, 0.16)
		var r := radius * _rng.randf_range(0.74, 1.12)
		_points.append(Vector2(cos(a), sin(a)) * r)

	_craters = []
	for i in range(_rng.randi_range(2, 4)):
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.1, 0.52) * radius
		_craters.append({
			"pos": Vector2(cos(a), sin(a)) * d,
			"r": _rng.randf_range(0.12, 0.26) * radius,
		})


func _light_direction() -> Vector2:
	# The star at world origin is the key light; nearby stations add fill light.
	var light := Vector2.ZERO
	var to_star := -global_position
	if to_star.length() > 1.0:
		light += to_star.normalized() * 1.7
	else:
		light += Vector2.RIGHT * 1.7
	for s in get_tree().get_nodes_in_group("stations"):
		if not is_instance_valid(s):
			continue
		var d := Vector2(s.global_position) - global_position
		var dist := d.length()
		if dist > 1.0 and dist < 1000.0:
			light += (d / dist) * ((1000.0 - dist) / 1000.0) * 1.1
	if light.length_squared() < 0.001:
		return Vector2.RIGHT
	return light.normalized()


func _draw() -> void:
	if _points.is_empty():
		return
	var light := _light_direction()
	var center := Vector2.ZERO

	# Individual facets: each gets its own Lambert-style shade from the light.
	for i in range(_points.size()):
		var p0: Vector2 = _points[i]
		var p1: Vector2 = _points[(i + 1) % _points.size()]
		var mid := (p0 + p1) * 0.5
		var normal := (mid - center).normalized()
		var lit := clampf(normal.dot(light), -1.0, 1.0)
		var face := _body.darkened(0.22)
		if lit > 0.0:
			face = _body.lightened(0.10 + 0.34 * lit)
		else:
			face = face.darkened(0.16 * -lit)
		draw_colored_polygon(PackedVector2Array([center, p0, p1]), face)

	var outline := _points.duplicate()
	outline.append(_points[0])
	draw_polyline(outline, _body.lightened(0.42), 1.6, true)

	for c in _craters:
		var pos: Vector2 = c["pos"]
		var cr: float = c["r"]
		draw_circle(pos, cr, _body.darkened(0.35))
		draw_circle(pos + light * cr * 0.18, cr * 0.62, _body.darkened(0.22))
		draw_arc(pos, cr, 0.0, TAU, 16, Color(1, 1, 1, 0.10), 1.0)

	# ore veins / glint
	draw_line(Vector2(-radius * 0.25, -radius * 0.55), Vector2(radius * 0.1, -radius * 0.75), _body.lightened(0.7), 1.5)
	draw_line(Vector2(radius * 0.05, -radius * 0.2), Vector2(radius * 0.3, -radius * 0.35), _body.lightened(0.55), 1.2)
	if DB.item_value(ore_id) >= 40:
		draw_circle(Vector2.ZERO, radius * 1.45, Color(_body.r, _body.g, _body.b, 0.09))

	if _volatile:
		var pulse := 0.28 + 0.24 * (0.5 + 0.5 * sin(_t * 4.0))
		draw_arc(Vector2.ZERO, radius * 1.2, 0.0, TAU, 32, Color(1.0, 0.52, 0.28, pulse), 2.0)
		draw_circle(Vector2(radius * 0.45, -radius * 0.62), 3.0, Color(1.0, 0.55, 0.25, 0.85))

	if _burst_t >= 0.0:
		var p := clampf(_burst_t / 0.6, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius * (1.1 + p * 2.2), 0.0, TAU, 32, Color(1.0, 0.72, 0.35, 1.0 - p), 3.0)
		draw_circle(Vector2.ZERO, radius * p * 1.4, Color(1.0, 0.85, 0.6, (1.0 - p) * 0.35))


func mine(amount: int, by_player: bool = true, source_position = null) -> int:
	## Removes up to `amount` units. Returns how many were actually removed.
	if _vanishing:
		return 0
	var got := mini(amount, int(ceil(richness)))
	if got <= 0:
		return 0
	richness -= float(got)
	var frac := clampf(richness / maxf(max_richness, 0.001), 0.0, 1.0)
	scale = Vector2.ONE * (0.42 + 0.58 * frac)
	if _label != null:
		_label.text = _tag_text()

	if by_player:
		_try_burst(source_position)
	if richness <= 0.01:
		_deplete()
	queue_redraw()
	return got


func burst_damage_at(distance: float) -> float:
	var v := DB.item_volatile(ore_id)
	if v.is_empty():
		return 0.0
	var base := float(v.get("burst_damage", 0.0))
	var blast_radius := maxf(1.0, float(v.get("burst_radius", VOLATILE_DEFAULT_RADIUS)))
	var surface_distance := maxf(0.0, distance - radius * scale.x)
	var falloff := clampf(1.0 - surface_distance / blast_radius, VOLATILE_MIN_SCALE, 1.0)
	return base * falloff


func _try_burst(source_position = null) -> void:
	if not _volatile or _vanishing:
		return
	var v := DB.item_volatile(ore_id)
	if v.is_empty() or randf() > float(v.get("burst_chance", 0.0)):
		return
	var distance := 0.0
	if source_position != null:
		distance = global_position.distance_to(source_position)
	var dmg := burst_damage_at(distance)
	var burst_item := String(v.get("burst_item", ""))
	var burst_amount := int(v.get("burst_amount", 0))
	if not burst_item.is_empty() and burst_amount > 0 and DB.has_item(burst_item):
		Game.add_item(burst_item, burst_amount)
	Game.damage_hull(dmg)
	_burst_t = 0.0
	set_process(true)
	var range_tag := ""
	if source_position != null:
		range_tag = "  //  %d m blast" % int(distance)
	Game.toast.emit("VOLATILE BURST! +%d %s, hull -%d%s" % [
		burst_amount, DB.item_name(burst_item), int(dmg), range_tag,
	], Color("#ff9f43"))


func _deplete() -> void:
	_vanishing = true
	collision_layer = 0
	if _label != null:
		_label.hide()
	depleted.emit(self)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)
