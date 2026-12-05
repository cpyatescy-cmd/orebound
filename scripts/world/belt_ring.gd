extends Node2D
## Draws the physical footprint of an asteroid belt: two boundary rings, a
## translucent band and a floating name tag. Purely cosmetic, but it makes the
## scaled-up systems readable at a glance.

var inner := 1200.0
var outer := 1800.0
var belt_name := "Asteroid Belt"
var tint := Color("#7f90a8")
var _t := 0.0


func configure(p_inner: float, p_outer: float, p_name: String, p_tint: Color) -> void:
	inner = maxf(1.0, p_inner)
	outer = maxf(inner + 1.0, p_outer)
	belt_name = p_name
	tint = p_tint


func _ready() -> void:
	z_index = -2
	var label := Label.new()
	label.text = belt_name.to_upper()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(tint.r, tint.g, tint.b, 0.72))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.9))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(outer * 0.72 - 90.0, -outer * 0.72 - 18.0)
	add_child(label)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var fill := Color(tint.r, tint.g, tint.b, 0.035)
	draw_arc(Vector2.ZERO, inner, 0.0, TAU, 128, Color(tint.r, tint.g, tint.b, 0.18), 1.2)
	draw_arc(Vector2.ZERO, outer, 0.0, TAU, 128, Color(tint.r, tint.g, tint.b, 0.18), 1.2)
	var steps := 96
	for i in range(steps):
		var a0 := TAU * float(i) / float(steps)
		var a1 := TAU * float(i + 1) / float(steps)
		var pulse := 0.5 + 0.5 * sin(_t * 0.35 + float(i) * 0.7)
		var alpha := 0.025 + 0.02 * pulse
		draw_colored_polygon(PackedVector2Array([
			Vector2(cos(a0), sin(a0)) * inner,
			Vector2(cos(a0), sin(a0)) * outer,
			Vector2(cos(a1), sin(a1)) * outer,
			Vector2(cos(a1), sin(a1)) * inner,
		]), Color(tint.r, tint.g, tint.b, alpha + fill.a * 0.4))
