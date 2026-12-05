extends Node2D
class_name PiratePoi
## Persistent clearance-site marker generated for a player's bounty contract.

var contract_id := ""
var display_name := "Pirate Clearance"
var spawn_radius := 360.0
var color := Color("#ff6b6b")
var _t := 0.0
var _label: Label


func configure(p_contract_id: String, p_name: String, p_spawn_radius: float = 360.0) -> void:
	contract_id = p_contract_id
	display_name = p_name
	spawn_radius = p_spawn_radius


func _ready() -> void:
	add_to_group("pirate_pois")
	z_index = 4
	_label = Label.new()
	_label.text = "PIRATE CLEARANCE  //  %s" % display_name.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-150, -62)
	_label.size = Vector2(300, 32)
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
	var pulse := 0.85 + 0.15 * sin(_t * 2.4)
	var halo := color
	halo.a = 0.12
	draw_circle(Vector2.ZERO, 30.0 * pulse, halo)
	draw_arc(Vector2.ZERO, 28.0 * pulse, 0.0, TAU, 40, color, 1.8)
	draw_arc(Vector2.ZERO, 22.0, _t * 0.7, _t * 0.7 + 4.8, 24, color.lightened(0.2), 1.0)
	draw_arc(Vector2.ZERO, 22.0, _t * 0.7 + PI, _t * 0.7 + PI + 4.8, 24, color.lightened(0.2), 1.0)
	var diamond := PackedVector2Array([
		Vector2(0, -10), Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0),
	])
	draw_colored_polygon(diamond, color)
	draw_line(Vector2(-16, -16), Vector2(16, 16), color.lightened(0.25), 1.6)
	draw_line(Vector2(16, -16), Vector2(-16, 16), color.lightened(0.25), 1.6)
	draw_arc(Vector2.ZERO, spawn_radius, 0.0, TAU, 64, Color(color.r, color.g, color.b, 0.08), 1.0)
