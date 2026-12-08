extends RefCounted
class_name HullArt
## Shared procedural ship art built from the reference sheets. Every family is
## drawn top-down with +X forward in a canonical ~70-unit frame; callers pass a
## transform scale. Player and NPC hulls use the first six families; pirates use
## the last six.

const PLAYER_FAMILIES := ["scout", "corvette", "survey", "destroyer", "freighter", "frigate"]
const PIRATE_FAMILIES := ["stinger", "scavenger", "cutthroat", "ravager", "marauder", "bloodhound"]


static func draw(canvas: CanvasItem, family: String, hull: Color, accent: Color,
		thrusting: bool, t: float, art_scale: float = 1.0) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(art_scale, art_scale))
	match family:
		"scout":
			_scout(canvas, hull, accent, thrusting, t)
		"corvette":
			_corvette(canvas, hull, accent, thrusting, t)
		"survey":
			_survey(canvas, hull, accent, thrusting, t)
		"destroyer":
			_destroyer(canvas, hull, accent, thrusting, t)
		"freighter":
			_freighter(canvas, hull, accent, thrusting, t)
		"frigate":
			_frigate(canvas, hull, accent, thrusting, t)
		"stinger":
			_stinger(canvas, hull, accent, thrusting, t)
		"scavenger":
			_scavenger(canvas, hull, accent, thrusting, t)
		"cutthroat":
			_cutthroat(canvas, hull, accent, thrusting, t)
		"ravager":
			_ravager(canvas, hull, accent, thrusting, t)
		"marauder":
			_marauder(canvas, hull, accent, thrusting, t)
		"bloodhound":
			_bloodhound(canvas, hull, accent, thrusting, t)
		_:
			_scout(canvas, hull, accent, thrusting, t)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ helpers

static func _poly(canvas: CanvasItem, points: Array, colour: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points), colour)


static func _outline(canvas: CanvasItem, points: Array, colour: Color, width: float) -> void:
	var loop := PackedVector2Array(points)
	loop.append(points[0])
	canvas.draw_polyline(loop, colour, width, true)


static func _mirror(points: Array) -> Array:
	var out: Array = []
	for p in points:
		out.append(Vector2(p.x, -p.y))
	return out


static func _both(canvas: CanvasItem, points: Array, colour: Color, outline: Color = Color.TRANSPARENT) -> void:
	_poly(canvas, points, colour)
	_poly(canvas, _mirror(points), colour)
	if outline.a > 0.0:
		_outline(canvas, points, outline, 1.0)
		_outline(canvas, _mirror(points), outline, 1.0)


static func _engine(canvas: CanvasItem, x: float, y: float, accent: Color, thrusting: bool, t: float) -> void:
	canvas.draw_rect(Rect2(Vector2(x - 2.0, y - 3.2), Vector2(4.0, 6.4)), Color(0.10, 0.12, 0.16))
	canvas.draw_circle(Vector2(x - 2.4, y), 1.5, Color(accent.r, accent.g, accent.b, 0.7))
	if thrusting:
		var flicker := 9.0 + 4.0 * sin(t * 26.0 + y * 1.7)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 2.0, y - 2.4), Vector2(x - 2.0 - flicker, y), Vector2(x - 2.0, y + 2.4),
		]), Color(0.42, 0.78, 1.0, 0.72))
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 2.0, y - 1.0), Vector2(x - 2.0 - flicker * 0.55, y), Vector2(x - 2.0, y + 1.0),
		]), Color(1.0, 0.95, 0.72, 0.9))


static func _cockpit(canvas: CanvasItem, x: float, y: float, radius: float, accent: Color) -> void:
	canvas.draw_circle(Vector2(x, y), radius + 0.8, Color(0.08, 0.11, 0.16, 0.95))
	canvas.draw_circle(Vector2(x, y), radius, accent.darkened(0.18))
	canvas.draw_circle(Vector2(x + 0.6, y - 0.6), radius * 0.38, Color(1, 1, 1, 0.9))


