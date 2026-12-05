extends Control
## On-screen twin-stick and action controls for Android / iOS.
##
## The game is built around the keyboard/gamepad actions from Game._setup_input.
## This overlay translates multi-touch input into those same InputMap actions, so
## ship, combat and docking code need no mobile-specific branches.
##
## Layout notes:
## - The left thumb owns a floating stick: horizontal = turn, vertical = thrust.
## - The right thumb owns FIRE, MINE, SCAN, DOCK, AUTO and PAUSE.
## - Controls respect DisplayServer.get_display_safe_area() so notches and rounded
##   corners do not cover a button.
## - The overlay is hidden while docked, paused, in a menu or in dialogue.

const DEADZONE := 0.18
const BASE_STICK_RADIUS := 112.0

var main
var enabled := false
var _visible_now := false
var _scale := 1.0
var _stick_center := Vector2.ZERO
var _stick_radius := BASE_STICK_RADIUS
var _stick_vector := Vector2.ZERO
var _stick_index := -1
var _touches: Dictionary = {}
var _pressed: Dictionary = {}
var _buttons: Array = []
var _stick_zone: Control
var _button_zones: Dictionary = {}
var _last_viewport := Vector2.ZERO
var _last_mode := ""
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_NONE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = get_theme_default_font()
	enabled = _detect_touch()
	_last_mode = String(Game.settings.get("touch_controls", "auto"))
	_layout(_viewport_size())
	_build_zones()
	visible = false


func _detect_touch() -> bool:
	return Game.touch_controls_visible()


func _viewport_size() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return vp if vp.x > 1.0 and vp.y > 1.0 else Vector2(1600, 900)


func _process(_delta: float) -> void:
	var mode := String(Game.settings.get("touch_controls", "auto"))
	if mode != _last_mode:
		_last_mode = mode
		enabled = _detect_touch()
	var should_show := _should_show()
	if should_show != _visible_now:
		_visible_now = should_show
		visible = should_show
		if not should_show:
			_release_all()
	if not _visible_now:
		return
	var vp := _viewport_size()
	if vp != _last_viewport:
		_layout(vp)
	queue_redraw()


func _should_show() -> bool:
	if not enabled:
		return false
	if not Game.current_station_key.is_empty():
		return false
	if Game.ui_menu_open or Game.ui_capture_text or Game.dialogue_busy():
		return false
	if get_tree().paused:
		return false
	if main != null and not bool(main._game_started):
		return false
	return true


func _layout(vp: Vector2) -> void:
	_last_viewport = vp
	var safe := Game.display_safe_insets(vp)
	var left := safe.x
	var top := safe.y
	var right := safe.z
	var bottom := safe.w
	_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.85, 1.35)
	_stick_radius = BASE_STICK_RADIUS * _scale
	_stick_center = Vector2(84.0 * _scale + left, vp.y - 104.0 * _scale - bottom)
	var bx := vp.x - 92.0 * _scale - right
	var by := vp.y - 110.0 * _scale - bottom
	var s := _scale
	_buttons = [
		{ "action": "fire", "label": "FIRE", "pos": Vector2(bx, by), "radius": 64.0 * s, "color": Color("#ff8a5c"), "one_shot": false },
		{ "action": "mine", "label": "MINE", "pos": Vector2(bx - 138.0 * s, by - 6.0 * s), "radius": 54.0 * s, "color": Color("#ffcf6b"), "one_shot": false },
		{ "action": "scan", "label": "SCAN", "pos": Vector2(bx - 6.0 * s, by - 138.0 * s), "radius": 48.0 * s, "color": Color("#4fd1ff"), "one_shot": true },
		{ "action": "dock", "label": "DOCK", "pos": Vector2(bx - 148.0 * s, by - 148.0 * s), "radius": 46.0 * s, "color": Color("#6ee7a8"), "one_shot": true },
		{ "action": "autopilot", "label": "AUTO", "pos": Vector2(bx - 4.0 * s, by - 248.0 * s), "radius": 40.0 * s, "color": Color("#c79cff"), "one_shot": true },
		{ "action": "pause", "label": "II", "pos": Vector2(vp.x * 0.5, 34.0 * s + top), "radius": 30.0 * s, "color": Color("#7f90a8"), "one_shot": true },
	]
	_position_zones()
	queue_redraw()


func _build_zones() -> void:
	if _stick_zone == null:
		_stick_zone = Control.new()
		_stick_zone.mouse_filter = Control.MOUSE_FILTER_STOP
		_stick_zone.focus_mode = Control.FOCUS_NONE
		_stick_zone.gui_input.connect(_on_stick_zone_input)
		add_child(_stick_zone)
	for action in _button_zones.keys():
		_button_zones[action].queue_free()
	_button_zones.clear()
	for button in _buttons:
		var action := String(button["action"])
		var zone := Control.new()
		zone.mouse_filter = Control.MOUSE_FILTER_STOP
		zone.focus_mode = Control.FOCUS_NONE
		zone.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		zone.gui_input.connect(_on_button_zone_input.bind(action, bool(button.get("one_shot", false))))
		add_child(zone)
		_button_zones[action] = zone
	_position_zones()


func _position_zones() -> void:
	if _stick_zone == null:
		return
	var hit := _stick_radius * 1.55
	_stick_zone.position = _stick_center - Vector2(hit, hit)
	_stick_zone.size = Vector2(hit * 2.0, hit * 2.0)
	for button in _buttons:
		var action := String(button["action"])
		var zone: Control = _button_zones.get(action, null)
		if zone == null:
			continue
		var radius := float(button["radius"]) * 1.28
		zone.position = Vector2(button["pos"]) - Vector2(radius, radius)
		zone.size = Vector2(radius * 2.0, radius * 2.0)


