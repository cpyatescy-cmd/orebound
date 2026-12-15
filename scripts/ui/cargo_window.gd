extends Control
## Standalone desktop Cargo & Storage window opened from the station Cargo tab.
## Movable/resizable, grid or list view, item tooltips and drag-and-drop between
## the ship hold and station storage.

const MIN_SIZE := Vector2(560.0, 430.0)
const ACCENT := Color("#4fd1ff")
const GOLD := Color("#ffcf6b")
const GREEN := Color("#6ee7a8")
const MUTED := Color("#7f90a8")
const TEXT := Color("#dbe7f3")


class CargoSlot extends Control:
	var window
	var item_id := ""
	var source := "ship"
	var count := 0
	var list_mode := false

	func configure(p_window, p_item_id: String, p_source: String, p_count: int,
			p_list_mode: bool) -> void:
		window = p_window
		item_id = p_item_id
		source = p_source
		count = p_count
		list_mode = p_list_mode
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		if list_mode:
			custom_minimum_size = Vector2(0.0, 38.0)
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			custom_minimum_size = Vector2(74.0, 74.0)
		var data := DB.items.get(item_id, {}) as Dictionary
		tooltip_text = "%s\nTier %d  //  %s  //  %d units\nVolume %d each  //  %d cr each  //  %d cr total\n%s\n\nDrag to move the stack between ship hold and station storage." % [
			String(data.get("name", item_id)), DB.item_tier(item_id),
			DB.item_category(item_id).capitalize(), count, DB.item_volume(item_id),
			DB.item_value(item_id), DB.item_value(item_id) * count,
			String(data.get("desc", "")),
		]

	func _get_drag_data(_at: Vector2):
		if item_id.is_empty() or count <= 0:
			return null
		var preview := Label.new()
		preview.text = " %s x%d " % [DB.item_name(item_id), count]
		preview.add_theme_font_size_override("font_size", 13)
		preview.add_theme_color_override("font_color", Color.WHITE)
		preview.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		preview.add_theme_constant_override("outline_size", 4)
		set_drag_preview(preview)
		return { "item_id": item_id, "source": source, "count": count }

	func _can_drop_data(_at: Vector2, data) -> bool:
		if not (data is Dictionary):
			return false
		var drag: Dictionary = data
		return not String(drag.get("item_id", "")).is_empty() \
			and String(drag.get("source", "")) != source

	func _drop_data(_at: Vector2, data) -> void:
		if window == null or not (data is Dictionary):
			return
		var drag: Dictionary = data
		window.transfer_item(String(drag.get("item_id", "")),
			String(drag.get("source", "")), source)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var col := DB.item_color(item_id)
		var tier := DB.item_tier(item_id)
		draw_rect(rect, Color(0.035, 0.062, 0.090, 0.97))
		draw_rect(rect, Color(col.r, col.g, col.b, 0.38), false, 1.2)
		if not list_mode:
			var icon_size := 34.0
			var icon_pos := Vector2((size.x - icon_size) * 0.5, 9.0)
			draw_rect(Rect2(icon_pos, Vector2(icon_size, icon_size)), Color(col.r * 0.42, col.g * 0.42, col.b * 0.42, 1.0))
			draw_rect(Rect2(icon_pos, Vector2(icon_size, icon_size)), Color(col.r, col.g, col.b, 0.95), false, 2.0)
			if tier > 0:
				draw_rect(Rect2(icon_pos + Vector2(2, 2), Vector2(icon_size - 4, 3)),
					Color(1.0, 0.81, 0.42, 0.8))
			var glyph := DB.item_name(item_id).substr(0, 1).to_upper()
			draw_string(ThemeDB.fallback_font, icon_pos + Vector2(0, 23),
				glyph, HORIZONTAL_ALIGNMENT_CENTER, icon_size, 16, Color(1, 1, 1, 0.95))
			draw_string(ThemeDB.fallback_font, Vector2(0, 59),
				DB.item_name(item_id), HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, TEXT)
			draw_string(ThemeDB.fallback_font, Vector2(0, 71),
				"x%d" % count, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, GOLD)
		else:
			var icon_rect := Rect2(Vector2(8, 7), Vector2(24, 24))
			draw_rect(icon_rect, Color(col.r, col.g, col.b, 0.88))
			draw_rect(icon_rect, Color(1, 1, 1, 0.25), false, 1.0)
			draw_string(ThemeDB.fallback_font, icon_rect.position + Vector2(0, 17),
				DB.item_name(item_id).substr(0, 1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 24, 11, Color.WHITE)
			draw_string(ThemeDB.fallback_font, Vector2(40, 17), DB.item_name(item_id),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT)
			draw_string(ThemeDB.fallback_font, Vector2(40, 31),
				"vol %d  //  %d cr each" % [DB.item_volume(item_id), DB.item_value(item_id)],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MUTED)
			draw_string(ThemeDB.fallback_font, Vector2(size.x - 72, 24),
				"x%d" % count, HORIZONTAL_ALIGNMENT_RIGHT, 62, 12, GOLD)


class CargoDropZone extends PanelContainer:
	var window
	var target_source := "ship"
	var items_host

	func _can_drop_data(_at: Vector2, data) -> bool:
		if not (data is Dictionary):
			return false
		var drag: Dictionary = data
		return not String(drag.get("item_id", "")).is_empty() \
			and String(drag.get("source", "")) != target_source

	func _drop_data(_at: Vector2, data) -> void:
		if window == null or not (data is Dictionary):
			return
		var drag: Dictionary = data
		window.transfer_item(String(drag.get("item_id", "")),
			String(drag.get("source", "")), target_source)


var station_ui
var _rect := Rect2(720.0, 150.0, 680.0, 500.0)
var _panel: PanelContainer
var _ship_zone: CargoDropZone
var _station_zone: CargoDropZone
var _ship_host: Control
var _station_host: Control
var _ship_label: Label
var _station_label: Label
var _view_button: Button
var _dragging := false
var _resizing := false
var _drag_mouse := Vector2.ZERO
var _drag_origin := Vector2.ZERO
var _drag_size := Vector2.ZERO
var _grid_view := true
var _built := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	var saved = Game.ui_layout.get("cargo_window", [])
	if saved is Array and (saved as Array).size() == 4:
		_rect = Rect2(float(saved[0]), float(saved[1]), float(saved[2]), float(saved[3]))
	if Game.ui_layout.has("cargo_window_grid"):
		_grid_view = bool(Game.ui_layout.get("cargo_window_grid", true))
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.018, 0.032, 0.048, 0.985)
	sb.border_color = Color(0.20, 0.42, 0.55, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.0, 0.3, 0.4, 0.20)
	sb.shadow_size = 16
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.gui_input.connect(_on_header_input)
	root.add_child(header)
	var title := Label.new()
	title.text = "CARGO & STORAGE"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title)
	_view_button = Button.new()
	_view_button.text = "GRID VIEW" if _grid_view else "LIST VIEW"
	_view_button.focus_mode = Control.FOCUS_NONE
	_view_button.add_theme_font_size_override("font_size", 11)
	_view_button.pressed.connect(_toggle_view)
	header.add_child(_view_button)
	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(_close_window)
	header.add_child(close_btn)
	var rule := ColorRect.new()
	rule.color = Color(0.33, 0.9, 1.0, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	root.add_child(rule)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)
	_ship_label = Label.new()
	_station_label = Label.new()
	_ship_zone = _make_zone("ship", "SHIP HOLD", _ship_label, body)
	_station_zone = _make_zone("station", "STATION STORAGE", _station_label, body)
	var hint := Label.new()
	hint.text = "DRAG ITEM STACKS BETWEEN SHIP HOLD AND STATION STORAGE  //  HOVER FOR DETAILS  //  DRAG HEADER TO MOVE  //  DRAG CORNER TO RESIZE"
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)
	var grip := Button.new()
	grip.text = "◢"
	grip.flat = true
	grip.focus_mode = Control.FOCUS_NONE
	grip.add_theme_font_size_override("font_size", 13)
	grip.add_theme_color_override("font_color", MUTED)
	grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	grip.gui_input.connect(_on_grip_input)
	add_child(grip)
	grip.name = "ResizeGrip"
	_apply_rect()