static func _stripe(canvas: CanvasItem, x: float, y: float, w: float, h: float, colour: Color) -> void:
	canvas.draw_rect(Rect2(Vector2(x, y), Vector2(w, h)), colour)


# ------------------------------------------------------------------ player

static func _scout(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.38)
	var edge := accent.darkened(0.2)
	_both(canvas, [
		Vector2(8, -5), Vector2(-10, -26), Vector2(-25, -22), Vector2(-15, -6),
	], hull.darkened(0.16), edge)
	_both(canvas, [
		Vector2(2, -5), Vector2(-7, -14), Vector2(-16, -12), Vector2(-10, -5),
	], hull.darkened(0.30), edge)
	_poly(canvas, [
		Vector2(40, 0), Vector2(20, -5), Vector2(5, -7), Vector2(-16, -6),
		Vector2(-23, 0), Vector2(-16, 6), Vector2(5, 7), Vector2(20, 5),
	], hull)
	_outline(canvas, [
		Vector2(40, 0), Vector2(20, -5), Vector2(5, -7), Vector2(-16, -6),
		Vector2(-23, 0), Vector2(-16, 6), Vector2(5, 7), Vector2(20, 5),
	], seam, 1.3)
	_poly(canvas, [
		Vector2(39, 0), Vector2(18, -3), Vector2(9, -4), Vector2(9, 4), Vector2(18, 3),
	], hull.lightened(0.22))
	canvas.draw_line(Vector2(6, 0), Vector2(-15, 0), seam, 1.2)
	# sensor fin and scanning vanes
	canvas.draw_line(Vector2(14, 0), Vector2(24, 0), accent, 1.4)
	canvas.draw_line(Vector2(-4, -6), Vector2(-9, -13), accent, 1.0)
	canvas.draw_line(Vector2(-4, 6), Vector2(-9, 13), accent, 1.0)
	_cockpit(canvas, 16, 0, 3.4, accent)
	_engine(canvas, -23, -7, accent, thrusting, t)
	_engine(canvas, -23, 7, accent, thrusting, t)
	canvas.draw_circle(Vector2(4, -6), 1.1, Color("#6ee7a8"))
	canvas.draw_circle(Vector2(4, 6), 1.1, Color("#ff6b6b"))


static func _corvette(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.42)
	var edge := accent.darkened(0.2)
	_both(canvas, [
		Vector2(6, -9), Vector2(-6, -18), Vector2(-18, -16), Vector2(-14, -8),
	], hull.darkened(0.22), edge)
	_poly(canvas, [
		Vector2(34, 0), Vector2(24, -8), Vector2(11, -12), Vector2(-14, -13),
		Vector2(-25, -9), Vector2(-28, 0), Vector2(-25, 9), Vector2(-14, 13),
		Vector2(11, 12), Vector2(24, 8),
	], hull)
	_outline(canvas, [
		Vector2(34, 0), Vector2(24, -8), Vector2(11, -12), Vector2(-14, -13),
		Vector2(-25, -9), Vector2(-28, 0), Vector2(-25, 9), Vector2(-14, 13),
		Vector2(11, 12), Vector2(24, 8),
	], seam, 1.4)
	# side weapon pods
	_both(canvas, [Vector2(2, -16), Vector2(14, -15), Vector2(16, -10), Vector2(0, -10)],
		hull.darkened(0.20), edge)
	_both(canvas, [Vector2(15, -13.5), Vector2(23, -13), Vector2(23, -11.5), Vector2(15, -12)],
		accent.darkened(0.15))
	# armour plating
	for y in [-7.0, 7.0]:
		canvas.draw_line(Vector2(-10, y), Vector2(16, y * 0.8), seam, 1.0)
		_stripe(canvas, -6, y - 1.2, 8, 2.4, hull.lightened(0.18))
	canvas.draw_line(Vector2(-2, -12), Vector2(-2, 12), seam, 1.1)
	_stripe(canvas, 16, -2.5, 8, 5.0, accent.darkened(0.35))
	_cockpit(canvas, 18, 0, 3.0, accent)
	_engine(canvas, -28, -6, accent, thrusting, t)
	_engine(canvas, -28, 6, accent, thrusting, t)
	canvas.draw_line(Vector2(-22, -4), Vector2(-10, -4), accent, 0.9)
	canvas.draw_line(Vector2(-22, 4), Vector2(-10, 4), accent, 0.9)


