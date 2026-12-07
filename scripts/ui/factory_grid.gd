extends Control
## Interactive top-down factory floor. Reads per-building buffers and belt cargo
## directly from Game, draws belt direction and moving cargo, and supports mouse
## plus gamepad focus placement. Conveyor clicks rotate; the Configure tool
## selects a processor for recipe editing.

const COL_BG := Color(0.02, 0.05, 0.09, 0.98)
const COL_GRID := Color(0.16, 0.28, 0.40, 0.75)
const COL_HOVER := Color(0.31, 0.82, 1.0, 0.35)
const COL_BAD := Color(1.0, 0.35, 0.35, 0.30)
const COL_CURSOR := Color(1.0, 0.85, 0.45, 0.95)
const TEXT := Color("#dbe7f3")
const FactoryTooltipScript := preload("res://scripts/ui/factory_tooltip.gd")

var main
var station_ui
var system_id := "sol"
var cell_size := 50.0
var cell_gap := 2.0
var cols := 16
var rows := 9
var preview_state: Dictionary = {}
var view_only := false

var _hover := Vector2i(-1, -1)
var _cursor := Vector2i(0, 0)
var _cursor_active := false
var _t := 0.0
var _module_tip
var _touch_hold_time := 0.0
var _touch_cell := Vector2i(-1, -1)
var _touch_pos := Vector2.ZERO
var _touch_holding := false


func _cols() -> int:
	return int(preview_state.get("cols", Game.factory_cols(system_id))) if not preview_state.is_empty() else Game.factory_cols(system_id)


func _rows() -> int:
	return int(preview_state.get("rows", Game.factory_rows(system_id))) if not preview_state.is_empty() else Game.factory_rows(system_id)


func _cells() -> Dictionary:
	return preview_state.get("cells", {}) if not preview_state.is_empty() else Game.factory_cells(system_id)


func _belts() -> Dictionary:
	return preview_state.get("belts", {}) if not preview_state.is_empty() else Game.factory_belts(system_id)


func _damaged() -> Dictionary:
	return preview_state.get("damaged", {}) if not preview_state.is_empty() else Game.factory_for(system_id).get("damaged", {})


func _health(key: String) -> float:
	if not preview_state.is_empty():
		return float(preview_state.get("health", {}).get(key, 1.0))
	return Game.factory_cell_health(system_id, key)


func _buffer(key: String) -> Dictionary:
	if not preview_state.is_empty():
		return preview_state.get("buffers", {}).get(key, { "in": {}, "out": {} })
	return Game.factory_building_buffer(system_id, key)


func _job(key: String) -> String:
	if not preview_state.is_empty():
		return String(preview_state.get("jobs", {}).get(key, ""))
	return String(Game.factory_for(system_id)["jobs"].get(key, ""))


func _progress(key: String) -> float:
	if not preview_state.is_empty():
		return float(preview_state.get("progress", {}).get(key, 0.0))
	return float(Game.factory_for(system_id)["progress"].get(key, 0.0))


func _module_at(at: Vector2i) -> String:
	if not preview_state.is_empty():
		return String(preview_state.get("cells", {}).get(Game.factory_key(at.x, at.y), ""))
	return Game.factory_module_at(system_id, at.x, at.y)


func _ready() -> void:
	cols = _cols()
	rows = _rows()
	custom_minimum_size = Vector2(float(cols) * cell_size, float(rows) * cell_size)
	_module_tip = FactoryTooltipScript.new()
	add_child(_module_tip)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	set_process(true)
	focus_entered.connect(func():
		_cursor_active = true
		queue_redraw()
	)
	focus_exited.connect(func():
		_cursor_active = false
		queue_redraw()
	)


