extends Control
## A real star-map canvas. Systems are placed from their galaxy coordinates.
## Undiscovered systems stay hidden until a jump reveals them.
##
## Left-click or tap a contact to inspect it. Left-click/tap-drag pans while
## zoomed. Double-click or double-tap opens that system's local view. Left-click
## a legend row to toggle that layer. Right-click drops or removes a nav pin.

signal system_picked(system_id: String)
signal system_opened(system_id: String)
signal view_changed(zoom: float, pan: Vector2)

var systems: Array = []
var selected_id := ""
var current_id := ""
var pins: Array = []
var filters: Dictionary = {
	"core": true,
	"deep": true,
	"claims": true,
	"property": true,
	"pins": true,
}

var _pulse := 0.0
var _hover_id := ""
var _legend_rows: Array = []
var _zoom := 1.0
var _pan := Vector2.ZERO
var _dragging := false
var _drag_moved := false
var _drag_last := Vector2.ZERO
var _press_pos := Vector2.ZERO


func _ready() -> void:
	if custom_minimum_size.y <= 0.0:
		custom_minimum_size = Vector2(0, 340)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	set_process(true)


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		_zoom_by(event.factor)
		accept_event()
		return
	if event is InputEventPanGesture:
		_zoom_by(1.0 - event.delta.y * 0.004)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(1.15)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(1.0 / 1.15)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				grab_focus()
				if _toggle_legend_at(event.position):
					accept_event()
					return
				if event.double_click:
					var double_hit := _hit_test(event.position)
					if not double_hit.is_empty():
						selected_id = double_hit
						system_picked.emit(double_hit)
						system_opened.emit(double_hit)
						accept_event()
						return
				_dragging = true
				_drag_moved = false
				_drag_last = event.position
				_press_pos = event.position
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_RIGHT:
				_toggle_pin_at(event.position)
				accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_dragging = false
			if not _drag_moved:
				var hit := _hit_test(event.position)
				if not hit.is_empty():
					selected_id = hit
					system_picked.emit(hit)
			accept_event()
		return
	if event is InputEventMouseMotion:
		if _dragging:
			var delta: Vector2 = event.position - _drag_last
			_drag_last = event.position
			if event.position.distance_to(_press_pos) > 4.0:
				_drag_moved = true
			if _drag_moved:
				_pan_by(delta)
				accept_event()
				return
		var hit := _hit_test(event.position)
		if hit != _hover_id:
			_hover_id = hit
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hit.is_empty() else Control.CURSOR_ARROW
			queue_redraw()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _toggle_legend_at(event.position):
				accept_event()
				return
			if event.double_tap:
				var tap_hit := _hit_test(event.position)
				if not tap_hit.is_empty():
					selected_id = tap_hit
					system_picked.emit(tap_hit)
					system_opened.emit(tap_hit)
					accept_event()
					return
			_dragging = true
			_drag_moved = false
			_drag_last = event.position
			_press_pos = event.position
			accept_event()
			return
		if _dragging:
			_dragging = false
			if not _drag_moved:
				var hit := _hit_test(event.position)
				if not hit.is_empty():
					selected_id = hit
					system_picked.emit(hit)
			accept_event()
		return
	if event is InputEventScreenDrag:
		if _dragging:
			var delta: Vector2 = event.position - _drag_last
			_drag_last = event.position
			if event.position.distance_to(_press_pos) > 6.0:
				_drag_moved = true
			if _drag_moved:
				_pan_by(delta)
				accept_event()
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
			_cycle_selection(1)
			accept_event()
		elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
			_cycle_selection(-1)
			accept_event()
		elif event.is_action_pressed("ui_accept"):
			if not selected_id.is_empty():
				system_picked.emit(selected_id)
			accept_event()


func _pan_limit() -> Vector2:
	## Keep the map inside the pane. At low zoom this only allows the fit
	## margin to move; once zoomed, it reveals the overflow evenly on both
	## sides so dragging always has room but never exposes blank space.
	var pts := _map_points()
	if pts.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var minv := Vector2(99999, 99999)
	var maxv := Vector2(-99999, -99999)
	for p in pts.values():
		minv.x = minf(minv.x, p.x)
		minv.y = minf(minv.y, p.y)
		maxv.x = maxf(maxv.x, p.x)
		maxv.y = maxf(maxv.y, p.y)
	var span := maxv - minv
	span.x = maxf(span.x, 0.01)
	span.y = maxf(span.y, 0.01)
	var margin := 56.0
	var usable := Vector2(maxf(10.0, size.x - margin * 2.0), maxf(10.0, size.y - margin * 2.0))
	var content := span * minf(usable.x / span.x, usable.y / span.y) * _zoom
	return Vector2(absf(size.x - content.x), absf(size.y - content.y)) * 0.5


