extends Node2D
class_name Station
## A dockable industrial station. Hubs are large modular mining/refining
## platforms: a central spine, three processing blocks, radial trusses, a
## segmented outer ring, solar wings and docking bays. Outposts are compact
## frontier rigs with drill arms and storage tanks.

var station_name := "Station"
var tier := "hub"                 ## "hub", "commerce", "mining" or "outpost"
var role := "hub"
var system_id := "sol"
var docking_radius := 240.0
var accent := Color("#4fd1ff")
var description := ""

var _t := 0.0
var _name_label: Label
var _factory_timer := 0.0
var _factory_defense := 0.0
var _factory_modules := 0
var _factory_damaged := 0


func _ready() -> void:
	add_to_group("stations")
	if tier == "outpost":
		accent = Color("#6ee7a8")
	elif role == "commerce" or tier == "commerce":
		accent = Color("#ffcf6b")
	elif role == "mining" or tier == "mining":
		accent = Color("#5ce0c0")
	var hub_like := tier in ["hub", "commerce"]
	_name_label = Label.new()
	_name_label.text = station_name.to_upper()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", accent)
	_name_label.add_theme_constant_override("outline_size", 4)
	_name_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_name_label.position = Vector2(-130, -142 if hub_like else -104)
	_name_label.size = Vector2(260, 22)
	add_child(_name_label)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_factory_timer -= delta
	if _factory_timer <= 0.0:
		_factory_timer = 0.6
		var summary := Game.factory_summary(system_id)
		_factory_defense = float(summary.get("defense", 0.0))
		_factory_modules = int(summary.get("modules", 0))
		_factory_damaged = int(summary.get("damaged", 0))
	queue_redraw()


func _draw() -> void:
	_draw_docking_envelope()
	if tier in ["hub", "commerce"]:
		_draw_hub()
	else:
		_draw_outpost()


func _draw_docking_envelope() -> void:
	draw_arc(Vector2.ZERO, docking_radius, 0.0, TAU, 96, Color(accent.r, accent.g, accent.b, 0.09), 2.0)
	draw_arc(Vector2.ZERO, docking_radius * 0.72, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.05), 1.0)
	var blink := 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 3.0))
	for i in range(6):
		var a := TAU * float(i) / 6.0 + _t * 0.15
		draw_circle(Vector2(cos(a), sin(a)) * docking_radius, 4.0, Color(accent.r, accent.g, accent.b, blink))


