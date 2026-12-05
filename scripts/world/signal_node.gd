extends Node2D
class_name SignalNode
## A Quiet Signal lattice relay. Scanned with R like an anomaly, but it is a
## persistent story site rather than a random wreck.

var node_id := ""
var system_id := ""
var display_name := "Signal Echo"
var color := Color("#c79cff")
var radius := 54.0

var _t := 0.0
var _label: Label


func configure(node: Dictionary) -> void:
	node_id = String(node.get("id", ""))
	system_id = String(node.get("system", ""))
	display_name = String(node.get("name", "Signal Echo"))


func _ready() -> void:
	add_to_group("signal_nodes")
	z_index = 3
	_label = Label.new()
	_label.text = "SIGNAL ECHO  //  %s" % display_name.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-150, -72)
	_label.size = Vector2(300, 30)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.88 + 0.12 * sin(_t * 2.0)
	draw_circle(Vector2.ZERO, radius * 0.55 * pulse, Color(color.r, color.g, color.b, 0.12))
	draw_arc(Vector2.ZERO, radius * 0.7 * pulse, 0.0, TAU, 48, Color(color.r, color.g, color.b, 0.55), 1.6)
	draw_arc(Vector2.ZERO, radius, _t * 0.45, _t * 0.45 + 4.6, 32, Color(color.r, color.g, color.b, 0.22), 1.0)
	draw_arc(Vector2.ZERO, radius, _t * 0.45 + PI, _t * 0.45 + PI + 4.6, 32, Color(color.r, color.g, color.b, 0.22), 1.0)
	var diamond := PackedVector2Array([
		Vector2(0, -13), Vector2(13, 0), Vector2(0, 13), Vector2(-13, 0),
	])
	draw_colored_polygon(diamond, Color(color.r, color.g, color.b, 0.9))
	draw_circle(Vector2.ZERO, 4.0, Color(0.02, 0.03, 0.06, 0.95))
	for i in range(4):
		var angle := _t * 0.9 + TAU * float(i) / 4.0
		draw_circle(Vector2(cos(angle), sin(angle)) * radius * 0.7, 2.0,
			Color(color.r, color.g, color.b, 0.8))


func mark_resolved() -> void:
	queue_free()
