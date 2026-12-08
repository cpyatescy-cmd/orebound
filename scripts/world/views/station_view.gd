extends UnitView
class_name StationView
## Presentation for stations. Station owns docking, factory summary polling and
## the name label; this view draws the hull. A `assets/visuals/stations/<tier>/`
## set swaps in sprite art while the docking envelope stays procedural.

var tier := "hub"
var visual := ""
var accent := Color("#4fd1ff")
var docking_radius := 240.0
var _t := 0.0
var _factory_defense := 0.0
var _factory_modules := 0
var _factory_damaged := 0


func _ready() -> void:
	# Hull art is 10% larger than the original models for a stronger sense of
	# scale. The docking envelope compensates in _draw_docking_envelope so the
	# gameplay docking radius stays exact.
	scale = Vector2(1.1, 1.1)


func apply_state(state: Dictionary) -> void:
	tier = String(state.get("tier", tier))
	visual = String(state.get("visual", visual))
	accent = state.get("accent", accent)
	docking_radius = float(state.get("docking_radius", docking_radius))
	_t = float(state.get("t", 0.0))
	_factory_defense = float(state.get("factory_defense", 0.0))
	_factory_modules = int(state.get("factory_modules", 0))
	_factory_damaged = int(state.get("factory_damaged", 0))
	ensure_sprite("stations/" + tier, VisualAssets.sprite_scale())
	queue_redraw()


func uses_sprite() -> bool:
	return sprite_ready


func _draw() -> void:
	_draw_docking_envelope()
	if sprite_ready:
		return
	match visual:
		"bastion":
			_draw_bastion()
		"refinery":
			_draw_refinery()
		"research":
			_draw_research()
		"habitat":
			_draw_habitat()
		"shipyard":
			_draw_shipyard()
		_:
			if tier in ["hub", "commerce"]:
				_draw_hub()
			else:
				_draw_outpost()


func _draw_docking_envelope() -> void:
	var ring := docking_radius / 1.1
	draw_arc(Vector2.ZERO, ring, 0.0, TAU, 96, Color(accent.r, accent.g, accent.b, 0.09), 2.0)
	draw_arc(Vector2.ZERO, ring * 0.72, 0.0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.05), 1.0)
	var blink := 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 3.0))
	for i in range(6):
		var a := TAU * float(i) / 6.0 + _t * 0.15
		draw_circle(Vector2(cos(a), sin(a)) * ring, 4.0, Color(accent.r, accent.g, accent.b, blink))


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


func _draw_bastion() -> void:
	var steel := Color(0.17, 0.21, 0.27)
	var dark := Color(0.08, 0.11, 0.15)
	var light := Color(0.35, 0.42, 0.50)
	var gold := Color("#ffcf6b")
	draw_set_transform(Vector2(4, 6))
	draw_colored_polygon(_ring_points(116.0, 8, PI / 8.0), Color(0, 0, 0, 0.30))
	draw_set_transform(Vector2.ZERO)
	var outer := _ring_points(112.0, 8, PI / 8.0)
	draw_colored_polygon(outer, dark)
	var inner := _ring_points(94.0, 8, PI / 8.0)
	draw_colored_polygon(inner, steel)
	_outline_points(outer, light, 1.4)
	_outline_points(inner, accent, 1.2)
	for i in range(8):
		var a := PI / 8.0 + TAU * float(i) / 8.0
		draw_line(Vector2(cos(a), sin(a)) * 96.0, Vector2(cos(a), sin(a)) * 112.0,
			light.darkened(0.15), 2.0)
	# fortress block
	draw_rect(Rect2(-48, -40, 96, 80), dark)
	draw_rect(Rect2(-42, -34, 84, 68), steel)
	draw_rect(Rect2(-42, -34, 84, 68), accent, false, 1.2)
	# reactor core
	var pulse := 0.6 + 0.4 * (0.5 + 0.5 * sin(_t * 2.0))
	draw_circle(Vector2.ZERO, 22.0, Color(accent.r, accent.g, accent.b, 0.16))
	draw_circle(Vector2.ZERO, 14.0, Color(accent.r, accent.g, accent.b, 0.5 * pulse))
	draw_circle(Vector2.ZERO, 6.0, Color(1, 1, 1, 0.9 * pulse))
	# docking arms
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(side * 96.0 - 8.0, -12, 16, 24), steel)
		draw_rect(Rect2(-8, side * 96.0 - 12.0, 16, 24), steel)
		draw_rect(Rect2(side * 96.0 - 12.0, -5, 8, 10), dark)
		draw_rect(Rect2(-5, side * 96.0 - 12.0, 10, 8), dark)
	# turrets and point defence
	for pos in [Vector2(-58, -42), Vector2(58, -42), Vector2(-58, 42), Vector2(58, 42)]:
		_draw_turret(pos, gold)
	for i in range(8):
		var a := PI / 8.0 + TAU * float(i) / 8.0
		draw_circle(Vector2(cos(a), sin(a)) * 104.0, 1.6,
			Color(accent.r, accent.g, accent.b, 0.8))
	if _factory_defense > 0.0:
		_draw_turret(Vector2(0, 52), gold)
	if _factory_damaged > 0:
		draw_circle(Vector2(-30, -20), 6.0, Color(1.0, 0.3, 0.2, 0.3))