static func _survey(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.40)
	var edge := accent.darkened(0.2)
	# solar wings
	for side in [-1.0, 1.0]:
		var y: float = 18.0 * float(side)
		canvas.draw_line(Vector2(2, y), Vector2(2, y + 6 * side), Color(0.32, 0.40, 0.50), 2.6)
		var panel := Rect2(-14, y + (6 if side > 0 else -22), 30, 16)
		canvas.draw_rect(panel, Color(0.08, 0.14, 0.22))
		canvas.draw_rect(panel, Color(0.30, 0.52, 0.72), false, 1.0)
		for i in range(1, 4):
			canvas.draw_line(Vector2(panel.position.x + i * 7.5, panel.position.y),
				Vector2(panel.position.x + i * 7.5, panel.end.y), Color(accent.r, accent.g, accent.b, 0.3), 0.8)
	# hull spine
	_poly(canvas, [
		Vector2(42, 0), Vector2(26, -6), Vector2(9, -8), Vector2(-13, -8),
		Vector2(-28, -5), Vector2(-32, 0), Vector2(-28, 5), Vector2(-13, 8),
		Vector2(9, 8), Vector2(26, 6),
	], hull)
	_outline(canvas, [
		Vector2(42, 0), Vector2(26, -6), Vector2(9, -8), Vector2(-13, -8),
		Vector2(-28, -5), Vector2(-32, 0), Vector2(-28, 5), Vector2(-13, 8),
		Vector2(9, 8), Vector2(26, 6),
	], seam, 1.4)
	# central survey ring
	canvas.draw_circle(Vector2(6, 0), 9.0, hull.darkened(0.28))
	canvas.draw_arc(Vector2(6, 0), 9.0, 0.0, TAU, 26, accent, 1.4)
	canvas.draw_arc(Vector2(6, 0), 4.5, t * 1.4, t * 1.4 + 4.2, 16, accent, 1.6)
	canvas.draw_circle(Vector2(6, 0), 2.0, Color(1, 1, 1, 0.9))
	# sampling arms
	for side in [-1.0, 1.0]:
		var y: float = 7.0 * float(side)
		canvas.draw_line(Vector2(20, y), Vector2(35, y + 4 * side), Color(0.38, 0.46, 0.55), 2.0)
		canvas.draw_circle(Vector2(35, y + 4 * side), 2.4, hull.darkened(0.35))
		canvas.draw_line(Vector2(35, y + 4 * side), Vector2(38, y + 2 * side), accent, 1.2)
	# dish and lab domes
	canvas.draw_circle(Vector2(-20, 0), 6.0, hull.darkened(0.30))
	canvas.draw_line(Vector2(-20, 0), Vector2(-16, -5), accent, 1.2)
	_both(canvas, [Vector2(-8, -7), Vector2(0, -12), Vector2(8, -8), Vector2(0, -6)],
		hull.lightened(0.15), edge)
	_cockpit(canvas, 26, 0, 2.8, accent)
	_engine(canvas, -32, -4, accent, thrusting, t)
	_engine(canvas, -32, 4, accent, thrusting, t)


