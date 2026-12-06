extends ScrollContainer
## A ScrollContainer that also scrolls when the background is dragged, not only
## when the scrollbars are grabbed. Controls that consume clicks (buttons, text
## fields) keep their normal behaviour; drags on empty page space scroll the page.


var _dragging := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			grab_focus()
			accept_event()
		return
	if event is InputEventMouseMotion and _dragging:
		_drag_by(event.relative)
		accept_event()
		return
	if event is InputEventScreenTouch:
		_dragging = event.pressed
		if event.pressed:
			accept_event()
		return
	if event is InputEventScreenDrag and _dragging:
		_drag_by(event.relative)
		accept_event()
		return


func _drag_by(relative: Vector2) -> void:
	if horizontal_scroll_mode != SCROLL_MODE_DISABLED:
		var hmax := maxi(0, int(get_h_scroll_bar().max_value - get_h_scroll_bar().page))
		scroll_horizontal = clampi(scroll_horizontal - int(relative.x), 0, hmax)
	if vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		var vmax := maxi(0, int(get_v_scroll_bar().max_value - get_v_scroll_bar().page))
		scroll_vertical = clampi(scroll_vertical - int(relative.y), 0, vmax)
