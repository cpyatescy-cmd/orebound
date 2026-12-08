extends UnitView
class_name AsteroidView
## Presentation for asteroids. Asteroid owns richness, patches, mining and
## shrinking; this view draws the rock. With `assets/visuals/asteroids/<ore_id>/`
## (or `asteroids/rock`) installed, the hull becomes a sprite and only ore
## patches, volatile warnings and burst effects stay procedural.

const BASE_RADIUS := 32.0

var radius := 24.0
var points := PackedVector2Array()
var craters: Array = []
var body := Color(0.6, 0.5, 0.4)
var patches: Array = []
var scanned := false
var volatile := false
var ore_id := "hematite"
var t := 0.0
var burst_t := -1.0


func apply_state(state: Dictionary) -> void:
	radius = float(state.get("radius", radius))
	points = state.get("points", points)
	craters = state.get("craters", craters)
	body = state.get("body", body)
	patches = state.get("patches", patches)
	scanned = bool(state.get("scanned", false))
	volatile = bool(state.get("volatile", false))
	ore_id = String(state.get("ore_id", ore_id))
	t = float(state.get("t", 0.0))
	burst_t = float(state.get("burst_t", -1.0))
	var chosen := VisualAssets.first_available(["asteroids/" + ore_id, "asteroids/rock"])
	ensure_sprite(chosen, VisualAssets.sprite_scale() * (radius / BASE_RADIUS))
	queue_redraw()


func uses_sprite() -> bool:
	return sprite_ready


func _draw() -> void:
	if points.is_empty() and not sprite_ready:
		return
	var light := _light_direction()
	if not sprite_ready:
		_draw_facets(light)
		_draw_craters(light)
	_draw_patches(light)
	if volatile:
		_draw_volatile()
	if burst_t >= 0.0:
		_draw_burst()


func _draw_facets(light: Vector2) -> void:
	# Individual facets: each gets its own Lambert-style shade from the light.
	for i in range(points.size()):
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[(i + 1) % points.size()]
		var mid := (p0 + p1) * 0.5
		var normal := mid.normalized()
		var lit := clampf(normal.dot(light), -1.0, 1.0)
		var face := body.darkened(0.22)
		if lit > 0.0:
			face = body.lightened(0.10 + 0.34 * lit)
		else:
			face = face.darkened(0.16 * -lit)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, p0, p1]), face)

	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, body.lightened(0.42), 1.6, true)


func _draw_craters(light: Vector2) -> void:
	for c in craters:
		var pos: Vector2 = c["pos"]
		var cr: float = c["r"]
		draw_circle(pos, cr, body.darkened(0.35))
		draw_circle(pos + light * cr * 0.18, cr * 0.62, body.darkened(0.22))
		draw_arc(pos, cr, 0.0, TAU, 16, Color(1, 1, 1, 0.10), 1.0)


func _draw_patches(light: Vector2) -> void:
	# Ore patches: hidden seams until the rock is scanned, then coloured deposits.
	for patch in patches:
		var pp: Vector2 = patch.get("pos", Vector2.ZERO) * radius * 0.78
		var pr := maxf(3.0, float(patch.get("radius", 0.35)) * radius * 0.62)
		if float(patch.get("remaining", 0.0)) <= 0.01:
			continue
		if scanned:
			var pc := DB.item_color(String(patch.get("ore", "hematite")))
			draw_circle(pp, pr, Color(pc.r, pc.g, pc.b, 0.45))
			draw_circle(pp + light * pr * 0.12, pr * 0.58, Color(pc.r, pc.g, pc.b, 0.75))
			draw_arc(pp, pr, 0.0, TAU, 18, Color(pc.r, pc.g, pc.b, 0.95), 1.2)
		else:
			draw_circle(pp, pr, Color(0.16, 0.16, 0.17, 0.45))
			draw_arc(pp, pr, 0.0, TAU, 18, Color(0.55, 0.55, 0.56, 0.25), 1.0)


func _draw_volatile() -> void:
	var pulse := 0.28 + 0.24 * (0.5 + 0.5 * sin(t * 4.0))
	draw_arc(Vector2.ZERO, radius * 1.2, 0.0, TAU, 32, Color(1.0, 0.52, 0.28, pulse), 2.0)
	draw_circle(Vector2(radius * 0.45, -radius * 0.62), 3.0, Color(1.0, 0.55, 0.25, 0.85))


func _draw_burst() -> void:
	var p := clampf(burst_t / 0.6, 0.0, 1.0)
	draw_arc(Vector2.ZERO, radius * (1.1 + p * 2.2), 0.0, TAU, 32, Color(1.0, 0.72, 0.35, 1.0 - p), 3.0)
	draw_circle(Vector2.ZERO, radius * p * 1.4, Color(1.0, 0.85, 0.6, (1.0 - p) * 0.35))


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
