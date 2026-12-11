extends Control
## Mobile/tablet controls.
##
## Movement is a virtual analog stick handled directly in _input with explicit
## finger tracking: vertical = thrust/brake, horizontal = turn. That mirrors the
## desktop W/S + A/D tank controls without relying on Control GUI hit-testing,
## which is where the 0.1alpha overlay failed on real devices.
##
## Action buttons are native TouchScreenButton nodes. They support multi-touch
## and drive InputMap actions directly, so a held FIRE button and a moving stick
## can be used by two fingers at once.

const BASE_STICK_RADIUS := 118.0
const HIT_SCALE := 1.08
const STICK_DEADZONE := 0.16
const THRUST_DEADZONE := 0.28

var main
var enabled := false
var _visible_now := false
var _scale := 1.0
var _stick_center := Vector2.ZERO
var _stick_radius := BASE_STICK_RADIUS
var _stick_index := -1
var _stick_vector := Vector2.ZERO
var _mouse_action := ""
var _buttons: Array = []
var _touch_buttons: Dictionary = {}
var _pressed_visual: Dictionary = {}
var _last_viewport := Vector2.ZERO
var _last_mode := ""
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_NONE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	_font = get_theme_default_font()
	enabled = _detect_touch()
	_last_mode = String(Game.settings.get("touch_controls", "auto"))
	_layout(_viewport_size())
	_build_buttons()
	visible = false


func _detect_touch() -> bool:
	return Game.touch_controls_visible()


func _viewport_size() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return vp if vp.x > 1.0 and vp.y > 1.0 else Vector2(1280, 720)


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
	# Keep the whole movement base inside the safe area. The old centre placed
	# the left/bottom edge partly off-screen on phones with rounded corners.
	var pad_margin := 18.0 * _scale
	_stick_center = Vector2(left + _stick_radius + pad_margin, vp.y - bottom - _stick_radius - pad_margin)
	var bx := vp.x - 92.0 * _scale - right
	var by := vp.y - 110.0 * _scale - bottom
	var s := _scale
	_buttons = [
		{ "action": "fire", "label": "FIRE", "pos": Vector2(bx, by), "radius": 64.0 * s, "color": Color("#ff8a5c") },
		{ "action": "mine", "label": "MINE", "pos": Vector2(bx - 138.0 * s, by - 6.0 * s), "radius": 54.0 * s, "color": Color("#ffcf6b") },
		{ "action": "scan", "label": "SCAN", "pos": Vector2(bx - 6.0 * s, by - 138.0 * s), "radius": 48.0 * s, "color": Color("#4fd1ff") },
		{ "action": "dock", "label": "DOCK", "pos": Vector2(bx - 148.0 * s, by - 148.0 * s), "radius": 46.0 * s, "color": Color("#6ee7a8") },
		{ "action": "jump", "label": "JUMP", "pos": Vector2(bx - 288.0 * s, by - 138.0 * s), "radius": 44.0 * s, "color": Color("#4fd1ff") },
		{ "action": "autopilot", "label": "AUTO", "pos": Vector2(bx - 288.0 * s, by - 6.0 * s), "radius": 40.0 * s, "color": Color("#c79cff") },
		{ "action": "pause", "label": "II", "pos": Vector2(vp.x * 0.5, 34.0 * s + top), "radius": 30.0 * s, "color": Color("#7f90a8") },
	]
	_place_buttons()
	queue_redraw()


func _build_buttons() -> void:
	for node in _touch_buttons.values():
		if is_instance_valid(node):
			node.queue_free()
	_touch_buttons.clear()
	for entry in _buttons:
		var action := String(entry["action"])
		var key := "btn:" + action
		var btn := _make_button(action, Vector2(entry["pos"]), float(entry["radius"]) * HIT_SCALE, key)
		_touch_buttons[key] = btn
	_place_buttons()