func _process(delta: float) -> void:
	_t += delta
	var next_cols := _cols()
	var next_rows := _rows()
	if next_cols != cols or next_rows != rows:
		cols = next_cols
		rows = next_rows
		custom_minimum_size = Vector2(float(cols) * cell_size, float(rows) * cell_size)
	if _touch_holding and _module_tip != null and not _module_tip.visible:
		_touch_hold_time += delta
		if _touch_hold_time >= 0.45:
			var name := module_name(_touch_cell)
			if not name.is_empty():
				_module_tip.show_name(name, _touch_pos)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not has_focus() or not _cursor_active or view_only:
		return
	if event.is_action_pressed("ui_left"):
		_cursor.x = maxi(0, _cursor.x - 1)
		queue_redraw()
		accept_event()
	elif event.is_action_pressed("ui_right"):
		_cursor.x = mini(cols - 1, _cursor.x + 1)
		queue_redraw()
		accept_event()
	elif event.is_action_pressed("ui_up"):
		_cursor.y = maxi(0, _cursor.y - 1)
		queue_redraw()
		accept_event()
	elif event.is_action_pressed("ui_down"):
		_cursor.y = mini(rows - 1, _cursor.y + 1)
		queue_redraw()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		_activate_cell(_cursor)
		accept_event()
	elif event.is_action_pressed("factory_rotate"):
		Game.rotate_factory_belt(system_id, _cursor.x, _cursor.y)
		accept_event()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_cell = _cell_at(event.position)
			_touch_pos = event.position
			_touch_hold_time = 0.0
			_touch_holding = not module_name(_touch_cell).is_empty()
			if _module_tip != null:
				_module_tip.hide_tip()
		else:
			_touch_holding = false
			if _module_tip != null:
				_module_tip.hide_tip()
		return
	if event is InputEventScreenDrag and _touch_holding:
		var drag_cell := _cell_at(event.position)
		if drag_cell != _touch_cell:
			_touch_cell = drag_cell
			_touch_hold_time = 0.0
			if _module_tip != null:
				_module_tip.hide_tip()
		_touch_pos = event.position
		return
	if event is InputEventMouseMotion:
		var next := _cell_at(event.position)
		if next != _hover:
			_hover = next
			tooltip_text = module_name(next)
			queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed:
		if view_only:
			return
		var at := _cell_at(event.position)
		if at.x < 0:
			return
		grab_focus()
		_cursor = at
		_cursor_active = true
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Game.remove_factory_module(system_id, at.x, at.y)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_activate_cell(at)
			accept_event()


func _activate_cell(at: Vector2i) -> void:
	if view_only:
		return
	var tool: String = station_ui._factory_tool if station_ui != null else "conveyor"
	var existing := Game.factory_module_at(system_id, at.x, at.y)
	if Game.factory_starter_locked(system_id) and tool != "delivery_point" and tool != "remove" and tool != "configure":
		Game.toast.emit("Deploy the free Delivery Point first", Color("#ff6b6b"))
		return
	if tool == "remove" or (tool == "configure" and existing.is_empty()):
		Game.remove_factory_module(system_id, at.x, at.y)
	elif tool == "configure":
		if station_ui != null:
			station_ui._select_factory_cell(at)
	elif tool == "conveyor" and existing == "conveyor":
		Game.rotate_factory_belt(system_id, at.x, at.y)
	else:
		Game.place_factory_module(system_id, at.x, at.y, tool)
	queue_redraw()


func module_name(at: Vector2i) -> String:
	if at.x < 0 or at.y < 0:
		return ""
	var id := _module_at(at)
	if id.is_empty():
		return ""
	var data := DB.factory_module_data(id)
	return String(data.get("name", id))


