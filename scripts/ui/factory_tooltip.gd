extends PanelContainer
class_name FactoryTooltip
## Floating module name tag used by the factory views for touch hold.

var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 80
	visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.97)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color("#dbe7f3"))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func show_name(text: String, at: Vector2) -> void:
	if text.is_empty():
		hide_tip()
		return
	_label.text = text
	reset_size()
	visible = true
	var parent := get_parent() as Control
	var limit := parent.size if parent != null else Vector2.ZERO
	var pos := at + Vector2(14.0, 14.0)
	if limit.x > 0.0:
		pos.x = clampf(pos.x, 0.0, maxf(0.0, limit.x - size.x))
		pos.y = clampf(pos.y, 0.0, maxf(0.0, limit.y - size.y))
	position = pos


func hide_tip() -> void:
	visible = false