func _pan_by(delta: Vector2) -> void:
	var limit := _pan_limit()
	_pan = (_pan + delta).clamp(-limit, limit)
	view_changed.emit(_zoom, _pan)
	queue_redraw()


func _clamp_pan() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		queue_redraw()
		return
	var limit := _pan_limit()
	_pan = _pan.clamp(-limit, limit)
	view_changed.emit(_zoom, _pan)
	queue_redraw()


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, 0.6, 3.0)
	_clamp_pan()


func _cycle_selection(step: int) -> void:
	var ids: Array = []
	for entry in systems:
		if bool(entry.get("discovered", false)) or bool(entry.get("current", false)):
			ids.append(String(entry.get("id", "")))
	if ids.is_empty():
		return
	var index := ids.find(selected_id)
	if index < 0:
		index = 0 if step > 0 else ids.size() - 1
	else:
		index = wrapi(index + step, 0, ids.size())
	selected_id = String(ids[index])
	system_picked.emit(selected_id)
	queue_redraw()


func _toggle_legend_at(local: Vector2) -> bool:
	for row in _legend_rows:
		var rect: Rect2 = row["rect"]
		if rect.has_point(local):
			var key := String(row["key"])
			filters[key] = not bool(filters.get(key, true))
			queue_redraw()
			return true
	return false


func _toggle_pin_at(local: Vector2) -> void:
	# Remove a nearby pin first, otherwise add one at the clicked map point.
	for i in range(pins.size() - 1, -1, -1):
		var p: Array = pins[i].get("pos", [0.0, 0.0])
		if _to_screen(Vector2(float(p[0]), float(p[1]))).distance_to(local) <= 16.0:
			pins.remove_at(i)
			queue_redraw()
			return
	var map_pos := _screen_to_map(local)
	pins.append({"pos": [map_pos.x, map_pos.y], "label": "NAV %d" % (pins.size() + 1)})
	queue_redraw()


func _map_points() -> Dictionary:
	var pts: Dictionary = {}
	for entry in systems:
		var gp: Array = entry.get("pos", [0.0, 0.0])
		pts[String(entry.get("id", ""))] = Vector2(float(gp[0]), float(gp[1]))
	return pts


func _screen_transform() -> Dictionary:
	var pts := _map_points()
	var minv := Vector2(99999, 99999)
	var maxv := Vector2(-99999, -99999)
	for p in pts.values():
		minv.x = minf(minv.x, p.x)
		minv.y = minf(minv.y, p.y)
		maxv.x = maxf(maxv.x, p.x)
		maxv.y = maxf(maxv.y, p.y)
	if absf(maxv.x - minv.x) < 0.01:
		maxv.x = minv.x + 1.0
	if absf(maxv.y - minv.y) < 0.01:
		maxv.y = minv.y + 1.0
	var margin := 56.0
	var usable := Vector2(maxf(10.0, size.x - margin * 2.0), maxf(10.0, size.y - margin * 2.0))
	var span := maxv - minv
	var scale_v := minf(usable.x / span.x, usable.y / span.y) * _zoom
	var center_map := (minv + maxv) * 0.5
	var center_screen := size * 0.5 + _pan
	return {"scale": scale_v, "center": center_map, "screen": center_screen}


func _to_screen(p: Vector2) -> Vector2:
	var t := _screen_transform()
	return Vector2(t["screen"]) + (p - Vector2(t["center"])) * float(t["scale"])


func _screen_to_map(local: Vector2) -> Vector2:
	var t := _screen_transform()
	return (local - Vector2(t["screen"])) / maxf(0.001, float(t["scale"])) + Vector2(t["center"])


func _entry_visible(entry: Dictionary) -> bool:
	# Uncharted contacts stay hidden until a jump reveals the system.
	if not bool(entry.get("discovered", false)) and not bool(entry.get("current", false)):
		return false
	var deep := bool(entry.get("generated", false))
	if deep and not bool(filters.get("deep", true)):
		return false
	if not deep and not bool(filters.get("core", true)):
		return false
	return true


