extends Node2D
## Visible logistics traffic: looping player freighters and one-shot shipment
## runs dispatched by factory Freight Export ports. Drawn as a small top-down
## container hull with running lights and a cargo tag.

const ACCENT := Color("#6ee7a8")
const GOLD := Color("#ffcf6b")

var main
var cargo_text := "CARGO"
var color := ACCENT
var speed := 145.0
var route_from := Vector2.ZERO
var route_to := Vector2.ZERO
var looping := true
var wait := 0.0
var _target := Vector2.ZERO
var _returning := false
var _t := 0.0
var _label: Label
var _dead := false


func configure(p_main, from: Vector2, to: Vector2, p_cargo: String, p_color: Color = ACCENT, p_loop: bool = true) -> void:
	main = p_main
	route_from = from
	route_to = to
	cargo_text = p_cargo
	color = p_color
	looping = p_loop
	position = from
	_target = to


func _ready() -> void:
	add_to_group("logistics_ships")
	z_index = 4
	_label = Label.new()
	_label.text = cargo_text.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-54, -30)
	_label.size = Vector2(108, 14)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	if _target == Vector2.ZERO:
		return
	var to_target := _target - global_position
	var dist := to_target.length()
	if dist <= 22.0:
		if not looping:
			_dead = true
			queue_free()
			return
		if wait <= 0.0:
			wait = 2.0
		wait -= delta
		if wait <= 0.0:
			_returning = not _returning
			_target = route_from if _returning else route_to
		return
	global_position += to_target / dist * minf(speed * delta, dist)
	rotation = lerp_angle(rotation, to_target.angle(), clampf(delta * 2.5, 0.0, 1.0))
	if _label != null and is_instance_valid(_label):
		_label.position = Vector2(-54, -30).rotated(-rotation)
		_label.rotation = -rotation
	queue_redraw()


func _draw() -> void:
	var hull := Color(0.10, 0.15, 0.20, 0.98)
	# engine glow
	draw_circle(Vector2(-15, 0), 5.0, Color(color.r, color.g, color.b, 0.30))
	# main spine
	draw_colored_polygon(PackedVector2Array([
		Vector2(18, 0), Vector2(8, -7), Vector2(-12, -7), Vector2(-16, -3),
		Vector2(-16, 3), Vector2(-12, 7), Vector2(8, 7),
	]), hull)
	# cargo containers
	for i in range(3):
		var x := -10.0 + float(i) * 7.0
		draw_rect(Rect2(Vector2(x, -10), Vector2(5.5, 20)), hull.lightened(0.05))
		draw_rect(Rect2(Vector2(x + 1, -8), Vector2(3.5, 6)), Color(color.r, color.g, color.b, 0.28))
		draw_rect(Rect2(Vector2(x + 1, 2), Vector2(3.5, 6)), Color(color.r, color.g, color.b, 0.20))
	# bridge and lights
	draw_circle(Vector2(12, 0), 2.6, color)
	draw_line(Vector2(6, -7), Vector2(14, -4), color, 1.2)
	draw_line(Vector2(6, 7), Vector2(14, 4), color, 1.2)
	draw_circle(Vector2(-15, -4), 1.2, Color("#ff6b6b"))
	draw_circle(Vector2(-15, 4), 1.2, Color("#6ee7a8"))
	# engine wash
	var flicker := 7.0 + randf() * 5.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-16, -3), Vector2(-16 - flicker, 0), Vector2(-16, 3),
	]), Color(0.45, 0.85, 1.0, 0.65))