func _cell_at(point: Vector2) -> Vector2i:
	var x := int(floor(point.x / cell_size))
	var y := int(floor(point.y / cell_size))
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COL_BG)
	for x in range(cols + 1):
		var px := float(x) * cell_size
		draw_line(Vector2(px, 0), Vector2(px, float(rows) * cell_size), COL_GRID, 1.0)
	for y in range(rows + 1):
		var py := float(y) * cell_size
		draw_line(Vector2(0, py), Vector2(float(cols) * cell_size, py), COL_GRID, 1.0)

	var cells := _cells()
	var belts := _belts()
	var damaged := _damaged()
	# belts first so machines draw over them
	for key in cells.keys():
		if String(cells[key]) == "conveyor":
			_draw_belt(String(key), belts, cells)
	for key in cells.keys():
		if String(cells[key]) != "conveyor":
			_draw_building(String(key), cells, damaged)

	var active := _hover if _hover.x >= 0 else _cursor
	if not view_only and active.x >= 0 and (active == _hover or _cursor_active):
		var rect := Rect2(Vector2(active) * cell_size + Vector2(cell_gap, cell_gap),
			Vector2(cell_size - cell_gap * 2.0, cell_size - cell_gap * 2.0))
		var tool: String = station_ui._factory_tool if station_ui != null else "conveyor"
		var ok := tool == "remove" or tool == "configure" or Game.factory_can_place(system_id, active.x, active.y, tool).is_empty()
		draw_rect(rect, (COL_HOVER if _hover.x >= 0 else COL_CURSOR) if ok else COL_BAD, false, 2.0)
		if _cursor_active:
			draw_rect(rect.grow(2.0), COL_CURSOR, false, 1.0)
		if tool != "remove" and tool != "configure":
			var data := DB.factory_module_data(tool)
			if not data.is_empty():
				draw_string(ThemeDB.fallback_font, Vector2(active.x * cell_size + 5.0, active.y * cell_size + 44.0),
					String(data.get("name", tool)).substr(0, 6), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.5))
	if not view_only and station_ui != null and station_ui._factory_selected_cell.x >= 0:
		var sel: Vector2i = station_ui._factory_selected_cell
		draw_rect(Rect2(Vector2(sel) * cell_size + Vector2(1, 1), Vector2(cell_size - 2, cell_size - 2)),
			Color("#ffcf6b"), false, 2.0)


func _draw_belt(key: String, belts: Dictionary, cells: Dictionary) -> void:
	var pos := Game.factory_parse_key(key)
	var rect := Rect2(Vector2(pos) * cell_size + Vector2(cell_gap, cell_gap),
		Vector2(cell_size - cell_gap * 2.0, cell_size - cell_gap * 2.0))
	var belt: Dictionary = belts.get(key, { "items": {}, "dir": 0 })
	var dir := int(belt.get("dir", 0))
	var offset := _dir_offset(dir)
	var center := rect.position + rect.size * 0.5
	draw_rect(rect, Color(0.10, 0.14, 0.19, 0.95))
	draw_rect(rect, Color(0.44, 0.55, 0.66, 0.65), false, 1.1)
	for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nkey := Game.factory_key(pos.x + n.x, pos.y + n.y)
		if cells.has(nkey):
			draw_line(center, center + Vector2(n) * (cell_size * 0.5 - cell_gap), Color(0.44, 0.55, 0.66, 0.35), 1.2)
	# direction chevron
	var tip := center + Vector2(offset) * (cell_size * 0.30)
	draw_line(center - Vector2(offset) * 5.0, tip, Color("#9fb3c8"), 2.0)
	draw_line(tip, tip - Vector2(offset).rotated(0.6) * 6.0, Color("#9fb3c8"), 1.6)
	draw_line(tip, tip - Vector2(offset).rotated(-0.6) * 6.0, Color("#9fb3c8"), 1.6)
	# visible cargo tokens
	var items: Dictionary = belt.get("items", {})
	var ids: Array = items.keys()
	if ids.is_empty():
		return
	var total := 0
	for id in ids:
		total += int(items[id])
	var shown := mini(total, Game.FACTORY_BELT_CAP)
	for i in range(shown):
		var phase := fmod(_t * 0.55 + float(i) / float(maxi(1, shown)), 1.0)
		var p := center - Vector2(offset) * (cell_size * 0.36) + Vector2(offset) * (cell_size * 0.72 * phase)
		var iid := String(ids[i % ids.size()])
		var col := DB.item_color(iid)
		draw_circle(p, 3.1, Color(col.r, col.g, col.b, 0.95))
		draw_circle(p, 4.4, Color(col.r, col.g, col.b, 0.22))