func _hit_test(local: Vector2) -> String:
	var best := ""
	var best_d := 22.0
	for entry in systems:
		if not _entry_visible(entry):
			continue
		var id := String(entry.get("id", ""))
		if id.is_empty():
			continue
		var gp: Array = entry.get("pos", [0.0, 0.0])
		var p := _to_screen(Vector2(float(gp[0]), float(gp[1])))
		var d := local.distance_to(p)
		if d < best_d:
			best_d = d
			best = id
	return best


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.028, 0.052, 0.99))
	draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, size.y * 0.42)), Color(0.05, 0.09, 0.16, 0.25))
	draw_rect(Rect2(Vector2(0, size.y * 0.62), Vector2(size.x, size.y * 0.38)), Color(0.10, 0.05, 0.13, 0.18))
	var star_rng := RandomNumberGenerator.new()
	star_rng.seed = 481516
	for i in range(96):
		var sp := Vector2(star_rng.randf() * size.x, star_rng.randf() * size.y)
		var twinkle := 0.5 + 0.5 * sin(_pulse * 1.3 + float(i) * 1.7)
		draw_circle(sp, 0.7 + star_rng.randf() * 1.3,
			Color(0.68, 0.82, 1.0, 0.12 + 0.30 * twinkle))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), Color(0.17, 0.31, 0.45, 0.7), false, 1.0)
	var visible_count := 0
	for entry in systems:
		if _entry_visible(entry):
			visible_count += 1
	if visible_count == 0:
		draw_string(get_theme_default_font(), Vector2(0, size.y * 0.5), "ALL LAYERS HIDDEN  -  CLICK A LEGEND ROW TO ENABLE A LAYER",
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.62, 0.7, 0.82, 0.95))

	var t := _screen_transform()
	var center: Vector2 = t["screen"]
	for i in range(1, 4):
		draw_arc(center, 90.0 + float(i) * 62.0, 0.0, TAU, 96, Color(0.2, 0.38, 0.55, 0.10), 1.0)
	for gx in range(1, 6):
		var x := size.x * float(gx) / 6.0
		draw_line(Vector2(x, 8), Vector2(x, size.y - 8), Color(0.2, 0.38, 0.55, 0.06), 1.0)
	for gy in range(1, 5):
		var y := size.y * float(gy) / 5.0
		draw_line(Vector2(8, y), Vector2(size.x - 8, y), Color(0.2, 0.38, 0.55, 0.06), 1.0)

	# Faction territory glow around discovered systems.
	if bool(filters.get("core", true)) or bool(filters.get("deep", true)):
		for entry in systems:
			if not _entry_visible(entry) or not bool(entry.get("discovered", false)):
				continue
			var tgp: Array = entry.get("pos", [0.0, 0.0])
			var tp := _to_screen(Vector2(float(tgp[0]), float(tgp[1])))
			var tc := Color(String(entry.get("color", "#7f90a8")))
			draw_circle(tp, 58.0, Color(tc.r, tc.g, tc.b, 0.045))
			draw_circle(tp, 34.0, Color(tc.r, tc.g, tc.b, 0.055))
			draw_arc(tp, 46.0, 0.0, TAU, 32, Color(tc.r, tc.g, tc.b, 0.07), 1.0)

	var current_pos := Vector2.ZERO
	for entry in systems:
		if String(entry.get("id", "")) == current_id:
			var gp: Array = entry.get("pos", [0.0, 0.0])
			current_pos = _to_screen(Vector2(float(gp[0]), float(gp[1])))
			break

	# Jump lanes from the current system to every visible discovered contact.
	if bool(filters.get("core", true)) or bool(filters.get("deep", true)):
		for entry in systems:
			var id := String(entry.get("id", ""))
			if id == current_id or not bool(entry.get("discovered", false)) or not _entry_visible(entry):
				continue
			var gp: Array = entry.get("pos", [0.0, 0.0])
			var p := _to_screen(Vector2(float(gp[0]), float(gp[1])))
			var lane := p - current_pos
			var locked_gate := bool(entry.get("locked", false))
			draw_dashed_line(current_pos, p,
				Color(0.8, 0.35, 0.32, 0.18) if locked_gate else Color(0.3, 0.55, 0.75, 0.18),
				1.0, 6.0)
			if lane.length() > 12.0:
				var travel := fmod(_pulse * 0.48 + float(id.hash() % 100) * 0.01, 1.0)
				var dot := current_pos + lane * travel
				var lane_dir := lane.normalized()
				draw_line(dot, dot - lane_dir * 16.0, Color(0.55, 0.9, 1.0, 0.55), 1.8)
				draw_circle(dot, 2.0, Color(0.72, 0.96, 1.0, 0.85))

	for entry in systems:
		if not _entry_visible(entry):
			continue
		_draw_system(entry)
	if bool(filters.get("pins", true)):
		_draw_pins()
	_draw_legend()

	draw_string(get_theme_default_font(), Vector2(16, size.y - 16),
		"LEFT CLICK / TAP INSPECT  //  DRAG TO PAN  //  WHEEL OR PINCH TO ZOOM  //  DOUBLE CLICK / TAP OPENS SYSTEM VIEW  //  RIGHT CLICK NAV PIN",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.45, 0.6, 0.75, 0.8))