static func _destroyer(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.44)
	var edge := accent.darkened(0.22)
	_poly(canvas, [
		Vector2(46, 0), Vector2(36, -11), Vector2(21, -19), Vector2(2, -23),
		Vector2(-20, -25), Vector2(-35, -17), Vector2(-40, -7), Vector2(-40, 7),
		Vector2(-35, 17), Vector2(-20, 25), Vector2(2, 23), Vector2(21, 19), Vector2(36, 11),
	], hull)
	_outline(canvas, [
		Vector2(46, 0), Vector2(36, -11), Vector2(21, -19), Vector2(2, -23),
		Vector2(-20, -25), Vector2(-35, -17), Vector2(-40, -7), Vector2(-40, 7),
		Vector2(-35, 17), Vector2(-20, 25), Vector2(2, 23), Vector2(21, 19), Vector2(36, 11),
	], seam, 1.6)
	# layered armour
	for y in [-14.0, 14.0]:
		_stripe(canvas, -14, y - 3.5, 26, 7, hull.darkened(0.22))
		_stripe(canvas, -10, y - 2.0, 18, 4, hull.lightened(0.12))
		canvas.draw_line(Vector2(0, y), Vector2(24, y * 0.5), seam, 1.0)
	_poly(canvas, [
		Vector2(30, 0), Vector2(20, -6), Vector2(4, -8), Vector2(-8, -6),
		Vector2(-8, 6), Vector2(4, 8), Vector2(20, 6),
	], hull.lightened(0.10))
	# command tower
	canvas.draw_rect(Rect2(-20, -7, 18, 14), hull.darkened(0.30))
	canvas.draw_rect(Rect2(-16, -4, 10, 8), accent.darkened(0.35))
	canvas.draw_line(Vector2(-20, -10), Vector2(-20, -18), seam, 2.0)
	canvas.draw_circle(Vector2(-20, -19), 2.0, Color("#ff6b6b"))
	# turrets
	for pos in [Vector2(12, -11), Vector2(12, 11), Vector2(30, 0)]:
		canvas.draw_circle(pos, 4.5, hull.darkened(0.42))
		canvas.draw_circle(pos, 2.6, hull.lightened(0.22))
		canvas.draw_line(pos, pos + Vector2(8, 0), accent, 1.6)
	# engine bank
	for y in [-15.0, -5.0, 5.0, 15.0]:
		_engine(canvas, -40, y, accent, thrusting, t)
	_cockpit(canvas, 33, 0, 3.2, accent)
	_stripe(canvas, -36, -2, 10, 4, accent.darkened(0.3))


static func _freighter(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.42)
	var edge := accent.darkened(0.2)
	# cargo pods
	for side in [-1.0, 1.0]:
		var y: float = 15.0 * float(side)
		for i in range(3):
			var x := -16.0 + float(i) * 13.0
			var pod := Rect2(x, y - 6, 10, 12)
			canvas.draw_rect(pod, hull.darkened(0.20))
			canvas.draw_rect(pod, Color(accent.r, accent.g, accent.b, 0.28), false, 1.0)
			canvas.draw_line(Vector2(x + 2, y - 3), Vector2(x + 8, y - 3), accent, 0.8)
			canvas.draw_line(Vector2(x + 2, y + 3), Vector2(x + 8, y + 3), accent, 0.8)
		for i in range(4):
			var bx := -18.0 + float(i) * 11.0
			canvas.draw_line(Vector2(bx, y), Vector2(bx, 8 * side), seam, 1.2)
	# spine
	_poly(canvas, [
		Vector2(38, 0), Vector2(28, -7), Vector2(14, -9), Vector2(-22, -9),
		Vector2(-32, -5), Vector2(-34, 0), Vector2(-32, 5), Vector2(-22, 9),
		Vector2(14, 9), Vector2(28, 7),
	], hull)
	_outline(canvas, [
		Vector2(38, 0), Vector2(28, -7), Vector2(14, -9), Vector2(-22, -9),
		Vector2(-32, -5), Vector2(-34, 0), Vector2(-32, 5), Vector2(-22, 9),
		Vector2(14, 9), Vector2(28, 7),
	], seam, 1.4)
	# truss and docking clamps
	for i in range(3):
		var x := -20.0 + float(i) * 16.0
		canvas.draw_line(Vector2(x, -9), Vector2(x, 9), seam, 1.0)
	for side in [-1.0, 1.0]:
		canvas.draw_line(Vector2(26, 4 * side), Vector2(34, 8 * side), accent, 1.4)
	# bridge and lights
	_stripe(canvas, 26, -4, 8, 8, hull.lightened(0.18))
	_cockpit(canvas, 30, 0, 2.8, accent)
	_engine(canvas, -34, -5, accent, thrusting, t)
	_engine(canvas, -34, 5, accent, thrusting, t)
	canvas.draw_circle(Vector2(-30, -7), 1.2, Color("#ff6b6b"))
	canvas.draw_circle(Vector2(-30, 7), 1.2, Color("#6ee7a8"))


