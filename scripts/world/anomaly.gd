extends Node2D
## A scan-and-salvage site drifting in a system. Derelicts, wrecks and strange
## crystalline bodies are deterministic per galaxy/system/site so loot cannot be
## rerolled by reloading, but their spawn positions vary with the galaxy seed.
## Fly close and press R to resolve it.

var site_id := ""
var anomaly_id := ""
var system_id := "sol"
var display_name := "Anomaly"
var color := Color("#c79cff")
var radius := 46.0
var description := ""

var _t := 0.0
var _label: Label
var _resolved := false


func configure(data: Dictionary, p_system: String, p_site: String) -> void:
	anomaly_id = String(data.get("id", ""))
	system_id = p_system
	site_id = p_site
	display_name = String(data.get("name", anomaly_id))
	color = Color(String(data.get("color", "#c79cff")))
	description = String(data.get("desc", ""))
	add_to_group("anomalies")


func _ready() -> void:
	z_index = 2
	_ensure_hull()
	_label = Label.new()
	_label.text = display_name.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-80, -radius - 28.0)
	_label.size = Vector2(160, 16)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _ensure_hull() -> void:
	## Match the 3D anomaly footprint so ships cannot fly through the model.
	var body := StaticBody2D.new()
	body.name = "AnomalyCore"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = maxf(24.0, radius * 0.9)
	shape.shape = circle
	body.add_child(shape)
	add_child(body)


func _process(delta: float) -> void:
	_t += delta
	if _label != null and is_instance_valid(_label):
		_label.modulate.a = 0.65 + 0.35 * sin(_t * 2.0)
	queue_redraw()


func mark_resolved() -> void:
	_resolved = true
	queue_free()


func _draw() -> void:
	var pulse := 1.0 + 0.06 * sin(_t * 2.2)
	draw_circle(Vector2.ZERO, radius * pulse, Color(color.r, color.g, color.b, 0.10))
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.55), 1.5)
	match anomaly_id:
		"derelict_freighter":
			_draw_freighter()
		"unstable_wreck":
			_draw_warship_wreck()
		"hulk_cluster":
			_draw_hulk_cluster()
		"planetary_research":
			_draw_research_cache()
		"ghost_beacon":
			_draw_beacon()
		"micro_jump", "rift":
			_draw_rift()
		"xenolith":
			_draw_xenolith()
		_:
			_draw_generic_rings()


func _draw_generic_rings() -> void:
	draw_arc(Vector2.ZERO, radius * 0.62, _t * 0.8, _t * 0.8 + 4.6, 28, Color(color.r, color.g, color.b, 0.9), 2.0)
	draw_arc(Vector2.ZERO, radius * 0.38, -_t * 1.1, -_t * 1.1 + 3.4, 24, Color(color.r, color.g, color.b, 0.75), 1.4)
	draw_circle(Vector2.ZERO, 5.0, Color(color.r, color.g, color.b, 0.95))
	for i in range(4):
		var a := _t * 0.5 + TAU * float(i) / 4.0
		var p := Vector2(cos(a), sin(a)) * radius * 0.82
		draw_circle(p, 2.0, Color(color.r, color.g, color.b, 0.7))


func _draw_freighter() -> void:
	var s := radius / 46.0
	var hull := Color("#5a6572")
	var dark := Color("#252c35")
	var trim := Color("#ffcf6b")
	var body := PackedVector2Array([
		Vector2(-58, 0) * s, Vector2(-48, -14) * s, Vector2(26, -14) * s,
		Vector2(48, -5) * s, Vector2(48, 5) * s, Vector2(26, 14) * s,
		Vector2(-48, 14) * s,
	])
	draw_colored_polygon(body, hull)
	var loop := body.duplicate()
	loop.append(body[0])
	draw_polyline(loop, Color("#8b98a8"), 1.2 * s, true)
	# Cargo racks and hull ribs.
	for x in [-34.0, -12.0, 10.0, 30.0]:
		draw_rect(Rect2(Vector2(x - 9, -18) * s, Vector2(18, 8) * s), dark)
		draw_rect(Rect2(Vector2(x - 9, -18) * s, Vector2(18, 8) * s), Color("#788596"), false, 0.8 * s)
		draw_line(Vector2(x, -14) * s, Vector2(x, 14) * s, Color("#39424d"), 1.0 * s)
	# Broken aft section and drifting plate.
	draw_line(Vector2(-58, -4) * s, Vector2(-72, 6) * s, Color("#39424d"), 2.0 * s)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-76, 10) * s, Vector2(-62, 16) * s, Vector2(-68, 25) * s,
	]), Color("#3d4651"))
	# Bridge lights and emergency strobe.
	draw_rect(Rect2(Vector2(20, -8) * s, Vector2(16, 12) * s), Color("#1b222a"))
	draw_circle(Vector2(26, -4) * s, 1.8 * s, trim)
	draw_circle(Vector2(-50, 0) * s, 2.2 * s, Color(1.0, 0.35, 0.25, 0.55 + 0.35 * sin(_t * 5.0)))


