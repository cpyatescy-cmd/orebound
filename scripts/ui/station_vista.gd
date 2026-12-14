extends Control
class_name StationVista
## Animated station-window backdrop: a slow orbital vista with a planet, ring
## station, running lights and distant traffic. Purely cosmetic; it never
## participates in station state or simulation.

const VIEWPORT_SIZE := Vector2(1600, 900)

var accent := Color("#4fd1ff")
var station_name := "Station"

var _t := 0.0
var _stars: Array = []
var _traffic: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_backdrop()
	set_process(true)


func _build_backdrop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41703
	_stars.clear()
	for i in range(190):
		_stars.append({
			"p": Vector2(rng.randf(), rng.randf()),
			"r": rng.randf_range(0.55, 1.8),
			"phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.35, 1.35),
			"warmth": rng.randf(),
		})
	_traffic.clear()
	for i in range(5):
		_traffic.append({
			"y": rng.randf_range(0.12, 0.82),
			"speed": rng.randf_range(0.006, 0.018),
			"offset": rng.randf(),
			"dir": 1.0 if rng.randf() > 0.45 else -1.0,
			"scale": rng.randf_range(0.7, 1.4),
		})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var vp := size if size.x > 1.0 and size.y > 1.0 else VIEWPORT_SIZE
	var w := vp.x
	var h := vp.y
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.004, 0.008, 0.016))

	# Soft nebula blooms behind the stars.
	for i in range(3):
		var c := accent.lerp(Color("#c79cff"), 0.35 + 0.2 * float(i))
		var p := Vector2(w * (0.16 + 0.34 * float(i)), h * (0.62 - 0.16 * float(i)))
		draw_circle(p, minf(w, h) * 0.32, Color(c.r, c.g, c.b, 0.018))

	for star in _stars:
		var p: Vector2 = star["p"] * vp
		var twinkle := 0.55 + 0.45 * sin(_t * float(star["speed"]) + float(star["phase"]))
		var col := Color(0.72, 0.84, 1.0).lerp(Color(1.0, 0.82, 0.62), float(star["warmth"]))
		draw_circle(p, float(star["r"]), Color(col.r, col.g, col.b, 0.38 + 0.55 * twinkle))

	_draw_planet(w, h)
	_draw_station_ring(w, h)
	_draw_docking_truss(w, h)
	_draw_traffic(w, h)