func _draw_refinery() -> void:
	var steel := Color(0.17, 0.21, 0.26)
	var dark := Color(0.08, 0.11, 0.14)
	var light := Color(0.34, 0.40, 0.47)
	var gold := Color("#ffcf6b")
	var heat := Color(1.0, 0.55, 0.22)
	draw_set_transform(Vector2(4, 6))
	draw_rect(Rect2(-124, -44, 248, 88), Color(0, 0, 0, 0.30))
	draw_set_transform(Vector2.ZERO)
	# spine truss
	draw_rect(Rect2(-120, -12, 240, 24), dark)
	draw_rect(Rect2(-116, -8, 232, 16), steel)
	for i in range(8):
		var x := -112.0 + float(i) * 32.0
		draw_line(Vector2(x, -12), Vector2(x + 16, 12), light.darkened(0.25), 1.0)
		draw_line(Vector2(x, 12), Vector2(x + 16, -12), light.darkened(0.25), 1.0)
	# central processing block
	draw_rect(Rect2(-44, -40, 88, 80), dark)
	draw_rect(Rect2(-38, -34, 76, 68), steel)
	draw_rect(Rect2(-38, -34, 76, 68), accent, false, 1.2)
	for i in range(3):
		var cx := -22.0 + float(i) * 22.0
		draw_circle(Vector2(cx, -6), 8.0, dark)
		draw_circle(Vector2(cx, -6), 5.0, light)
		draw_circle(Vector2(cx, -6), 2.6, Color(heat.r, heat.g, heat.b, 0.85))
		draw_line(Vector2(cx, -14), Vector2(cx, -30), Color(0.30, 0.36, 0.42), 3.0)
		draw_circle(Vector2(cx, -31), 2.0, Color(heat.r, heat.g, heat.b, 0.55))
	# side tanks and pipes
	for side in [-1.0, 1.0]:
		var p := Vector2(side * 84.0, 0)
		draw_circle(p, 20.0, dark)
		draw_circle(p, 16.0, light)
		draw_circle(p, 11.0, steel)
		draw_arc(p, 20.0, 0.0, TAU, 24, accent.darkened(0.35), 1.2)
		draw_line(p + Vector2(0, -18), p + Vector2(0, 18), accent, 1.0)
		draw_line(Vector2(side * 64.0, 0), Vector2(side * 44.0, 0), light, 3.0)
	# solar wing
	var panel := Rect2(-146, -54, 24, 108)
	draw_rect(panel, Color(0.07, 0.11, 0.18))
	draw_rect(panel, Color(0.25, 0.48, 0.66), false, 1.0)
	for i in range(1, 4):
		draw_line(Vector2(panel.position.x, panel.position.y + float(i) * 27.0),
			Vector2(panel.end.x, panel.position.y + float(i) * 27.0),
			Color(accent.r, accent.g, accent.b, 0.25), 0.9)
	draw_line(Vector2(-120, 0), Vector2(-122, 0), light, 3.0)
	# crane
	draw_line(Vector2(104, -36), Vector2(126, -48), light, 2.4)
	draw_line(Vector2(126, -48), Vector2(126, -24), accent, 1.4)
	draw_circle(Vector2(126, -24), 2.2, gold)
	for i in range(3):
		draw_circle(Vector2(-30.0 + float(i) * 30.0, 34), 1.6, gold)
	if _factory_defense > 0.0:
		_draw_turret(Vector2(62, 34), gold)
	if _factory_damaged > 0:
		draw_circle(Vector2(20, -26), 5.0, Color(1.0, 0.3, 0.2, 0.35))