func _draw_building(key: String, cells: Dictionary, damaged: Dictionary) -> void:
	var pos := Game.factory_parse_key(key)
	var type := String(cells[key])
	var data := DB.factory_module_data(type)
	if data.is_empty():
		return
	var rect := Rect2(Vector2(pos) * cell_size + Vector2(cell_gap, cell_gap),
		Vector2(cell_size - cell_gap * 2.0, cell_size - cell_gap * 2.0))
	var col := Color(String(data.get("color", "#6f8199")))
	var category := String(data.get("category", ""))
	var health := _health(key)
	var is_damaged := health < 0.999

	draw_rect(rect, Color(0.07, 0.11, 0.16, 0.98))
	draw_rect(rect, col.darkened(0.25), true)
	var inner := rect.grow(-4.0)
	draw_rect(inner, Color(col.r, col.g, col.b, 0.16))
	draw_rect(inner, Color(col.r, col.g, col.b, 0.75), false, 1.3)

	var label := _label_for(type, data)
	draw_string(ThemeDB.fallback_font, inner.position + Vector2(0, inner.size.y * 0.5 + 5.0),
		label, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 13, Color(col.r, col.g, col.b, 0.98))

	var buf: Dictionary = _buffer(key)
	var in_count := 0
	var out_count := 0
	for id in buf.get("in", {}):
		in_count += int(buf["in"][id])
	for id in buf.get("out", {}):
		out_count += int(buf["out"][id])
	if in_count > 0:
		draw_rect(Rect2(inner.position + Vector2(2, 2), Vector2(3, 6)), Color("#4fd1ff"))
	if out_count > 0:
		draw_rect(Rect2(inner.position + Vector2(inner.size.x - 5, 2), Vector2(3, 6)), Color("#ffcf6b"))

	if category == "processor":
		var job := _job(key)
		var recipe := DB.recipe_by_id(job)
		var frac := 0.0
		if not recipe.is_empty():
			var duration := maxf(1.0, Game.recipe_time(recipe))
			frac = clampf(_progress(key) / duration, 0.0, 1.0)
		var bar := Rect2(inner.position + Vector2(2, inner.size.y - 4.0), Vector2(inner.size.x - 4.0, 3.0))
		draw_rect(bar, Color(0.02, 0.04, 0.07, 0.9))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
		if not job.is_empty():
			draw_string(ThemeDB.fallback_font, inner.position + Vector2(0, inner.size.y - 7.0),
				String(recipe.get("id", "")).substr(0, 5).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 7, Color(1, 1, 1, 0.55))
	elif category == "power":
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_circle(inner.position + inner.size * 0.5, 4.0 + pulse * 2.0, Color(1.0, 0.85, 0.4, 0.35))
	if is_damaged:
		draw_rect(inner, Color(1.0, 0.25, 0.25, 0.22))
		draw_line(inner.position + Vector2(6, 6), inner.position + inner.size - Vector2(6, 6), Color("#ff6b6b"), 2.4)
		draw_line(inner.position + Vector2(inner.size.x - 6, 6), inner.position + Vector2(6, inner.size.y - 6), Color("#ff6b6b"), 2.4)
		var hbar := Rect2(inner.position + Vector2(2, inner.size.y - 8.0), Vector2(inner.size.x - 4.0, 3.0))
		draw_rect(hbar, Color(0.05, 0.03, 0.03, 0.9))
		draw_rect(Rect2(hbar.position, Vector2(hbar.size.x * clampf(health, 0.0, 1.0), hbar.size.y)), Color("#ff8a5c"))


func _dir_offset(dir: int) -> Vector2i:
	match dir % 4:
		0:
			return Vector2i(1, 0)
		1:
			return Vector2i(0, 1)
		2:
			return Vector2i(-1, 0)
		_:
			return Vector2i(0, -1)


func _label_for(type: String, data: Dictionary) -> String:
	match String(data.get("category", "")):
		"power":
			return "PWR"
		"processor":
			return "REF" if String(data.get("mode", "")) == "refine" else "FAB"
		"defense":
			return "TUR" if type == "turret" else "SHD"
		"storage":
			return "STO"
		"port":
			match String(data.get("mode", "")):
				"input":
					return "IN"
				"market":
					return "$"
				"ship":
					return "SHIP"
				_:
					return "OUT"
		_:
			return type.substr(0, 3).to_upper()