static func _frigate(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.42)
	var edge := accent.darkened(0.2)
	# nacelles
	for side in [-1.0, 1.0]:
		var y: float = 15.0 * float(side)
		canvas.draw_line(Vector2(2, y * 0.55), Vector2(2, y), Color(0.22, 0.28, 0.36), 2.4)
		_poly(canvas, [
			Vector2(18, y - 4), Vector2(4, y - 5), Vector2(-16, y - 4),
			Vector2(-20, y), Vector2(-16, y + 4), Vector2(4, y + 5), Vector2(18, y + 4),
		], hull.darkened(0.26))
		canvas.draw_circle(Vector2(16, y), 2.0, accent)
	# main hull
	_poly(canvas, [
		Vector2(46, 0), Vector2(30, -5), Vector2(15, -7), Vector2(0, -11),
		Vector2(-19, -13), Vector2(-30, -8), Vector2(-33, 0), Vector2(-30, 8),
		Vector2(-19, 13), Vector2(0, 11), Vector2(15, 7), Vector2(30, 5),
	], hull)
	_outline(canvas, [
		Vector2(46, 0), Vector2(30, -5), Vector2(15, -7), Vector2(0, -11),
		Vector2(-19, -13), Vector2(-30, -8), Vector2(-33, 0), Vector2(-30, 8),
		Vector2(-19, 13), Vector2(0, 11), Vector2(15, 7), Vector2(30, 5),
	], seam, 1.4)
	# spine cannon
	canvas.draw_rect(Rect2(-6, -2.4, 34, 4.8), hull.darkened(0.52))
	canvas.draw_line(Vector2(28, 0), Vector2(46, 0), accent, 1.4)
	# red identification stripes
	_both(canvas, [Vector2(-6, -12), Vector2(2, -12), Vector2(6, -8), Vector2(-4, -9)],
		Color(1.0, 0.42, 0.38, 0.75))
	for side in [-1.0, 1.0]:
		_stripe(canvas, -22, 4 * side - 1.5, 12, 3, accent.darkened(0.35))
	_cockpit(canvas, 26, 0, 3.0, accent)
	_engine(canvas, -33, -5, accent, thrusting, t)
	_engine(canvas, -33, 5, accent, thrusting, t)


# ------------------------------------------------------------------ pirates