func _draw_hub() -> void:
	var steel := Color(0.16, 0.21, 0.29)
	var dark := Color(0.09, 0.12, 0.18)
	var light := Color(0.33, 0.40, 0.50)
	var gold := Color("#ffcf6b")

	# shadow under the whole station
	draw_set_transform(Vector2(4, 6))
	draw_rect(Rect2(-118, -92, 236, 184), Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)

	# segmented outer ring, offset to starboard like a mining wheel
	var ring_center := Vector2(96, 0)
	draw_arc(ring_center, 86, -1.55, 1.55, 80, Color(accent.r, accent.g, accent.b, 0.18), 6.0)
	draw_arc(ring_center, 76, -1.55, 1.55, 80, dark, 4.0)
	for i in range(10):
		var a := -1.45 + float(i) * 0.32
		var p := ring_center + Vector2(cos(a), sin(a)) * 82.0
		var dir := Vector2(cos(a), sin(a))
		draw_line(p - dir * 7.0, p + dir * 7.0, light, 2.0)
		draw_circle(p + dir * 9.0, 1.8, Color(accent.r, accent.g, accent.b, 0.8))
	# ring support trusses
	for y in [-42.0, 0.0, 42.0]:
		draw_line(Vector2(48, y), ring_center + Vector2(-74, y * 0.8), dark, 4.5)
		draw_line(Vector2(50, y - 2), ring_center + Vector2(-72, y * 0.8 - 2), Color(light.r, light.g, light.b, 0.35), 1.2)

	# solar wings above and below
	_draw_solar_wing(Vector2(-8, -108), 1.0)
	_draw_solar_wing(Vector2(-8, 108), -1.0)

	# three processing blocks along the spine
	for i in range(3):
		var x := -84.0 + float(i) * 84.0
		_draw_processing_block(Vector2(x, 0), steel, dark, light, gold)
		if i < 2:
			# conveyor/pipe bridge between blocks
			draw_rect(Rect2(x + 29, -15, 26, 30), dark)
			draw_rect(Rect2(x + 32, -10, 20, 20), Color(0.22, 0.28, 0.36))
			for k in range(3):
				draw_line(Vector2(x + 35 + k * 7, -9), Vector2(x + 35 + k * 7, 9), Color(accent.r, accent.g, accent.b, 0.35), 1.0)
			draw_circle(Vector2(x + 42, 0), 2.0, gold)

	# central command spine / bridge
	draw_rect(Rect2(-30, -34, 60, 68), dark)
	draw_rect(Rect2(-24, -28, 48, 56), steel)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20, -24), Vector2(20, -24), Vector2(28, -8), Vector2(28, 8),
		Vector2(20, 24), Vector2(-20, 24), Vector2(-28, 8), Vector2(-28, -8),
	]), Color(0.20, 0.27, 0.36))
	draw_polyline(PackedVector2Array([
		Vector2(-20, -24), Vector2(20, -24), Vector2(28, -8), Vector2(28, 8),
		Vector2(20, 24), Vector2(-20, 24), Vector2(-28, 8), Vector2(-28, -8), Vector2(-20, -24),
	]), accent, 1.6)
	# glowing command core
	var core := 0.65 + 0.35 * sin(_t * 2.2)
	draw_circle(Vector2.ZERO, 13.0, Color(accent.r, accent.g, accent.b, 0.18))
	draw_circle(Vector2.ZERO, 7.0, Color(accent.r, accent.g, accent.b, 0.55))
	draw_circle(Vector2.ZERO, 3.0, Color(1, 1, 1, 0.95 * core))
	# bridge windows
	for x in [-16, -8, 0, 8, 16]:
		draw_rect(Rect2(x - 1.3, -26, 2.6, 2.2), Color(0.55, 0.9, 1.0, 0.8))

	# docking bays on the port side
	for y in [-58.0, 58.0]:
		draw_rect(Rect2(-132, y - 16, 34, 32), dark)
		draw_rect(Rect2(-128, y - 12, 26, 24), Color(0.10, 0.15, 0.21))
		draw_rect(Rect2(-126, y - 9, 22, 18), Color(0.05, 0.08, 0.11))
		for k in range(3):
			draw_line(Vector2(-124, y - 6 + k * 6), Vector2(-106, y - 6 + k * 6), Color(gold.r, gold.g, gold.b, 0.55), 1.0)
		draw_circle(Vector2(-132, y), 2.5, Color("#6ee7a8"))

	# storage tanks / refinery drums
	for i in range(3):
		var p := Vector2(-44 + i * 30, 76)
		draw_circle(p, 9.0, dark)
		draw_circle(p, 6.5, light)
		draw_circle(p, 4.2, Color(0.24, 0.31, 0.39))
		draw_line(p + Vector2(0, -6), p + Vector2(0, 6), accent, 1.0)

	# greebles, antennae and running lights
	for i in range(20):
		var gx := -112.0 + float((i * 37) % 220)
		var gy := -72.0 + float((i * 53) % 144)
		var s := 1.5 + float(i % 3)
		draw_rect(Rect2(gx, gy, s, s), Color(0.34, 0.42, 0.52, 0.7))
	draw_line(Vector2(-20, -34), Vector2(-26, -62), light, 1.3)
	draw_circle(Vector2(-26, -62), 2.0, Color("#ff6b6b"))
	draw_line(Vector2(20, 34), Vector2(26, 62), light, 1.3)
	draw_circle(Vector2(26, 62), 2.0, Color("#6ee7a8"))

	# rotating radar dish
	var radar_a := _t * 1.4
	var radar_p := Vector2(-82, 86) + Vector2(cos(radar_a), sin(radar_a)) * 4.0
	draw_circle(Vector2(-82, 86), 8.0, dark)
	draw_line(Vector2(-82, 86), radar_p, light, 2.0)
	draw_circle(radar_p, 2.2, accent)

	# factory defenses are visible on the hull
	if _factory_defense > 0.0:
		_draw_turret(Vector2(-104, -24), gold)
		_draw_turret(Vector2(104, 24), gold)
	if _factory_modules > 0:
		draw_arc(Vector2.ZERO, 58, _t * 0.7, _t * 0.7 + 2.2, 32, Color(accent.r, accent.g, accent.b, 0.25), 1.2)
	if _factory_damaged > 0:
		draw_circle(Vector2(18, -56), 5.0, Color(1.0, 0.3, 0.2, 0.35))
		draw_circle(Vector2(18, -56), 2.0, Color("#ff6b6b"))


