extends UnitView
class_name AsteroidView
## Presentation for asteroids. Asteroid owns richness, patches, mining and
## shrinking; this view draws the rock. With `assets/visuals/asteroids/<ore_id>/`
## (or `asteroids/rock`) installed, the hull becomes a sprite and only ore
## patches, volatile warnings and burst effects stay procedural.
##
## Six procedural families follow the reference sheet: iron-nickel, copper/
## pyrite, bauxite, titanium/platinum, crystalline ice/lithium and the glowing
## exotic core. Family selection is derived from the dominant ore.

const BASE_RADIUS := 32.0
const FAMILY_IRON := "iron"
const FAMILY_COPPER := "copper"
const FAMILY_BAUXITE := "bauxite"
const FAMILY_TITANIUM := "titanium"
const FAMILY_ICE := "ice"
const FAMILY_EXOTIC := "exotic"

const FAMILY_BODY := {
	FAMILY_IRON: Color(0.38, 0.36, 0.34),
	FAMILY_COPPER: Color(0.38, 0.26, 0.16),
	FAMILY_BAUXITE: Color(0.52, 0.30, 0.26),
	FAMILY_TITANIUM: Color(0.22, 0.24, 0.28),
	FAMILY_ICE: Color(0.55, 0.75, 0.86),
	FAMILY_EXOTIC: Color(0.16, 0.28, 0.16),
}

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
var seed_value := 1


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
	seed_value = int(state.get("seed", 1))
	var chosen := VisualAssets.first_available(["asteroids/" + ore_id, "asteroids/rock"])
	ensure_sprite(chosen, VisualAssets.sprite_scale() * (radius / BASE_RADIUS))
	queue_redraw()


func uses_sprite() -> bool:
	return sprite_ready


func family() -> String:
	return family_for(ore_id)


static func family_for(ore: String) -> String:
	match ore:
		"chalcopyrite", "copper":
			return FAMILY_COPPER
		"bauxite":
			return FAMILY_BAUXITE
		"ilmenite", "rutile", "titanium", "platinum", "iridium", "chromite", "cobalt":
			return FAMILY_TITANIUM
		"ice", "methane_ice", "lithium", "quartz":
			return FAMILY_ICE
		"resonance_crystal", "rare_earth":
			return FAMILY_EXOTIC
		_:
			return FAMILY_IRON


func _base_body() -> Color:
	var tint: Color = FAMILY_BODY.get(family(), FAMILY_BODY[FAMILY_IRON])
	if scanned:
		return body.lerp(tint, 0.55)
	return tint


func _draw() -> void:
	if points.is_empty() and not sprite_ready:
		return
	var light := _light_direction()
	if not sprite_ready:
		_draw_facets(light)
		_draw_craters(light)
		_draw_family_details(light)
	_draw_patches(light)
	if volatile:
		_draw_volatile()
	if burst_t >= 0.0:
		_draw_burst()


func _draw_facets(light: Vector2) -> void:
	var shade := _base_body()
	for i in range(points.size()):
		var p0: Vector2 = points[i]
		var p1: Vector2 = points[(i + 1) % points.size()]
		var mid := (p0 + p1) * 0.5
		var normal := mid.normalized()
		var lit := clampf(normal.dot(light), -1.0, 1.0)
		var face := shade.darkened(0.22)
		if lit > 0.0:
			face = shade.lightened(0.10 + 0.34 * lit)
		else:
			face = face.darkened(0.16 * -lit)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, p0, p1]), face)

	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, shade.lightened(0.42), 1.6, true)


func _draw_craters(light: Vector2) -> void:
	var shade := _base_body()
	for c in craters:
		var pos: Vector2 = c["pos"]
		var cr: float = c["r"]
		draw_circle(pos, cr, shade.darkened(0.38))
		draw_circle(pos + light * cr * 0.18, cr * 0.62, shade.darkened(0.24))
		draw_arc(pos, cr, 0.0, TAU, 16, Color(1, 1, 1, 0.10), 1.0)