static func _stinger(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.48)
	var rust := Color(0.62, 0.43, 0.34)
	_poly(canvas, [
		Vector2(32, 0), Vector2(18, -4), Vector2(4, -7), Vector2(-10, -11),
		Vector2(-20, -7), Vector2(-18, 0), Vector2(-20, 7), Vector2(-10, 11),
		Vector2(4, 7), Vector2(18, 4),
	], hull)
	_outline(canvas, [
		Vector2(32, 0), Vector2(18, -4), Vector2(4, -7), Vector2(-10, -11),
		Vector2(-20, -7), Vector2(-18, 0), Vector2(-20, 7), Vector2(-10, 11),
		Vector2(4, 7), Vector2(18, 4),
	], seam, 1.3)
	# forward harpoon prongs
	for side in [-1.0, 1.0]:
		canvas.draw_line(Vector2(16, 3 * side), Vector2(31, 1.5 * side), Color(0.35, 0.33, 0.32), 2.2)
		_poly(canvas, [Vector2(31, 1.5 * side), Vector2(35, 1.0 * side), Vector2(31, 0.3 * side)],
			Color(0.78, 0.74, 0.68))
	# battle scars and stripes
	_both(canvas, [Vector2(-8, -10), Vector2(2, -10), Vector2(6, -7), Vector2(-4, -7)], rust)
	_stripe(canvas, -6, -2, 14, 4, Color(0.85, 0.28, 0.24, 0.8))
	_stripe(canvas, -2, 3, 10, 2, Color(0.94, 0.90, 0.82, 0.5))
	_cockpit(canvas, 12, 0, 2.6, accent)
	_engine(canvas, -20, -6, accent, thrusting, t)
	_engine(canvas, -20, 6, accent, thrusting, t)
	canvas.draw_circle(Vector2(-14, 0), 2.0, Color(0.9, 0.4, 0.3, 0.8))


static func _scavenger(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.5)
	var rust := Color(0.60, 0.42, 0.34)
	# asymmetric main hull
	_poly(canvas, [
		Vector2(26, 0), Vector2(20, -8), Vector2(3, -12), Vector2(-14, -9),
		Vector2(-20, 0), Vector2(-14, 9), Vector2(3, 12), Vector2(20, 8),
	], hull)
	_outline(canvas, [
		Vector2(26, 0), Vector2(20, -8), Vector2(3, -12), Vector2(-14, -9),
		Vector2(-20, 0), Vector2(-14, 9), Vector2(3, 12), Vector2(20, 8),
	], seam, 1.3)
	# salvage dish
	canvas.draw_circle(Vector2(-1, -11), 6.5, hull.darkened(0.35))
	canvas.draw_circle(Vector2(-1, -11), 4.5, Color(0.30, 0.36, 0.42))
	canvas.draw_line(Vector2(-1, -11), Vector2(6, -16), accent, 1.2)
	# patch plates and exposed greebles
	_stripe(canvas, -12, 2, 12, 5, rust)
	_stripe(canvas, 0, 4, 9, 4, Color(0.72, 0.66, 0.56, 0.7))
	_stripe(canvas, -16, -4, 7, 3, Color(0.36, 0.34, 0.31))
	canvas.draw_line(Vector2(-18, -2), Vector2(-24, -7), Color(0.4, 0.38, 0.34), 1.4)
	# mismatched engines
	_engine(canvas, -20, -5, accent, thrusting, t)
	canvas.draw_circle(Vector2(-16, 6), 4.0, hull.darkened(0.5))
	canvas.draw_circle(Vector2(-16, 6), 2.0, Color(accent.r, accent.g, accent.b, 0.7))
	_cockpit(canvas, 12, 0, 2.4, accent)
	_stripe(canvas, 2, -3, 8, 2, Color(0.9, 0.3, 0.25, 0.7))