func _draw_warship_wreck() -> void:
	var s := radius / 46.0
	var hull := Color("#4e5560")
	var hot := Color("#ff8a5c")
	var body := PackedVector2Array([
		Vector2(52, 0) * s, Vector2(10, -16) * s, Vector2(-30, -9) * s,
		Vector2(-14, 0) * s, Vector2(-38, 10) * s, Vector2(8, 16) * s,
	])
	draw_colored_polygon(body, hull)
	var loop := body.duplicate()
	loop.append(body[0])
	draw_polyline(loop, Color("#9aa6b4"), 1.2 * s, true)
	# Broken port wing and exposed spar.
	draw_line(Vector2(2, -14) * s, Vector2(-18, -30) * s, Color("#7b8794"), 3.0 * s)
	draw_line(Vector2(-18, -30) * s, Vector2(-2, -35) * s, Color("#4a525d"), 1.6 * s)
	draw_line(Vector2(-6, 12) * s, Vector2(-26, 30) * s, Color("#39424d"), 2.2 * s)
	# Flickering magazine fire.
	var flicker := 0.45 + 0.4 * absf(sin(_t * 6.5))
	draw_circle(Vector2(-24, 4) * s, (4.0 + 1.5 * sin(_t * 9.0)) * s, Color(hot.r, hot.g, hot.b, flicker))
	draw_circle(Vector2(-24, 4) * s, 1.4 * s, Color(1.0, 0.9, 0.5, 0.9))
	for i in range(3):
		var a := _t * 1.6 + TAU * float(i) / 3.0
		var p := Vector2(-24, 4) * s + Vector2(cos(a), sin(a)) * 9.0 * s
		draw_circle(p, 1.0 * s, Color(hot.r, hot.g, hot.b, 0.7))


func _draw_hulk_cluster() -> void:
	var s := radius / 46.0
	_draw_wreck_ship(Vector2(-18, -8) * s, -0.5, 0.9 * s, Color("#56616e"))
	_draw_wreck_ship(Vector2(14, 10) * s, 2.2, 0.75 * s, Color("#424b56"))
	_draw_wreck_ship(Vector2(16, -18) * s, 1.1, 0.55 * s, Color("#6a7482"))
	draw_circle(Vector2(-4, 2) * s, 1.6 * s, Color(1.0, 0.55, 0.25, 0.6 + 0.3 * sin(_t * 4.0)))
	for i in range(5):
		var a := _t * 0.4 + TAU * float(i) / 5.0
		var p := Vector2(cos(a), sin(a)) * radius * 0.7
		draw_circle(p, 1.3, Color("#77828f"))


func _draw_wreck_ship(offset: Vector2, rot: float, scale: float, tint: Color) -> void:
	draw_set_transform(offset, rot, Vector2.ONE)
	var hull := PackedVector2Array([
		Vector2(20, 0) * scale, Vector2(4, -7) * scale, Vector2(-14, -5) * scale,
		Vector2(-10, 0) * scale, Vector2(-16, 6) * scale, Vector2(5, 7) * scale,
	])
	draw_colored_polygon(hull, tint)
	draw_line(Vector2(-12, -4) * scale, Vector2(-20, -10) * scale, Color("#2d343d"), 1.4 * scale)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_research_cache() -> void:
	var s := radius / 46.0
	var hull := Color("#5f7180")
	var panel := Color("#2d6f8e")
	var glow := Color("#4fd1ff")
	# Core cylinder.
	draw_rect(Rect2(Vector2(-11, -22) * s, Vector2(22, 44) * s), hull)
	draw_rect(Rect2(Vector2(-11, -22) * s, Vector2(22, 44) * s), Color("#9fb4c2"), false, 1.0 * s)
	# Solar panels.
	for sign_x_v in [-1.0, 1.0]:
		var sign_x := float(sign_x_v)
		var px := 16.0 * sign_x
		draw_rect(Rect2(Vector2(px if sign_x > 0 else px - 26, -7) * s, Vector2(26, 14) * s), panel)
		draw_rect(Rect2(Vector2(px if sign_x > 0 else px - 26, -7) * s, Vector2(26, 14) * s), Color("#68c8e6"), false, 0.8 * s)
		draw_line(Vector2(11 * sign_x, 0) * s, Vector2(px, 0) * s, Color("#8fa3b1"), 1.4 * s)
		for i in range(3):
			var gx: float = (px if sign_x > 0 else px - 26) + 5.0 + i * 7.0
			draw_line(Vector2(gx, -6) * s, Vector2(gx, 6) * s, Color("#1d4f66"), 0.8 * s)
	# Antenna and blinking archive light.
	draw_line(Vector2(0, -22) * s, Vector2(0, -36) * s, Color("#9fb4c2"), 1.6 * s)
	draw_arc(Vector2(0, -38) * s, 7.0 * s, PI * 0.15, PI * 0.85, 12, Color("#9fb4c2"), 1.6 * s)
	draw_circle(Vector2(0, -26) * s, 2.0 * s, Color(glow.r, glow.g, glow.b, 0.55 + 0.4 * sin(_t * 3.5)))