func _draw_research() -> void:
	var steel := Color(0.18, 0.22, 0.28)
	var dark := Color(0.08, 0.12, 0.18)
	var light := Color(0.36, 0.44, 0.54)
	draw_set_transform(Vector2(4, 6))
	draw_rect(Rect2(-132, -58, 264, 116), Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	# solar wings
	for side in [-1.0, 1.0]:
		var panel := Rect2(side * 100.0 - 36.0, -58, 72, 116)
		draw_rect(panel, Color(0.07, 0.12, 0.19))
		draw_rect(panel, Color(0.26, 0.50, 0.72), false, 1.2)
		for i in range(1, 5):
			draw_line(Vector2(panel.position.x + float(i) * 14.4, panel.position.y),
				Vector2(panel.position.x + float(i) * 14.4, panel.end.y),
				Color(accent.r, accent.g, accent.b, 0.25), 0.9)
		for i in range(1, 5):
			draw_line(Vector2(panel.position.x, panel.position.y + float(i) * 23.2),
				Vector2(panel.end.x, panel.position.y + float(i) * 23.2),
				Color(accent.r, accent.g, accent.b, 0.20), 0.9)
		draw_line(Vector2(side * 36.0, 0), Vector2(side * 64.0, 0), light, 4.0)
	# central ring
	draw_circle(Vector2.ZERO, 36.0, dark)
	draw_circle(Vector2.ZERO, 30.0, steel)
	draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 48, accent, 1.6)
	draw_arc(Vector2.ZERO, 24.0, _t * 0.8, _t * 0.8 + 4.6, 24, light, 1.2)
	draw_circle(Vector2.ZERO, 12.0, Color(accent.r, accent.g, accent.b, 0.35))
	draw_circle(Vector2.ZERO, 5.0, Color(1, 1, 1, 0.9))
	# dish and lab pods
	draw_circle(Vector2(0, -52), 10.0, dark)
	draw_circle(Vector2(0, -52), 7.0, light)
	draw_line(Vector2(0, -52), Vector2(8, -59), accent, 1.2)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(-26, side * 56.0 - 10.0, 52, 20), steel)
		draw_rect(Rect2(-20, side * 56.0 - 6.0, 40, 12), Color(accent.r, accent.g, accent.b, 0.18))
		for i in range(3):
			draw_circle(Vector2(-14.0 + float(i) * 14.0, side * 56.0), 1.4, Color(0.7, 0.9, 1.0, 0.8))
	# science running lights
	for i in range(4):
		var a := TAU * float(i) / 4.0 + _t * 0.25
		draw_circle(Vector2(cos(a), sin(a)) * 42.0, 1.4, Color(accent.r, accent.g, accent.b, 0.8))
	if _factory_damaged > 0:
		draw_circle(Vector2(-24, 18), 4.0, Color(1.0, 0.3, 0.2, 0.3))


func _draw_habitat() -> void:
	var steel := Color(0.18, 0.23, 0.28)
	var dark := Color(0.07, 0.11, 0.14)
	var light := Color(0.37, 0.45, 0.52)
	var green := Color(0.45, 0.95, 0.62)
	draw_set_transform(Vector2(4, 6))
	draw_circle(Vector2.ZERO, 106.0, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	# solar panels
	for side in [-1.0, 1.0]:
		var panel := Rect2(side * 112.0 - 12.0, -46, 24, 92)
		draw_rect(panel, Color(0.07, 0.12, 0.18))
		draw_rect(panel, Color(0.25, 0.48, 0.66), false, 1.0)
		for i in range(1, 4):
			draw_line(Vector2(panel.position.x, panel.position.y + float(i) * 23.0),
				Vector2(panel.end.x, panel.position.y + float(i) * 23.0),
				Color(accent.r, accent.g, accent.b, 0.22), 0.9)
		draw_line(Vector2(side * 60.0, 0), Vector2(side * 100.0, 0), light, 3.0)
	# outer ring
	draw_arc(Vector2.ZERO, 98.0, 0.0, TAU, 96, dark, 14.0)
	draw_arc(Vector2.ZERO, 98.0, 0.0, TAU, 96, steel, 10.0)
	# biosphere band
	draw_arc(Vector2.ZERO, 78.0, 0.0, TAU, 80, Color(0.35, 0.75, 0.50, 0.22), 8.0)
	draw_arc(Vector2.ZERO, 78.0, 0.0, TAU, 80, Color(green.r, green.g, green.b, 0.55), 2.0)
	# spokes
	for i in range(4):
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var inner := Vector2(cos(a), sin(a)) * 34.0
		var outer := Vector2(cos(a), sin(a)) * 98.0
		draw_line(inner, outer, light, 3.0)
	# hub
	draw_circle(Vector2.ZERO, 34.0, dark)
	draw_circle(Vector2.ZERO, 28.0, steel)
	draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 32, accent, 1.4)
	var pulse := 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * 1.8))
	draw_circle(Vector2.ZERO, 10.0, Color(green.r, green.g, green.b, 0.35 * pulse))
	draw_circle(Vector2.ZERO, 4.0, Color(1, 1, 1, 0.9))
	# habitat modules and windows
	for i in range(4):
		var a := TAU * float(i) / 4.0
		var p := Vector2(cos(a), sin(a)) * 88.0
		draw_rect(Rect2(p - Vector2(14, 9), Vector2(28, 18)), dark)
		draw_rect(Rect2(p - Vector2(11, 7), Vector2(22, 14)), light)
		for k in range(3):
			draw_circle(p + Vector2(-6.0 + float(k) * 6.0, 0), 1.3, Color(0.75, 1.0, 0.85, 0.8))
	# running lights
	for i in range(6):
		var a := TAU * float(i) / 6.0 + _t * 0.1
		draw_circle(Vector2(cos(a), sin(a)) * 106.0, 1.5, Color(green.r, green.g, green.b, 0.7))
	if _factory_damaged > 0:
		draw_circle(Vector2(30, -20), 4.0, Color(1.0, 0.3, 0.2, 0.3))


