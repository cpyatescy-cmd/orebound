extends Node2D
## Pulsing 2D flight-world highlight for the map destination selected by the
## player while in the current system. Mirrored in 3D by Flight3DView.

const ACCENT := Color("#ffcf6b")

var _pulse := 0.0


func _ready() -> void:
	z_index = 8
	set_process(true)


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func _draw() -> void:
	var wave := 0.5 + 0.5 * sin(_pulse * 3.2)
	var radius := 46.0 + 5.0 * wave
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.18), 7.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.92), 2.2, true)
	draw_arc(Vector2.ZERO, radius + 15.0 + 7.0 * wave, 0.0, TAU, 48,
		Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.34), 1.4, true)
	for i in range(4):
		var angle := PI * 0.25 + float(i) * PI * 0.5 + _pulse * 0.15
		var dir := Vector2(cos(angle), sin(angle))
		draw_line(dir * (radius + 9.0), dir * (radius + 23.0),
			Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.80), 2.0, true)
	var diamond := 6.0 + 1.6 * wave
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, -diamond), Vector2(diamond, 0.0),
		Vector2(0.0, diamond), Vector2(-diamond, 0.0),
	]), Color(1.0, 0.86, 0.54, 0.96))
	draw_circle(Vector2.ZERO, 2.2, Color.WHITE)