func _draw_family_details(light: Vector2) -> void:
	match family():
		FAMILY_IRON:
			_draw_speckles(light, Color(0.62, 0.36, 0.22, 0.5), 7, 0.07)
			_draw_veins(light, Color(0.30, 0.28, 0.26, 0.8), 2, 1.2, false)
		FAMILY_COPPER:
			_draw_veins(light, Color(0.92, 0.53, 0.22, 0.9), 3, 1.8, true)
			_draw_veins(light, Color(0.42, 0.75, 0.42, 0.55), 2, 1.0, false)
			_draw_speckles(light, Color(0.95, 0.60, 0.25, 0.7), 5, 0.05)
		FAMILY_BAUXITE:
			_draw_plates(Color(0.78, 0.50, 0.44, 0.45), 5)
			_draw_speckles(light, Color(0.93, 0.76, 0.68, 0.5), 6, 0.05)
		FAMILY_TITANIUM:
			_draw_veins(light, Color(0.82, 0.88, 0.96, 0.85), 4, 1.3, true)
			_draw_speckles(light, Color(0.95, 0.98, 1.0, 0.7), 5, 0.04)
		FAMILY_ICE:
			_draw_crystals(5)
			draw_arc(Vector2.ZERO, radius * 1.01, 0.0, TAU, 32, Color(0.62, 0.88, 1.0, 0.35), 1.4)
		FAMILY_EXOTIC:
			var pulse := 0.55 + 0.35 * (0.5 + 0.5 * sin(t * 2.6))
			_draw_veins(light, Color(0.45, 1.0, 0.55, 0.95 * pulse), 4, 2.0, true)
			_draw_speckles(light, Color(0.55, 1.0, 0.60, 0.75), 6, 0.06)


func _draw_veins(light: Vector2, colour: Color, count: int, width: float, glow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 31
	for i in range(count):
		var angle := rng.randf() * TAU
		var start := Vector2(cos(angle), sin(angle)) * radius * rng.randf_range(0.1, 0.45)
		var direction := Vector2(cos(angle + rng.randf_range(-0.7, 0.7)),
			sin(angle + rng.randf_range(-0.7, 0.7)))
		var pts := PackedVector2Array([start])
		var cursor := start
		for k in range(3):
			cursor += direction * radius * rng.randf_range(0.12, 0.26)
			cursor += Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			pts.append(cursor)
		if glow:
			var halo := colour
			halo.a *= 0.22
			draw_polyline(pts, halo, width * 3.2, true)
		draw_polyline(pts, colour, width, true)
		# A bright pinch where the vein crosses the lit side.
		draw_circle(pts[pts.size() - 1], width * 0.9, Color(colour.r, colour.g, colour.b, colour.a * 0.8))


func _draw_speckles(_light: Vector2, colour: Color, count: int, size_fraction: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 53
	for i in range(count):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(0.2, 0.75) * radius
		var pos := Vector2(cos(angle), sin(angle)) * dist
		draw_circle(pos, maxf(1.2, radius * size_fraction * rng.randf_range(0.6, 1.4)), colour)


func _draw_plates(colour: Color, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 71
	for i in range(count):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(0.15, 0.62) * radius
		var centre := Vector2(cos(angle), sin(angle)) * dist
		var w := radius * rng.randf_range(0.10, 0.20)
		var h := w * rng.randf_range(0.6, 1.1)
		var tilt := rng.randf_range(-0.6, 0.6)
		var corners := PackedVector2Array([
			centre + Vector2(-w, -h).rotated(tilt),
			centre + Vector2(w, -h * 0.8).rotated(tilt),
			centre + Vector2(w * 0.7, h).rotated(tilt),
			centre + Vector2(-w * 0.8, h * 0.7).rotated(tilt),
		])
		draw_colored_polygon(corners, colour)
		var loop := corners.duplicate()
		loop.append(corners[0])
		draw_polyline(loop, Color(0.9, 0.72, 0.65, 0.4), 1.0, true)


func _draw_crystals(count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 97
	for i in range(count):
		var angle := rng.randf() * TAU
		var centre := Vector2(cos(angle), sin(angle)) * radius * rng.randf_range(0.3, 0.68)
		var size := radius * rng.randf_range(0.07, 0.15)
		var pts := PackedVector2Array([
			centre + Vector2(0, -size),
			centre + Vector2(size * 0.7, 0),
			centre + Vector2(0, size),
			centre + Vector2(-size * 0.7, 0),
		])
		draw_circle(centre, size * 1.9, Color(0.35, 0.75, 1.0, 0.10))
		draw_colored_polygon(pts, Color(0.58, 0.86, 1.0, 0.55))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color(0.78, 0.96, 1.0, 0.9), 1.0, true)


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