func _draw_system(entry: Dictionary) -> void:
	var id := String(entry.get("id", ""))
	var gp: Array = entry.get("pos", [0.0, 0.0])
	var p := _to_screen(Vector2(float(gp[0]), float(gp[1])))
	var col := Color(String(entry.get("color", "#7f90a8")))
	var selected := id == selected_id
	var current := id == current_id
	var locked := bool(entry.get("locked", false))
	var glow := 15.0 + (3.0 * sin(_pulse * 2.4 + float(id.hash() % 7))) if selected else 12.0
	draw_circle(p, glow * 2.1, Color(col.r, col.g, col.b, 0.045))
	draw_circle(p, glow * 1.35, Color(col.r, col.g, col.b, 0.08))
	draw_circle(p, glow, Color(col.r, col.g, col.b, 0.12))
	if selected or current:
		for r in range(8):
			var ray_angle := float(r) * TAU / 8.0 + _pulse * 0.25
			var ray_dir := Vector2(cos(ray_angle), sin(ray_angle))
			draw_line(p + ray_dir * 13.0, p + ray_dir * (20.0 + 4.0 * sin(_pulse * 2.6 + float(r))),
				Color(col.r, col.g, col.b, 0.32), 1.1)
	draw_circle(p, 6.0, col)
	draw_circle(p + Vector2(-1.8, -1.8), 2.0, col.lightened(0.45))
	draw_arc(p, 11.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.7), 1.4)
	# Illuminated jump gate ring on charted systems.
	if bool(entry.get("discovered", false)):
		var gate_alpha := 0.20 if locked else 0.45 + 0.15 * sin(_pulse * 2.4)
		draw_arc(p, 22.0, -PI * 0.35, PI * 0.35, 18, Color(0.45, 0.9, 0.75, gate_alpha), 1.4)
		draw_arc(p, 22.0, PI * 0.65, PI * 1.35, 18, Color(0.45, 0.9, 0.75, gate_alpha), 1.4)
	if locked:
		draw_arc(p, 15.0, -0.6, 0.6, 14, Color(1.0, 0.35, 0.35, 0.85), 1.6)
		draw_arc(p, 15.0, PI - 0.6, PI + 0.6, 14, Color(1.0, 0.35, 0.35, 0.85), 1.6)
	if current:
		draw_arc(p, 17.0 + 2.0 * sin(_pulse * 3.0), 0.0, TAU, 32, Color(0.43, 0.9, 0.65, 0.9), 2.0)
	if bool(entry.get("claimable", false)):
		draw_arc(p, 13.0, -0.5, 0.5, 12, Color(1.0, 0.81, 0.42, 0.55), 1.2)
	if bool(filters.get("claims", true)) and int(entry.get("claims", 0)) > 0:
		draw_arc(p, 20.0, 0.35, PI - 0.35, 18, Color(0.43, 0.9, 0.65, 0.8), 1.5)
		_draw_claim_markers(p, int(entry.get("claims", 0)))
	if bool(filters.get("property", true)) and int(entry.get("outposts", 0)) > 0:
		_draw_property_marker(p)
	if int(entry.get("signal", 0)) > 0:
		var sq := p + Vector2(18, -20)
		var sd := PackedVector2Array([
			sq + Vector2(0, -5), sq + Vector2(5, 0), sq + Vector2(0, 5), sq + Vector2(-5, 0),
		])
		draw_colored_polygon(sd, Color(0.78, 0.61, 1.0, 0.95))
		draw_arc(sq, 8.0, 0.0, TAU, 18, Color(0.78, 0.61, 1.0, 0.55), 1.0)
	if float(entry.get("war", 0.0)) > 0.08:
		draw_arc(p, 24.0 + 2.0 * sin(_pulse * 3.0), 0.0, TAU, 32, Color(1.0, 0.42, 0.3, 0.65), 1.8)
	var label := String(entry.get("name", id))
	draw_string(get_theme_default_font(), p + Vector2(-90, 25), label, HORIZONTAL_ALIGNMENT_CENTER, 180, 12,
		Color(0.82, 0.9, 1.0, 0.92) if selected or current else Color(0.62, 0.74, 0.88, 0.8))
	if id == _hover_id:
		var detail := ""
		if locked:
			detail = "LOCKED // " + String(entry.get("gate", "TECH REQUIRED"))
		else:
			detail = "TIER %d  //  RISK %d%%" % [int(entry.get("tier", 0)), int(float(entry.get("risk", 0.0)) * 100.0)]
		draw_string(get_theme_default_font(), p + Vector2(-110, 39), detail, HORIZONTAL_ALIGNMENT_CENTER, 220, 10,
			Color(1.0, 0.45, 0.45, 0.95) if locked else Color(0.55, 0.68, 0.82, 0.9))