func _on_stick_zone_input(event: InputEvent) -> void:
	if not _visible_now:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _stick_index < 0:
			_stick_index = event.index
			_update_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == _stick_index:
			_release_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _stick_index:
		_update_stick(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _stick_index < 0:
			_stick_index = -2
			_update_stick(event.position)
			accept_event()
		elif not event.pressed and _stick_index == -2:
			_release_stick()
			accept_event()
	elif event is InputEventMouseMotion and _stick_index == -2:
		_update_stick(event.position)
		accept_event()


func _on_button_zone_input(event: InputEvent, action: String, one_shot: bool) -> void:
	if not _visible_now:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if not _pressed.has(action):
				Input.vibrate_handheld(18)
				_press(action, 1.0, one_shot)
			_touches[event.index] = { "kind": "action", "action": action }
			accept_event()
		elif _touches.has(event.index):
			_release_touch(event.index)
			accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _pressed.has(action):
			_press(action, 1.0, one_shot)
		elif not event.pressed:
			_release(action)
		accept_event()


func _input(event: InputEvent) -> void:
	if not _visible_now:
		return
	# Drag capture for a finger that leaves the (generous) joystick zone.
	if event is InputEventScreenDrag and event.index == _stick_index:
		_update_stick(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _stick_index == -2:
		_update_stick(event.position)
		get_viewport().set_input_as_handled()


func _action_at(pos: Vector2) -> String:
	for button in _buttons:
		if pos.distance_to(Vector2(button["pos"])) <= float(button["radius"]) * 1.08:
			return String(button["action"])
	return ""


func _is_one_shot(action: String) -> bool:
	for button in _buttons:
		if String(button["action"]) == action:
			return bool(button.get("one_shot", false))
	return false


func _update_stick(pos: Vector2) -> void:
	var delta := pos - _stick_center
	if delta.length() > _stick_radius:
		delta = delta.normalized() * _stick_radius
	_stick_vector = delta / maxf(1.0, _stick_radius)
	_axis("turn_right", "turn_left", _stick_vector.x)
	_axis("thrust", "brake", -_stick_vector.y)


func _axis(positive: String, negative: String, value: float) -> void:
	if value > DEADZONE:
		_press(positive, clampf(value, 0.0, 1.0), false)
		_release(negative)
	elif value < -DEADZONE:
		_press(negative, clampf(-value, 0.0, 1.0), false)
		_release(positive)
	else:
		_release(positive)
		_release(negative)


func _press(action: String, strength: float, one_shot: bool) -> void:
	if action == "pause":
		if main != null and main.has_method("_toggle_pause_menu"):
			main._toggle_pause_menu()
		return
	_pressed[action] = int(_pressed.get(action, 0)) + 1
	Input.action_press(action, strength)
	if one_shot:
		# Polling code reads is_action_just_pressed() on the next frame; releasing
		# here would cancel it before that frame arrives. Keep it until touch-up.
		pass


func _release(action: String) -> void:
	if not _pressed.has(action):
		return
	var count := int(_pressed[action]) - 1
	if count <= 0:
		_pressed.erase(action)
		Input.action_release(action)
	else:
		_pressed[action] = count


func _release_stick() -> void:
	_stick_index = -1
	_stick_vector = Vector2.ZERO
	_release("turn_left")
	_release("turn_right")
	_release("thrust")
	_release("brake")


func _release_touch(index: int) -> void:
	var touch: Dictionary = _touches.get(index, {})
	_touches.erase(index)
	if String(touch.get("kind", "")) == "stick":
		_stick_index = -1
		_stick_vector = Vector2.ZERO
		_release("turn_left")
		_release("turn_right")
		_release("thrust")
		_release("brake")
	elif String(touch.get("kind", "")) == "action":
		_release(String(touch.get("action", "")))


func _release_all() -> void:
	for action in _pressed.keys():
		Input.action_release(String(action))
	_pressed.clear()
	_touches.clear()
	_stick_index = -1
	_stick_vector = Vector2.ZERO

func _draw() -> void:
	if not _visible_now:
		return
	var stick_color := Color(0.20, 0.62, 0.82, 0.26)
	var stick_edge := Color(0.35, 0.78, 1.0, 0.55)
	draw_circle(_stick_center, _stick_radius, stick_color)
	draw_arc(_stick_center, _stick_radius, 0.0, TAU, 48, stick_edge, 2.0 * _scale, true)
	draw_line(_stick_center - Vector2(_stick_radius, 0), _stick_center + Vector2(_stick_radius, 0), Color(1, 1, 1, 0.10), 1.0)
	draw_line(_stick_center - Vector2(0, _stick_radius), _stick_center + Vector2(0, _stick_radius), Color(1, 1, 1, 0.10), 1.0)
	draw_circle(_stick_center + _stick_vector * _stick_radius, 34.0 * _scale, Color(0.35, 0.78, 1.0, 0.55))
	for button in _buttons:
		var pos := Vector2(button["pos"])
		var radius := float(button["radius"])
		var color: Color = button["color"]
		var held := _pressed.has(String(button["action"]))
		draw_circle(pos, radius, Color(color.r, color.g, color.b, 0.28 if not held else 0.52))
		draw_arc(pos, radius, 0.0, TAU, 36, Color(color.r, color.g, color.b, 0.9), 2.0 * _scale, true)
		var label := String(button["label"])
		var font_size := int(clampf(15.0 * _scale, 11.0, 20.0))
		draw_string(_font, pos + Vector2(-radius, font_size * 0.35), label,
			HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Color(1, 1, 1, 0.92))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()