func _make_button(action: String, pos: Vector2, radius: float, key: String) -> TouchScreenButton:
	var btn := TouchScreenButton.new()
	btn.position = pos
	btn.action = "" if action == "pause" else action
	btn.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	var shape := CircleShape2D.new()
	shape.radius = radius
	btn.shape = shape
	# No texture: the parent Control draws the skin. The shape stays centred on
	# the node origin, so the enlarged hit circle is centred on the drawn circle.
	btn.shape_centered = false
	btn.shape_visible = false
	btn.pressed.connect(_on_button_down.bind(key, action))
	btn.released.connect(_on_button_up.bind(key))
	add_child(btn)
	return btn


func _place_buttons() -> void:
	for entry in _buttons:
		var key := "btn:" + String(entry["action"])
		var btn: TouchScreenButton = _touch_buttons.get(key, null)
		if btn == null or not is_instance_valid(btn):
			continue
		btn.position = Vector2(entry["pos"])
		(btn.shape as CircleShape2D).radius = float(entry["radius"]) * HIT_SCALE


func _input(event: InputEvent) -> void:
	if not _visible_now:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _stick_index < 0 and _is_stick_zone(event.position):
				_stick_index = event.index
				_update_stick(event.position)
				get_viewport().set_input_as_handled()
		elif event.index == _stick_index:
			_release_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _stick_index:
			_update_stick(event.position)
			get_viewport().set_input_as_handled()
	elif _mouse_enabled() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if event.pressed:
			var action := _action_at(pos)
			if not action.is_empty():
				_mouse_press(action)
				get_viewport().set_input_as_handled()
			elif _stick_index < 0 and _is_stick_zone(pos):
				_stick_index = -2
				_update_stick(pos)
				get_viewport().set_input_as_handled()
		elif not _mouse_action.is_empty():
			_mouse_release()
			get_viewport().set_input_as_handled()
		elif _stick_index == -2:
			_release_stick()
			get_viewport().set_input_as_handled()
	elif _mouse_enabled() and event is InputEventMouseMotion and _stick_index == -2:
		_update_stick(event.position)
		get_viewport().set_input_as_handled()


func _mouse_enabled() -> bool:
	# Desktop testing fallback only. On a real touch device the native
	# TouchScreenButton path is used and emulated mouse events are ignored.
	return not Game.is_real_mobile() and not DisplayServer.is_touchscreen_available()


func _is_stick_zone(pos: Vector2) -> bool:
	if not _action_at(pos).is_empty():
		return false
	return pos.distance_to(_stick_center) <= _stick_radius * 1.65


func _action_at(pos: Vector2) -> String:
	for button in _buttons:
		if pos.distance_to(Vector2(button["pos"])) <= float(button["radius"]) * HIT_SCALE:
			return String(button["action"])
	return ""


func _update_stick(pos: Vector2) -> void:
	var offset := pos - _stick_center
	var length := offset.length()
	if length > _stick_radius:
		offset = offset / length * _stick_radius
	_stick_vector = offset / _stick_radius
	_apply_stick_actions()
	queue_redraw()


func _release_stick() -> void:
	_stick_index = -1
	_stick_vector = Vector2.ZERO
	Input.action_release("thrust")
	Input.action_release("brake")
	Input.action_release("turn_left")
	Input.action_release("turn_right")
	queue_redraw()