func _draw_processing_block(pos: Vector2, steel: Color, dark: Color, light: Color, gold: Color) -> void:
	draw_set_transform(pos)
	# main block with chamfered corners
	draw_colored_polygon(PackedVector2Array([
		Vector2(-28, -44), Vector2(22, -44), Vector2(30, -30), Vector2(30, 30),
		Vector2(22, 44), Vector2(-28, 44), Vector2(-34, 30), Vector2(-34, -30),
	]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-24, -38), Vector2(18, -38), Vector2(25, -26), Vector2(25, 26),
		Vector2(18, 38), Vector2(-24, 38), Vector2(-29, 26), Vector2(-29, -26),
	]), steel)
	draw_polyline(PackedVector2Array([
		Vector2(-24, -38), Vector2(18, -38), Vector2(25, -26), Vector2(25, 26),
		Vector2(18, 38), Vector2(-24, 38), Vector2(-29, 26), Vector2(-29, -26), Vector2(-24, -38),
	]), light, 1.2)
	# central smelting channel
	draw_rect(Rect2(-8, -30, 16, 60), Color(0.10, 0.14, 0.20))
	draw_rect(Rect2(-5, -28, 10, 56), Color(accent.r, accent.g, accent.b, 0.22))
	for i in range(4):
		draw_line(Vector2(-5, -20 + i * 13), Vector2(5, -20 + i * 13), Color(gold.r, gold.g, gold.b, 0.5), 1.2)
	# side tanks
	for side in [-1.0, 1.0]:
		for i in range(2):
			var p := Vector2(side * 20.0, -18.0 + float(i) * 34.0)
			draw_circle(p, 7.0, dark)
			draw_circle(p, 5.0, light)
			draw_circle(p, 2.6, Color(0.25, 0.32, 0.40))
		# radiator fins
		for i in range(3):
			draw_line(Vector2(side * 30, -20 + i * 16), Vector2(side * 38, -20 + i * 16), light, 1.4)
	# dock lights
	for i in range(3):
		draw_circle(Vector2(-24 + i * 8, -44), 1.4, Color(gold.r, gold.g, gold.b, 0.8))
	draw_set_transform(Vector2.ZERO)


func _draw_solar_wing(center: Vector2, side: float) -> void:
	draw_line(center, center + Vector2(0, side * 18), Color(0.30, 0.38, 0.48), 3.0)
	var panel := Rect2(center.x - 52, center.y + side * 18 - (0 if side > 0 else 38), 104, 38)
	draw_rect(panel, Color(0.08, 0.13, 0.20))
	draw_rect(panel, Color(0.24, 0.42, 0.62), false, 1.2)
	for i in range(1, 5):
		draw_line(Vector2(panel.position.x + float(i) * 20.0, panel.position.y),
			Vector2(panel.position.x + float(i) * 20.0, panel.end.y), Color(accent.r, accent.g, accent.b, 0.25), 1.0)
	draw_line(Vector2(panel.position.x, panel.position.y + 19), Vector2(panel.end.x, panel.position.y + 19),
		Color(accent.r, accent.g, accent.b, 0.25), 1.0)


