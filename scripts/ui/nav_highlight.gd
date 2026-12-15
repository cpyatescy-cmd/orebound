extends Control
## Screen-space destination highlight drawn over the flight view. Works for
## both the 2D camera and the 3D chase camera via Main's projection helper.

const ACCENT := Color("#ffcf6b")

var main
var _pulse := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_pulse += delta
	if visible:
		queue_redraw()


func destination_screen_position() -> Vector2:
	if main == null or not main.has_method("nav_destination_screen_position"):
		return Vector2.ZERO
	return main.nav_destination_screen_position()


func _draw() -> void:
	if not Game.nav_destination_local():
		return
	var viewport := get_viewport_rect().size
	var target := destination_screen_position()
	if target.x < 16.0 or target.y < 16.0 \
			or target.x > viewport.x - 16.0 or target.y > viewport.y - 16.0:
		return
	var wave := 0.5 + 0.5 * sin(_pulse * 3.4)
	var radius := 34.0 + 4.5 * wave
	draw_arc(target, radius, 0.0, TAU, 40, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.16), 8.0, true)
	draw_arc(target, radius, 0.0, TAU, 40, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.94), 2.4, true)
	for i in range(4):
		var base_angle := PI * 0.25 + float(i) * PI * 0.5 + _pulse * 0.22
		draw_arc(target, radius + 11.0 + 4.0 * wave, base_angle, base_angle + PI * 0.18,
			10, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.78), 2.2, true)
	var diamond := 5.0 + 1.4 * wave
	draw_colored_polygon(PackedVector2Array([
		target + Vector2(0.0, -diamond), target + Vector2(diamond, 0.0),
		target + Vector2(0.0, diamond), target + Vector2(-diamond, 0.0),
	]), Color(1.0, 0.86, 0.54, 0.96))
	draw_circle(target, 1.8, Color.WHITE)
