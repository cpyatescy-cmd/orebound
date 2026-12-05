extends Node2D
## A scan-and-salvage site drifting in a system. Derelicts, wrecks and strange
## crystalline bodies are deterministic per galaxy/system/site so loot cannot be
## rerolled by reloading, but their spawn positions vary with the galaxy seed.
## Fly close and press R to resolve it.

var site_id := ""
var anomaly_id := ""
var system_id := "sol"
var display_name := "Anomaly"
var color := Color("#c79cff")
var radius := 46.0
var description := ""

var _t := 0.0
var _label: Label
var _resolved := false


func configure(data: Dictionary, p_system: String, p_site: String) -> void:
	anomaly_id = String(data.get("id", ""))
	system_id = p_system
	site_id = p_site
	display_name = String(data.get("name", anomaly_id))
	color = Color(String(data.get("color", "#c79cff")))
	description = String(data.get("desc", ""))
	add_to_group("anomalies")


func _ready() -> void:
	z_index = 2
	_label = Label.new()
	_label.text = display_name.to_upper()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-80, -radius - 28.0)
	_label.size = Vector2(160, 16)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	if _label != null and is_instance_valid(_label):
		_label.modulate.a = 0.65 + 0.35 * sin(_t * 2.0)
	queue_redraw()


func mark_resolved() -> void:
	_resolved = true
	queue_free()


func _draw() -> void:
	var pulse := 1.0 + 0.06 * sin(_t * 2.2)
	draw_circle(Vector2.ZERO, radius * pulse, Color(color.r, color.g, color.b, 0.10))
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.55), 1.5)
	draw_arc(Vector2.ZERO, radius * 0.62, _t * 0.8, _t * 0.8 + 4.6, 28, Color(color.r, color.g, color.b, 0.9), 2.0)
	draw_arc(Vector2.ZERO, radius * 0.38, -_t * 1.1, -_t * 1.1 + 3.4, 24, Color(color.r, color.g, color.b, 0.75), 1.4)
	draw_circle(Vector2.ZERO, 5.0, Color(color.r, color.g, color.b, 0.95))
	for i in range(4):
		var a := _t * 0.5 + TAU * float(i) / 4.0
		var p := Vector2(cos(a), sin(a)) * radius * 0.82
		draw_circle(p, 2.0, Color(color.r, color.g, color.b, 0.7))