func _make_zone(source: String, title_text: String, count_label: Label, parent: Node) -> CargoDropZone:
	var zone := CargoDropZone.new()
	zone.window = self
	zone.target_source = source
	zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zone.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.045, 0.065, 0.95)
	sb.border_color = Color(0.12, 0.25, 0.32, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	zone.add_theme_stylebox_override("panel", sb)
	parent.add_child(zone)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	zone.add_child(v)
	var heading := Label.new()
	heading.text = title_text
	heading.add_theme_font_size_override("font_size", 12)
	heading.add_theme_color_override("font_color", GOLD)
	v.add_child(heading)
	count_label.add_theme_font_size_override("font_size", 10)
	count_label.add_theme_color_override("font_color", MUTED)
	v.add_child(count_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var host := Control.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(host)
	if source == "ship":
		_ship_host = host
	else:
		_station_host = host
	zone.items_host = host
	return zone


func set_window_open(open: bool) -> void:
	if not _built:
		_build()
	visible = open
	if open:
		_clamp_rect()
		_apply_rect()
		refresh()
		move_to_front()


func _refresh_items(host: Control, source: String, ids: Array, grid_view: bool) -> void:
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()
	if ids.is_empty():
		var empty := Label.new()
		empty.text = "Empty"
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", MUTED)
		empty.position = Vector2(6, 6)
		host.add_child(empty)
		return
	if grid_view:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		host.add_child(grid)
		for item_id in ids:
			var count := int(Game.items.get(item_id, 0)) if source == "ship" \
				else Game.storage_count(String(item_id))
			if count <= 0:
				continue
			var slot := CargoSlot.new()
			slot.configure(self, String(item_id), source, count, false)
			grid.add_child(slot)
		host.custom_minimum_size = Vector2(0.0, 180.0)
	else:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		host.add_child(list)
		for item_id in ids:
			var count := int(Game.items.get(item_id, 0)) if source == "ship" \
				else Game.storage_count(String(item_id))
			if count <= 0:
				continue
			var slot := CargoSlot.new()
			slot.configure(self, String(item_id), source, count, true)
			list.add_child(slot)
		host.custom_minimum_size = Vector2(0.0, 40.0 * float(ids.size()))


func refresh() -> void:
	if not _built:
		_build()
	if not _grid_view:
		_view_button.text = "LIST VIEW"
	else:
		_view_button.text = "GRID VIEW"
	_ship_label.text = "SHIP  %d / %d   //   FREE %d" % [
		Game.cargo_used(), Game.cargo_capacity, Game.free_capacity()]
	_station_label.text = "STATION  %d / %d   //   FREE %d" % [
		Game.storage_used(), Game.storage_capacity(), Game.storage_free()]
	var ship_ids: Array = []
	for entry in Game.cargo_manifest():
		if entry is Dictionary:
			ship_ids.append(String(entry.get("id", "")))
	var station_ids: Array = Game.storage_items()
	_refresh_items(_ship_host, "ship", ship_ids, _grid_view)
	_refresh_items(_station_host, "station", station_ids, _grid_view)


func transfer_item(item_id: String, from_source: String, to_source: String) -> void:
	if item_id.is_empty() or from_source == to_source:
		return
	var moved := 0
	if from_source == "ship" and to_source == "station":
		moved = Game.deposit_item(item_id, -1)
	elif from_source == "station" and to_source == "ship":
		moved = Game.withdraw_item(item_id, -1)
	if moved > 0:
		if is_instance_valid(Audio):
			Audio.play("confirm")
	refresh()


func _toggle_view() -> void:
	_grid_view = not _grid_view
	Game.ui_layout["cargo_window_grid"] = _grid_view
	if _view_button != null:
		_view_button.text = "GRID VIEW" if _grid_view else "LIST VIEW"
	refresh()


func _close_window() -> void:
	if station_ui != null and station_ui.has_method("set_cargo_window_open"):
		station_ui.set_cargo_window_open(false)
	else:
		set_window_open(false)


func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_resizing = false
			_drag_mouse = get_viewport().get_mouse_position()
			_drag_origin = _rect.position
			move_to_front()
			accept_event()
		else:
			_dragging = false
			_save_rect()


func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_resizing = true
			_dragging = false
			_drag_mouse = get_viewport().get_mouse_position()
			_drag_size = _rect.size
		else:
			_resizing = false
			_save_rect()


func _input(event: InputEvent) -> void:
	if not visible or _panel == null:
		return
	if event is InputEventMouseMotion:
		var mouse: Vector2 = event.position
		if _dragging:
			var delta := mouse - _drag_mouse
			_rect.position = _drag_origin + delta
			_clamp_rect()
			_apply_rect()
		elif _resizing:
			var vp := get_viewport_rect().size
			var delta := mouse - _drag_mouse
			_rect.size = Vector2(
				clampf(_drag_size.x + delta.x, MIN_SIZE.x,
					maxf(MIN_SIZE.x, vp.x - _rect.position.x - 8.0)),
				clampf(_drag_size.y + delta.y, MIN_SIZE.y,
					maxf(MIN_SIZE.y, vp.y - _rect.position.y - 8.0)))
			_apply_rect()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _dragging or _resizing:
			_dragging = false
			_resizing = false
			_save_rect()


func _clamp_rect() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0:
		return
	_rect.size.x = clampf(_rect.size.x, MIN_SIZE.x, maxf(MIN_SIZE.x, vp.x - 16.0))
	_rect.size.y = clampf(_rect.size.y, MIN_SIZE.y, maxf(MIN_SIZE.y, vp.y - 16.0))
	_rect.position.x = clampf(_rect.position.x, 8.0, maxf(8.0, vp.x - _rect.size.x - 8.0))
	_rect.position.y = clampf(_rect.position.y, 8.0, maxf(8.0, vp.y - _rect.size.y - 8.0))


func _apply_rect() -> void:
	position = _rect.position
	size = _rect.size
	_clamp_rect_children()


func _clamp_rect_children() -> void:
	var grip := get_node_or_null("ResizeGrip") as Control
	if grip != null:
		grip.position = _rect.size - Vector2(26.0, 26.0)
		grip.size = Vector2(24.0, 24.0)


func _save_rect() -> void:
	Game.ui_layout["cargo_window"] = [
		_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y]