static func _cutthroat(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.48)
	var rust := Color(0.63, 0.44, 0.35)
	_poly(canvas, [
		Vector2(34, 0), Vector2(23, -7), Vector2(9, -12), Vector2(-8, -16),
		Vector2(-20, -13), Vector2(-25, -5), Vector2(-25, 5), Vector2(-20, 13),
		Vector2(-8, 16), Vector2(9, 12), Vector2(23, 7),
	], hull)
	_outline(canvas, [
		Vector2(34, 0), Vector2(23, -7), Vector2(9, -12), Vector2(-8, -16),
		Vector2(-20, -13), Vector2(-25, -5), Vector2(-25, 5), Vector2(-20, 13),
		Vector2(-8, 16), Vector2(9, 12), Vector2(23, 7),
	], seam, 1.3)
	# missile pods
	for side in [-1.0, 1.0]:
		_stripe(canvas, 10, 9 * side - 3, 12, 6, hull.darkened(0.28))
		for i in range(2):
			var tip := Vector2(23 + i * 3, 9 * side - 1.5 + i * 3 * side)
			_poly(canvas, [tip, tip + Vector2(4, 1.2 * side), tip + Vector2(0, 2.4 * side)],
				Color(0.9, 0.35, 0.28))
	# spikes
	for side in [-1.0, 1.0]:
		_poly(canvas, [Vector2(-20, 13 * side), Vector2(-31, 20 * side), Vector2(-24, 11 * side)],
			hull.darkened(0.25))
	# scars and stripes
	_both(canvas, [Vector2(-10, -14), Vector2(0, -14), Vector2(4, -10), Vector2(-6, -10)], rust)
	_stripe(canvas, -12, -2, 16, 4, Color(0.9, 0.30, 0.24, 0.8))
	_cockpit(canvas, 14, 0, 2.8, accent)
	for y in [-10.0, -3.0, 3.0, 10.0]:
		_engine(canvas, -25, y, accent, thrusting, t)


static func _ravager(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.5)
	var rust := Color(0.60, 0.41, 0.33)
	_poly(canvas, [
		Vector2(36, 0), Vector2(27, -8), Vector2(11, -13), Vector2(-10, -18),
		Vector2(-25, -13), Vector2(-30, -4), Vector2(-30, 4), Vector2(-25, 13),
		Vector2(-10, 18), Vector2(11, 13), Vector2(27, 8),
	], hull)
	_outline(canvas, [
		Vector2(36, 0), Vector2(27, -8), Vector2(11, -13), Vector2(-10, -18),
		Vector2(-25, -13), Vector2(-30, -4), Vector2(-30, 4), Vector2(-25, 13),
		Vector2(-10, 18), Vector2(11, 13), Vector2(27, 8),
	], seam, 1.4)
	# broadside pods
	for side in [-1.0, 1.0]:
		_stripe(canvas, -4, 13 * side - 4, 16, 8, hull.darkened(0.32))
		canvas.draw_line(Vector2(12, 13 * side), Vector2(24, 15 * side), accent, 1.6)
		canvas.draw_line(Vector2(-2, 13 * side), Vector2(-12, 15 * side), seam, 1.2)
	# prow blades
	for side in [-1.0, 1.0]:
		_poly(canvas, [Vector2(24, 4 * side), Vector2(38, 9 * side), Vector2(30, 16 * side)],
			hull.darkened(0.22))
	_both(canvas, [Vector2(-12, -16), Vector2(-2, -16), Vector2(2, -12), Vector2(-8, -12)], rust)
	# skull mark
	canvas.draw_circle(Vector2(-4, 0), 4.0, Color(0.86, 0.83, 0.76, 0.85))
	canvas.draw_circle(Vector2(-5.2, -1.2), 1.0, Color(0.08, 0.08, 0.08))
	canvas.draw_circle(Vector2(-2.8, -1.2), 1.0, Color(0.08, 0.08, 0.08))
	_cockpit(canvas, 18, 0, 3.0, accent)
	for y in [-9.0, -3.0, 3.0, 9.0]:
		_engine(canvas, -30, y, accent, thrusting, t)