func _draw_claim_markers(p: Vector2, count: int) -> void:
	var shown := mini(count, 4)
	for i in range(shown):
		var cp := p + Vector2(14.0 + float(i) * 7.0, 14.0)
		var diamond := PackedVector2Array([cp + Vector2(0, -3), cp + Vector2(3, 0), cp + Vector2(0, 3), cp + Vector2(-3, 0)])
		draw_colored_polygon(diamond, Color(0.43, 0.9, 0.65, 0.95))
	if count > 4:
		draw_string(get_theme_default_font(), p + Vector2(42, 18), "+%d" % (count - 4), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.43, 0.9, 0.65, 0.95))


func _draw_property_marker(p: Vector2) -> void:
	var q := p + Vector2(-28, -18)
	draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.81, 0.42, 0.95))
	draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.81, 0.42, 0.6), false, 1.0)
	draw_string(get_theme_default_font(), q + Vector2(8, 4), "PLAYER", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.81, 0.42, 0.95))


func _draw_pins() -> void:
	for pin in pins:
		var gp: Array = pin.get("pos", [0.0, 0.0])
		var p := _to_screen(Vector2(float(gp[0]), float(gp[1])))
		var flag := PackedVector2Array([
			p + Vector2(0, -9), p + Vector2(9, -4), p + Vector2(0, 1),
		])
		draw_line(p + Vector2(0, -10), p + Vector2(0, 8), Color(1.0, 0.81, 0.42, 0.9), 1.5)
		draw_colored_polygon(flag, Color(1.0, 0.81, 0.42, 0.9))
		draw_string(get_theme_default_font(), p + Vector2(12, 1), String(pin.get("label", "NAV")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.81, 0.42, 0.9))


func _draw_legend() -> void:
	var claim_total := 0
	var property_total := 0
	for entry in systems:
		if not bool(entry.get("discovered", false)):
			continue
		claim_total += int(entry.get("claims", 0))
		property_total += int(entry.get("outposts", 0))
	var rows := [
		{"key": "core", "label": "CORE SYSTEMS", "color": Color("#4fd1ff")},
		{"key": "deep", "label": "DEEP SPACE", "color": Color("#c79cff")},
		{"key": "claims", "label": "ASTEROID CLAIMS (%d)" % claim_total, "color": Color("#6ee7a8")},
		{"key": "property", "label": "PLAYER PROPERTY (%d)" % property_total, "color": Color("#ffcf6b")},
		{"key": "pins", "label": "NAV PINS (%d)" % pins.size(), "color": Color("#ffe0a0")},
	]
	_legend_rows.clear()
	var x := 14.0
	var y := 14.0
	var w := 190.0
	var h := 18.0
	draw_rect(Rect2(Vector2(x - 8, y - 8), Vector2(w, float(rows.size()) * h + 14)), Color(0.02, 0.05, 0.09, 0.86))
	draw_rect(Rect2(Vector2(x - 8, y - 8), Vector2(w, float(rows.size()) * h + 14)), Color(0.2, 0.38, 0.55, 0.45), false, 1.0)
	for row in rows:
		var key := String(row["key"])
		var on := bool(filters.get(key, true))
		var rect := Rect2(Vector2(x, y), Vector2(w - 16, h - 1))
		draw_rect(Rect2(Vector2(x, y + 3), Vector2(9, 9)), Color(row["color"]).darkened(0.2) if on else Color(0.2, 0.25, 0.3, 0.7))
		draw_rect(Rect2(Vector2(x, y + 3), Vector2(9, 9)), row["color"] if on else Color(0.25, 0.3, 0.36, 0.8), false, 1.0)
		draw_string(get_theme_default_font(), Vector2(x + 16, y + 12), String(row["label"]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.88, 1.0, 0.95) if on else Color(0.4, 0.48, 0.58, 0.8))
		_legend_rows.append({"key": key, "rect": rect})
		y += h
	draw_string(get_theme_default_font(), Vector2(x, y + 14), "CLICK ROW TO FILTER",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.45, 0.6, 0.75, 0.8))