func _draw_beacon() -> void:
	var s := radius / 46.0
	var metal := Color("#8ea2b2")
	var pulse := 0.45 + 0.4 * absf(sin(_t * 2.5))
	draw_line(Vector2(0, 30) * s, Vector2(0, -26) * s, metal, 3.0 * s)
	draw_line(Vector2(-14, 26) * s, Vector2(0, 18) * s, metal, 1.6 * s)
	draw_line(Vector2(14, 26) * s, Vector2(0, 18) * s, metal, 1.6 * s)
	# Dish array.
	for r in [18.0, 11.0]:
		draw_arc(Vector2(0, -26) * s, r * s, PI * 0.15, PI * 0.85, 16, Color(metal.r, metal.g, metal.b, 0.8), 1.4 * s)
	draw_circle(Vector2(0, -28) * s, 3.0 * s, color.lightened(0.25))
	draw_circle(Vector2(0, -28) * s, 7.0 * s, Color(color.r, color.g, color.b, pulse * 0.35))
	draw_circle(Vector2(0, 26) * s, 2.2 * s, Color(1.0, 0.35, 0.3, pulse))


func _draw_rift() -> void:
	var s := radius / 46.0
	var rings := [[0.92, 2.0], [0.68, 1.6], [0.42, 1.3]]
	for ring in rings:
		var r: float = float(ring[0]) * radius
		var w: float = float(ring[1]) * s
		var start := _t * 0.9
		draw_arc(Vector2.ZERO, r, start, start + 4.9, 36, Color(color.r, color.g, color.b, 0.85), w)
		draw_arc(Vector2.ZERO, r, start + PI, start + PI + 4.9, 36, Color(color.r, color.g, color.b, 0.35), w * 0.7)
	# Dark fold core.
	draw_circle(Vector2.ZERO, radius * 0.26, Color(0.02, 0.03, 0.06, 0.92))
	draw_circle(Vector2.ZERO, radius * 0.12, Color(color.r, color.g, color.b, 0.5))
	for i in range(6):
		var a := _t * 1.4 + TAU * float(i) / 6.0
		draw_circle(Vector2(cos(a), sin(a)) * radius * 0.55, 1.6 * s, Color(color.r, color.g, color.b, 0.8))


func _draw_xenolith() -> void:
	var s := radius / 46.0
	var shards := [
		[Vector2(0, -38), Vector2(16, -8), Vector2(4, 20), Vector2(-14, -6)],
		[Vector2(20, 4), Vector2(34, 22), Vector2(12, 30), Vector2(4, 14)],
		[Vector2(-18, 8), Vector2(-30, 26), Vector2(-8, 34), Vector2(-4, 16)],
	]
	var shades := [color.lightened(0.25), color.darkened(0.15), color.darkened(0.3)]
	for i in range(shards.size()):
		var points := PackedVector2Array()
		for p in shards[i]:
			points.append(p * s)
		draw_colored_polygon(points, Color(shades[i].r, shades[i].g, shades[i].b, 0.92))
		var loop := points.duplicate()
		loop.append(points[0])
		draw_polyline(loop, color.lightened(0.45), 1.2 * s, true)
	draw_circle(Vector2(2, -2) * s, 3.0 * s, color.lightened(0.5))
