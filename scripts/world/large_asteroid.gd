extends StaticBody2D
## A huge, stationary ore body. Too massive for a ship to cut: it becomes a
## passive generator once a Mining Platform is anchored to it. Production state
## and remaining reserve live in Game so they survive saves and system jumps.

var site_id := ""
var system_id := "sol"
var display_name := "Large Asteroid"
var ore_id := "hematite"
var secondary_id := ""
var radius := 200.0
var reserve := 0

var _points := PackedVector2Array()
var _craters: Array = []
var _veins: Array = []
var _body := Color("#8b6a55")
var _accent := Color("#5ce0c0")
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _label: Label
var _status: Label
var _last_status := ""


func configure(site: Dictionary, p_system_id: String) -> void:
	site_id = String(site.get("id", ""))
	system_id = p_system_id
	display_name = String(site.get("name", site_id))
	ore_id = String(site.get("ore", "hematite"))
	secondary_id = String(site.get("secondary", ""))
	radius = maxf(60.0, float(site.get("radius", 200.0)))
	_body = DB.item_color(ore_id)
	_rng.seed = hash("%s:%s" % [p_system_id, site_id])
	Game.register_platform_site(p_system_id, site)
	reserve = Game.platform_reserve(p_system_id, site_id)


func _ready() -> void:
	add_to_group("large_asteroids")
	_build_shape()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius * 0.82
	shape.shape = circle
	add_child(shape)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var label_shift := -220.0 if position.x > 0.0 else 220.0
	_label.position = Vector2(label_shift - 250.0, -radius - 62)
	_label.size = Vector2(500, 24)
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", _body.lightened(0.45))
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.position = Vector2(label_shift - 250.0, -radius - 38)
	_status.size = Vector2(500, 20)
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", _accent)
	_status.add_theme_constant_override("outline_size", 3)
	_status.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)

	_refresh_labels()
	queue_redraw()


func _build_shape() -> void:
	_points = PackedVector2Array()
	var verts := _rng.randi_range(15, 21)
	var offset := _rng.randf() * TAU
	for i in range(verts):
		var a := offset + TAU * float(i) / float(verts) + _rng.randf_range(-0.08, 0.08)
		var r := radius * _rng.randf_range(0.82, 1.1)
		_points.append(Vector2(cos(a), sin(a)) * r)

	_craters = []
	for i in range(_rng.randi_range(7, 12)):
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.12, 0.7) * radius
		_craters.append({
			"pos": Vector2(cos(a), sin(a)) * d,
			"r": _rng.randf_range(0.06, 0.17) * radius,
		})

	_veins = []
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.4
		_veins.append({
			"from": Vector2(cos(a), sin(a)) * radius * _rng.randf_range(0.2, 0.45),
			"to": Vector2(cos(a + 0.18), sin(a + 0.18)) * radius * _rng.randf_range(0.55, 0.82),
		})


func _light_direction() -> Vector2:
	var to_star := -global_position
	if to_star.length() > 1.0:
		return to_star.normalized()
	return Vector2.RIGHT


func _process(delta: float) -> void:
	_t += delta
	_refresh_labels()
	queue_redraw()


func _refresh_labels() -> void:
	var st := Game.platform_state_for(system_id, site_id)
	var online := bool(st.get("deployed", false))
	var remain := int(st.get("reserve", reserve))
	if _label != null:
		_label.text = "%s  //  %s  %d" % [
			display_name.to_upper(), DB.item_name(ore_id).to_upper(), remain,
		]
	if _status == null:
		return
	var text := "STATIC ORE BODY  -  PLATFORM SITE"
	if online and remain <= 0:
		text = "PLATFORM IDLE  -  RESERVE EXHAUSTED"
	elif online:
		text = "PLATFORM ONLINE  -  %s DELIVERY" % Game.factory_station_name(system_id).to_upper()
	if text != _last_status:
		_last_status = text
		_status.text = text
		_status.add_theme_color_override("font_color",
			_accent if online and remain > 0 else Color("#8fa0b8"))


func _draw() -> void:
	if _points.is_empty():
		return
	var light := _light_direction()
	var center := Vector2.ZERO

	draw_circle(Vector2.ZERO, radius * 1.42, Color(_body.r, _body.g, _body.b, 0.05))
	draw_arc(Vector2.ZERO, radius * 1.18, 0.0, TAU, 72, Color(_body.r, _body.g, _body.b, 0.34), 2.0)
	draw_arc(Vector2.ZERO, radius * 1.24, 0.0, TAU, 72, Color(_body.r, _body.g, _body.b, 0.12), 8.0)

	for i in range(_points.size()):
		var p0: Vector2 = _points[i]
		var p1: Vector2 = _points[(i + 1) % _points.size()]
		var mid := (p0 + p1) * 0.5
		var lit := clampf((mid - center).normalized().dot(light), -1.0, 1.0)
		var face := _body.darkened(0.28)
		if lit > 0.0:
			face = _body.lightened(0.06 + 0.3 * lit)
		else:
			face = face.darkened(0.2 * -lit)
		draw_colored_polygon(PackedVector2Array([center, p0, p1]), face)

	var outline := _points.duplicate()
	outline.append(_points[0])
	draw_polyline(outline, _body.lightened(0.4), 2.0, true)

	for c in _craters:
		var pos: Vector2 = c["pos"]
		var cr: float = c["r"]
		draw_circle(pos, cr, _body.darkened(0.4))
		draw_circle(pos + light * cr * 0.2, cr * 0.6, _body.darkened(0.26))
		draw_arc(pos, cr, 0.0, TAU, 16, Color(1, 1, 1, 0.08), 1.0)

	# Rich ore veins: primary colour with occasional secondary flashes.
	for vein in _veins:
		draw_line(vein["from"], vein["to"], _body.lightened(0.55), 2.0)
	var sec_col := DB.item_color(secondary_id) if not secondary_id.is_empty() else _body.lightened(0.5)
	draw_line(Vector2(-radius * 0.45, radius * 0.1), Vector2(-radius * 0.12, radius * 0.42), sec_col, 3.0)

	if Game.platform_deployed(system_id, site_id):
		_draw_platform()


func _draw_platform() -> void:
	var core := Vector2(0, -radius * 0.34)
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	var reserve_left := Game.platform_reserve(system_id, site_id) > 0
	var glow := _accent if reserve_left else Color("#8fa0b8")

	draw_circle(core, 46, Color(glow.r, glow.g, glow.b, 0.10 + 0.08 * pulse))
	draw_circle(core, 26, Color(0.05, 0.12, 0.17, 0.96))
	draw_arc(core, 28, 0.0, TAU, 24, glow, 2.0)
	draw_circle(core, 8, glow)

	# Drill arms reaching into the crust.
	for i in range(4):
		var a := TAU * float(i) / 4.0 + _t * 0.25
		var tip := core + Vector2(cos(a), sin(a)) * 74.0
		draw_line(core, tip, Color(glow.r, glow.g, glow.b, 0.65), 3.0)
		draw_circle(tip, 5, glow)

	# Cargo shuttle running the delivery route.
	var orbit := _t * 0.7
	var shuttle := Vector2(cos(orbit), sin(orbit)) * radius * 1.14
	draw_line(core, shuttle, Color(_accent.r, _accent.g, _accent.b, 0.18), 1.0)
	draw_circle(shuttle, 4, _accent)
	draw_circle(shuttle, 8, Color(_accent.r, _accent.g, _accent.b, 0.16))
