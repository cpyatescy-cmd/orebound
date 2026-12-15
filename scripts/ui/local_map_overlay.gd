extends Control
## Full-screen local-system map opened by scrolling out past the 3D flight
## camera's maximum zoom. Pauses the simulation like the mining view and hands
## the map to the existing interactive SystemMap control.

const SystemMapScript := preload("res://scripts/ui/system_map.gd")

var main
var _map
var _return_button: Button
var _font: Font
var _closing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = get_theme_default_font()
	_map = SystemMapScript.new()
	_map.main = main
	_map.system_id = Game.current_system
	_map.live_world = true
	_map.process_mode = Node.PROCESS_MODE_ALWAYS
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.offset_left = 32.0
	_map.offset_top = 78.0
	_map.offset_right = -32.0
	_map.offset_bottom = -32.0
	_return_button = Button.new()
	_return_button.text = "RETURN TO FLIGHT  [ESC]"
	_return_button.focus_mode = Control.FOCUS_NONE
	_return_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_return_button.add_theme_font_size_override("font_size", 12)
	_return_button.anchor_left = 1.0
	_return_button.anchor_right = 1.0
	_return_button.anchor_top = 0.0
	_return_button.anchor_bottom = 0.0
	_return_button.offset_left = -260.0
	_return_button.offset_right = -32.0
	_return_button.offset_top = 20.0
	_return_button.offset_bottom = 56.0
	_return_button.pressed.connect(_close)
	add_child(_return_button)
	_map.call_deferred("_clamp_pan")
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.014, 0.026, 1.0))
	var data := DB.system_data(Game.current_system)
	var system_name := String(data.get("name", Game.current_system))
	draw_string(_font, Vector2(32.0, 38.0), "LOCAL SYSTEM MAP  //  %s" % system_name.to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#4fd1ff"))
	draw_string(_font, Vector2(32.0, 61.0),
		"WHEEL: ZOOM MAP  •  DRAG: PAN  •  CLICK: INSPECT  •  ESC: RETURN TO FLIGHT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7f90a8"))


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.is_action_pressed("ui_cancel") \
				or event.is_action_pressed("pause"):
			_close()
			get_viewport().set_input_as_handled()


func _close() -> void:
	if _closing:
		return
	_closing = true
	if main != null and main.has_method("close_local_map_view"):
		main.close_local_map_view()
	else:
		queue_free()
