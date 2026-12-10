extends Node2D
class_name JumpPortal
## A physical jump point. Fly inside and press J to open the destination list
## (or jump straight to a star-map destination). Bastion stations and patrols
## guard each portal.

var system_id := "sol"
var display_name := "Jump Portal"
var radius := 150.0

var _t := 0.0
var _label: Label


func configure(p_system_id: String) -> void:
	system_id = p_system_id
	display_name = "Jump Portal  //  %s" % String(DB.system_data(p_system_id).get("name", p_system_id)).to_upper()


func _ready() -> void:
	add_to_group("jump_portals")
	z_index = 1
	_label = Label.new()
	_label.text = display_name
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-170, -radius - 44.0)
	_label.size = Vector2(340, 24)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("#4fd1ff"))
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + 0.03 * sin(_t * 1.8)
	draw_circle(Vector2.ZERO, radius * 0.28, Color(0.31, 0.82, 1.0, 0.10))
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 96, Color(0.31, 0.82, 1.0, 0.75), 2.0)
	draw_arc(Vector2.ZERO, radius * 0.72 * pulse, _t * 0.5, _t * 0.5 + 5.4, 72,
		Color(0.55, 0.9, 1.0, 0.55), 1.5)
	draw_arc(Vector2.ZERO, radius * 0.45, -_t * 0.8, -_t * 0.8 + 4.2, 56,
		Color(0.75, 0.65, 1.0, 0.65), 1.2)
	draw_circle(Vector2.ZERO, 6.0, Color(0.65, 0.95, 1.0, 0.95))
	for i in range(4):
		var a := _t * 0.6 + TAU * float(i) / 4.0
		draw_circle(Vector2(cos(a), sin(a)) * radius * 0.9, 3.0,
			Color(0.55, 0.9, 1.0, 0.8))
