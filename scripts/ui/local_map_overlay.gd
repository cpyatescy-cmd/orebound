extends Control
## Full-screen local-system map opened by scrolling out past the 3D flight
## camera's maximum zoom. Pauses the simulation like the mining view and hands
## the map to the existing interactive SystemMap control.

const SystemMapScript := preload("res://scripts/ui/system_map.gd")

var main
var _map
var _return_button: Button
var _cargo_panel: PanelContainer
var _cargo_title: Label
var _cargo_list: VBoxContainer
var _cargo_sig := ""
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
	_build_cargo_panel()
	_refresh_cargo()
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
	_refresh_cargo()
	queue_redraw()


func _build_cargo_panel() -> void:
	_cargo_panel = PanelContainer.new()
	_cargo_panel.name = "MapCargoPanel"
	_cargo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cargo_panel.anchor_left = 1.0
	_cargo_panel.anchor_right = 1.0
	_cargo_panel.anchor_top = 0.0
	_cargo_panel.anchor_bottom = 0.0
	_cargo_panel.offset_left = -300.0
	_cargo_panel.offset_right = -32.0
	_cargo_panel.offset_top = 78.0
	_cargo_panel.offset_bottom = 78.0
	_cargo_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_cargo_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.92)
	sb.border_color = Color(0.22, 0.4, 0.55, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	_cargo_panel.add_theme_stylebox_override("panel", sb)
	add_child(_cargo_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cargo_panel.add_child(v)
	_cargo_title = Label.new()
	_cargo_title.add_theme_font_size_override("font_size", 12)
	_cargo_title.add_theme_color_override("font_color", Color("#4fd1ff"))
	_cargo_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_cargo_title)
	_cargo_list = VBoxContainer.new()
	_cargo_list.add_theme_constant_override("separation", 1)
	_cargo_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_cargo_list)


func _refresh_cargo() -> void:
	if _cargo_panel == null or not is_instance_valid(_cargo_panel):
		return
	var manifest := Game.cargo_manifest()
	var sig := "%d/%d" % [Game.cargo_used(), Game.cargo_capacity]
	for entry in manifest:
		sig += "|%s:%d" % [String(entry.get("id", "")), int(entry.get("count", 0))]
	if sig == _cargo_sig:
		return
	_cargo_sig = sig
	_cargo_title.text = "SHIP CARGO  %d / %d  //  FREE %d" % [
		Game.cargo_used(), Game.cargo_capacity, Game.free_capacity(),
	]
	for child in _cargo_list.get_children():
		_cargo_list.remove_child(child)
		child.queue_free()
	if manifest.is_empty():
		var empty := Label.new()
		empty.text = "EMPTY HOLD"
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", Color("#7f90a8"))
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cargo_list.add_child(empty)
		return
	var max_rows := 16
	for i in range(mini(manifest.size(), max_rows)):
		var entry: Dictionary = manifest[i]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cargo_list.add_child(row)
		var name_label := Label.new()
		name_label.text = String(entry.get("name", entry.get("id", "")))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 10)
		name_label.add_theme_color_override("font_color", Color("#dbe7f3"))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(name_label)
		var count_label := Label.new()
		count_label.text = "x%d" % int(entry.get("count", 0))
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.add_theme_font_size_override("font_size", 10)
		count_label.add_theme_color_override("font_color", Color("#ffcf6b"))
		count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(count_label)
	if manifest.size() > max_rows:
		var more := Label.new()
		more.text = "+%d MORE" % (manifest.size() - max_rows)
		more.add_theme_font_size_override("font_size", 10)
		more.add_theme_color_override("font_color", Color("#7f90a8"))
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cargo_list.add_child(more)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.014, 0.026, 1.0))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 70.0)), Color(0.03, 0.07, 0.12, 0.65))
	draw_line(Vector2(0.0, 70.0), Vector2(size.x, 70.0), Color(0.31, 0.82, 1.0, 0.22), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91827
	var twinkle_time := float(Time.get_ticks_msec()) * 0.0014
	for i in range(110):
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var twinkle := 0.5 + 0.5 * sin(twinkle_time + float(i) * 1.7)
		draw_circle(p, 0.6 + rng.randf() * 1.3, Color(0.68, 0.84, 1.0, 0.08 + 0.26 * twinkle))
	var data := DB.system_data(Game.current_system)
	var system_name := String(data.get("name", Game.current_system))
	draw_string(_font, Vector2(32.0, 38.0), "LOCAL SYSTEM MAP  //  %s" % system_name.to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#4fd1ff"))
	draw_string(_font, Vector2(32.0, 61.0),
		"WHEEL: ZOOM MAP  //  DRAG: PAN  //  CLICK: INSPECT  //  M / ESC: RETURN TO FLIGHT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#7f90a8"))


func _input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("map") or event.keycode == KEY_M:
			_close()
			get_viewport().set_input_as_handled()
			return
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
