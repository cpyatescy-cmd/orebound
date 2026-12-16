extends Node2D
## Cosmetic drifting scrap used in 2D fallback and mirrored into the 3D
## Flight3DView with the supplied debris models. No collision or gameplay.

var kind := "chunk"
var radius := 26.0
var color := Color("#7f8c9b")
var _t := 0.0
var _spin := 0.12
var _rng := RandomNumberGenerator.new()
var _scratches: Array = []


func configure(p_kind: String = "chunk", p_radius: float = 26.0, p_seed: int = 0) -> void:
	kind = p_kind
	radius = maxf(8.0, p_radius)
	_rng.seed = p_seed
	_spin = _rng.randf_range(-0.22, 0.22)
	rotation = _rng.randf() * TAU
	var palette := [Color("#7f8c9b"), Color("#6a7786"), Color("#9a8774"), Color("#5b6878")]
	color = palette[absi(p_seed) % palette.size()]


func _ready() -> void:
	z_index = 1
	for i in range(3):
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.1, 0.55) * radius
		_scratches.append({
			"a": Vector2(cos(a), sin(a)) * d,
			"b": Vector2(cos(a + _rng.randf_range(-0.7, 0.7)),
				sin(a + _rng.randf_range(-0.7, 0.7))) * (d + _rng.randf_range(-0.25, 0.45) * radius),
		})


func _process(delta: float) -> void:
	_t += delta
	rotation += _spin * delta
	queue_redraw()


func _draw() -> void:
	if kind == "strut" or kind == "panel":
		var w := radius * (0.9 if kind == "strut" else 0.7)
		var h := radius * (0.18 if kind == "strut" else 0.42)
		draw_rect(Rect2(Vector2(-w, -h), Vector2(w * 2.0, h * 2.0)), color.darkened(0.32))
		draw_rect(Rect2(Vector2(-w, -h), Vector2(w * 2.0, h * 2.0)), color.lightened(0.22), false, 1.2)
		draw_line(Vector2(-w * 0.7, 0), Vector2(w * 0.7, 0), color.lightened(0.35), 1.0)
	elif kind == "tank":
		draw_circle(Vector2(-radius * 0.22, 0), radius * 0.42, color.darkened(0.28))
		draw_circle(Vector2(radius * 0.22, 0), radius * 0.42, color.darkened(0.16))
		draw_arc(Vector2.ZERO, radius * 0.62, -PI * 0.5, PI * 0.5, 16, color.lightened(0.3), 1.4)
	else:
		var verts := 6 + (absi(kind.hash()) % 3)
		var pts := PackedVector2Array()
		for i in range(verts):
			var a := TAU * float(i) / float(verts)
			pts.append(Vector2(cos(a), sin(a)) * radius * (0.72 + 0.24 * float((i * 7 + absi(kind.hash())) % 3) / 2.0))
		draw_colored_polygon(pts, color.darkened(0.24))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, color.lightened(0.22), 1.2, true)
	for s in _scratches:
		draw_line(s["a"], s["b"], color.lightened(0.4), 1.0)
	draw_circle(Vector2.ZERO, maxf(1.5, radius * 0.06), color.lightened(0.42))