func _apply_stick_actions() -> void:
	var x := _stick_vector.x
	var y := _stick_vector.y
	var turn := 0.0
	if absf(x) > STICK_DEADZONE:
		turn = signf(x) * clampf((absf(x) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
	if turn > 0.01:
		Input.action_press("turn_right", turn)
		Input.action_release("turn_left")
	elif turn < -0.01:
		Input.action_press("turn_left", -turn)
		Input.action_release("turn_right")
	else:
		Input.action_release("turn_left")
		Input.action_release("turn_right")
	var thrust := -y
	if thrust > THRUST_DEADZONE:
		Input.action_press("thrust", clampf((thrust - THRUST_DEADZONE) / (1.0 - THRUST_DEADZONE), 0.0, 1.0))
		Input.action_release("brake")
	elif thrust < -THRUST_DEADZONE:
		Input.action_press("brake", clampf((-thrust - THRUST_DEADZONE) / (1.0 - THRUST_DEADZONE), 0.0, 1.0))
		Input.action_release("thrust")
	else:
		Input.action_release("thrust")
		Input.action_release("brake")


func _on_button_down(key: String, action: String) -> void:
	_pressed_visual[key] = true
	Input.vibrate_handheld(18)
	if action == "pause" and main != null and main.has_method("_toggle_pause_menu"):
		main._toggle_pause_menu()
	queue_redraw()


func _on_button_up(key: String) -> void:
	_pressed_visual.erase(key)
	queue_redraw()


func _mouse_press(action: String) -> void:
	if action == "pause":
		if main != null and main.has_method("_toggle_pause_menu"):
			main._toggle_pause_menu()
		return
	_mouse_action = action
	_pressed_visual["btn:" + action] = true
	Input.action_press(action)
	queue_redraw()


func _mouse_release() -> void:
	if _mouse_action.is_empty():
		return
	Input.action_release(_mouse_action)
	_pressed_visual.erase("btn:" + _mouse_action)
	_mouse_action = ""
	queue_redraw()


func _release_all() -> void:
	# Clear the engine-side press state first. A hidden/backgrounded button would
	# otherwise stay "held" and ignore the next finger on that same button.
	_release_stick()
	_mouse_release()
	for btn in _touch_buttons.values():
		if is_instance_valid(btn):
			btn.notification(Node.NOTIFICATION_PAUSED)
	for action in ["thrust", "brake", "turn_left", "turn_right", "fire", "mine", "scan", "dock", "deploy", "autopilot"]:
		Input.action_release(action)
	_pressed_visual.clear()


func _draw() -> void:
	if not _visible_now:
		return
	var active := _stick_index != -1
	var base := Color(0.20, 0.62, 0.82, 0.28 if active else 0.20)
	var edge := Color(0.35, 0.78, 1.0, 0.85 if active else 0.55)
	draw_circle(_stick_center, _stick_radius, base)
	draw_arc(_stick_center, _stick_radius, 0.0, TAU, 64, edge, 2.0 * _scale, true)
	# Direction chevrons at the base edge.
	var chevron := Color(0.55, 0.95, 1.0, 0.85 if active else 0.55)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var tip: Vector2 = _stick_center + dir * (_stick_radius - 10.0 * _scale)
		var back: Vector2 = tip - dir * 14.0 * _scale
		var side: Vector2 = dir.orthogonal() * 9.0 * _scale
		draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), chevron)
	# Knob follows the stick vector but stays inside the base.
	var knob := _stick_center + _stick_vector * _stick_radius * 0.62
	var knob_radius := _stick_radius * 0.30
	draw_circle(knob, knob_radius, Color(0.20, 0.62, 0.82, 0.55 if active else 0.35))
	draw_arc(knob, knob_radius, 0.0, TAU, 40, Color(0.55, 0.95, 1.0, 0.95), 2.0 * _scale, true)
	draw_circle(knob, knob_radius * 0.22, Color(1, 1, 1, 0.85))
	for entry in _buttons:
		var action := String(entry["action"])
		var pos := Vector2(entry["pos"])
		var radius := float(entry["radius"])
		var color: Color = entry["color"]
		var down := _pressed_visual.has("btn:" + action)
		draw_circle(pos, radius, Color(color.r, color.g, color.b, 0.50 if down else 0.26))
		draw_arc(pos, radius, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.95), 2.0 * _scale, true)
		var label := String(entry["label"])
		var font_size := int(clampf(16.0 * _scale, 12.0, 21.0))
		draw_string(_font, pos + Vector2(-radius, font_size * 0.35), label,
			HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Color(1, 1, 1, 0.95))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()
