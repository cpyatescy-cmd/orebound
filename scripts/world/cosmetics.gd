extends RefCounted
class_name Cosmetics
## Cosmetics - small self-drawing props that need no textures.
## Used as `Cosmetics.Star.new()` etc. from the world builder.

class Star extends Node2D:
	var radius := 260.0
	var core := Color("#fff0c0")

	func _ready() -> void:
		z_index = -8
		queue_redraw()

	func _draw() -> void:
		for i in range(8):
			var r := radius * (4.2 - float(i) * 0.45)
			var a := 0.012 + 0.011 * float(i)
			draw_circle(Vector2.ZERO, r, Color(core.r, core.g, core.b, a))
		draw_circle(Vector2.ZERO, radius * 1.05, Color(1.0, 0.75, 0.35, 0.35))
		draw_circle(Vector2.ZERO, radius, core)
		draw_circle(Vector2(-radius * 0.15, -radius * 0.15), radius * 0.55, Color(1.0, 1.0, 0.9, 0.55))


class Planet extends Node2D:
	var radius := 340.0
	var base := Color("#2f5f8a")
	var accent := Color("#4a86b8")

	func _ready() -> void:
		z_index = -6
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, radius * 1.04, Color(base.r, base.g, base.b, 0.18))
		draw_circle(Vector2.ZERO, radius, base)
		# latitude bands
		var bands := 7
		for i in range(bands):
			var t := (float(i) + 0.5) / float(bands)
			var y := (t - 0.5) * radius * 1.7
			var w := sqrt(max(0.0, radius * radius - y * y))
			var c := accent
			c.a = 0.16 + 0.06 * float(i % 2)
			draw_rect(Rect2(Vector2(-w, y - radius * 0.09), Vector2(w * 2.0, radius * 0.18)), c)
		# terminator shadow
		draw_circle(Vector2(radius * 0.45, radius * 0.3), radius * 0.95, Color(0.02, 0.03, 0.06, 0.45))
		draw_arc(Vector2.ZERO, radius * 1.02, 0.0, TAU, 96, Color(0.55, 0.8, 1.0, 0.35), 3.0)


class Beacon extends Node2D:
	var radius := 420.0
	var _t := 0.0

	func _ready() -> void:
		z_index = -4
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_t * 2.0)
		var col := Color(0.43, 0.9, 0.65, 0.35 + 0.35 * pulse)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(col.r, col.g, col.b, 0.18), 2.0)
		# dashed inner ring
		var segs := 36
		for i in range(segs):
			if i % 2 == 0:
				continue
			var a0 := TAU * float(i) / float(segs)
			var a1 := a0 + TAU / float(segs)
			draw_arc(Vector2.ZERO, radius * 0.92, a0, a1, 6, col, 3.0)
		draw_circle(Vector2.ZERO, 14.0, Color(0.43, 0.9, 0.65, 0.9))
		draw_arc(Vector2.ZERO, 26.0 + 6.0 * pulse, 0.0, TAU, 32, col, 2.0)