func _draw_planet(w: float, h: float) -> void:
	var center := Vector2(w * 0.08, h * 0.92)
	var radius := minf(w, h) * 0.38
	draw_circle(center, radius * 1.12, Color(accent.r, accent.g, accent.b, 0.035))
	draw_circle(center, radius, Color(0.055, 0.105, 0.18))
	for i in range(5):
		var rr := radius * (0.24 + 0.15 * float(i))
		draw_arc(center, rr, 0.0, TAU, 80, Color(0.34, 0.58, 0.78, 0.075), 16.0)
	var band := radius * 0.78
	draw_arc(center, band, 0.0, TAU, 96, Color(0.48, 0.72, 0.9, 0.10), 22.0)
	draw_arc(center, radius, 0.0, TAU, 128, Color(accent.r, accent.g, accent.b, 0.28), 2.0)

	# Tilted planetary ring.
	draw_set_transform(center, -0.2, Vector2(1.0, 0.27))
	draw_arc(Vector2.ZERO, radius * 1.58, 0.0, TAU, 128, Color(0.48, 0.6, 0.76, 0.16), 2.0)
	draw_arc(Vector2.ZERO, radius * 1.8, 0.0, TAU, 128, Color(0.36, 0.48, 0.66, 0.09), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_station_ring(w: float, h: float) -> void:
	var center := Vector2(w * 1.02, h * 0.3)
	var radius := minf(w, h) * 0.43
	var rot := _t * 0.045

	for i in range(3):
		var start := rot + TAU * float(i) / 3.0
		draw_arc(center, radius, start, start + 1.45, 56, Color(0.48, 0.6, 0.72, 0.28), 3.0)
		draw_arc(center, radius * 0.74, start + 0.55, start + 1.7, 48,
			Color(0.38, 0.5, 0.62, 0.18), 2.0)

	# Radial docking trusses.
	for i in range(6):
		var a := rot * 0.7 + TAU * float(i) / 6.0
		var inner := center + Vector2(cos(a), sin(a)) * radius * 0.45
		var outer := center + Vector2(cos(a), sin(a)) * radius * 1.18
		draw_line(inner, outer, Color(0.38, 0.5, 0.62, 0.18), 2.0)
		draw_line(inner + Vector2(3, 0), outer + Vector2(3, 0),
			Color(0.18, 0.25, 0.34, 0.35), 1.0)

	# Solar wings at the rim.
	for i in range(4):
		var a := rot * 0.55 + TAU * float(i) / 4.0 + 0.4
		var p := center + Vector2(cos(a), sin(a)) * radius * 1.03
		var side := Vector2(-sin(a), cos(a))
		var normal := Vector2(cos(a), sin(a))
		var panel := PackedVector2Array([
			p + side * 34.0, p + side * 34.0 + normal * 46.0,
			p - side * 34.0 + normal * 46.0, p - side * 34.0,
		])
		if not _is_drawable_panel(panel):
			continue
		var panel_color := Color(0.10, 0.17, 0.26, 0.75)
		draw_colored_polygon(PackedVector2Array([panel[0], panel[1], panel[2]]), panel_color)
		draw_colored_polygon(PackedVector2Array([panel[0], panel[2], panel[3]]), panel_color)
		draw_polyline(PackedVector2Array([panel[0], panel[1], panel[2], panel[3], panel[0]]),
			Color(0.28, 0.4, 0.52, 0.35), 1.0)
		for line in range(1, 4):
			var y := float(line) / 4.0
			draw_line(p + side * 34.0 + normal * (46.0 * y),
				p - side * 34.0 + normal * (46.0 * y),
				Color(0.24, 0.36, 0.48, 0.22), 1.0)

	# Habitat and docking lights.
	for i in range(28):
		var a := rot + TAU * float(i) / 28.0
		var p := center + Vector2(cos(a), sin(a)) * radius
		var blink := 0.25 + 0.75 * maxf(0.0, sin(_t * 1.25 + float(i) * 1.7))
		draw_circle(p, 1.8, Color(accent.r, accent.g, accent.b, 0.2 + 0.55 * blink))
		if i % 7 == 0:
			draw_circle(p, 4.2, Color(accent.r, accent.g, accent.b, 0.05 + 0.12 * blink))

	# Slow warning beacon.
	var beacon := center + Vector2(cos(rot * 2.0), sin(rot * 2.0)) * radius * 0.58
	draw_circle(beacon, 3.0 + 2.0 * (0.5 + 0.5 * sin(_t * 3.0)),
		Color(1.0, 0.55, 0.3, 0.22 + 0.2 * (0.5 + 0.5 * sin(_t * 3.0))))


static func _is_drawable_panel(panel: PackedVector2Array) -> bool:
	if panel.size() != 4:
		return false
	for point in panel:
		if not is_finite(point.x) or not is_finite(point.y):
			return false

	var turn_sign := 0.0
	for i in range(4):
		var edge := panel[(i + 1) % 4] - panel[i]
		var next_edge := panel[(i + 2) % 4] - panel[(i + 1) % 4]
		var turn := edge.cross(next_edge)
		if not is_finite(turn) or absf(turn) < 0.001:
			return false
		if turn_sign == 0.0:
			turn_sign = signf(turn)
		elif signf(turn) != turn_sign:
			return false
	return true


func _draw_docking_truss(w: float, h: float) -> void:
	var y := h * 0.955
	draw_line(Vector2(0, y), Vector2(w, y), Color(0.16, 0.23, 0.32, 0.85), 3.0)
	draw_line(Vector2(0, y + 10), Vector2(w, y + 10), Color(0.10, 0.16, 0.24, 0.85), 2.0)
	for i in range(17):
		var x := w * float(i) / 16.0
		draw_line(Vector2(x, y - 5), Vector2(x, y + 15), Color(0.22, 0.3, 0.4, 0.7), 1.0)
		if i % 3 == 0:
			var blink := 0.35 + 0.65 * maxf(0.0, sin(_t * 1.4 + float(i) * 1.3))
			draw_circle(Vector2(x, y + 3), 2.2, Color(accent.r, accent.g, accent.b, 0.25 + 0.45 * blink))
	# Docking bay apertures.
	for i in range(3):
		var bx := w * (0.52 + 0.05 * float(i))
		draw_rect(Rect2(Vector2(bx, y - 22), Vector2(42, 24)), Color(0.03, 0.06, 0.10, 0.9))
		draw_rect(Rect2(Vector2(bx, y - 22), Vector2(42, 24)), Color(0.3, 0.42, 0.55, 0.45), false, 1.0)
		draw_line(Vector2(bx + 4, y - 18), Vector2(bx + 38, y - 18),
			Color(accent.r, accent.g, accent.b, 0.22), 1.0)


func _draw_traffic(w: float, h: float) -> void:
	for entry in _traffic:
		var x := fposmod(float(entry["offset"]) + _t * float(entry["speed"]) * float(entry["dir"]), 1.0)
		var p := Vector2(x * w, float(entry["y"]) * h)
		var s := float(entry["scale"]) * 7.0
		var dir := 1.0 if float(entry["dir"]) >= 0.0 else -1.0
		var tri := PackedVector2Array([
			p + Vector2(s * dir, 0),
			p + Vector2(-s * 0.7 * dir, s * 0.34),
			p + Vector2(-s * 0.7 * dir, -s * 0.34),
		])
		draw_colored_polygon(tri, Color(0.62, 0.75, 0.9, 0.35))
		draw_line(p, p - Vector2(s * 1.4 * dir, 0), Color(accent.r, accent.g, accent.b, 0.18), 1.5)