func _draw_turret(pos: Vector2, gold: Color) -> void:
	draw_circle(pos, 7.0, Color(0.10, 0.14, 0.20))
	draw_circle(pos, 4.5, Color(0.26, 0.33, 0.42))
	var aim := Vector2(cos(_t * 1.3 + pos.x), sin(_t * 1.3 + pos.x))
	draw_line(pos, pos + aim * 10.0, gold, 2.0)
	draw_circle(pos + aim * 10.0, 1.5, Color(1.0, 0.8, 0.4, 0.9))


func _draw_outpost() -> void:
	var steel := Color(0.16, 0.24, 0.24)
	var dark := Color(0.08, 0.13, 0.14)
	var light := Color(0.30, 0.46, 0.44)
	var gold := Color("#ffcf6b")

	# shadow
	draw_set_transform(Vector2(3, 5))
	draw_circle(Vector2.ZERO, 42.0, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)

	# central module
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30, -34), Vector2(22, -34), Vector2(34, -18), Vector2(34, 18),
		Vector2(22, 34), Vector2(-30, 34), Vector2(-38, 18), Vector2(-38, -18),
	]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-26, -28), Vector2(18, -28), Vector2(28, -15), Vector2(28, 15),
		Vector2(18, 28), Vector2(-26, 28), Vector2(-32, 15), Vector2(-32, -15),
	]), steel)
	draw_polyline(PackedVector2Array([
		Vector2(-26, -28), Vector2(18, -28), Vector2(28, -15), Vector2(28, 15),
		Vector2(18, 28), Vector2(-26, 28), Vector2(-32, 15), Vector2(-32, -15), Vector2(-26, -28),
	]), accent, 1.5)
	# drill arms
	for side in [-1.0, 1.0]:
		var root := Vector2(0, side * 16)
		draw_line(root, Vector2(62, side * 30), light, 4.0)
		draw_line(Vector2(62, side * 30), Vector2(84, side * 24), Color(0.40, 0.55, 0.55), 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(84, side * 24), Vector2(96, side * 20), Vector2(84, side * 16),
		]), Color(0.56, 0.68, 0.68))
		for i in range(3):
			draw_circle(Vector2(70 + i * 7, side * (29 - i * 2)), 2.0, gold)
	# storage tanks
	for i in range(2):
		var p := Vector2(-16 + i * 26, 44)
		draw_circle(p, 10.0, dark)
		draw_circle(p, 7.0, light)
		draw_circle(p, 3.5, Color(0.22, 0.34, 0.34))
	# solar panel
	draw_rect(Rect2(-50, -62, 54, 20), Color(0.08, 0.13, 0.16))
	draw_rect(Rect2(-50, -62, 54, 20), Color(0.25, 0.50, 0.48), false, 1.0)
	for i in range(1, 4):
		draw_line(Vector2(-50 + i * 13, -62), Vector2(-50 + i * 13, -42), Color(accent.r, accent.g, accent.b, 0.3), 1.0)
	draw_line(Vector2(-24, -42), Vector2(-20, -28), light, 2.0)
	# crane
	draw_line(Vector2(24, -30), Vector2(46, -48), light, 2.5)
	draw_line(Vector2(46, -48), Vector2(46, -30), accent, 1.5)
	draw_circle(Vector2(46, -30), 2.0, gold)
	# running lights
	draw_circle(Vector2(0, 0), 5.0, Color(accent.r, accent.g, accent.b, 0.5))
	draw_circle(Vector2(0, 0), 2.2, Color(1, 1, 1, 0.9))
	for i in range(4):
		var a := TAU * float(i) / 4.0 + _t * 0.3
		draw_circle(Vector2(cos(a), sin(a)) * 30.0, 1.6, Color(accent.r, accent.g, accent.b, 0.7))
	if _factory_defense > 0.0:
		_draw_turret(Vector2(-28, -20), gold)
	if _factory_damaged > 0:
		draw_circle(Vector2(14, 14), 4.0, Color(1.0, 0.3, 0.2, 0.35))