func _draw_shipyard() -> void:
	var steel := Color(0.18, 0.22, 0.27)
	var dark := Color(0.07, 0.10, 0.14)
	var light := Color(0.36, 0.42, 0.50)
	var gold := Color("#ffcf6b")
	draw_set_transform(Vector2(4, 6))
	draw_rect(Rect2(-130, -72, 260, 144), Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	# rails
	for y in [-46.0, 46.0]:
		draw_rect(Rect2(-126, y - 8.0, 252, 16), dark)
		draw_rect(Rect2(-122, y - 4.0, 244, 8), steel)
	# cross beams
	for i in range(7):
		var x := -108.0 + float(i) * 36.0
		draw_rect(Rect2(x, -46, 6, 92), steel.darkened(0.22))
		draw_line(Vector2(x + 3, -46), Vector2(x + 3, 46), light.darkened(0.3), 1.0)
	# central dock
	draw_rect(Rect2(-50, -30, 100, 60), dark)
	draw_rect(Rect2(-44, -24, 88, 48), steel)
	# hull under construction
	var frame := PackedVector2Array([
		Vector2(34, 0), Vector2(22, -10), Vector2(2, -13), Vector2(-20, -11),
		Vector2(-30, -5), Vector2(-30, 5), Vector2(-20, 11), Vector2(2, 13), Vector2(22, 10),
	])
	draw_colored_polygon(frame, Color(0.29, 0.34, 0.40))
	_outline_points(frame, accent, 1.2)
	draw_line(Vector2(20, 0), Vector2(-16, 0), accent.darkened(0.2), 1.0)
	for i in range(3):
		draw_line(Vector2(-14.0 + float(i) * 14.0, -9), Vector2(-14.0 + float(i) * 14.0, 9),
			light.darkened(0.35), 0.9)
	# clamps
	for side in [-1.0, 1.0]:
		draw_line(Vector2(side * 44.0, -24), Vector2(side * 58.0, -38), light, 4.0)
		draw_line(Vector2(side * 44.0, 24), Vector2(side * 58.0, 38), light, 4.0)
		draw_circle(Vector2(side * 58.0, -38), 3.0, gold)
		draw_circle(Vector2(side * 58.0, 38), 3.0, gold)
	# gantry cranes
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 102.0
		draw_rect(Rect2(x - 6.0, -64, 12, 128), steel.darkened(0.18))
		draw_line(Vector2(x, -64), Vector2(x - side * 42.0, -82), light, 3.0)
		draw_line(Vector2(x - side * 42.0, -82), Vector2(x - side * 42.0, -52), accent, 1.4)
		draw_circle(Vector2(x - side * 42.0, -50), 2.4, gold)
	# work lights and status
	for i in range(4):
		draw_circle(Vector2(-54.0 + float(i) * 36.0, 58), 1.6, gold)
	draw_circle(Vector2(0, -34), 2.0, Color("#6ee7a8"))
	if _factory_defense > 0.0:
		_draw_turret(Vector2(74, -56), gold)
	if _factory_damaged > 0:
		draw_circle(Vector2(-18, 12), 5.0, Color(1.0, 0.3, 0.2, 0.32))


func _ring_points(radius: float, count: int, offset: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(count):
		var a := offset + TAU * float(i) / float(count)
		points.append(Vector2(cos(a), sin(a)) * radius)
	return points


func _outline_points(points: PackedVector2Array, colour: Color, width: float) -> void:
	var loop := points.duplicate()
	loop.append(points[0])
	draw_polyline(loop, colour, width, true)