static func _marauder(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.48)
	var rust := Color(0.62, 0.43, 0.34)
	# missile skids
	for side in [-1.0, 1.0]:
		var y: float = 16.0 * float(side)
		_stripe(canvas, -16, y - 5, 34, 10, hull.darkened(0.26))
		canvas.draw_rect(Rect2(-16, y - 5, 34, 10), Color(0.34, 0.36, 0.38), false, 1.0)
		for i in range(3):
			var x := 6.0 + float(i) * 7.0
			_poly(canvas, [Vector2(x, y - 2.6), Vector2(x + 6, y), Vector2(x, y + 2.6)],
				Color(0.92, 0.42, 0.32))
		canvas.draw_line(Vector2(-12, y), Vector2(-16, y), seam, 1.2)
	# spine
	_poly(canvas, [
		Vector2(38, 0), Vector2(26, -5), Vector2(10, -7), Vector2(-16, -7),
		Vector2(-26, -4), Vector2(-28, 0), Vector2(-26, 4), Vector2(-16, 7),
		Vector2(10, 7), Vector2(26, 5),
	], hull)
	_outline(canvas, [
		Vector2(38, 0), Vector2(26, -5), Vector2(10, -7), Vector2(-16, -7),
		Vector2(-26, -4), Vector2(-28, 0), Vector2(-26, 4), Vector2(-16, 7),
		Vector2(10, 7), Vector2(26, 5),
	], seam, 1.3)
	_stripe(canvas, -6, -2, 16, 4, Color(0.9, 0.31, 0.25, 0.8))
	_both(canvas, [Vector2(-13, -6), Vector2(-3, -6), Vector2(1, -3), Vector2(-9, -3)], rust)
	_cockpit(canvas, 20, 0, 2.6, accent)
	_engine(canvas, -28, -4, accent, thrusting, t)
	_engine(canvas, -28, 4, accent, thrusting, t)


static func _bloodhound(canvas: CanvasItem, hull: Color, accent: Color, thrusting: bool, t: float) -> void:
	var seam := hull.darkened(0.48)
	var rust := Color(0.6, 0.42, 0.34)
	_poly(canvas, [
		Vector2(34, 0), Vector2(24, -8), Vector2(6, -12), Vector2(-16, -11),
		Vector2(-28, -6), Vector2(-31, 0), Vector2(-28, 6), Vector2(-16, 11),
		Vector2(6, 12), Vector2(24, 8),
	], hull)
	_outline(canvas, [
		Vector2(34, 0), Vector2(24, -8), Vector2(6, -12), Vector2(-16, -11),
		Vector2(-28, -6), Vector2(-31, 0), Vector2(-28, 6), Vector2(-16, 11),
		Vector2(6, 12), Vector2(24, 8),
	], seam, 1.4)
	# boarding arms and drill
	for side in [-1.0, 1.0]:
		canvas.draw_line(Vector2(20, 7 * side), Vector2(36, 13 * side), Color(0.38, 0.4, 0.42), 3.0)
		_poly(canvas, [Vector2(36, 13 * side), Vector2(44, 15 * side), Vector2(38, 8 * side)],
			Color(0.68, 0.7, 0.72))
		canvas.draw_line(Vector2(24, 4 * side), Vector2(35, 7 * side), accent, 1.2)
	_poly(canvas, [Vector2(34, -4), Vector2(44, 0), Vector2(34, 4)], Color(0.72, 0.74, 0.76))
	canvas.draw_line(Vector2(34, -3), Vector2(34, 3), Color(0.34, 0.36, 0.38), 1.4)
	# grapple lines
	canvas.draw_line(Vector2(-4, -10), Vector2(-16, -16), Color(0.5, 0.48, 0.44), 1.0)
	canvas.draw_line(Vector2(-4, 10), Vector2(-16, 16), Color(0.5, 0.48, 0.44), 1.0)
	_stripe(canvas, -10, -2, 14, 4, Color(0.9, 0.30, 0.24, 0.8))
	_both(canvas, [Vector2(-18, -10), Vector2(-8, -10), Vector2(-4, -6), Vector2(-14, -6)], rust)
	_cockpit(canvas, 16, 0, 2.8, accent)
	for y in [-7.0, 0.0, 7.0]:
		_engine(canvas, -31, y, accent, thrusting, t)
