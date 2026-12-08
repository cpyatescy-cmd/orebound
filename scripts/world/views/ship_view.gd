extends UnitView
class_name ShipView
## Presentation for the player ship. Ship owns flight, fuel, weapons and mining;
## this view owns everything visual. With `assets/visuals/ships/<id>/` present it
## shows a normal-mapped sprite and keeps only shield/weapon feedback procedural.

var ship_id := "kestrel"
var shape := "dart"
var visual := ""
var hull_color := Color("#dbe7f3")
var accent := Color("#4fd1ff")
var thrusting := false
var time := 0.0
var shield := 0.0
var shield_max := 0.0
var _shot_time := 0.0
var _shot_target := Vector2.ZERO
var _shot_hit := true
var _shot_class := "gun"
var _projectiles: Array = []
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font


func apply_state(state: Dictionary) -> void:
	ship_id = String(state.get("ship_id", ship_id))
	shape = String(state.get("shape", shape))
	visual = String(state.get("visual", visual))
	hull_color = state.get("hull_color", hull_color)
	accent = state.get("accent", accent)
	thrusting = bool(state.get("thrusting", false))
	time = float(state.get("t", 0.0))
	shield = float(state.get("shield", 0.0))
	shield_max = float(state.get("shield_max", 0.0))
	_shot_time = float(state.get("shot_time", 0.0))
	_shot_target = state.get("shot_target", Vector2.ZERO)
	_shot_hit = bool(state.get("shot_hit", true))
	_shot_class = String(state.get("shot_class", "gun"))
	_projectiles = state.get("projectiles", [])
	ensure_sprite("ships/" + ship_id, VisualAssets.sprite_scale())
	queue_redraw()


func uses_sprite() -> bool:
	return sprite_ready


func _draw() -> void:
	if sprite_ready:
		# The hull is a sprite behind us; keep gameplay feedback readable.
		_draw_shield_ring()
		_draw_weapon()
		_draw_projectiles()
		return
	if not visual.is_empty():
		_draw_shield()
		HullArt.draw(self, visual, hull_color, accent, thrusting, time, 0.72)
		_draw_weapon()
		_draw_projectiles()
		return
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
	if shield_max <= 0.0 or shield <= 0.0:
		return
	var frac := clampf(shield / shield_max, 0.0, 1.0)
	var col := Color(0.31, 0.82, 1.0, 0.14 + 0.18 * frac)
	draw_circle(Vector2.ZERO, 26.0, col)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(0.31, 0.82, 1.0, 0.55), 1.2)


func _draw_shield_ring() -> void:
	if shield_max <= 0.0 or shield <= 0.0:
		return
	var frac := clampf(shield / shield_max, 0.0, 1.0)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(0.31, 0.82, 1.0, 0.35 + 0.25 * frac), 1.4)


func _draw_weapon() -> void:
	if _shot_time <= 0.0:
		return
	var end := _shot_target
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
				var offset := Vector2(cos(time * 6.0 + float(i) * TAU / 3.0),
					sin(time * 6.0 + float(i) * TAU / 3.0)) * 7.0
				draw_circle(end + offset, 1.4, color)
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
			draw_line(pos + side - dir * 9.0, pos + side, Color(1.0, 0.70, 0.35, 0.9), 2.0)
			draw_circle(pos + side, 1.8, Color(1.0, 0.86, 0.55, 0.95))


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
			draw_rect(Rect2(Vector2(-13, -10), Vector2(9, 5)), hull_color.darkened(0.35))
			draw_rect(Rect2(Vector2(-13, 5), Vector2(9, 5)), hull_color.darkened(0.35))
			draw_line(Vector2(-2, -11), Vector2(7, -11), accent, 1.1)
			draw_line(Vector2(-2, 11), Vector2(7, 11), accent, 1.1)
			draw_rect(Rect2(Vector2(-6, -7), Vector2(4, 14)), accent.darkened(0.45), false, 1.0)
			draw_line(Vector2(-17, -6), Vector2(-17, 6), Color("#ffcf6b"), 2.0)
		"hauler":
			for i in range(3):
				var x := -15.0 + float(i) * 10.0
				var r := Rect2(Vector2(x, -9.0), Vector2(8.5, 18.0))
				draw_rect(r, hull_color.darkened(0.28))
				draw_rect(r, accent.darkened(0.42), false, 1.1)
				draw_line(Vector2(x + 1.5, -5), Vector2(x + 7.0, -5), accent, 0.9)
				draw_line(Vector2(x + 1.5, 5), Vector2(x + 7.0, 5), accent, 0.9)
			draw_line(Vector2(12, -10), Vector2(12, 10), hull_color.lightened(0.24), 1.8)
			draw_line(Vector2(4, -10), Vector2(6, -17), accent.darkened(0.2), 1.4)
			draw_line(Vector2(6, -17), Vector2(14, -17), accent, 1.4)
			draw_circle(Vector2(4, -10), 1.4, accent.lightened(0.2))
			draw_rect(Rect2(Vector2(-23, -4), Vector2(3, 8)), hull_color.darkened(0.45))
		"arrow":
			draw_line(Vector2(27, 0), Vector2(2, 0), accent.darkened(0.10), 1.3)
			draw_line(Vector2(8, -4), Vector2(-9, -5), hull_color.lightened(0.30), 1.0)
			draw_line(Vector2(8, 4), Vector2(-9, 5), hull_color.lightened(0.30), 1.0)
			for y in [-1.0, 1.0]:
				draw_rect(Rect2(Vector2(3, y * 7.0 - 1), Vector2(13, 2)), hull_color.darkened(0.4))
				draw_circle(Vector2(17, y * 7.0), 1.2, Color("#ff8a5c"))
			draw_line(Vector2(-8, -4), Vector2(-14, 0), accent, 1.0)
			draw_line(Vector2(-8, 4), Vector2(-14, 0), accent, 1.0)
		"cruiser":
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
			draw_line(Vector2(24, -4.5), Vector2(28, -3.5), Color("#6ee7a8"), 1.2)
			draw_line(Vector2(24, 4.5), Vector2(28, 3.5), Color("#ff6b6b"), 1.2)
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
			draw_rect(Rect2(Vector2(30, -1.6), Vector2(18, 3.2)), hull_color.darkened(0.52))
			draw_line(Vector2(47, 0), Vector2(51, 0), Color("#ffcf6b"), 1.7)
		_:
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
