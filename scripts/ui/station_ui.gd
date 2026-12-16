extends CanvasLayer
class_name StationUI
## Station interface: refining, fabrication, market, storage, shipyard, skills,
## contracts and the star map. The window can be dragged and its height resized, and the
## active tab survives the state-driven rebuild after every button press.

const ACCENT := Color("#54e6ff")
const ACCENT_DIM := Color("#2a8ea6")
const GOLD := Color("#ffb454")
const GREEN := Color("#4dffa0")
const RED := Color("#ff5470")
const MAGENTA := Color("#d65cff")
const MUTED := Color("#5d7687")
const TEXT := Color("#d5e9f4")
const FAINT := Color("#314655")
const PANEL_BG := Color("#0a1016")
const PANEL_BG2 := Color("#0d151d")
const PANEL_LINE := Color("#16242f")
const PANEL_LINE2 := Color("#22384a")

const MIN_WINDOW := Vector2(980, 580)
const VIEWPORT_SIZE := Vector2(1600, 900)
const MISSION_LOG_RESERVE := 394.0
const STAR_MAP_HEIGHT := 480.0
const DESKTOP_MAP_SCALE := 1.25
const FACTORY_TAB_INDEX := 6
const CONTRACT_TYPES := ["extraction", "processing", "delivery", "bounty", "story"]
const FactoryGridScript := preload("res://scripts/ui/factory_grid.gd")
const FactoryIsoViewScript := preload("res://scripts/ui/factory_iso_view.gd")
const PriceChartScript := preload("res://scripts/ui/price_chart.gd")
const DragScrollScript := preload("res://scripts/ui/drag_scroll.gd")
const CargoWindowScript := preload("res://scripts/ui/cargo_window.gd")
const StarMapScript := preload("res://scripts/ui/star_map.gd")
const SystemMapScript := preload("res://scripts/ui/system_map.gd")
const StationVistaScript := preload("res://scripts/ui/station_vista.gd")

var main

var _root: Control
var _host: Control
var _window: PanelContainer
var _grip: Button
var _page_host: Control
var _sidebar: VBoxContainer
var _side_panel: PanelContainer
var _side_scroll: ScrollContainer
var _sidebar_scroll := 0
var _nav_panel: PanelContainer
var _nav_bar: HFlowContainer
var _sub_nav_panel: PanelContainer
var _sub_nav: HFlowContainer
var _category_buttons: Dictionary = {}
var _nav_category := "INDUSTRY"
var _header_bar: Control
var _footer_label: Label
var _factory_mode := false
var _starmap_selected := ""
var _starmap_local := false
var _starmap_local_system := ""
var _starmap_header: VBoxContainer
var _galaxy_map
var _galaxy_zoom := 1.0
var _galaxy_pan := Vector2.ZERO
var _local_pick_key := ""
var _local_pick: Dictionary = {}
var _local_map
var _local_zoom := 1.0
var _local_pan := Vector2.ZERO
var _page_controls: Array = []
var _page_titles: Array = []
var _page_categories: Array = []
var _page_icons: Array = []
var _page_buttons: Array = []
var _page_scroll: Dictionary = {}
var _trade_item := "food"
var _market_mode := "buy"
var _market_chart_item := "steel"
var _market_chart_option: OptionButton
var _trade_option: OptionButton
var _fuel_credits := 0
var _fuel_edit: LineEdit
var _fuel_preview: Label
var _fuel_spend_btn: Button
var _order_item := "coal"
var _order_option: OptionButton
var _order_price_edit: LineEdit
var _order_amount_spin: SpinBox
var _order_price_value := 0
var _recipe_search := { "refine": "", "fabricate": "" }
var _recipe_rows: Dictionary = {}
var _recipe_empty: Dictionary = {}
var _open := false
var _station: Station
var _factory_tool := "conveyor"
var _factory_grid
var _factory_iso := true
var _factory_iso_view
var _factory_buttons: Dictionary = {}
var _credits_label: Label
var _content_width := 900.0
var _contract_type := "extraction"
var _hull_role := "general"
var _module_preview := ""
var _contract_tab_buttons: Dictionary = {}
var _cargo_item_option: OptionButton
var _cargo_target_option: OptionButton
var _cargo_amount_spin: SpinBox
var _factory_stats_label: Label
var _factory_ops_label: Label
var _factory_buffer_box: VBoxContainer
var _factory_selected_cell := Vector2i(-1, -1)
var _factory_recipe_option: OptionButton
var _factory_machine_label: Label
var _factory_expansion_label: Label
var _factory_raid_label: Label
var _rebinding_action := ""
var _low_fuel_dialog: ConfirmationDialog
var _skill_nav_style: StyleBoxFlat
var _skill_nav_pulse := 0.0
var _ledger_corp_name: LineEdit
var _ledger_corp_tag: LineEdit
var _ledger_contract_item: OptionButton
var _ledger_contract_qty: SpinBox
var _ledger_contract_reward: LineEdit
var _ledger_trade_target: OptionButton
var _ledger_trade_item: OptionButton
var _ledger_trade_qty: SpinBox
var _ledger_trade_price: LineEdit
var _ledger_chat_edit: LineEdit
var _ledger_order_side: OptionButton
var _ledger_order_item: OptionButton
var _ledger_order_qty: SpinBox
var _ledger_order_price: LineEdit

var _win_rect := Rect2(18, 52, 1188, 792)
var _tab_index := 0
var _dragging := false
var _resizing := false
var _custom_width := false
var _cargo_window
var _cargo_window_open := false
var _drag_mouse := Vector2.ZERO
var _drag_origin := Vector2.ZERO
var _drag_size := Vector2.ZERO

var _job_visual: Dictionary = {}
var _job_visuals: Array = []
var _pinned_job_panel: PanelContainer
var _job_pulse := 0.0
var _vista
var _last_viewport := Vector2.ZERO
var _last_screen := -1
var _last_dpi_scale := 0.0
var _window_check := 0.0
var _rebuild_pending := false
var _rebuild_debounce := 0.0
var _ui_theme: Theme
var _grid_texture: Texture2D


func _station_theme() -> Theme:
	if _ui_theme != null:
		return _ui_theme
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = font
	theme.default_font_size = 13
	_ui_theme = theme
	return theme


func _make_grid_texture() -> Texture2D:
	if _grid_texture != null:
		return _grid_texture
	var img := Image.create(56, 56, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var line := Color(0.33, 0.9, 1.0, 0.09)
	for x in range(0, 56):
		img.set_pixel(x, 0, line)
	for y in range(0, 56):
		img.set_pixel(0, y, line)
	_grid_texture = ImageTexture.create_from_image(img)
	return _grid_texture


func _panel_style(bg: Color, border: Color, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var wr: Array = Game.ui_layout.get("win_rect", [])
	if wr.size() == 4:
		_win_rect = Rect2(float(wr[0]), float(wr[1]), float(wr[2]), float(wr[3]))
	_custom_width = bool(Game.ui_layout.get("win_custom_width", false))
	_tab_index = int(Game.ui_layout.get("tab", 0))
	_hull_role = String(Game.ui_layout.get("hull_role", "general"))
	if not _hull_role in ["general", "combat", "hauling", "mining"]:
		_hull_role = "general"
	Game.apply_ui_scale()

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var vista = StationVistaScript.new()
	vista.set_anchors_preset(Control.PRESET_FULL_RECT)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vista)
	_vista = vista

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.25)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	_host = Control.new()
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_host)
	_cargo_window = CargoWindowScript.new()
	_cargo_window.station_ui = self
	_root.add_child(_cargo_window)
	_cargo_window.set_window_open(false)

	Game.changed.connect(_on_game_changed)
	Ledger.changed.connect(_on_ledger_changed)
	Ledger.notice.connect(_on_ledger_notice)
	get_window().size_changed.connect(_on_window_changed)
	_last_viewport = _viewport_size()
	_last_screen = DisplayServer.window_get_current_screen()
	_last_dpi_scale = DisplayServer.screen_get_scale(_last_screen)


func _on_game_changed() -> void:
	if not _open:
		return
	if _tab_index >= 0 and _tab_index < _page_titles.size() \
			and String(_page_titles[_tab_index]) == Loc.t("tab.factory", "Factory Floor"):
		_refresh_factory_panel()
	else:
		_request_rebuild()
	if _cargo_window != null and is_instance_valid(_cargo_window) and _cargo_window_open:
		_cargo_window.refresh()


func _input(event: InputEvent) -> void:
	if not _open or Game.ui_menu_open:
		return
	if not _rebinding_action.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		Game.rebind_action(_rebinding_action, int(event.physical_keycode))
		_rebinding_action = ""
		get_viewport().set_input_as_handled()
		call_deferred("_rebuild")
		return
	# Text fields own the keyboard while focused. In particular, typing Q/E or
	# Enter in the recipe search must not switch station tabs.
	var focus := get_viewport().gui_get_focus_owner()
	if event is InputEventKey and (focus is LineEdit or focus is TextEdit):
		if event.is_action_pressed("ui_cancel"):
			focus.release_focus()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("tab_left"):
		_select_page(_tab_index - 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("tab_right"):
		_select_page(_tab_index + 1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var mouse: Vector2 = event.position
		var vp := _viewport_size()
		if _dragging:
			var delta: Vector2 = mouse - _drag_mouse
			var pos: Vector2 = _drag_origin + delta
			pos.x = clampf(pos.x, _log_reserve() + 18.0,
				maxf(_log_reserve() + 18.0, vp.x - MIN_WINDOW.x - 18.0))
			pos.y = clampf(pos.y, 6.0, vp.y - _win_rect.size.y - 6.0)
			_win_rect.position = pos
			_apply_window_rect()
		elif _resizing:
			var delta: Vector2 = mouse - _drag_mouse
			var max_size := Vector2(
				vp.x - _win_rect.position.x - 18.0,
				vp.y - _win_rect.position.y - 6.0
			)
			var sz: Vector2 = _drag_size + delta
			sz.x = clampf(sz.x, MIN_WINDOW.x, maxf(MIN_WINDOW.x, max_size.x))
			sz.y = clampf(sz.y, MIN_WINDOW.y, maxf(MIN_WINDOW.y, max_size.y))
			if absf(sz.x - _drag_size.x) > 0.5:
				_custom_width = true
			_win_rect.size = sz
			_apply_window_rect()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
		_resizing = false
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if main != null and main.has_method("_toggle_pause_menu"):
				main._toggle_pause_menu()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_animate_skill_nav(delta)
	if _window != null and is_instance_valid(_window) and not _mobile() and not _factory_mode:
		# Wide station pages can briefly report a tall minimum while their
		# wrapping labels settle. Keep the window on its saved rect instead of
		# letting that transient minimum push content past the screen.
		if not _window.size.is_equal_approx(_win_rect.size):
			_window.size = _win_rect.size
	_window_check -= delta
	if _window_check <= 0.0:
		_window_check = 0.5
		var screen := DisplayServer.window_get_current_screen()
		var dpi := DisplayServer.screen_get_scale(screen)
		var vp := _viewport_size()
		var viewport_changed := absf(vp.x - _last_viewport.x) > 0.5 or absf(vp.y - _last_viewport.y) > 0.5
		if screen != _last_screen or viewport_changed or absf(dpi - _last_dpi_scale) > 0.01:
			_on_window_changed()
	if _rebuild_pending:
		if not _open:
			_rebuild_pending = false
		else:
			_rebuild_debounce -= delta
			if _rebuild_debounce <= 0.0:
				_rebuild_pending = false
				_rebuild()
				return
	if not _open or (_job_visual.is_empty() and _job_visuals.is_empty()):
		return
	if not Game.crafting_busy():
		_job_visual = {}
		_job_visuals.clear()
		return
	_job_pulse += delta
	for visual in _job_visuals:
		var bar = visual.get("bar")
		if bar == null or not is_instance_valid(bar):
			continue
		bar.value = Game.craft_progress() * 100.0
		var fill = visual.get("fill")
		if fill is StyleBoxFlat:
			fill.bg_color = ACCENT.lerp(GREEN, 0.5 + 0.5 * sin(_job_pulse * 4.0))
		var lbl = visual.get("label")
		if lbl != null and is_instance_valid(lbl):
			lbl.text = "RUN %d  //  %d%%  //  ETA %s" % [
				Game.craft_job_runs(), int(round(Game.craft_progress() * 100.0)),
				_duration_text(Game.craft_time_left()),
			]


func _viewport_size() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	if vp.x > 1.0 and vp.y > 1.0:
		return vp
	return VIEWPORT_SIZE


func _mobile() -> bool:
	return Game.is_mobile()


func _available_window_width(vp: Vector2) -> float:
	# The station pane sits to the right of the left-hand mission-log/chat rail.
	var safe := Game.display_safe_insets(vp)
	return maxf(0.0, vp.x - _win_rect.position.x - 18.0 - safe.z)


func _log_reserve() -> float:
	# Desktop stations reserve the left column for the mission log and chat.
	# Mobile/tablet stations use the full width and hide the docked log.
	return 0.0 if Game.is_mobile() else MISSION_LOG_RESERVE


func _window_min_size() -> Vector2:
	if _mobile():
		return _win_rect.size
	return Vector2(minf(MIN_WINDOW.x, maxf(320.0, _win_rect.size.x)), MIN_WINDOW.y)


func _refresh_content_width() -> void:
	var side := 200.0
	var pad := 24.0 if _mobile() else 44.0
	var gap := 8.0 if _mobile() else 12.0
	var tail := 12.0 if _mobile() else 18.0
	_content_width = maxf(320.0, _win_rect.size.x - pad - side - gap - tail)


func _refresh_content_width_and_queue() -> void:
	var previous := _content_width
	_refresh_content_width()
	if not is_equal_approx(previous, _content_width):
		_request_rebuild()


func _mobile_window_rect(vp: Vector2) -> Rect2:
	var safe := Game.display_safe_insets(vp)
	return Rect2(
		Vector2(6.0 + safe.x, 6.0 + safe.y),
		Vector2(vp.x - 12.0 - safe.x - safe.z, vp.y - 12.0 - safe.y - safe.w))


func _on_window_changed() -> void:
	var vp := _viewport_size()
	var old_vp := _last_viewport if _last_viewport.x > 1.0 else vp
	_last_viewport = vp
	_last_screen = DisplayServer.window_get_current_screen()
	_last_dpi_scale = DisplayServer.screen_get_scale(_last_screen)
	if _window == null or not is_instance_valid(_window):
		return
	if _mobile():
		_win_rect = _mobile_window_rect(vp)
		_refresh_content_width_and_queue()
		_window.position = _win_rect.position
		_window.size = _win_rect.size
		_window.custom_minimum_size = _window_min_size()
		_sync_grip()
		return
	if _factory_mode:
		var factory_safe := Game.display_safe_insets(vp)
		_window.position = Vector2(factory_safe.x, factory_safe.y)
		_window.size = vp - Vector2(factory_safe.x + factory_safe.z, factory_safe.y + factory_safe.w)
		_window.custom_minimum_size = _window.size
		_sync_grip()
		return
	var safe := Game.display_safe_insets(vp)
	var old_max_y := old_vp.y - _win_rect.position.y - 6.0
	var fill_y := _win_rect.size.y >= old_max_y - 8.0
	_win_rect.position.x = clampf(_win_rect.position.x, _log_reserve() + 18.0 + safe.x,
		maxf(_log_reserve() + 18.0 + safe.x, vp.x - MIN_WINDOW.x - 18.0 - safe.z))
	_win_rect.position.y = clampf(_win_rect.position.y, 6.0 + safe.y,
		maxf(6.0 + safe.y, vp.y - MIN_WINDOW.y - 6.0 - safe.w))
	# Width is derived from the space between the left rail and the right edge.
	_win_rect.size.x = _available_window_width(vp)
	var max_h := maxf(MIN_WINDOW.y, vp.y - _win_rect.position.y - 6.0 - safe.w)
	if fill_y:
		_win_rect.size.y = max_h
	_win_rect.size.y = clampf(_win_rect.size.y, MIN_WINDOW.y, max_h)
	_refresh_content_width_and_queue()
	_window.position = _win_rect.position
	_window.size = _win_rect.size
	_window.custom_minimum_size = _window_min_size()
	_sync_grip()


func _request_rebuild() -> void:
	_rebuild_pending = true
	_rebuild_debounce = 0.25


func _apply_window_rect() -> void:
	var vp := _viewport_size()
	var safe := Game.display_safe_insets(vp)
	if _mobile():
		_win_rect = _mobile_window_rect(vp)
		_refresh_content_width_and_queue()
	elif not _factory_mode:
		_win_rect.position.x = maxf(_win_rect.position.x, _log_reserve() + 18.0 + safe.x)
		_win_rect.position.y = maxf(_win_rect.position.y, 6.0 + safe.y)
		var available := _available_window_width(vp)
		if _custom_width:
			_win_rect.size.x = clampf(_win_rect.size.x, MIN_WINDOW.x,
				maxf(MIN_WINDOW.x, available))
		else:
			_win_rect.size.x = available
		_refresh_content_width_and_queue()
	if _window != null and is_instance_valid(_window):
		_window.position = _win_rect.position
		_window.size = _win_rect.size
		_window.custom_minimum_size = _window_min_size()
	Game.ui_layout["win_rect"] = [_win_rect.position.x, _win_rect.position.y, _win_rect.size.x, _win_rect.size.y]
	Game.ui_layout["win_custom_width"] = _custom_width
	_sync_grip()


func _sync_grip() -> void:
	if _grip == null or not is_instance_valid(_grip):
		return
	_grip.visible = not _mobile() and not _factory_mode
	_grip.position = _win_rect.position + _win_rect.size - Vector2(30, 30)
	_grip.size = Vector2(24, 24)


func open(station: Station) -> void:
	_station = station
	if _vista != null:
		_vista.accent = station.accent
		_vista.station_name = station.station_name
	Game.current_station_key = "%s:%s" % [Game.current_system, station.station_name]
	Game.current_station_npc = not _is_player_station()
	_open = true
	_root.visible = true
	_rebuild()
	if not _page_buttons.is_empty() and is_instance_valid(_page_buttons[0]):
		_page_buttons[0].grab_focus()


func _request_depart() -> void:
	if _low_fuel_dialog != null and is_instance_valid(_low_fuel_dialog) and _low_fuel_dialog.visible:
		return
	if Game.fuel < Game.fuel_max * 0.5:
		_open_low_fuel_dialog()
		return
	close()


func _open_low_fuel_dialog() -> void:
	var pct := int(round(Game.fuel / maxf(1.0, Game.fuel_max) * 100.0))
	var cost := int(ceil((Game.fuel_max - Game.fuel) * float(DB.fuel_price)))
	if _low_fuel_dialog == null:
		_low_fuel_dialog = ConfirmationDialog.new()
		_low_fuel_dialog.title = "LOW FUEL"
		_low_fuel_dialog.ok_button_text = "REFUEL & DEPART"
		_low_fuel_dialog.add_button("DEPART ANYWAY", true, "depart_anyway")
		_low_fuel_dialog.confirmed.connect(_refuel_and_depart)
		_low_fuel_dialog.custom_action.connect(_on_low_fuel_action)
		add_child(_low_fuel_dialog)
	_low_fuel_dialog.dialog_text = "Fuel at %d%%. A full refill costs %d cr.\n\nRefuel before departing?" % [
		pct, cost,
	]
	_low_fuel_dialog.get_ok_button().disabled = Game.credits < cost
	_low_fuel_dialog.popup_centered()


func _refuel_and_depart() -> void:
	if Game.credits < int(ceil((Game.fuel_max - Game.fuel) * float(DB.fuel_price))):
		return
	if Game.refuel(Game.fuel_max) or Game.fuel >= Game.fuel_max - 0.5:
		close()


func _on_low_fuel_action(action: String) -> void:
	if action != "depart_anyway":
		return
	if _low_fuel_dialog != null and is_instance_valid(_low_fuel_dialog):
		_low_fuel_dialog.hide()
	close()


func close() -> void:
	if _low_fuel_dialog != null and is_instance_valid(_low_fuel_dialog):
		_low_fuel_dialog.hide()
	_cargo_window_open = false
	if _cargo_window != null and is_instance_valid(_cargo_window):
		_cargo_window.set_window_open(false)
	_open = false
	_rebuild_pending = false
	if _factory_mode:
		_set_factory_mode(false)
	Game.current_station_key = ""
	Game.current_station_npc = false
	_root.visible = false
	if main != null:
		main.on_station_closed()


func is_open() -> bool:
	return _open


func restore_focus() -> void:
	# A dialogue CONTINUE button can steal keyboard/gamepad focus while the
	# station is paused. Put focus back on the active station tab when the
	# transmission closes so menu navigation works again.
	if _mobile():
		return
	if _tab_index >= 0 and _tab_index < _page_buttons.size():
		var btn: Button = _page_buttons[_tab_index]
		if btn != null and is_instance_valid(btn):
			btn.grab_focus()


func _on_tab_changed(index: int) -> void:
	var was_factory := _tab_index == FACTORY_TAB_INDEX
	_tab_index = index
	Game.ui_layout["tab"] = index
	if not _open:
		return
	if index == FACTORY_TAB_INDEX:
		_refresh_factory_panel()
	elif was_factory:
		call_deferred("_rebuild")


# ------------------------------------------------------------------ layout

func _rebuild() -> void:
	_rebuild_pending = false
	if not _open:
		return
	for i in range(_page_controls.size()):
		if is_instance_valid(_page_controls[i]):
			_page_scroll[String(_page_titles[i])] = _page_controls[i].scroll_vertical
	if _side_scroll != null and is_instance_valid(_side_scroll):
		_sidebar_scroll = _side_scroll.scroll_vertical
	if _local_map != null and is_instance_valid(_local_map):
		_local_zoom = float(_local_map._zoom)
		_local_pan = Vector2(_local_map._pan)
		_local_pick_key = String(_local_map.selected_key)
	if _galaxy_map != null and is_instance_valid(_galaxy_map):
		_galaxy_zoom = float(_galaxy_map._zoom)
		_galaxy_pan = Vector2(_galaxy_map._pan)
	for c in _host.get_children():
		_host.remove_child(c)
		c.queue_free()
	_window = null
	_page_host = null
	_local_map = null
	_sidebar = null
	_side_panel = null
	_side_scroll = null
	_grip = null
	_pinned_job_panel = null
	_job_visual = {}
	_job_visuals.clear()
	_page_controls.clear()
	_page_titles.clear()
	_page_categories.clear()
	_page_buttons.clear()
	_recipe_rows.clear()
	_recipe_empty.clear()
	if _station == null:
		return

	var vp := _viewport_size()
	if _mobile():
		_win_rect = _mobile_window_rect(vp)
	else:
		_win_rect.position.x = clampf(_win_rect.position.x, _log_reserve() + 18.0,
			maxf(_log_reserve() + 18.0, vp.x - MIN_WINDOW.x - 18.0))
		_win_rect.position.y = clampf(_win_rect.position.y, 6.0, vp.y - MIN_WINDOW.y - 6.0)
		var available_w := _available_window_width(vp)
		if _custom_width:
			_win_rect.size.x = clampf(_win_rect.size.x, MIN_WINDOW.x,
				maxf(MIN_WINDOW.x, available_w))
		else:
			_win_rect.size.x = available_w
		_win_rect.size.y = clampf(_win_rect.size.y, MIN_WINDOW.y, vp.y - _win_rect.position.y - 6.0)
	_refresh_content_width()

	_window = PanelContainer.new()
	var sb := _panel_style(Color(0.02, 0.035, 0.05, 0.99), Color(0.12, 0.24, 0.31, 0.95),
		2 if not _mobile() else 4)
	sb.shadow_color = Color(0.0, 0.3, 0.4, 0.16)
	sb.shadow_size = 18
	_window.add_theme_stylebox_override("panel", sb)
	_window.theme = _station_theme()
	_window.position = _win_rect.position
	_window.size = _win_rect.size
	_window.custom_minimum_size = _window_min_size()
	_window.mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(_window)

	var grid := TextureRect.new()
	grid.texture = _make_grid_texture()
	grid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grid.stretch_mode = TextureRect.STRETCH_TILE
	grid.modulate = Color(1, 1, 1, 0.55)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(grid)

	var margin := MarginContainer.new()
	var pad := 12 if _mobile() else 22
	margin.add_theme_constant_override("margin_left", pad)
	margin.add_theme_constant_override("margin_right", pad)
	margin.add_theme_constant_override("margin_top", 10 if _mobile() else 14)
	margin.add_theme_constant_override("margin_bottom", 10 if _mobile() else 14)
	_window.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8 if _mobile() else 9)
	margin.add_child(v)

	_header(v)
	var header_rule := ColorRect.new()
	header_rule.color = Color(0.33, 0.9, 1.0, 0.22)
	header_rule.custom_minimum_size = Vector2(0, 1)
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(header_rule)

	var nav_shell := PanelContainer.new()
	var nav_sb := _panel_style(Color(0.03, 0.055, 0.075, 0.9), Color(0.09, 0.17, 0.22, 0.85), 2)
	nav_sb.content_margin_left = 8
	nav_sb.content_margin_right = 8
	nav_sb.content_margin_top = 5
	nav_sb.content_margin_bottom = 5
	nav_shell.add_theme_stylebox_override("panel", nav_sb)
	v.add_child(nav_shell)
	_nav_panel = nav_shell
	_nav_bar = HFlowContainer.new()
	_nav_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav_bar.add_theme_constant_override("h_separation", 4)
	_nav_bar.add_theme_constant_override("v_separation", 3)
	nav_shell.add_child(_nav_bar)

	var sub_shell := PanelContainer.new()
	var sub_sb := _panel_style(Color(0.025, 0.045, 0.06, 0.9), Color(0.07, 0.14, 0.18, 0.8), 2)
	sub_sb.content_margin_left = 8
	sub_sb.content_margin_right = 8
	sub_sb.content_margin_top = 4
	sub_sb.content_margin_bottom = 4
	sub_shell.add_theme_stylebox_override("panel", sub_sb)
	v.add_child(sub_shell)
	_sub_nav_panel = sub_shell
	_sub_nav = HFlowContainer.new()
	_sub_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_nav.add_theme_constant_override("h_separation", 3)
	_sub_nav.add_theme_constant_override("v_separation", 2)
	sub_shell.add_child(_sub_nav)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8 if _mobile() else 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	body.add_child(left_col)

	_starmap_header = VBoxContainer.new()
	_starmap_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_starmap_header.add_theme_constant_override("separation", 6)
	_starmap_header.visible = false
	left_col.add_child(_starmap_header)

	# Active production job pinned above the scrolling recipe list so it stays
	# readable and actionable while browsing lower recipes.
	_build_pinned_job_panel(left_col)

	var scroll_host := ScrollContainer.new()
	scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_host.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_host.clip_contents = true
	left_col.add_child(scroll_host)

	var side_panel := PanelContainer.new()
	var side_sb := _panel_style(Color(0.03, 0.055, 0.075, 0.94), Color(0.09, 0.17, 0.22, 0.9), 2)
	side_sb.content_margin_left = 10
	side_sb.content_margin_right = 10
	side_sb.content_margin_top = 10
	side_sb.content_margin_bottom = 10
	side_panel.add_theme_stylebox_override("panel", side_sb)
	side_panel.custom_minimum_size = Vector2(200, 0)
	body.add_child(side_panel)
	_side_panel = side_panel

	_sidebar = VBoxContainer.new()
	_sidebar.add_theme_constant_override("separation", 7 if _mobile() else 5)
	_sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side_scroll := DragScrollScript.new()
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.follow_focus = false
	_side_scroll = side_scroll
	side_panel.add_child(side_scroll)
	side_scroll.add_child(_sidebar)

	_page_host = VBoxContainer.new()
	_page_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_host.custom_minimum_size = Vector2(_content_width, 0)
	_page_host.add_theme_constant_override("separation", 0)
	scroll_host.add_child(_page_host)

	_add_page(Loc.t("tab.refine", "Refine"), "INDUSTRY", "⚙", func(page): _build_refine_tab(page))
	_add_page(Loc.t("tab.fabricate", "Fabricate"), "INDUSTRY", "🔧", func(page): _build_fabricate_tab(page))
	_add_page(Loc.t("tab.factory", "Factory Floor"), "INDUSTRY", "🏭", func(page): _build_factory_floor_tab(page))
	_add_page(Loc.t("tab.market", "Market"), "MARKET", "💰", func(page): _build_market_tab(page))
	_add_page(Loc.t("tab.contracts", "Contracts"), "MARKET", "📜", func(page): _build_contracts_tab(page))
	_add_page("Ledger", "MARKET", "L", func(page): _build_ledger_tab(page))
	_add_page("Agency", "MARKET", "A", func(page): _build_agency_tab(page))
	_add_page(Loc.t("tab.trade", "Trade"), "MARKET", "📈", func(page): _build_trade_tab(page))
	_add_page(Loc.t("tab.skills", "Skills"), "PERSONAL", "🧠", func(page): _build_skills_tab(page))
	_add_page(Loc.t("tab.research", "Research"), "PERSONAL", "🔬", func(page): _build_research_tab(page))
	_add_page(Loc.t("tab.cargo", "Cargo"), "STORAGE", "📋", func(page): _build_cargo_tab(page))
	_add_page(Loc.t("tab.story", "Story"), "PERSONAL", "🛰", func(page): _build_story_tab(page))
	_add_page(Loc.t("tab.shipyard", "Shipyard"), "SHIPYARD", "🚀", func(page): _build_shipyard_tab(page))
	_add_page(Loc.t("tab.outfitting", "Outfitting"), "SHIPYARD", "🛠", func(page): _build_outfitting_tab(page))
	_add_page(Loc.t("tab.upgrades", "Upgrades"), "SHIPYARD", "⬆", func(page): _build_upgrades_tab(page))
	_add_page(Loc.t("tab.fleet", "Fleet"), "SHIPYARD", "👥", func(page): _build_fleet_tab(page))
	_add_page("Corporation", "SHIPYARD", "C", func(page): _build_corporation_tab(page))
	_add_page(Loc.t("tab.starmap", "Star Map"), "NAVIGATION", "🗺", func(page): _build_starmap_tab(page))

	_build_sidebar()
	_build_context_rail()
	if _side_scroll != null and is_instance_valid(_side_scroll):
		_side_scroll.set_deferred("scroll_vertical", _sidebar_scroll)
	_footer(v)
	_select_page(clampi(_tab_index, 0, _page_controls.size() - 1))
	if _cargo_window != null and is_instance_valid(_cargo_window):
		_cargo_window.set_window_open(_cargo_window_open and not _mobile())
		if _cargo_window_open and not _mobile():
			_cargo_window.refresh()

	_grip = Button.new()
	_grip.text = "◢"
	_grip.flat = true
	_grip.focus_mode = Control.FOCUS_NONE
	_grip.add_theme_font_size_override("font_size", 14)
	_grip.add_theme_color_override("font_color", MUTED)
	_grip.tooltip_text = "Drag to resize height"
	_grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_grip.gui_input.connect(_on_grip_input)
	_host.add_child(_grip)
	if _factory_mode:
		_grip.visible = false
	_sync_grip()


func _header(v: VBoxContainer) -> void:
	var mobile := _mobile()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10 if mobile else 12)
	if not mobile:
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.mouse_default_cursor_shape = Control.CURSOR_MOVE
		h.gui_input.connect(_on_header_input)
	v.add_child(h)
	_header_bar = h

	if not mobile:
		var drag := Label.new()
		drag.text = "⠿"
		drag.add_theme_font_size_override("font_size", 18)
		drag.add_theme_color_override("font_color", FAINT)
		drag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drag.tooltip_text = "Drag the header to move this window"
		h.add_child(drag)

	var mark := Label.new()
	mark.text = "◆"
	mark.add_theme_font_size_override("font_size", 18)
	mark.add_theme_color_override("font_color", ACCENT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.tooltip_text = "Orebound station interface"
	h.add_child(mark)

	var title := Label.new()
	title.text = _station.station_name.to_upper()
	title.add_theme_font_size_override("font_size", 30 if mobile else 22)
	title.add_theme_color_override("font_color", TEXT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(title)

	var sys := DB.system_data(Game.current_system)
	var sub := Label.new()
	var pirate_faction := String(_station.get_meta("pirate_faction", ""))
	var is_pirate := not pirate_faction.is_empty() or _station.tier == "pirate" \
		or String(_station.role) == "pirate_outpost"
	var player_owned := not is_pirate and _station.tier != "hub" \
		and _station.tier != "commerce" and _station.tier != "mining"
	var station_role := "COMMUNAL HUB  -  NO PLAYER OWNERSHIP"
	if is_pirate:
		var pf := pirate_faction if not pirate_faction.is_empty() else "rustjaw"
		station_role = "%s PIRATE OUTPOST  //  DOCK / REPAIR / TRADE" % DB.faction_name(pf).to_upper()
	elif player_owned:
		station_role = "PLAYER-OWNED FRONTIER OUTPOST"
	elif _station.tier == "commerce":
		station_role = "NPC COMMERCE STATION  -  VIEW ONLY"
	elif _station.tier == "mining":
		station_role = "NPC MINING STATION  -  VIEW ONLY"
	if mobile:
		sub.text = "  //  %s" % String(sys.get("name", Game.current_system)).to_upper()
	else:
		sub.text = "  //  %s" % String(sys.get("name", Game.current_system)).to_upper()
	title.tooltip_text = "%s\n%s" % [_station.station_name, station_role]
	sub.add_theme_font_size_override("font_size", 13 if mobile else 12)
	sub.add_theme_color_override("font_color",
		Color("#ff8a5c") if is_pirate else (GREEN if player_owned else MUTED))
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sub)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spacer)

	if not mobile:
		var reps := HBoxContainer.new()
		reps.add_theme_constant_override("separation", 5)
		reps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for fid in DB.faction_ids():
			if not DB.factions.has(fid):
				continue
			var rep := Game.faction_rep(String(fid))
			var short := String(DB.faction_data(String(fid)).get("short", DB.faction_name(String(fid))))
			var chip := Label.new()
			chip.text = "%s ◆%d" % [short, rep]
			chip.add_theme_font_size_override("font_size", 8)
			chip.add_theme_color_override("font_color", DB.faction_color(String(fid)))
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.tooltip_text = "%s  //  %s" % [DB.faction_name(String(fid)), _standing(rep)]
			reps.add_child(chip)
		h.add_child(reps)

	var credit_box := HBoxContainer.new()
	credit_box.add_theme_constant_override("separation", 6)
	credit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var credit_mark := Label.new()
	credit_mark.text = "⬢"
	credit_mark.add_theme_font_size_override("font_size", 16)
	credit_mark.add_theme_color_override("font_color", GOLD)
	credit_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credit_box.add_child(credit_mark)
	var credits := Label.new()
	credits.text = _thousands(Game.credits)
	credits.add_theme_font_size_override("font_size", 24 if mobile else 18)
	credits.add_theme_color_override("font_color", GOLD)
	credits.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	credits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credit_box.add_child(credits)
	var credit_unit := Label.new()
	credit_unit.text = "CR"
	credit_unit.add_theme_font_size_override("font_size", 9)
	credit_unit.add_theme_color_override("font_color", GOLD)
	credit_unit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	credit_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credit_box.add_child(credit_unit)
	h.add_child(credit_box)
	_credits_label = credits

	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 2)
	actions.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(actions)
	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.add_theme_constant_override("separation", 8)
	actions.add_child(action_row)

	var menu_btn := _button(action_row, "MENU", MUTED, 70)
	menu_btn.tooltip_text = "Open the save and options menu"
	menu_btn.pressed.connect(func():
		if main != null and main.has_method("_toggle_pause_menu"):
			main._toggle_pause_menu()
	)

	var close_btn := _button(action_row, "DEPART", ACCENT, 82)
	close_btn.pressed.connect(_request_depart)

	if Game.fuel < Game.fuel_max * 0.5:
		var low := _label(actions, "LOW FUEL %d%%  //  REFUEL" % int(round(Game.fuel / maxf(1.0, Game.fuel_max) * 100.0)),
			9, RED if Game.fuel < Game.fuel_max * 0.25 else GOLD)
		low.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		low.tooltip_text = "Departing below 50% fuel triggers a refuel offer."


func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_resizing = false
			_drag_mouse = get_viewport().get_mouse_position()
			_drag_origin = _win_rect.position
			get_viewport().set_input_as_handled()
		else:
			_dragging = false


func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_resizing = true
			_dragging = false
			_drag_mouse = get_viewport().get_mouse_position()
			_drag_size = _win_rect.size
			get_viewport().set_input_as_handled()
		else:
			_resizing = false


func _footer(v: VBoxContainer) -> void:
	var l := Label.new()
	if _mobile():
		l.text = "v%s" % Game.VERSION
	else:
		l.text = "v%s  •  Drag the header to move this window  •  drag the lower-right corner to resize height  •  Esc opens the menu  •  Ctrl-click a build button to run it repeatedly" % Game.VERSION
	l.add_theme_font_size_override("font_size", 10 if _mobile() else 9)
	l.add_theme_color_override("font_color", FAINT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	_footer_label = l


func _add_page(title: String, category: String, icon: String, builder: Callable) -> void:
	var scroll := DragScrollScript.new()
	scroll.name = title
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(_content_width, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.clip_contents = true
	scroll.visible = false
	var nav_page := category == "NAVIGATION"
	if nav_page:
		# The star map fills the remaining window instead of scrolling.
		scroll.custom_minimum_size = Vector2(0, 300)
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_host.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(0, 0) if nav_page else Vector2(_content_width, 0)
	v.add_theme_constant_override("separation", 9)
	scroll.add_child(v)
	_page_controls.append(scroll)
	_page_titles.append(title)
	_page_categories.append(category)
	_page_icons.append(icon)
	builder.call(v)
	_apply_mobile_touch_sizes(v)
	_fit_page_width(v)
	if _page_scroll.has(title):
		scroll.set_deferred("scroll_vertical", int(_page_scroll[title]))


func _apply_mobile_touch_sizes(node: Node) -> void:
	if not _mobile():
		return
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			if child is Button or child is CheckBox or child is OptionButton \
					or child is LineEdit or child is SpinBox:
				control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, 44.0)
				if child is Button or child is CheckBox:
					control.add_theme_font_size_override("font_size", 16)
				else:
					control.add_theme_font_size_override("font_size", 15)
		_apply_mobile_touch_sizes(child)


func _fit_page_width(node: Node) -> void:
	## Keep every page inside the fixed column left of the mission log. Content
	## that is too wide for the column wraps rather than growing the station window.
	for child in node.get_children():
		if not (child is Control):
			continue
		var control := child as Control
		if control.custom_minimum_size.x > _content_width:
			control.custom_minimum_size.x = _content_width
		if control is Label:
			var label := control as Label
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF \
				and label.get_minimum_size().x > _content_width:
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.custom_minimum_size = Vector2(0, 0)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fit_page_width(control)


func _build_sidebar() -> void:
	var mobile := _mobile()
	if _nav_bar == null or _sub_nav == null:
		return
	for child in _nav_bar.get_children():
		child.queue_free()
	for child in _sub_nav.get_children():
		child.queue_free()
	_page_buttons.clear()
	_category_buttons.clear()
	_skill_nav_style = null
	if _tab_index >= 0 and _tab_index < _page_categories.size():
		_nav_category = String(_page_categories[_tab_index])
	var normal_nav := _nav_style(false)
	var hover_nav := _nav_style(false, true)
	var nav_scale := _nav_scale()
	var cat_font := int(round((15.0 if mobile else 12.0) * 1.25 * nav_scale))
	var page_font := int(round((15.0 if mobile else 11.0) * 1.25 * nav_scale))
	var cat_height := int(round((40.0 if mobile else 30.0) * nav_scale))
	var page_height := int(round((38.0 if mobile else 26.0) * nav_scale))
	var categories: Array = []
	for c in _page_categories:
		var cat := String(c)
		if cat != "PERSONAL" and cat not in categories:
			categories.append(cat)
	for cat in categories:
		var cat_btn := Button.new()
		cat_btn.text = String(cat)
		cat_btn.flat = false
		cat_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		cat_btn.add_theme_font_size_override("font_size", cat_font)
		cat_btn.add_theme_color_override("font_color", MUTED)
		cat_btn.add_theme_color_override("font_hover_color", ACCENT)
		cat_btn.add_theme_color_override("font_pressed_color", ACCENT)
		cat_btn.add_theme_color_override("font_focus_color", ACCENT)
		cat_btn.custom_minimum_size = Vector2(0, cat_height)
		cat_btn.add_theme_stylebox_override("normal", normal_nav)
		cat_btn.add_theme_stylebox_override("hover", hover_nav)
		cat_btn.add_theme_stylebox_override("pressed", hover_nav)
		cat_btn.add_theme_stylebox_override("focus", normal_nav)
		cat_btn.pressed.connect(_on_category_selected.bind(String(cat)))
		_nav_bar.add_child(cat_btn)
		_category_buttons[String(cat)] = cat_btn
	for i in range(_page_titles.size()):
		var category := String(_page_categories[i])
		var btn := Button.new()
		btn.text = "%s  %s" % [_icons_for(i), String(_page_titles[i])]
		btn.flat = false
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", page_font)
		btn.add_theme_color_override("font_color", MUTED)
		btn.add_theme_color_override("font_hover_color", ACCENT)
		btn.add_theme_color_override("font_pressed_color", ACCENT)
		btn.add_theme_color_override("font_focus_color", ACCENT)
		btn.custom_minimum_size = Vector2(0, page_height)
		btn.add_theme_stylebox_override("normal", normal_nav)
		btn.add_theme_stylebox_override("hover", hover_nav)
		btn.add_theme_stylebox_override("pressed", hover_nav)
		btn.add_theme_stylebox_override("focus", normal_nav)
		if String(_page_titles[i]) == Loc.t("tab.skills", "Skills") and Game.skill_points > 0:
			_skill_nav_style = _skills_nav_style()
			for state in ["normal", "hover", "pressed", "focus"]:
				btn.add_theme_stylebox_override(state, _skill_nav_style)
		btn.pressed.connect(_select_page.bind(i))
		_sub_nav.add_child(btn)
		_page_buttons.append(btn)
	_refresh_nav_visibility()


func _on_category_selected(category: String) -> void:
	if category == _nav_category and _sub_nav_panel != null and _sub_nav_panel.visible:
		_sub_nav_panel.visible = false
		return
	_nav_category = category
	var target := -1
	for i in range(_page_categories.size()):
		if String(_page_categories[i]) == category:
			target = i
			break
	if target >= 0:
		_select_page(target)
	else:
		_refresh_nav_visibility()


func _refresh_nav_visibility() -> void:
	if _sub_nav_panel == null:
		return
	_sub_nav_panel.visible = not _nav_category.is_empty()
	for i in range(_page_buttons.size()):
		var btn: Button = _page_buttons[i]
		if btn == null or not is_instance_valid(btn):
			continue
		var category := String(_page_categories[i]) if i < _page_categories.size() else ""
		var active := i == _tab_index
		btn.visible = category == _nav_category
		btn.add_theme_color_override("font_color", ACCENT if active else MUTED)
		btn.modulate = Color.WHITE
		var skills_pulse := String(_page_titles[i]) == Loc.t("tab.skills", "Skills") \
			and Game.skill_points > 0 and _skill_nav_style != null
		if not skills_pulse:
			var st := _nav_style(active)
			btn.add_theme_stylebox_override("normal", st)
			btn.add_theme_stylebox_override("focus", st)
	for key in _category_buttons:
		var cat_btn: Button = _category_buttons[key]
		if cat_btn == null or not is_instance_valid(cat_btn):
			continue
		var active_cat := String(key) == _nav_category
		cat_btn.add_theme_color_override("font_color", ACCENT if active_cat else MUTED)
		cat_btn.add_theme_stylebox_override("normal", _nav_style(active_cat))
		cat_btn.add_theme_stylebox_override("focus", _nav_style(active_cat))


func _rail_heading(text: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_sidebar.add_child(h)
	var l := _label(h, text, 9, ACCENT_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rule := ColorRect.new()
	rule.color = Color(0.33, 0.9, 1.0, 0.18)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rule)


func _build_context_rail() -> void:
	if _sidebar == null:
		return
	for child in _sidebar.get_children():
		child.queue_free()
	if _is_starmap_page():
		_build_starmap_context_rail()
		return
	var sys_name := String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper()
	_rail_heading("STATION")
	_label(_sidebar, _station.station_name.to_upper(), 13, TEXT)
	_label(_sidebar, "%s  //  %s" % [sys_name, Game.VERSION], 9, MUTED)

	_rail_heading("ACTIVE JOB")
	if Game.crafting_busy():
		_label(_sidebar, Game.craft_job_name().to_upper(), 11, GREEN)
		_label(_sidebar, "%d runs  //  %d%%  //  %s" % [
			Game.craft_job_runs(), int(round(Game.craft_progress() * 100.0)),
			_duration_text(Game.craft_time_left()),
		], 9, MUTED)
		_load_meter(_sidebar, "PROGRESS", int(round(Game.craft_progress() * 100.0)), 100, ACCENT)
	else:
		_label(_sidebar, "NO ACTIVE JOB", 10, MUTED)
		_label(_sidebar, "Queue a recipe to start production.", 9, FAINT)

	_rail_heading("HOLD")
	_load_meter(_sidebar, "CARGO", Game.cargo_used(), Game.cargo_capacity, GOLD)
	_label(_sidebar, "FREE %d  //  VALUE %d cr" % [Game.free_capacity(), Game.cargo_total_value()],
		9, MUTED)

	_rail_heading("MARKET")
	var shown := 0
	for iid in DB.buyable_ids():
		if shown >= 3:
			break
		var id := String(iid)
		var trend := Game.price_trend(Game.current_system, id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_sidebar.add_child(row)
		var name := _label(row, DB.item_name(id), 9, TEXT)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(row, "%d cr" % Game.sell_price(id, 1), 9,
			GREEN if trend == "UP" else (RED if trend == "DOWN" else MUTED))
		shown += 1

	_rail_heading("SHORTCUTS")
	_label(_sidebar, "ESC   MAIN MENU", 9, MUTED)
	_label(_sidebar, "CTRL-CLICK   REPEAT BUILD", 9, MUTED)
	_label(_sidebar, "DRAG HEADER / CORNER   MOVE / RESIZE", 9, MUTED)


func _nav_scale() -> float:
	## Scale the command bars with the station window so larger screens get
	## proportionally larger labels instead of fixed-size tabs.
	return clampf(_win_rect.size.x / 1188.0, 0.8, 1.4)


func _nav_style(active: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(0.33, 0.9, 1.0, 0.10)
		sb.border_color = Color(0.33, 0.9, 1.0, 0.72)
		sb.border_width_left = 3
		sb.border_width_top = 0
		sb.border_width_right = 0
		sb.border_width_bottom = 0
	elif hover:
		sb.bg_color = Color(0.33, 0.9, 1.0, 0.06)
		sb.border_color = Color(0, 0, 0, 0)
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


func _skills_nav_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.7, 0.2, 0.16)
	sb.border_color = Color(1.0, 0.86, 0.3, 0.9)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


func _animate_skill_nav(delta: float) -> void:
	if _skill_nav_style == null:
		return
	if Game.skill_points <= 0:
		_skill_nav_style = null
		return
	_skill_nav_pulse += delta
	var t := 0.5 + 0.5 * sin(_skill_nav_pulse * 6.0)
	_skill_nav_style.border_color = Color(1.0, 0.86, 0.3, 0.35 + 0.65 * t)
	_skill_nav_style.bg_color = Color(0.95, 0.7, 0.2, 0.06 + 0.20 * t)


func _icons_for(index: int) -> String:
	if index >= 0 and index < _page_icons.size():
		return String(_page_icons[index])
	return "•"


func _select_page(index: int) -> void:
	if _page_controls.is_empty():
		return
	if _tab_index >= 0 and _tab_index < _page_controls.size() and is_instance_valid(_page_controls[_tab_index]):
		_page_scroll[String(_page_titles[_tab_index])] = _page_controls[_tab_index].scroll_vertical
	var was_starmap := _is_starmap_page()
	index = clampi(index, 0, _page_controls.size() - 1)
	_tab_index = index
	Game.ui_layout["tab"] = index
	if index < _page_categories.size():
		_nav_category = String(_page_categories[index])
	for i in range(_page_controls.size()):
		_page_controls[i].visible = i == index
	if _starmap_header != null and is_instance_valid(_starmap_header):
		_starmap_header.visible = _is_starmap_page()
	if was_starmap != _is_starmap_page():
		_build_context_rail()
	_refresh_nav_visibility()
	if index < _page_buttons.size() and is_instance_valid(_page_buttons[index]):
		_page_buttons[index].grab_focus()
	var is_factory := String(_page_titles[index]) == Loc.t("tab.factory", "Factory Floor")
	_set_factory_mode(is_factory)
	if is_factory:
		_refresh_factory_panel()
	_update_pinned_job_visibility()


func _is_production_page(index: int = -1) -> bool:
	if index < 0:
		index = _tab_index
	if index < 0 or index >= _page_titles.size():
		return false
	var title := String(_page_titles[index])
	return title == Loc.t("tab.refine", "Refine") \
		or title == Loc.t("tab.fabricate", "Fabricate")


func _update_pinned_job_visibility() -> void:
	if _pinned_job_panel == null or not is_instance_valid(_pinned_job_panel):
		return
	_pinned_job_panel.visible = Game.crafting_busy() and _is_production_page() \
		and not _starmap_local and not _factory_mode


func _set_factory_mode(enabled: bool) -> void:
	_factory_mode = enabled
	if _window == null or not is_instance_valid(_window):
		return
	if enabled:
		var vp := _viewport_size()
		_window.position = Vector2.ZERO
		_window.size = vp
		_window.custom_minimum_size = vp
		if _grip != null and is_instance_valid(_grip):
			_grip.visible = false
		if _header_bar != null and is_instance_valid(_header_bar):
			_header_bar.visible = false
		if _nav_panel != null and is_instance_valid(_nav_panel):
			_nav_panel.visible = false
		if _sub_nav_panel != null and is_instance_valid(_sub_nav_panel):
			_sub_nav_panel.visible = false
		if _side_panel != null and is_instance_valid(_side_panel):
			_side_panel.visible = false
		if _footer_label != null and is_instance_valid(_footer_label):
			_footer_label.visible = false
		if main != null and main.hud != null and main.hud.has_method("set_factory_mode"):
			main.hud.set_factory_mode(true)
	else:
		var vp := _viewport_size()
		_win_rect.position.x = clampf(_win_rect.position.x, _log_reserve() + 18.0,
			maxf(_log_reserve() + 18.0, vp.x - MIN_WINDOW.x - 18.0))
		_win_rect.position.y = clampf(_win_rect.position.y, 6.0,
			maxf(6.0, vp.y - MIN_WINDOW.y - 6.0))
		_win_rect.size.x = _available_window_width(vp)
		_win_rect.size.y = clampf(_win_rect.size.y, MIN_WINDOW.y,
			vp.y - _win_rect.position.y - 6.0)
		_refresh_content_width()
		# Shrink the minimum before assigning the normal size. The factory view
		# sets a full-viewport minimum, and assigning size first would keep the
		# window at viewport size until the next rebuild.
		_window.custom_minimum_size = _window_min_size()
		_window.position = _win_rect.position
		_window.size = _win_rect.size
		if _grip != null and is_instance_valid(_grip):
			_grip.visible = true
		if _header_bar != null and is_instance_valid(_header_bar):
			_header_bar.visible = true
		if _nav_panel != null and is_instance_valid(_nav_panel):
			_nav_panel.visible = true
		if _sub_nav_panel != null and is_instance_valid(_sub_nav_panel):
			_sub_nav_panel.visible = not _nav_category.is_empty()
		if _side_panel != null and is_instance_valid(_side_panel):
			_side_panel.visible = true
		if _footer_label != null and is_instance_valid(_footer_label):
			_footer_label.visible = true
		if main != null and main.hud != null and main.hud.has_method("set_factory_mode"):
			main.hud.set_factory_mode(false)


func _is_player_station() -> bool:
	return _station != null and (_station.tier == "outpost" or Game.debug_player_station)


func _is_factory_readonly() -> bool:
	return not _is_player_station()


func _select_page_by_title(title: String) -> bool:
	for i in range(_page_titles.size()):
		if String(_page_titles[i]) == title:
			_select_page(i)
			return true
	return false


# ------------------------------------------------------------------ tabs

func _build_refine_tab(v: VBoxContainer) -> void:
	_section(v, "PRODUCTION", "A single queue services both refining and fabrication. The active job runs above while the next five requests wait below; click a recipe again to add runs to the same queued request.")
	_production_queue_view(v)
	_recipe_search_bar(v, "refine")
	_recipe_rows["refine"] = []
	for recipe in Game.recipes_sorted_for_station("refine"):
		var row := _recipe_row(v, recipe)
		_recipe_rows["refine"].append({ "control": row, "text": _recipe_search_text(recipe) })
	var empty := _label(v, "No refining recipes match this search.", 12, MUTED)
	empty.visible = false
	_recipe_empty["refine"] = empty
	_apply_recipe_filter("refine")


func _build_fabricate_tab(v: VBoxContainer) -> void:
	_section(v, "PRODUCTION", "A single queue services both refining and fabrication. The active job runs above while the next five requests wait below; click a recipe again to add runs to the same queued request.")
	_production_queue_view(v)
	_recipe_search_bar(v, "fabricate")
	_recipe_rows["fabricate"] = []
	for recipe in Game.recipes_sorted_for_station("fabricate"):
		var row := _recipe_row(v, recipe)
		_recipe_rows["fabricate"].append({ "control": row, "text": _recipe_search_text(recipe) })
	var empty := _label(v, "No fabrication recipes match this search.", 12, MUTED)
	empty.visible = false
	_recipe_empty["fabricate"] = empty
	_apply_recipe_filter("fabricate")


func _build_pinned_job_panel(parent: VBoxContainer) -> void:
	if not Game.crafting_busy():
		return
	var job_recipe := DB.recipe_by_id(String(Game.craft_job.get("recipe_id", "")))
	if job_recipe.is_empty():
		return
	var panel := PanelContainer.new()
	panel.name = "PinnedActiveJob"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := _panel_style(Color(0.035, 0.075, 0.085, 0.98), Color(0.24, 0.55, 0.45, 0.85), 3)
	sb.border_width_left = 3
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.visible = false
	parent.add_child(panel)
	_pinned_job_panel = panel
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	panel.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var job_cat := "REFINERY" if Game.craft_job_category() == "refine" else "FABRICATION"
	var title := _label(row, "ACTIVE  //  %s  //  %s  x%d" % [
		job_cat, Game.craft_job_name().to_upper(), Game.craft_job_runs(),
	], 13, GREEN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rid := String(Game.craft_job.get("recipe_id", ""))
	if Game.can_add_run_to_active_craft(rid):
		var add_btn := _button(row, "ADD RUN  (+1)", GOLD, 118)
		add_btn.name = "AddActiveRunButton"
		add_btn.tooltip_text = "Add one more run to this active %s job (%s x%d available)." % [
			job_cat.to_lower(), String(job_recipe.get("name", rid)),
			maxi(1, Game.max_craftable(rid))]
		add_btn.pressed.connect(_add_active_run.bind(rid))
	_label(body, "OUTPUT  //  %s" % _outputs_text(job_recipe), 11, GREEN)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = Game.craft_progress() * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14 if not _mobile() else 18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.05, 0.09, 0.95)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	body.add_child(bar)
	var job_fee := int(Game.craft_job.get("fee", 0))
	var fee_note := "  //  FEE %d cr" % job_fee if job_fee > 0 else ""
	var chain_note := "  //  MULTISTAGE" if bool(Game.craft_job.get("chained", false)) else ""
	var status := _label(body, "RUN %d  //  %d%%  //  ETA %s%s%s" % [
		Game.craft_job_runs(), int(round(Game.craft_progress() * 100.0)),
		_duration_text(Game.craft_time_left()), fee_note, chain_note,
	], 11, GOLD)
	_job_visuals.append({ "bar": bar, "fill": fill, "label": status })


func _add_active_run(recipe_id: String) -> void:
	Game.add_run_to_active_craft(recipe_id)


func _production_queue_view(v: VBoxContainer) -> void:
	var card := _card(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	card.add_child(head)
	var title := _label(head, "PRODUCTION QUEUE", 13, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(head, "%d / %d WAITING" % [Game.craft_queue_size(), Game.MAX_CRAFT_QUEUE], 11, MUTED)
	if not Game.crafting_busy():
		_label(card, "No active job. Queue a recipe below.", 12, MUTED)
	_label(card, "NEXT UP  //  click a recipe twice to add runs to its queued request", 11, MUTED)
	var queue_row := HBoxContainer.new()
	queue_row.add_theme_constant_override("separation", 6)
	card.add_child(queue_row)
	if Game.craft_queue.is_empty():
		_label(queue_row, "Empty.", 12, MUTED)
	else:
		for job in Game.craft_queue:
			var cell := VBoxContainer.new()
			cell.custom_minimum_size = Vector2(150 if not _mobile() else 120, 0)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_theme_constant_override("separation", 2)
			queue_row.add_child(cell)
			_label(cell, "%s x%d" % [String((job as Dictionary).get("name", "?")), int(job.get("runs", 1))], 12, TEXT)
			var cat := "REFINE" if String(job.get("category", "")) == "refine" else "FABRICATE"
			_label(cell, "%s  //  QUEUED" % cat, 10, MUTED)


func _recipe_search_bar(v: VBoxContainer, category: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_label(row, "SEARCH", 12, MUTED)
	var edit := LineEdit.new()
	edit.placeholder_text = "Search recipes" if _mobile() else "Filter recipes by name, process, input or output"
	edit.text = String(_recipe_search.get(category, ""))
	edit.custom_minimum_size = Vector2(360 if not _mobile() else 0, 44 if _mobile() else 30)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _mobile() else Control.SIZE_SHRINK_BEGIN
	edit.add_theme_font_size_override("font_size", 15 if _mobile() else 13)
	edit.text_changed.connect(func(text): _set_recipe_search(category, text))
	row.add_child(edit)
	var clear := _button(row, "CLEAR", MUTED, 78)
	clear.pressed.connect(func():
		edit.text = ""
		_set_recipe_search(category, "")
	)
	if not _mobile():
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)


func _set_recipe_search(category: String, text: String) -> void:
	_recipe_search[category] = text.strip_edges().to_lower()
	_apply_recipe_filter(category)


func _apply_recipe_filter(category: String) -> void:
	var query := String(_recipe_search.get(category, "")).to_lower()
	var visible_count := 0
	for entry in _recipe_rows.get(category, []):
		var control: Control = entry.get("control")
		if control == null or not is_instance_valid(control):
			continue
		var matches := query.is_empty() or String(entry.get("text", "")).contains(query)
		control.visible = matches
		if matches:
			visible_count += 1
	var empty: Label = _recipe_empty.get(category)
	if empty != null and is_instance_valid(empty):
		empty.visible = visible_count == 0


func _recipe_search_text(recipe: Dictionary) -> String:
	var parts := [
		String(recipe.get("id", "")),
		String(recipe.get("name", "")),
		String(recipe.get("process", "")),
		String(recipe.get("desc", "")),
		_inputs_text(recipe),
		_outputs_text(recipe),
	]
	return " ".join(parts).to_lower()


func _build_market_tab(v: VBoxContainer) -> void:
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	v.add_child(modes)
	var buy_tab := _button(modes, "BUY", ACCENT if _market_mode == "buy" else MUTED, 140)
	buy_tab.pressed.connect(func():
		_market_mode = "buy"
		_rebuild()
	)
	var sell_tab := _button(modes, "SELL", GOLD if _market_mode == "sell" else MUTED, 140)
	sell_tab.pressed.connect(func():
		_market_mode = "sell"
		_rebuild()
	)
	if _market_mode == "sell":
		_build_market_sell(v)
		return
	_section(v, "COMMODITIES", "Prices are local and reactive: your trades, faction traffic and system events all move them. Buy low in one system, sell high in another.")
	var fid := DB.system_faction(Game.current_system)
	var rep := Game.faction_rep(fid)
	_label(v, "%s   //   REP %d   //   %s" % [
		DB.faction_name(fid).to_upper(), rep, _standing(rep),
	], 13, DB.faction_color(fid))
	_market_price_panel(v)
	_heading(v, "SYSTEM EVENTS")
	var events := Game.active_events_for(Game.current_system)
	if events.is_empty():
		_label(v, "  No active system events. Local prices are stable.", 12, MUTED)
	for e in events:
		var event_card := _card(v)
		_label(event_card, "%s   //   %s LEFT" % [
			String(e.get("name", "System Event")).to_upper(),
			Game.format_time(float(e.get("remaining", 0.0))),
		], 13, Color("#c79cff"))
		var effect_line := _label(event_card, "EFFECT  //  %s" % Game.event_effect_summary(e), 11, GOLD)
		effect_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_line.custom_minimum_size = Vector2(0, 0)
		var desc_line := _label(event_card, String(e.get("desc", "")), 10, MUTED)
		desc_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_line.custom_minimum_size = Vector2(0, 0)
		desc_line.visible = not _mobile()

	if not Game.economy_feed.is_empty():
		_heading(v, "FACTION ACTIVITY")
		for line in Game.economy_feed.slice(0, 2 if _mobile() else 4):
			_label(v, "  " + String(line), 11, MUTED)

	_build_order_panel(v)

	_heading(v, "FOR SALE")
	for id in DB.buyable_ids():
		var row := _market_row(v, DB.item_name(id), _buy_price_text(id), Game.item_count(id))
		var b1 := _cost_button(row, "BUY 1", ACCENT, 84, Game.buy_price(id, 1))
		b1.pressed.connect(_buy.bind(id, 1))
		var b5 := _cost_button(row, "BUY 5", ACCENT, 84, Game.buy_price(id, 5))
		b5.pressed.connect(_buy.bind(id, 5))
		var b25 := _cost_button(row, "BUY 25", ACCENT, 90, Game.buy_price(id, 25))
		b25.pressed.connect(_buy.bind(id, 25))

	_heading(v, "SHIP SERVICES")
	var fuel_row := _market_row(v, "Refined Fuel", "%d cr per unit" % DB.fuel_price, int(Game.fuel))
	var fr := _cost_button(fuel_row, "REFUEL", GREEN, 110, int(ceil((Game.fuel_max - Game.fuel) * float(DB.fuel_price))))
	fr.pressed.connect(_refuel)
	var repair_row := _market_row(v, "Hull Repair", "%d cr" % Game.repair_cost(), int(Game.hull))
	var rr := _cost_button(repair_row, "REPAIR", GREEN, 110, Game.repair_cost())
	rr.disabled = Game.repair_cost() <= 0 or Game.credits < Game.repair_cost()
	rr.pressed.connect(_repair)

	_heading(v, "BLACK MARKET")
	if not _mobile():
		_label(v, "Contraband pays well but raises system heat. Customs may seize it and fine you on arrival. Defense Grid modules reduce scan risk.", 11, MUTED)
	for id in DB.contraband_ids():
		var iid := String(id)
		var row := _market_row(v, DB.item_name(iid), "buy %d cr   sell %d cr" % [
			Game.black_market_buy_price(iid), Game.black_market_sell_price(iid),
		], Game.item_count(iid))
		var bb := _cost_button(row, "BUY", Color("#c79cff"), 84, Game.black_market_buy_price(iid))
		bb.pressed.connect(_buy_contraband.bind(iid, 1))
	_label(v, "HEAT  %d  //  FINES PAID  %d" % [int(Game.heat_for(Game.current_system)), Game.enforcement_fines], 11,
		RED if Game.heat_for(Game.current_system) > 40.0 else MUTED)


func _build_market_sell(v: VBoxContainer) -> void:
	_section(v, "SELL", "Sell from your ship hold or this station's storage at the local price after territory tax.")
	var tax_fid := DB.system_faction(Game.current_system)
	_label(v, "TERRITORY  %s   //   SALES TAX %d%%   //   NET PRICES SHOWN" % [
		DB.faction_name(tax_fid).to_upper(), int(round(Game.sell_tax_rate() * 100.0))],
		12, DB.faction_color(tax_fid))
	_heading(v, "SHIP CARGO")
	var any := false
	for id in Game.items.keys():
		var count := Game.item_count(id)
		if count <= 0 or DB.item_value(id) <= 0 or DB.is_contraband(id):
			continue
		any = true
		var row := _market_row(v, DB.item_name(id), _sell_price_text(id), count)
		var s1 := _button(row, "SELL 1", GOLD, 84)
		s1.pressed.connect(_sell.bind(id, 1))
		var sa := _button(row, "SELL ALL", GOLD, 100)
		sa.pressed.connect(_sell.bind(id, -1))
	if not any:
		_label(v, "  Empty. Go mine something.", 13, MUTED)
	_heading(v, "STATION STORAGE")
	var stored := false
	for id in Game.storage_items():
		var count := Game.storage_count(id)
		if count <= 0 or DB.item_value(id) <= 0 or DB.is_contraband(id):
			continue
		stored = true
		var row := _market_row(v, DB.item_name(id), _sell_price_text(id), count)
		var s1 := _button(row, "SELL 1", GOLD, 84)
		s1.pressed.connect(_sell_storage.bind(id, 1))
		var sa := _button(row, "SELL ALL", GOLD, 100)
		sa.pressed.connect(_sell_storage.bind(id, -1))
	if not stored:
		_label(v, "  Station storage is empty.", 13, MUTED)
	_heading(v, "BLACK MARKET")
	for id in DB.contraband_ids():
		var iid := String(id)
		var row := _market_row(v, DB.item_name(iid),
			"sell %d cr" % Game.black_market_sell_price(iid), Game.item_count(iid))
		var bs := _button(row, "SELL", GOLD, 84)
		bs.disabled = Game.item_count(iid) <= 0
		bs.pressed.connect(_sell_contraband.bind(iid, -1))
	_label(v, "HEAT  %d  //  FINES PAID  %d" % [int(Game.heat_for(Game.current_system)), Game.enforcement_fines], 11,
		RED if Game.heat_for(Game.current_system) > 40.0 else MUTED)


func _market_price_panel(v: VBoxContainer) -> void:
	var ids := DB.buyable_ids()
	if ids.is_empty():
		return
	var string_ids: Array = ids.map(func(x): return String(x))
	if _market_chart_item not in string_ids:
		_market_chart_item = String(ids[0])
	var item := _market_chart_item
	var history := Game.price_history_for(Game.current_system, item)
	var last := Game.sell_price(item, 1)
	var trend := Game.price_trend(Game.current_system, item)
	var change := 0.0
	if history.size() >= 2:
		var before := float(history[history.size() - 2])
		if before > 0.0:
			change = (float(history[history.size() - 1]) - before) / before * 100.0
	var card := _card(v)
	var sym := HBoxContainer.new()
	sym.add_theme_constant_override("separation", 12)
	card.add_child(sym)
	var sym_name := _label(sym, "%s / CR" % DB.item_name(item).to_upper(), 14, TEXT)
	sym_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var select := OptionButton.new()
	select.add_theme_font_size_override("font_size", 12)
	select.add_theme_color_override("font_color", TEXT)
	select.add_theme_color_override("font_hover_color", ACCENT)
	select.add_theme_stylebox_override("normal", _button_style(ACCENT_DIM, "normal"))
	select.add_theme_stylebox_override("hover", _button_style(ACCENT_DIM, "hover"))
	select.add_theme_stylebox_override("pressed", _button_style(ACCENT_DIM, "pressed"))
	select.add_theme_stylebox_override("focus", _button_style(ACCENT_DIM, "normal"))
	select.custom_minimum_size = Vector2(230, 28)
	for i in range(ids.size()):
		var iid := String(ids[i])
		select.add_item(DB.item_name(iid), i)
		select.set_item_metadata(i, iid)
		if iid == item:
			select.select(i)
	select.item_selected.connect(_select_market_chart_item)
	_market_chart_option = select
	sym.add_child(select)
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 12)
	card.add_child(price_row)
	var price := _label(price_row, "%d cr" % last, 22, TEXT)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var delta := _label(price_row, "%s   %+.1f%%" % [trend, change], 11,
		GREEN if trend == "UP" else (RED if trend == "DOWN" else MUTED))
	delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var frame := PanelContainer.new()
	var fs := _panel_style(Color(0.02, 0.05, 0.075, 0.88), Color(0.10, 0.20, 0.26, 0.9), 2)
	frame.add_theme_stylebox_override("panel", fs)
	card.add_child(frame)
	var chart = PriceChartScript.new()
	chart.candle = true
	chart.history = history
	chart.color = DB.item_color(item)
	chart.custom_minimum_size = Vector2(0, 150)
	frame.add_child(chart)
	_label(card, "EACH CANDLE IS ONE SNAPSHOT  //  GREEN = RISING  //  RED = FALLING", 9, FAINT)



func _select_market_chart_item(index: int) -> void:
	if _market_chart_option == null or not is_instance_valid(_market_chart_option):
		return
	_market_chart_item = String(_market_chart_option.get_item_metadata(index))
	call_deferred("_rebuild")


func _build_order_panel(v: VBoxContainer) -> void:
	_heading(v, "LIMIT ORDERS  //  STATION EXCHANGE")
	var ids := DB.buyable_ids()
	if ids.is_empty():
		return
	if _order_item not in ids.map(func(x): return String(x)):
		_order_item = String(ids[0])
	var book := Game.order_book(_order_item)
	_label(v, "BROKER FEE %.0f%% (min %d cr)   //   SLOTS %d / %d   //   NPC BID %d cr   //   NPC ASK %d cr   //   STOCK %d" % [
		Game.ORDER_FEE_RATE * 100.0, Game.ORDER_FEE_MIN, Game.active_order_count(), Game.order_slots(),
		int(book["npc_bid"]), int(book["npc_ask"]), int(book["stock"]),
	], 11, MUTED)
	if not _mobile():
		_label(v, "Limit orders hold escrow until filled or cancelled. Buy orders pay at the NPC ask or better; sell orders receive the NPC bid or better. Fills only occur in the order's system.", 11, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var select_row := HBoxContainer.new()
	select_row.add_theme_constant_override("separation", 10)
	v.add_child(select_row)
	_label(select_row, "ITEM", 12, MUTED)
	var select := OptionButton.new()
	select.custom_minimum_size = Vector2(320, 30)
	select.add_theme_font_size_override("font_size", 13)
	var selected_index := 0
	for i in range(ids.size()):
		var iid := String(ids[i])
		select.add_item(DB.item_name(iid), i)
		select.set_item_metadata(i, iid)
		if iid == _order_item:
			selected_index = i
	select.select(selected_index)
	select.item_selected.connect(_select_order_item)
	_order_option = select
	select_row.add_child(select)

	if _order_price_value <= 0:
		_order_price_value = int(book["npc_ask"])
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 10)
	v.add_child(fields)
	_label(fields, "PRICE", 12, MUTED)
	_order_price_edit = LineEdit.new()
	_order_price_edit.text = str(_order_price_value)
	_order_price_edit.custom_minimum_size = Vector2(110, 30)
	_order_price_edit.add_theme_font_size_override("font_size", 13)
	fields.add_child(_order_price_edit)
	_label(fields, "AMOUNT", 12, MUTED)
	_order_amount_spin = SpinBox.new()
	_order_amount_spin.min_value = 1
	_order_amount_spin.max_value = 999
	_order_amount_spin.value = 5
	_order_amount_spin.custom_minimum_size = Vector2(96, 30)
	fields.add_child(_order_amount_spin)
	var buy_btn := _button(fields, "PLACE BUY", ACCENT, 120)
	buy_btn.pressed.connect(_place_order.bind("buy"))
	var sell_btn := _button(fields, "PLACE SELL", GOLD, 120)
	sell_btn.pressed.connect(_place_order.bind("sell"))
	_label(fields, "2%% fee  //  min %d cr" % Game.ORDER_FEE_MIN, 11, MUTED)

	var bids: Array = book["bids"]
	var asks: Array = book["asks"]
	if bids.is_empty() and asks.is_empty():
		_label(v, "  No player orders here. NPC exchange remains available above.", 11, MUTED)
	for entry in bids:
		var row := _market_row(v, "YOUR BID  //  %s" % DB.item_name(_order_item),
			"%d cr  //  %d / %d filled" % [int(entry["price"]), int(entry["filled"]), int(entry["amount"])], 0)
		var cancel := _button(row, "CANCEL", RED, 84)
		cancel.pressed.connect(_cancel_order.bind(int(entry["id"])))
	for entry in asks:
		var row2 := _market_row(v, "YOUR ASK  //  %s" % DB.item_name(_order_item),
			"%d cr  //  %d / %d filled" % [int(entry["price"]), int(entry["filled"]), int(entry["amount"])], 0)
		var cancel2 := _button(row2, "CANCEL", RED, 84)
		cancel2.pressed.connect(_cancel_order.bind(int(entry["id"])))

	var all_orders := Game.trade_orders_for_current()
	var other := all_orders.filter(func(o): return String(o.get("item", "")) != _order_item)
	if not other.is_empty():
		_heading(v, "OTHER OPEN ORDERS")
		for o in other:
			var remaining := int(o.get("amount", 0)) - int(o.get("filled", 0))
			var row3 := _market_row(v, "%s  //  %s" % [
				String(o.get("side", "")).to_upper(), DB.item_name(String(o.get("item", ""))),
			], "%d cr  //  %d remaining" % [int(o.get("price", 0)), remaining], 0)
			var cancel3 := _button(row3, "CANCEL", RED, 84)
			cancel3.pressed.connect(_cancel_order.bind(int(o.get("id", 0))))


func _select_order_item(index: int) -> void:
	if _order_option == null:
		return
	_order_item = String(_order_option.get_item_metadata(index))
	_order_price_value = Game.buy_price(_order_item, 1)
	call_deferred("_rebuild")


func _place_order(side: String) -> void:
	if _order_price_edit == null or _order_amount_spin == null:
		return
	var price := int(_order_price_edit.text.strip_edges())
	var amount := int(_order_amount_spin.value)
	_order_price_value = price
	Game.place_trade_order(_order_item, side, price, amount)
	call_deferred("_rebuild")


func _cancel_order(order_id: int) -> void:
	Game.cancel_trade_order(order_id)
	call_deferred("_rebuild")


func _build_cargo_tab(v: VBoxContainer) -> void:
	_section(v, "CARGO & STATION STORAGE", "Your ship hold and this station's storage in one view. Move cargo between them, jettison it into space, or hand it to another pilot in this system.")
	if not _mobile():
		var float_btn := _button(v, "CLOSE CARGO & STORAGE WINDOW" if _cargo_window_open \
			else "OPEN CARGO & STORAGE WINDOW  (GRID / LIST / DRAG-DROP)", ACCENT, 460)
		float_btn.tooltip_text = "Open a movable, resizable cargo window beside the station window."
		float_btn.pressed.connect(_toggle_cargo_window)
	_label(v, "SHIP  %d / %d   //   FREE %d   //   %d units   //   %d cr" % [
		Game.cargo_used(), Game.cargo_capacity, Game.free_capacity(),
		Game.cargo_total_units(), Game.cargo_total_value(),
	], 14, GREEN if Game.free_capacity() > 0 else RED)
	_label(v, "STATION  %d / %d   //   FREE %d" % [
		Game.storage_used(), Game.storage_capacity(), Game.storage_free(),
	], 14, GREEN if Game.storage_free() > 0 else RED)
	_build_cargo_load_card(v)

	var expansions := Game.storage_expansion_count()
	var maxed := Game.storage_expansion_maxed()
	_heading(v, "STORAGE EXPANSION")
	_label(v, "PURCHASED +%d  //  %d / %d blocks  //  %s" % [
		expansions * Game.storage_expansion_size(), expansions, Game.storage_expansion_limit(),
		"MAXIMUM" if maxed else "next +%d for %d cr" % [
			Game.storage_expansion_size(), Game.storage_expansion_cost()],
	], 12, GOLD if not maxed else MUTED)
	var storage_row := HBoxContainer.new()
	storage_row.add_theme_constant_override("separation", 8)
	v.add_child(storage_row)
	var storage_buy := _button(storage_row,
		"MAX CAPACITY" if maxed else "BUY +%d STORAGE  (%d cr)" % [
			Game.storage_expansion_size(), Game.storage_expansion_cost()],
		GOLD if not maxed else MUTED, 280)
	storage_buy.disabled = maxed or Game.credits < Game.storage_expansion_cost()
	storage_buy.tooltip_text = "Add permanent capacity to this system's station storage"
	storage_buy.pressed.connect(_buy_storage_expansion)

	_heading(v, "SHIP CARGO")
	var manifest := Game.cargo_manifest()
	if manifest.is_empty():
		_label(v, "  Cargo hold is empty.", 13, MUTED)
	else:
		for entry in manifest:
			var card := _card(v)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 12)
			card.add_child(h)
			var left := VBoxContainer.new()
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(left)
			_label(left, "%s   //   TIER %d   //   %s" % [
				String(entry["name"]), int(entry["tier"]), String(entry["category"]).to_upper(),
			], 15, TEXT)
			_label(left, "%d units   //   %d vol each   //   %d cr total" % [
				int(entry["count"]), int(entry["volume"]), int(entry["value"]),
			], 12, MUTED)
			var actions := VBoxContainer.new()
			actions.add_theme_constant_override("separation", 4)
			h.add_child(actions)
			var move_row := HBoxContainer.new()
			move_row.add_theme_constant_override("separation", 6)
			actions.add_child(move_row)
			var deposit_five := _button(move_row, "DEPOSIT 5", ACCENT, 110)
			deposit_five.tooltip_text = "Move five units into station storage"
			deposit_five.pressed.connect(_deposit.bind(String(entry["id"]), 5))
			var deposit_all := _button(move_row, "DEPOSIT ALL", ACCENT, 110)
			deposit_all.tooltip_text = "Move the stack into station storage"
			deposit_all.pressed.connect(_deposit.bind(String(entry["id"]), -1))
			var drop_row := HBoxContainer.new()
			drop_row.add_theme_constant_override("separation", 6)
			actions.add_child(drop_row)
			var drop_one := _button(drop_row, "DROP 1", MUTED, 84)
			drop_one.tooltip_text = "Jettison one unit into space"
			drop_one.pressed.connect(_drop_cargo.bind(String(entry["id"]), 1))
			var drop_all := _button(drop_row, "DROP ALL", RED, 100)
			drop_all.tooltip_text = "Jettison the entire stack into space"
			drop_all.pressed.connect(_drop_cargo.bind(String(entry["id"]), int(entry["count"])))

	_heading(v, "STATION STORAGE")
	var store_any := false
	for id in Game.storage_items():
		var count := Game.storage_count(id)
		if count <= 0:
			continue
		store_any = true
		var row := _market_row(v, DB.item_name(id), "vol %d" % DB.item_volume(id), count)
		var take_five := _button(row, "TAKE 5", GOLD, 100)
		take_five.tooltip_text = "Move five units into the ship hold"
		take_five.pressed.connect(_withdraw.bind(id, 5))
		var take_all := _button(row, "TAKE ALL", GOLD, 100)
		take_all.tooltip_text = "Move the stack into the ship hold"
		take_all.pressed.connect(_withdraw.bind(id, -1))
	if not store_any:
		_label(v, "  Nothing stored here yet.", 13, MUTED)

	_heading(v, "PLATFORM DELIVERIES")
	var sites: Dictionary = Game.platform_state.get(Game.current_system, {})
	var any_platform := false
	for id in sites:
		var st: Dictionary = sites[id]
		if not bool(st.get("deployed", false)):
			continue
		any_platform = true
		var reserve := int(st.get("reserve", 0))
		_label(v, "%s  //  %s  //  %d shipped  //  %s" % [
			String(st.get("name", id)),
			DB.item_name(String(st.get("ore", ""))),
			int(st.get("delivered", 0)),
			"%d reserve" % reserve if reserve > 0 else "EXHAUSTED",
		], 12, GREEN if reserve > 0 else MUTED)
	if not any_platform:
		_label(v, "  No platforms online here. Anchor one on a large static asteroid to ship ore home.", 12, MUTED)

	_heading(v, "TRANSFER TO PILOT")
	var targets := _cargo_transfer_targets()
	if Net.mode == "off":
		_label(v, "  Multiplayer is offline. Host or join a session to transfer cargo to another pilot.", 12, MUTED)
		return
	if targets.is_empty():
		_label(v, "  No other pilots are in this system. Cargo transfers require both ships to be at the same station/system.", 12, MUTED)
		return
	if manifest.is_empty():
		_label(v, "  Nothing in the hold to transfer.", 12, MUTED)
		return

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_label(row, "ITEM", 10, MUTED)
	_cargo_item_option = OptionButton.new()
	_cargo_item_option.custom_minimum_size = Vector2(240, 32)
	for entry in manifest:
		_cargo_item_option.add_item(String(entry["name"]))
		_cargo_item_option.set_item_metadata(_cargo_item_option.item_count - 1, String(entry["id"]))
	_cargo_item_option.item_selected.connect(_on_cargo_item_selected)
	row.add_child(_cargo_item_option)

	_label(row, "TO", 10, MUTED)
	_cargo_target_option = OptionButton.new()
	_cargo_target_option.custom_minimum_size = Vector2(190, 32)
	for target in targets:
		_cargo_target_option.add_item(String(target["name"]))
		_cargo_target_option.set_item_metadata(_cargo_target_option.item_count - 1, int(target["peer_id"]))
	row.add_child(_cargo_target_option)

	_label(row, "AMOUNT", 10, MUTED)
	_cargo_amount_spin = SpinBox.new()
	_cargo_amount_spin.min_value = 1
	_cargo_amount_spin.max_value = int(manifest[0]["count"])
	_cargo_amount_spin.value = 1
	_cargo_amount_spin.custom_minimum_size = Vector2(96, 32)
	row.add_child(_cargo_amount_spin)

	var send := _button(row, "TRANSFER", ACCENT, 112)
	send.pressed.connect(_transfer_cargo_from_panel)
	_label(v, "Direct cargo handoff to a pilot in the same system. The recipient's free cargo space is respected; any excess is returned.", 10, MUTED)
	_on_cargo_item_selected(0)


func _build_cargo_load_card(v: VBoxContainer) -> void:
	var card := _card(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	card.add_child(head)
	var title := _label(head, "CARGO WEIGHT CALCULATOR", 13, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(head, "SHIP HOLD", 10, MUTED)
	_load_meter(card, "HOLD", Game.cargo_used(), Game.cargo_capacity, ACCENT)
	var hull_mass := int(round(Game.hull_max))
	_load_meter(card, "JUMP MASS", Game.cargo_used() + hull_mass,
		Game.cargo_capacity + hull_mass, GOLD)
	_label(card, "FREE %d   //   VALUE %d cr   //   %d units" % [
		Game.free_capacity(), Game.cargo_total_value(), Game.cargo_total_units(),
	], 11, TEXT)
	var pct := int(round(100.0 * float(Game.cargo_used()) / maxf(1.0, float(Game.cargo_capacity))))
	var note := "WITHIN SAFE JUMP LIMIT"
	if pct >= 90:
		note = "OVERLOAD  //  JUMP FUEL PENALTY"
	elif pct >= 75:
		note = "HEAVY LOAD  //  JUMP FUEL PENALTY"
	_label(card, "LOAD %d%%   //   %s" % [pct, note], 10,
		RED if pct >= 90 else (GOLD if pct >= 75 else MUTED))


func _load_meter(parent: Node, caption: String, used: int, cap: int, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var name_label := _label(row, caption, 10, MUTED)
	name_label.custom_minimum_size = Vector2(86, 0)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = clampf(100.0 * float(used) / maxf(1.0, float(cap)), 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.05, 0.09, 0.95)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(bar)
	_label(row, "%d / %d" % [used, cap], 10, TEXT)


func _on_cargo_item_selected(index: int) -> void:
	if _cargo_item_option == null or _cargo_amount_spin == null:
		return
	if index < 0 or index >= _cargo_item_option.item_count:
		return
	var item_id := String(_cargo_item_option.get_item_metadata(index))
	_cargo_amount_spin.max_value = maxi(1, Game.item_count(item_id))
	_cargo_amount_spin.value = mini(float(_cargo_amount_spin.value), _cargo_amount_spin.max_value)


func _transfer_cargo_from_panel() -> void:
	if _cargo_item_option == null or _cargo_target_option == null or _cargo_amount_spin == null:
		return
	if _cargo_item_option.item_count <= 0 or _cargo_target_option.item_count <= 0:
		return
	var item_id := String(_cargo_item_option.get_item_metadata(_cargo_item_option.selected))
	var target := int(_cargo_target_option.get_item_metadata(_cargo_target_option.selected))
	if Game.send_cargo_to_player(target, item_id, int(_cargo_amount_spin.value)):
		_rebuild()


func _drop_cargo(item_id: String, amount: int) -> void:
	if main != null and main.has_method("drop_cargo"):
		main.drop_cargo(item_id, amount)
	else:
		Game.jettison_item(item_id, amount)
	_rebuild()


func _cargo_transfer_targets() -> Array:
	var out: Array = []
	if not Net.active():
		return out
	var local_id := Net.local_peer_id()
	for peer_id in Net.players.keys():
		if int(peer_id) == local_id:
			continue
		var rec: Dictionary = Net.players[peer_id]
		if String(rec.get("system", "")) != Game.current_system:
			continue
		out.append({
			"peer_id": int(peer_id),
			"name": String(rec.get("name", "Pilot %d" % int(peer_id))),
		})
	out.sort_custom(func(a, b): return String(a["name"]).to_lower() < String(b["name"]).to_lower())
	return out


func _build_shipyard_tab(v: VBoxContainer) -> void:
	_section(v, "SHIPYARD", "Only owned hulls stored at this station, plus the ship you are flying, are listed below. Other owned hulls stay at the station where you left them; the purchase catalog is separate.")

	_heading(v, "REFUEL")
	var fuel_card := _card(v)
	var fuel_head := HBoxContainer.new()
	fuel_head.add_theme_constant_override("separation", 10)
	fuel_card.add_child(fuel_head)
	_label(fuel_head, "FUEL  %d / %d" % [int(round(Game.fuel)), int(round(Game.fuel_max))], 13, TEXT)
	var fuel_pct := int(round(Game.fuel / maxf(1.0, Game.fuel_max) * 100.0))
	_label(fuel_head, "%d%%" % fuel_pct, 13, GREEN if fuel_pct >= 50 else GOLD)
	_fuel_edit = LineEdit.new()
	_fuel_edit.placeholder_text = "Credits to spend"
	_fuel_edit.text = str(_fuel_credits) if _fuel_credits > 0 else ""
	_fuel_edit.custom_minimum_size = Vector2(180, 32)
	_fuel_edit.add_theme_font_size_override("font_size", 13)
	_fuel_edit.text_changed.connect(_on_fuel_credits_changed)
	fuel_card.add_child(_fuel_edit)
	_fuel_preview = _label(fuel_card, "", 11, MUTED)
	var fuel_actions := HBoxContainer.new()
	fuel_actions.add_theme_constant_override("separation", 8)
	fuel_card.add_child(fuel_actions)
	_fuel_spend_btn = _button(fuel_actions, "REFUEL", ACCENT, 120)
	_fuel_spend_btn.pressed.connect(_refuel_credits)
	var full_btn := _button(fuel_actions, "FULL (100%)", GREEN, 150)
	full_btn.disabled = Game.fuel >= Game.fuel_max - 0.5
	full_btn.pressed.connect(_refuel)
	_update_fuel_preview()

	var repair_card := _card(v)
	var repair_head := HBoxContainer.new()
	repair_head.add_theme_constant_override("separation", 10)
	repair_card.add_child(repair_head)
	_label(repair_head, "HULL  %d / %d" % [int(round(Game.hull)), int(round(Game.hull_max))], 13, TEXT)
	var hull_pct := int(round(Game.hull / maxf(1.0, Game.hull_max) * 100.0))
	_label(repair_head, "%d%%" % hull_pct, 13, GREEN if hull_pct >= 50 else GOLD)
	var repair_note := _label(repair_card, "Hull repair restores the ship to full hull. Cost scales with missing hull and the local repair modifier.", 11, MUTED)
	repair_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	repair_note.custom_minimum_size = Vector2(0, 0)
	var repair_actions := HBoxContainer.new()
	repair_actions.add_theme_constant_override("separation", 8)
	repair_card.add_child(repair_actions)
	var repair_cost := Game.repair_cost()
	var repair_btn := _cost_button(repair_actions,
		"REPAIR  //  %d cr" % repair_cost if repair_cost > 0 else "HULL INTACT",
		GREEN, 190, repair_cost)
	repair_btn.disabled = repair_cost <= 0 or Game.credits < repair_cost
	repair_btn.pressed.connect(_repair)

	var current := Game.current_ship_data()
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	_ship_preview(h, Game.current_ship, 270, 128)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	_label(info, "CURRENT HULL:  %s" % String(current.get("name", Game.current_ship)), 18, ACCENT)
	_label(info, "Class %s   |   %s %s   |   Power %.1f   |   Cargo %d   |   Mining %.1f   |   Speed %d   |   Hull %d" % [
		String(current.get("class", "Vessel")),
		String(current.get("role", "general")).capitalize(), String(current.get("size", "s")).to_upper(),
		float(current.get("power", 1.0)),
		int(current.get("cargo", 60)),
		float(current.get("mining", 9.0)),
		int(current.get("speed", 560)),
		int(current.get("hull", 100)),
	], 13, TEXT)
	_label(info, "Mounts  //  %s" % _mount_summary(Game.current_ship), 11, MUTED)
	var desc := _label(info, String(current.get("desc", "")), 12, MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 0)

	_heading(v, "HULL INSURANCE")
	var sid := Game.current_ship
	if sid == "kestrel":
		_label(v, "  The starter Kestrel is self-insured. Buy a larger hull to insure it.", 12, MUTED)
	else:
		var active := Game.has_insurance(sid)
		var premium := Game.insurance_premium(sid)
		var payout := Game.insurance_payout(sid)
		_label(v, "POLICY  //  %s  //  PREMIUM %d cr  //  PAYOUT %d cr  //  %s" % [
			String(current.get("name", sid)).to_upper(), premium, payout,
			"ACTIVE" if active else "UNINSURED",
		], 13, GREEN if active else GOLD)
		_label(v, "A policy pays once if this hull is destroyed. The ship is lost and a replacement Kestrel is issued; cargo is not covered.", 11, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var ins_btn := _cost_button(v, "INSURED" if active else "INSURE  //  %d cr" % premium,
			MUTED if active else ACCENT, 190, premium)
		ins_btn.disabled = active or Game.credits < premium
		ins_btn.pressed.connect(_buy_insurance)

	_heading(v, "YOUR HULLS  //  CURRENT STATION")
	var here := Game.ships_in_current_station()
	for id in here:
		var data := DB.ship_data(id)
		var row := _market_row(v, String(data.get("name", id)),
			"cargo %d   mine %.1f   speed %d" % [
				int(data.get("cargo", 0)), float(data.get("mining", 0.0)), int(data.get("speed", 0)),
			], 0)
		var btn := _button(row, "CURRENT" if id == Game.current_ship else "SELECT", ACCENT, 100)
		btn.disabled = id == Game.current_ship or not Game.can_select_ship(id)
		btn.pressed.connect(_select_ship.bind(id))
	var elsewhere := Game.owned_ships.filter(func(id): return not here.has(id))
	if not elsewhere.is_empty():
		_label(v, "  %d other owned hull%s stored at another station." % [
			elsewhere.size(), "" if elsewhere.size() == 1 else "s",
		], 11, MUTED)

	_heading(v, "HULL CLASS  //  SELECT A CLASS")
	var class_tabs := HFlowContainer.new()
	class_tabs.add_theme_constant_override("h_separation", 8)
	class_tabs.add_theme_constant_override("v_separation", 6)
	v.add_child(class_tabs)
	for role in ["general", "combat", "hauling", "mining"]:
		var selected: bool = String(role) == _hull_role
		var cls_btn := _button(class_tabs, "%s%s" % ["[x] " if selected else "[ ] ", role.to_upper()],
			ACCENT if selected else MUTED, 130)
		cls_btn.pressed.connect(_select_hull_role.bind(role))

	_heading(v, "%s HULL LICENSES" % _hull_role.to_upper())
	var any_license := false
	for lid in _license_ids_for_role(_hull_role):
		any_license = true
		var lic := DB.hull_license_data(lid)
		var owned := Game.hull_license_owned(lid)
		var reason := Game.hull_license_lock_reason(lid)
		var lic_row := _market_row(v, String(lic.get("name", lid)),
			"%s-SIZE  //  %s" % [String(lic.get("size", "s")).to_upper(), String(lic.get("desc", ""))], 0)
		if owned:
			_label(lic_row, "LICENSED", 12, GREEN)
		else:
			var lic_btn := _cost_button(lic_row, "LICENSE", GOLD, 110, Game.hull_license_cost(lid))
			lic_btn.disabled = not Game.can_buy_hull_license(lid)
			lic_btn.tooltip_text = reason
			lic_btn.pressed.connect(_buy_hull_license.bind(lid))
	if not any_license:
		_label(v, "  No licenses registered for this class.", 12, MUTED)

	_heading(v, "AVAILABLE TO PURCHASE")
	var shown := 0
	for id in DB.ship_ids_sorted():
		if Game.ship_role(id) != _hull_role:
			continue
		if id in Game.owned_ships:
			continue
		shown += 1
		var data := DB.ship_data(id)
		var license_id := Game.ship_license_id(id)
		var licensed := Game.hull_license_owned(license_id)
		var card2 := _card(v)
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 18)
		card2.add_child(row2)
		_ship_preview(row2, id, 230, 118)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(left)
		_label(left, "%s  //  %d cr" % [String(data.get("name", id)), Game.ship_cost(id)], 16, TEXT)
		_label(left, "%s %s   Power %.1f   Cargo %d   Mining %.1f   Speed %d   Hull %d" % [
			String(data.get("role", "general")).capitalize(), String(data.get("size", "s")).to_upper(),
			float(data.get("power", 1.0)), int(data.get("cargo", 0)),
			float(data.get("mining", 0.0)), int(data.get("speed", 0)), int(data.get("hull", 0)),
		], 12, MUTED)
		_label(left, "MOUNTS  //  %s" % _mount_summary(id), 11, MUTED)
		var license_text := "License held" if licensed else "Requires %s" % String(DB.hull_license_data(license_id).get("name", license_id))
		var access_text := "Sold in core systems" if String(data.get("availability", "core")) == "core" else "Sold in frontier systems"
		var status_color := GREEN if licensed and Game.ship_available_here(id) else GOLD
		_label(left, "%s   //   %s" % [license_text, access_text], 11, status_color)
		var note := _label(left, "Requires: %s" % _requirement_text(data.get("requires", [])), 11,
			GREEN if Game.can_buy_ship(id) else MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var d := _label(left, String(data.get("desc", "")), 12, MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(0, 0)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		left.add_child(actions)
		var btn := _cost_button(actions, "BUY", GREEN, 96, Game.ship_cost(id))
		btn.disabled = not Game.can_buy_ship(id)
		btn.tooltip_text = "" if licensed else "Purchase the %s first" % license_id
		btn.pressed.connect(_buy_ship.bind(id))
		var build_total := Game.ship_build_credits(id)
		var build_btn := _cost_button(actions, "BUILD", ACCENT, 110, build_total)
		build_btn.disabled = not Game.can_construct_ship(id)
		build_btn.tooltip_text = "Components: %s  //  %d cr" % [_component_summary(id), build_total]
		build_btn.pressed.connect(_construct_ship.bind(id))
		_label(actions, "BUILD: %s" % _component_summary(id), 11, MUTED)
	if shown == 0:
		_label(v, "  No additional %s hulls are listed here. Check class licenses or another system." % _hull_role, 12, MUTED)

	_heading(v, "OUTPOST & PLATFORM DEPLOYMENT")
	_label(v, "Outpost kits aboard: %d     Mining platforms aboard: %d" % [
		Game.item_count("outpost_kit"), Game.item_count("mining_platform"),
	], 14, GREEN if Game.item_count("outpost_kit") + Game.item_count("mining_platform") > 0 else MUTED)
	_label(v, "Fabricate an outpost kit, fly to the system's green survey beacon, then deploy the kit.", 12, MUTED)
	_label(v, "Mining platforms anchor on large static asteroids (radar rings). Deploy a kit alongside one to start passive ore delivery.", 12, MUTED)
	_label(v, "Platform cargo ships to %s storage. Each system keeps its own outpost, platforms, storage and depleted fields." % Game.factory_station_name(), 12, MUTED)


func _build_upgrades_tab(v: VBoxContainer) -> void:
	_section(v, "HULL UPGRADES", "Permanent upgrade lines for the active hull. Each line has its own cap and skill or research gate, and persists when you swap ships at a station.")
	var current := Game.current_ship_data()
	_label(v, "ACTIVE HULL  //  %s  //  %s" % [
		String(current.get("name", Game.current_ship)).to_upper(), Game.ship_class_label(),
	], 18, ACCENT)
	_label(v, "CARGO %d   //   MINING x%.2f   //   ENGINE x%.2f   //   CREDITS %d" % [
		Game.cargo_capacity, Game.mining_multiplier(), Game.engine_multiplier(), Game.credits,
	], 13, TEXT)
	_label(v, "Upgrade lines below are rated for %s-size hulls only. Switch hull class or size to access other refit lines." % Game.ship_size().to_upper(), 11, MUTED)

	var last_tier := -1
	for data in Game.upgrades_for_current_ship():
		var tier := int(data.get("tier", 0))
		if tier != last_tier:
			last_tier = tier
			var tier_name := "CORE SYSTEMS"
			match tier:
				1: tier_name = "INDUSTRIAL"
				2: tier_name = "COMBAT & SURVEY"
				3: tier_name = "ADVANCED"
			_heading(v, "TIER %d  //  %s" % [tier, tier_name])
		_upgrade_row(v, data)

	_heading(v, "CURRENT EFFECTS")
	_label(v, "CARGO CAPACITY  %d" % Game.cargo_capacity, 12, GREEN)
	_label(v, "MINING SPEED  x%.2f" % Game.mining_multiplier(), 12, GREEN)
	_label(v, "ENGINE OUTPUT  x%.2f" % Game.engine_multiplier(), 12, GREEN)
	_label(v, "FUEL BURN  x%.2f" % Game.fuel_multiplier(), 12, GREEN)
	_label(v, "HULL / SHIELD  %d / %d" % [int(Game.hull_max), int(Game.shield_max)], 12, GREEN)
	_label(v, "WEAPON DAMAGE / RANGE  %.1f / %d" % [Game.weapon_damage(), int(Game.weapon_range())], 12, GREEN)
	_label(v, "SCAN RANGE BONUS  +%d" % int(Game.scan_range_bonus()), 12, GREEN)
	_label(v, "SALVAGE YIELD  x%.2f" % Game.salvage_multiplier(), 12, GREEN)
	_label(v, "SALE VALUE  x%.2f" % Game.trade_multiplier(), 12, GREEN)


func _ship_preview(parent: Node, ship_id: String, w: float, h: float) -> void:
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)

	var glow := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.015, 0.035, 0.06, 0.95)
	sb.border_color = Color(0.18, 0.36, 0.5, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	glow.add_theme_stylebox_override("panel", sb)
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(glow)

	var preview := Ship.new()
	preview.configure(ship_id)
	preview.set_physics_process(false)
	preview.process_mode = Node.PROCESS_MODE_DISABLED
	preview.scale = Vector2(2.35, 2.35)
	preview.position = Vector2(w * 0.5, h * 0.5)
	preview.rotation = -0.08
	box.add_child(preview)

	var tag := Label.new()
	tag.text = String(DB.ship_data(ship_id).get("shape", "hull")).to_upper()
	tag.position = Vector2(8, h - 20)
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", MUTED)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)


func _build_skills_tab(v: VBoxContainer) -> void:
	_section(v, "SKILL TREE", "Spend points earned from objectives and contracts. Skills unlock recipes, ships and star systems.")
	_label(v, "SKILL POINTS  %d      REPUTATION  %d      LEARNED  %d" % [
		Game.skill_points, Game.reputation, Game.skills.size()
	], 15, GOLD)
	if Game.skills_unlocked() and not Game.skill_training_unlocked():
		var notice := _label(v, "TRAINING LOCKED  //  %s" % Game.skill_training_reason(), 13, GOLD)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notice.custom_minimum_size = Vector2(0, 0)

	if not Game.skills_unlocked():
		_locked_progression_card(v, "SKILL TREE LOCKED", Game.skills_unlock_reason(),
			"Skill points held: %d" % Game.skill_points)
		_build_settings_section(v)
		return

	for tier in range(DB.max_skill_tier() + 1):
		_heading(v, "TIER %d" % tier)
		for s in DB.skills_in_tier(tier):
			var id := String(s["id"])
			var card := _card(v)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 16)
			card.add_child(h)
			var left := VBoxContainer.new()
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(left)
			var skill_cost := Game.skill_point_cost(id)
			_label(left, "%s   (%d pt%s)" % [
				String(s.get("name", id)), skill_cost, "" if skill_cost == 1 else "s",
			], 16, TEXT if Game.has_skill(id) else ACCENT)
			_label(left, String(s.get("effect", "")), 12, GREEN)
			var d := _label(left, String(s.get("desc", "")), 12, MUTED)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(0, 0)
			_label(left, "Requires: %s" % _requirement_text(s.get("requires", [])), 11, MUTED)
			var text := "LEARNED"
			if not Game.has_skill(id):
				text = "LEARN" if Game.can_learn_skill(id) else "LOCKED"
			var btn := _button(h, text, GREEN if Game.has_skill(id) else ACCENT, 110)
			btn.disabled = Game.has_skill(id) or not Game.can_learn_skill(id)
			btn.pressed.connect(_learn.bind(id))

	_build_settings_section(v)


func _locked_progression_card(v: VBoxContainer, title: String, reason: String, extra: String = "") -> void:
	var card := _card(v)
	_label(card, title, 18, GOLD)
	var msg := _label(card, reason, 13, MUTED)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(0, 0)
	if not extra.is_empty():
		_label(card, extra, 11, GOLD)
	var step := Game.campaign_current()
	if not step.is_empty():
		_label(card, "CURRENT CAMPAIGN  //  %s" % String(step.get("name", "")), 12, ACCENT)
		var text := _label(card, String(step.get("text", "")), 11, MUTED)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(0, 0)


func _build_settings_section(v: VBoxContainer) -> void:
	_heading(v, "ACCESSIBILITY & SETTINGS")
	_label(v, "UI SCALE  %.0f%%   //   HIGH CONTRAST  %s   //   CAPTIONS  %s   //   TOUCH  %s   //   MUSIC  %s" % [
		float(Game.settings.get("ui_scale", 1.0)) * 100.0,
		"ON" if bool(Game.settings.get("high_contrast", false)) else "OFF",
		"ON" if bool(Game.settings.get("captions", true)) else "OFF",
		String(Game.settings.get("touch_controls", "auto")).to_upper(),
		"ON" if bool(Game.settings.get("music", true)) else "OFF",
	], 13, GOLD)
	var settings_row := HFlowContainer.new()
	settings_row.add_theme_constant_override("h_separation", 8)
	settings_row.add_theme_constant_override("v_separation", 6)
	v.add_child(settings_row)
	var scale_btn := _button(settings_row, "UI SCALE", ACCENT, 120)
	scale_btn.pressed.connect(_cycle_ui_scale)
	var contrast_btn := _button(settings_row, "HIGH CONTRAST", ACCENT, 150)
	contrast_btn.pressed.connect(Game.toggle_high_contrast)
	var caption_btn := _button(settings_row, "CAPTIONS", ACCENT, 120)
	caption_btn.pressed.connect(Game.toggle_captions)
	var music_btn := _button(settings_row, "MUSIC", ACCENT, 100)
	music_btn.pressed.connect(Game.toggle_music)
	var touch_btn := _button(settings_row, "TOUCH CONTROLS", ACCENT, 170)
	touch_btn.pressed.connect(func(): Game.cycle_touch_controls(); call_deferred("_rebuild"))
	var layout_btn := _button(settings_row, "RESET WINDOW", MUTED, 150)
	layout_btn.pressed.connect(_reset_layout)
	var remap_btn := _button(settings_row, "REMAP FIRE", ACCENT, 130)
	remap_btn.pressed.connect(_start_rebind.bind("fire"))


func _build_contracts_tab(v: VBoxContainer) -> void:
	var saved_type := String(Game.ui_layout.get("contract_type", "extraction"))
	if saved_type in CONTRACT_TYPES:
		_contract_type = saved_type
	if _contract_type not in CONTRACT_TYPES:
		_contract_type = "extraction"
	_section(v, "CONTRACT BOARD", "Jobs run on a clock. Each contract type has its own board. Finish before the quick-turn window closes for bonus credits, then press TURN IN. Nothing completes automatically.")
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	v.add_child(tabs)
	_contract_tab_buttons.clear()
	for type in CONTRACT_TYPES:
		var active := _contract_active_count(type)
		var open := _contract_open_count(type)
		var selected: bool = type == _contract_type
		var btn := _button(tabs, "%s%s  %d/%d" % ["▸ " if selected else "   ", _contract_type_name(type), active, open],
			GOLD if selected else MUTED, 190)
		btn.add_theme_font_size_override("font_size", 13)
		btn.modulate = Color(1.16, 1.16, 1.16) if selected else Color.WHITE
		btn.tooltip_text = "%d active, %d open" % [active, open]
		btn.pressed.connect(_set_contract_type.bind(type))
		_contract_tab_buttons[type] = btn

	var description := _label(v, _contract_type_description(_contract_type), 12, MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size = Vector2(0, 0)
	description.visible = not _mobile()

	var type_name := _contract_type_name(_contract_type)
	_heading(v, "ACTIVE  //  %s" % type_name)
	var active_count := 0
	for cid in Game.active_contracts:
		var c := DB.contract_by_id(String(cid))
		if c.is_empty() or String(c.get("type", "")) != _contract_type:
			continue
		active_count += 1
		var row := _contract_row(v, c)
		var ready := Game.can_turn_in_contract(c)
		var btn := _button(row, "TURN IN", GREEN if ready else MUTED, 130)
		btn.disabled = not ready
		btn.tooltip_text = "Ready to turn in" if ready else Game.turn_in_reason(c)
		btn.pressed.connect(_turn_in.bind(String(cid)))
	if active_count == 0:
		_label(v, "  No active %s contracts." % type_name.to_lower(), 13, MUTED)

	_heading(v, "AVAILABLE  //  %s" % type_name)
	var open_count := 0
	for c in DB.contracts:
		if String(c.get("type", "")) != _contract_type:
			continue
		var id := String(c["id"])
		if id in Game.active_contracts or id in Game.completed_contracts or id in Game.failed_contracts:
			continue
		open_count += 1
		var row := _contract_row(v, c, false)
		var btn := _button(row, "ACCEPT", ACCENT, 110)
		btn.disabled = not Game.can_accept_contract(c)
		btn.pressed.connect(_accept_contract.bind(id))
	if open_count == 0:
		_label(v, "  No new %s contracts on the board." % type_name.to_lower(), 13, MUTED)

	_heading(v, "HISTORY  //  %s" % type_name)
	var completed_names := PackedStringArray()
	for cid in Game.completed_contracts:
		var c := DB.contract_by_id(String(cid))
		if String(c.get("type", "")) == _contract_type:
			completed_names.append(String(c.get("title", cid)))
	var failed_names := PackedStringArray()
	for cid in Game.failed_contracts:
		var c := DB.contract_by_id(String(cid))
		if String(c.get("type", "")) == _contract_type:
			failed_names.append(String(c.get("title", cid)))
	if completed_names.is_empty() and failed_names.is_empty():
		_label(v, "  No completed or failed %s contracts." % type_name.to_lower(), 13, MUTED)
	else:
		if not completed_names.is_empty():
			var done := _label(v, "  COMPLETED:  " + "   /   ".join(completed_names), 12, GREEN)
			done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not failed_names.is_empty():
			var failed := _label(v, "  FAILED:  " + "   /   ".join(failed_names), 12, RED)
			failed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _contract_type_name(type: String) -> String:
	match type:
		"extraction": return "EXTRACTION"
		"processing": return "PROCESSING"
		"delivery": return "DELIVERY"
		"bounty": return "BOUNTY"
		"story": return "STORYLINE"
	return type.to_upper()


func _contract_type_description(type: String) -> String:
	match type:
		"extraction":
			return "Ore and raw-material quotas. Cargo and this station's storage both count toward the quota, and the goods are consumed on turn-in."
		"processing":
			return "Craft or refine a specific item after accepting. Only production completed for that contract counts toward the quota."
		"delivery":
			return "Carry goods to the named system and hand them over at its station. The cargo is consumed on turn-in."
		"bounty":
			return "Destroy hostile ships after accepting. Kills scored before acceptance do not count toward the quota."
		"story":
			return "Authored story operations. These do not consume a normal contract slot. Accept here, complete the chapter objective, then turn in at any station."
	return "Contract board."


func _contract_active_count(type: String) -> int:
	var count := 0
	for cid in Game.active_contracts:
		if String(DB.contract_by_id(String(cid)).get("type", "")) == type:
			count += 1
	return count


func _contract_open_count(type: String) -> int:
	var count := 0
	for c in DB.contracts:
		if String(c.get("type", "")) != type:
			continue
		var id := String(c.get("id", ""))
		if id in Game.active_contracts or id in Game.completed_contracts or id in Game.failed_contracts:
			continue
		count += 1
	return count


func _set_contract_type(type: String) -> void:
	if type not in CONTRACT_TYPES:
		return
	_contract_type = type
	Game.ui_layout["contract_type"] = type
	_rebuild()


func _on_ledger_changed() -> void:
	if _open:
		_request_rebuild()


func _on_ledger_notice(text: String, color: Color) -> void:
	Game.toast.emit(text, color)


func _build_ledger_tab(v: VBoxContainer) -> void:
	_section(v, "SOCIAL LEDGER", "Corporations, escrowed player contracts and secure pilot trades. Single-player uses a local ledger; in a host or dedicated-server session the host owns the ledger and clients send requests.")
	var authority := "HOST AUTHORITY" if Ledger.authority() else "CLIENT  //  REQUESTS ROUTE TO HOST"
	_label(v, "MODE  //  %s  //  %s" % [Ledger.mode_label(), authority], 12,
		ACCENT if Ledger.authority() else GOLD)
	_build_ledger_corp(v)
	_build_ledger_contracts(v)
	_build_ledger_orders(v)
	_build_ledger_trades(v)
	_build_ledger_territory(v)
	if not Ledger.corporation_for(Ledger.local_peer()).is_empty():
		_build_ledger_chat(v)


func _build_ledger_corp(v: VBoxContainer) -> void:
	_heading(v, "CORPORATION")
	var me := Ledger.local_peer()
	var corp := Ledger.corporation_for(me)
	if corp.is_empty():
		for invite in Ledger.corp_invites():
			var inv_row := HBoxContainer.new()
			inv_row.add_theme_constant_override("separation", 8)
			var inv_label := _label(inv_row, "INVITE  //  %s [%s]" % [
				String(invite.get("name", "")), String(invite.get("tag", "")),
			], 12, GOLD)
			inv_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var accept := _button(inv_row, "ACCEPT", GREEN, 100)
			accept.pressed.connect(_accept_ledger_invite.bind(String(invite.get("id", ""))))
			v.add_child(inv_row)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_ledger_corp_name = LineEdit.new()
		_ledger_corp_name.placeholder_text = "Corporation name"
		_ledger_corp_name.custom_minimum_size = Vector2(260, 32)
		_ledger_corp_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_ledger_corp_name)
		_ledger_corp_tag = LineEdit.new()
		_ledger_corp_tag.placeholder_text = "TAG"
		_ledger_corp_tag.custom_minimum_size = Vector2(90, 32)
		row.add_child(_ledger_corp_tag)
		var create := _button(row, "FOUND", ACCENT, 110)
		create.pressed.connect(_create_ledger_corp)
		v.add_child(row)
		_label(v, "Corporations share a credit bank. Invites are sent to pilots in the same system.", 10, MUTED)
		return
	_label(v, "%s [%s]  //  BANK %d cr" % [
		String(corp.get("name", "")), String(corp.get("tag", "")), Ledger.corp_bank(),
	], 13, GREEN)
	var bank_row := HBoxContainer.new()
	bank_row.add_theme_constant_override("separation", 6)
	for amount in [100, 500, 1000]:
		var dep := _button(bank_row, "DEPOSIT %d" % amount, ACCENT, 0)
		dep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dep.pressed.connect(_ledger_bank_deposit.bind(amount))
		var wit := _button(bank_row, "WITHDRAW %d" % amount, GOLD, 0)
		wit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wit.pressed.connect(_ledger_bank_withdraw.bind(amount))
	v.add_child(bank_row)
	var members := PackedStringArray()
	for member in Ledger.corp_members():
		members.append("%s (%s)" % [String(member.get("name", "")), String(member.get("role", ""))])
	_label(v, "MEMBERS  //  %s" % "   ".join(members), 11, TEXT)
	for peer in _ledger_other_peers():
		if not Ledger.corporation_for(peer).is_empty():
			continue
		var inv := _button(v, "INVITE %s" % Ledger.peer_name(peer), ACCENT, 0)
		inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inv.pressed.connect(_ledger_invite.bind(peer))
	var leave := _button(v, "LEAVE CORPORATION", RED, 0)
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.pressed.connect(_leave_ledger_corp)
	v.add_child(leave)


func _build_ledger_contracts(v: VBoxContainer) -> void:
	_heading(v, "PLAYER CONTRACTS")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_ledger_contract_item = OptionButton.new()
	_ledger_contract_item.custom_minimum_size = Vector2(220, 32)
	_ledger_contract_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_ledger_items(_ledger_contract_item, _ledger_item_ids())
	row.add_child(_ledger_contract_item)
	_ledger_contract_qty = SpinBox.new()
	_ledger_contract_qty.min_value = 1
	_ledger_contract_qty.max_value = 999
	_ledger_contract_qty.value = 5
	_ledger_contract_qty.custom_minimum_size = Vector2(80, 32)
	row.add_child(_ledger_contract_qty)
	_ledger_contract_reward = LineEdit.new()
	_ledger_contract_reward.text = "300"
	_ledger_contract_reward.custom_minimum_size = Vector2(100, 32)
	row.add_child(_ledger_contract_reward)
	var post := _button(row, "POST", ACCENT, 90)
	post.pressed.connect(_post_ledger_contract)
	v.add_child(row)
	_label(v, "Reward is escrowed. Another pilot accepts, delivers the cargo and is paid by the host ledger.", 10, MUTED)
	var open := Ledger.open_contracts()
	if open.is_empty():
		_label(v, "  No open player contracts.", 11, MUTED)
	for contract in open:
		var cid := String(contract.get("id", ""))
		var poster := int(contract.get("poster", 0))
		var acceptor := int(contract.get("acceptor", 0))
		var line := "%s  //  %d x %s  //  %d cr  //  %s" % [
			Ledger.peer_name(poster), int(contract.get("qty", 0)),
			DB.item_name(String(contract.get("item", ""))), int(contract.get("reward", 0)),
			String(contract.get("status", "")).to_upper(),
		]
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 6)
		var clabel := _label(crow, line, 11, TEXT)
		clabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if String(contract.get("status", "")) == "open" and poster != Ledger.local_peer():
			var accept := _button(crow, "ACCEPT", GREEN, 90)
			accept.pressed.connect(_accept_ledger_contract.bind(cid))
		elif String(contract.get("status", "")) == "accepted" and acceptor == Ledger.local_peer():
			var deliver := _button(crow, "DELIVER", ACCENT, 90)
			deliver.pressed.connect(_deliver_ledger_contract.bind(cid))
		if poster == Ledger.local_peer():
			var cancel := _button(crow, "CANCEL", RED, 90)
			cancel.pressed.connect(_cancel_ledger_contract.bind(cid))
		v.add_child(crow)


func _build_ledger_trades(v: VBoxContainer) -> void:
	_heading(v, "SECURE TRADE")
	if not Net.active() or Net.players.size() < 2:
		_label(v, "  A second pilot is required for secure trade. Single-player continues in local mode.", 11, MUTED)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_ledger_trade_target = OptionButton.new()
		_ledger_trade_target.custom_minimum_size = Vector2(180, 32)
		for peer in _ledger_other_peers():
			_ledger_trade_target.add_item(Ledger.peer_name(peer))
			_ledger_trade_target.set_item_metadata(_ledger_trade_target.item_count - 1, peer)
		row.add_child(_ledger_trade_target)
		_ledger_trade_item = OptionButton.new()
		_ledger_trade_item.custom_minimum_size = Vector2(180, 32)
		_populate_ledger_items(_ledger_trade_item, Game.items.keys())
		row.add_child(_ledger_trade_item)
		_ledger_trade_qty = SpinBox.new()
		_ledger_trade_qty.min_value = 1
		_ledger_trade_qty.max_value = 999
		_ledger_trade_qty.value = 1
		_ledger_trade_qty.custom_minimum_size = Vector2(70, 32)
		row.add_child(_ledger_trade_qty)
		_ledger_trade_price = LineEdit.new()
		_ledger_trade_price.text = "100"
		_ledger_trade_price.custom_minimum_size = Vector2(90, 32)
		row.add_child(_ledger_trade_price)
		var propose := _button(row, "PROPOSE", ACCENT, 100)
		propose.pressed.connect(_propose_ledger_trade)
		v.add_child(row)
	for trade in Ledger.incoming_trades():
		var tid := String(trade.get("id", ""))
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 6)
		var tlabel := _label(trow, "%s wants %d x %s for %d cr" % [
			Ledger.peer_name(int(trade.get("proposer", 0))), int(trade.get("qty", 0)),
			DB.item_name(String(trade.get("item", ""))), int(trade.get("price", 0)),
		], 11, TEXT)
		tlabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accept := _button(trow, "ACCEPT", GREEN, 90)
		accept.pressed.connect(_respond_ledger_trade.bind(tid, true))
		var decline := _button(trow, "DECLINE", RED, 90)
		decline.pressed.connect(_respond_ledger_trade.bind(tid, false))
		v.add_child(trow)
	for trade in Ledger.my_outgoing_trades():
		var tid := String(trade.get("id", ""))
		var orow := HBoxContainer.new()
		orow.add_theme_constant_override("separation", 6)
		var olabel := _label(orow, "OUTGOING  //  %d x %s for %d cr  //  %s" % [
			int(trade.get("qty", 0)), DB.item_name(String(trade.get("item", ""))),
			int(trade.get("price", 0)), String(trade.get("status", "")).to_upper(),
		], 11, MUTED)
		olabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cancel := _button(orow, "CANCEL", RED, 90)
		cancel.pressed.connect(_cancel_ledger_trade.bind(tid))
		v.add_child(orow)


func _build_ledger_orders(v: VBoxContainer) -> void:
	_heading(v, "SHARED ORDER BOOK")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_ledger_order_side = OptionButton.new()
	_ledger_order_side.custom_minimum_size = Vector2(90, 32)
	_ledger_order_side.add_item("BUY")
	_ledger_order_side.add_item("SELL")
	row.add_child(_ledger_order_side)
	_ledger_order_item = OptionButton.new()
	_ledger_order_item.custom_minimum_size = Vector2(200, 32)
	_ledger_order_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_populate_ledger_items(_ledger_order_item, _ledger_item_ids())
	row.add_child(_ledger_order_item)
	_ledger_order_qty = SpinBox.new()
	_ledger_order_qty.min_value = 1
	_ledger_order_qty.max_value = 999
	_ledger_order_qty.value = 5
	_ledger_order_qty.custom_minimum_size = Vector2(75, 32)
	row.add_child(_ledger_order_qty)
	_ledger_order_price = LineEdit.new()
	_ledger_order_price.text = "100"
	_ledger_order_price.custom_minimum_size = Vector2(90, 32)
	row.add_child(_ledger_order_price)
	var place := _button(row, "PLACE", ACCENT, 90)
	place.pressed.connect(_place_ledger_order)
	v.add_child(row)
	_label(v, "The host holds escrow and matches crossing buy/sell orders in the current system.", 10, MUTED)
	var open := Ledger.open_orders(Game.current_system)
	if open.is_empty():
		_label(v, "  No open orders in this system.", 11, MUTED)
	for order in open:
		var oid := String(order.get("id", ""))
		var orow := HBoxContainer.new()
		orow.add_theme_constant_override("separation", 6)
		var olabel := _label(orow, "%s  //  %s  //  %d x %s @ %d cr" % [
			String(order.get("side", "")).to_upper(), Ledger.peer_name(int(order.get("owner", 0))),
			int(order.get("remaining", 0)), DB.item_name(String(order.get("item", ""))),
			int(order.get("price", 0)),
		], 11, TEXT)
		olabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if int(order.get("owner", 0)) == Ledger.local_peer():
			var cancel := _button(orow, "CANCEL", RED, 90)
			cancel.pressed.connect(_cancel_ledger_order.bind(oid))
		v.add_child(orow)


func _build_ledger_territory(v: VBoxContainer) -> void:
	_heading(v, "TERRITORY")
	var corp := Ledger.corporation_for(Ledger.local_peer())
	if corp.is_empty():
		_label(v, "  Join a corporation to fortify systems and contest control.", 11, MUTED)
		return
	var sys := Game.current_system
	var control := Ledger.territory_control(sys)
	var own := Ledger.territory_influence(sys, String(corp.get("id", "")))
	_label(v, "%s  //  CONTROL %s  //  YOUR INFLUENCE %d" % [
		String(DB.system_data(sys).get("name", sys)).to_upper(),
		Ledger.corporation_name(control) if not control.is_empty() else "UNCLAIMED",
		own,
	], 11, GREEN if control == String(corp.get("id", "")) else TEXT)
	var fortify := _button(v, "FORTIFY CURRENT SYSTEM  //  500 CR FROM BANK", ACCENT, 0)
	fortify.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fortify.pressed.connect(_fortify_ledger_system)
	v.add_child(fortify)
	_label(v, "The corporation with the most influence controls a system. Members get a 10% jump discount there.", 10, MUTED)
	var rows := 0
	for sid in DB.system_ids_sorted():
		var system_id := String(sid)
		var data := Ledger.territory_for(system_id)
		if data.is_empty():
			continue
		var holder := Ledger.territory_control(system_id)
		if holder.is_empty():
			continue
		_label(v, "  %s  //  %s" % [
			String(DB.system_data(system_id).get("name", system_id)),
			Ledger.corporation_name(holder),
		], 10, GOLD)
		rows += 1
	if rows == 0:
		_label(v, "  No systems controlled yet.", 10, MUTED)


func _build_ledger_chat(v: VBoxContainer) -> void:
	_heading(v, "CORPORATION CHAT")
	var start := maxi(0, Ledger.corp_chat.size() - 6)
	for entry in Ledger.corp_chat.slice(start):
		_label(v, "[%s] %s: %s" % [
			String(entry.get("time", "")), String(entry.get("from", "")), String(entry.get("text", "")),
		], 10, MUTED)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_ledger_chat_edit = LineEdit.new()
	_ledger_chat_edit.placeholder_text = "Corporation message"
	_ledger_chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ledger_chat_edit.text_submitted.connect(func(_text): _send_ledger_chat())
	row.add_child(_ledger_chat_edit)
	var send := _button(row, "SEND", ACCENT, 90)
	send.pressed.connect(_send_ledger_chat)
	v.add_child(row)


func _ledger_other_peers() -> Array:
	var out: Array = []
	if not Net.active():
		return out
	for peer in Net.players.keys():
		var pid := int(peer)
		if pid != Ledger.local_peer() and Ledger.same_system(pid, Ledger.local_peer()):
			out.append(pid)
	return out


func _ledger_item_ids() -> Array:
	var ids: Array = DB.items.keys()
	ids.sort_custom(func(a, b): return DB.item_name(String(a)) < DB.item_name(String(b)))
	return ids


func _populate_ledger_items(select: OptionButton, ids: Array) -> void:
	select.clear()
	for id in ids:
		select.add_item("%s (%d)" % [DB.item_name(String(id)), Game.item_count(String(id))])
		select.set_item_metadata(select.item_count - 1, String(id))
	if ids.is_empty():
		select.add_item("NO CARGO")
		select.disabled = true


func _create_ledger_corp() -> void:
	if _ledger_corp_name == null or _ledger_corp_tag == null:
		return
	Ledger.create_corporation(_ledger_corp_name.text, _ledger_corp_tag.text)


func _accept_ledger_invite(cid: String) -> void:
	Ledger.accept_invite(cid)


func _ledger_invite(peer: int) -> void:
	Ledger.invite_pilot(peer)


func _leave_ledger_corp() -> void:
	Ledger.leave_corporation()


func _ledger_bank_deposit(amount: int) -> void:
	Ledger.bank_deposit(amount)


func _ledger_bank_withdraw(amount: int) -> void:
	Ledger.bank_withdraw(amount)


func _post_ledger_contract() -> void:
	if _ledger_contract_item == null or _ledger_contract_item.disabled:
		return
	var idx := _ledger_contract_item.selected
	if idx < 0:
		return
	var item := String(_ledger_contract_item.get_item_metadata(idx))
	var qty := int(_ledger_contract_qty.value) if _ledger_contract_qty != null else 1
	var reward := int(_ledger_contract_reward.text) if _ledger_contract_reward != null else 0
	Ledger.post_supply_contract(item, qty, reward)


func _accept_ledger_contract(id: String) -> void:
	Ledger.accept_contract(id)


func _deliver_ledger_contract(id: String) -> void:
	Ledger.deliver_contract(id)


func _cancel_ledger_contract(id: String) -> void:
	Ledger.cancel_contract(id)


func _propose_ledger_trade() -> void:
	if _ledger_trade_target == null or _ledger_trade_item == null:
		return
	var target_idx := _ledger_trade_target.selected
	var item_idx := _ledger_trade_item.selected
	if target_idx < 0 or item_idx < 0 or _ledger_trade_item.disabled:
		return
	var target := int(_ledger_trade_target.get_item_metadata(target_idx))
	var item := String(_ledger_trade_item.get_item_metadata(item_idx))
	var qty := int(_ledger_trade_qty.value) if _ledger_trade_qty != null else 1
	var price := int(_ledger_trade_price.text) if _ledger_trade_price != null else 0
	Ledger.propose_trade(target, item, qty, price)


func _place_ledger_order() -> void:
	if _ledger_order_side == null or _ledger_order_item == null:
		return
	var item_idx := _ledger_order_item.selected
	if item_idx < 0 or _ledger_order_item.disabled:
		return
	var side := "buy" if _ledger_order_side.selected == 0 else "sell"
	var item := String(_ledger_order_item.get_item_metadata(item_idx))
	var qty := int(_ledger_order_qty.value) if _ledger_order_qty != null else 1
	var price := int(_ledger_order_price.text) if _ledger_order_price != null else 0
	Ledger.place_order(side, item, qty, price, Game.current_system)


func _cancel_ledger_order(id: String) -> void:
	Ledger.cancel_order(id)


func _fortify_ledger_system() -> void:
	Ledger.fortify_system(Game.current_system)


func _respond_ledger_trade(id: String, accept: bool) -> void:
	Ledger.respond_trade(id, accept)


func _cancel_ledger_trade(id: String) -> void:
	Ledger.cancel_trade(id)


func _send_ledger_chat() -> void:
	if _ledger_chat_edit == null:
		return
	Ledger.send_corp_chat(_ledger_chat_edit.text)
	_ledger_chat_edit.text = ""


func _build_story_tab(v: VBoxContainer) -> void:
	_section(v, "STORYLINES", "First Light is the introduction: it teaches the Kestrel's controls, introduces the people who run the frontier, and establishes the world. Complete it to unlock the Quiet Signal mystery, the Cinder War and the Freeholder Ledger. Story operations do not consume normal contract slots.")
	var station := Game.station_state()
	if not station.is_empty():
		var dossier := _card(v)
		_heading(dossier, "STATION DOSSIER  //  %s" % String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper())
		_label(dossier, "CHARTER %s   PROSPERITY %d   MORALE %d" % [
			String(station.get("charter", "freeholders")).to_upper(), int(station.get("prosperity", 0.0)),
			int(station.get("morale", 0.0)),
		], 12, TEXT)
		var needs: Dictionary = station.get("needs", {})
		_story_bar(dossier, "FOOD", float(needs.get("food", 0.0)))
		_story_bar(dossier, "WATER", float(needs.get("water", 0.0)))
		_story_bar(dossier, "MEDICINE", float(needs.get("medicine", 0.0)))
		_story_bar(dossier, "FUEL", float(needs.get("fuel", 0.0)))
		var supply_row := HFlowContainer.new()
		supply_row.add_theme_constant_override("h_separation", 8)
		supply_row.add_theme_constant_override("v_separation", 6)
		dossier.add_child(supply_row)
		for entry in [["food", "FOOD"], ["water", "WATER"], ["medicine", "MEDICINE"], ["fuel_cell", "FUEL"]]:
			var item_id := String(entry[0])
			var have := Game.item_count(item_id) + Game.storage_count(item_id)
			var btn := _button(supply_row, "DELIVER %s  (%d)" % [String(entry[1]), have], GREEN if have > 0 else MUTED, 180)
			btn.disabled = have <= 0
			btn.tooltip_text = "Deliver one unit to this station from cargo or storage"
			btn.pressed.connect(_deliver_station_supply.bind(item_id))

	for row in Game.story_overview():
		var card := _card(v)
		var color := Color(String(row.get("color", "#c79cff")))
		_label(card, String(row.get("name", "")).to_upper(), 15, color)
		var tagline := _label(card, String(row.get("tagline", "")), 11, MUTED)
		tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var status := "COMPLETE"
		if not bool(row.get("completed", false)):
			if bool(row.get("locked", false)):
				status = "LOCKED"
			elif not (row.get("choices", []) as Array).is_empty():
				status = "DECISION READY"
			else:
				status = "CHAPTER %d / %d" % [int(row.get("index", 0)) + 1, int(row.get("total", 0))]
		_label(card, "%s  //  %s" % [status, String(row.get("chapter_name", ""))], 12, GOLD if status == "DECISION READY" else color)
		var body := _label(card, String(row.get("chapter_text", "")), 11, TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(0, 0)
		if bool(row.get("completed", false)):
			_label(card, "Archive complete. Review the ending in the codex below.", 11, MUTED)
			continue
		if bool(row.get("locked", false)):
			_label(card, "LOCKED  //  %s" % String(row.get("unlock_text", "")), 11, MUTED)
			continue
		var progress: Dictionary = row.get("progress", {})
		_label(card, "OBJECTIVE  //  %s   [%d / %d]" % [
			String(row.get("objective", "")), int(progress.get("have", 0)), int(progress.get("need", 0)),
		], 11, GOLD)
		if not (row.get("choices", []) as Array).is_empty():
			_label(card, "The decision is yours. Each choice changes faction standing, station charters and the ending.", 11, GREEN)
			for choice in row.get("choices", []):
				_label(card, String(choice.get("text", "")), 10, MUTED)
				var choice_btn := _button(card, String(choice.get("name", "CHOOSE")), color, 360)
				choice_btn.pressed.connect(_choose_story.bind(String(row.get("id", "")), String(choice.get("id", ""))))
			continue
		var mission_id := String(row.get("mission_id", ""))
		var mission: Dictionary = row.get("mission", {})
		if not mission.is_empty():
			_label(card, "OPERATION  //  %s" % String(mission.get("title", "")), 12, TEXT)
			var desc := _label(card, String(mission.get("desc", "")), 10, MUTED)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if bool(row.get("active", false)):
				var ready := bool(progress.get("done", false))
				var turn_btn := _button(card, "TURN IN" if ready else "IN PROGRESS", GREEN if ready else MUTED, 220)
				turn_btn.disabled = not ready
				turn_btn.tooltip_text = "Ready to turn in" if ready else Game.turn_in_reason(mission)
				if ready:
					turn_btn.pressed.connect(_turn_in.bind(mission_id))
			elif bool(row.get("can_accept", false)):
				var accept := _button(card, "ACCEPT OPERATION", color, 220)
				accept.pressed.connect(_accept_story.bind(mission_id))

	_heading(v, "WAR FRONTS")
	var fronts := Game.war_fronts()
	if fronts.is_empty():
		_label(v, "No active front. Complete The Proxima Incident to open the Cinder War.", 11, MUTED)
	else:
		for front in fronts:
			var intensity := int(round(float(front.get("intensity", 0.0)) * 100.0))
			_label(v, "%s  //  %s  //  %d%% intensity  //  %d battles" % [
				String(front.get("name", "")), String(front.get("controller", "contest")).to_upper(),
				intensity, int(front.get("battles", 0)),
			], 11, RED if bool(front.get("active", false)) else MUTED)

	_heading(v, "CREW & CONTACTS")
	for character_id in DB.character_ids():
		var character := DB.character_by_id(String(character_id))
		if character.is_empty():
			continue
		var name_label := _label(v, "%s  //  %s" % [
			String(character.get("name", character_id)), String(character.get("role", "Contact")),
		], 11, Color(String(character.get("color", "#4fd1ff"))))
		name_label.add_theme_constant_override("outline_size", 0)
		var bio := _label(v, String(character.get("bio", "")), 10, MUTED)
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio.custom_minimum_size = Vector2(0, 0)

	_heading(v, "CODEX")
	var codex := Game.story_codex_entries()
	if codex.is_empty():
		_label(v, "No entries recovered yet. Scan anomalies and signal nodes.", 11, MUTED)
	else:
		for entry in codex:
			var title := _label(v, String(entry.get("title", "")), 11, GOLD)
			title.add_theme_constant_override("outline_size", 0)
			var text := _label(v, String(entry.get("text", "")), 10, MUTED)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size = Vector2(0, 0)


func _story_bar(parent: Node, label_text: String, value: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var label := _label(row, label_text, 10, MUTED)
	label.custom_minimum_size = Vector2(88, 0)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = clampf(value, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	var value_label := _label(row, "%d%%" % int(round(clampf(value, 0.0, 1.0) * 100.0)), 10,
		RED if value > 0.7 else GOLD if value > 0.4 else GREEN)
	value_label.custom_minimum_size = Vector2(46, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _accept_story(contract_id: String) -> void:
	Game.accept_contract(contract_id)


func _choose_story(story_id: String, choice_id: String) -> void:
	Game.story_choose(story_id, choice_id)


func _deliver_station_supply(item_id: String) -> void:
	Game.deliver_station_supply(Game.current_system, item_id, 1)


func starmap_height() -> float:
	## Desktop gets a taller galaxy map; phones keep the compact height.
	return STAR_MAP_HEIGHT * (DESKTOP_MAP_SCALE if not Game.is_mobile() else 1.0)


func _build_starmap_tab(v: VBoxContainer) -> void:
	_build_starmap_header()
	if _starmap_local:
		_build_starmap_local(v)
	else:
		_build_starmap_galaxy(v)


func _build_starmap_header() -> void:
	if _starmap_header == null or not is_instance_valid(_starmap_header):
		return
	for child in _starmap_header.get_children():
		child.queue_free()
	if _starmap_local:
		_section(_starmap_header, "LOCAL SYSTEM", "%s. Stations, planets, asteroid fields and jump points. Scanned rocks carry ore data; no ships are shown." % String(DB.system_data(_local_system()).get("name", _local_system())))
	else:
		_section(_starmap_header, "STAR MAP", "Galaxy seed %d. Discovered systems reveal their name, faction, ores, prices and hazard level. Uncharted systems stay hidden until a jump charts them." % Game.galaxy_seed)
	var map_tabs := HBoxContainer.new()
	map_tabs.add_theme_constant_override("separation", 8)
	_starmap_header.add_child(map_tabs)
	var galaxy_tab := _button(map_tabs, "GALAXY", ACCENT if not _starmap_local else MUTED, 110)
	galaxy_tab.pressed.connect(_set_starmap_local.bind(false))
	var local_tab := _button(map_tabs, "LOCAL SYSTEM", ACCENT if _starmap_local else MUTED, 154)
	local_tab.pressed.connect(_set_starmap_local.bind(true))


func _local_system() -> String:
	if not _starmap_local_system.is_empty() and _starmap_local_system in Game.discovered_systems \
			and not DB.system_data(_starmap_local_system).is_empty():
		return _starmap_local_system
	return Game.current_system


func _is_starmap_page() -> bool:
	return _tab_index >= 0 and _tab_index < _page_categories.size() \
		and String(_page_categories[_tab_index]) == "NAVIGATION"


func _build_starmap_galaxy(v: VBoxContainer) -> void:
	var selected := _starmap_selected
	if selected.is_empty() or DB.system_data(selected).is_empty() \
			or selected not in Game.discovered_systems:
		selected = Game.current_system
	_starmap_selected = selected
	var entries: Array = []
	for sid in DB.system_ids_sorted():
		var id := String(sid)
		var data := DB.system_data(id)
		var gp: Array = data.get("galaxy_pos", [0.0, 0.0])
		var faction := DB.system_faction(id)
		var gate := Game.jump_gate(id)
		entries.append({
			"id": id,
			"name": String(data.get("name", id)),
			"pos": gp,
			"tier": int(data.get("tier", 0)),
			"risk": float(data.get("risk", 0.0)),
			"discovered": id in Game.discovered_systems,
			"current": id == Game.current_system,
			"claimable": Game.can_own_system(id),
			"claims": Game.claim_count(id),
			"outposts": Game.outpost_count(id),
			"generated": bool(data.get("generated", false)),
			"locked": not gate.is_empty(),
			"gate": String(gate.get("name", "")),
			"color": DB.faction_color(faction).to_html(false),
			"signal": Game.pending_signal_count(id),
			"war": Game.war_intensity(id),
		})
	var canvas: Variant = StarMapScript.new()
	canvas.systems = entries
	canvas.selected_id = selected
	canvas.current_id = Game.current_system
	canvas.pins = Game.starmap_pins
	canvas.filters = Game.starmap_filters
	canvas.custom_minimum_size = Vector2(0, 240)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas._zoom = _galaxy_zoom
	canvas._pan = _galaxy_pan
	canvas.system_picked.connect(_pick_starmap)
	canvas.system_opened.connect(_open_starmap_system)
	canvas.view_changed.connect(_on_galaxy_view_changed)
	v.add_child(canvas)
	_galaxy_map = canvas
	_local_map = null
	canvas.call_deferred("_clamp_pan")


func _build_starmap_local(v: VBoxContainer) -> void:
	var sys := _local_system()
	var local_map: Variant = SystemMapScript.new()
	local_map.main = main
	local_map.system_id = sys
	local_map.live_world = sys == Game.current_system
	local_map.custom_minimum_size = Vector2(0, 240)
	local_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	local_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	local_map.selected_key = _local_pick_key
	local_map._zoom = _local_zoom
	local_map._pan = _local_pan
	local_map.entry_picked.connect(_pick_local_entry)
	v.add_child(local_map)
	_local_map = local_map
	_galaxy_map = null
	local_map.call_deferred("_clamp_pan")


func _on_galaxy_view_changed(zoom: float, pan: Vector2) -> void:
	_galaxy_zoom = zoom
	_galaxy_pan = pan


func _open_starmap_system(system_id: String) -> void:
	if system_id.is_empty() or system_id not in Game.discovered_systems:
		return
	_starmap_selected = system_id
	_starmap_local_system = system_id
	_starmap_local = true
	_local_pick_key = ""
	_local_pick = {}
	_local_zoom = 1.0
	_local_pan = Vector2.ZERO
	call_deferred("_rebuild")


func _build_starmap_context_rail() -> void:
	if _starmap_local:
		_build_local_starmap_rail()
	else:
		_build_galaxy_starmap_rail()


func _build_galaxy_starmap_rail() -> void:
	var selected := _starmap_selected
	if selected.is_empty() or DB.system_data(selected).is_empty() \
			or selected not in Game.discovered_systems:
		selected = Game.current_system
	var data := DB.system_data(selected)
	_rail_heading("STAR MAP")
	var title := _label(_sidebar, String(data.get("name", selected)).to_upper(), 12, TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(0, 0)
	_label(_sidebar, "GALAXY SEED %d" % Game.galaxy_seed, 9, MUTED)
	if not (selected in Game.discovered_systems):
		_label(_sidebar, "UNCHARTED CONTACT", 9, Color("#c79cff"))
		return
	var sfid := DB.system_faction(selected)
	_label(_sidebar, "TIER %d  //  RISK %d%%" % [
		int(data.get("tier", 0)), int(float(data.get("risk", 0.0)) * 100.0),
	], 9, MUTED)
	_label(_sidebar, "%s  //  STANDING %d" % [DB.faction_name(sfid), Game.faction_rep(sfid)], 9, DB.faction_color(sfid))
	var desc := _label(_sidebar, String(data.get("description", "")), 9, MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 0)

	_rail_heading("NAVIGATION")
	var is_dest := String(Game.nav_destination.get("system", "")) == selected
	var dest := _button(_sidebar, "CLEAR DESTINATION" if is_dest else "SET DESTINATION",
		GOLD if is_dest else ACCENT, 0)
	dest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dest.tooltip_text = "Toggle this system as your travel destination"
	dest.pressed.connect(_toggle_system_destination.bind(selected))
	if not is_dest and not Game.nav_destination.is_empty():
		var clear := _button(_sidebar, "CLEAR CURRENT DESTINATION", MUTED, 0)
		clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear.pressed.connect(_clear_destination)
	var reason := Game.jump_reason(selected)
	var btn_text := "CURRENT SYSTEM" if selected == Game.current_system else "JUMP"
	if not reason.is_empty() and selected != Game.current_system:
		btn_text = "JUMP LOCKED"
	var jump_btn := _button(_sidebar, btn_text, GREEN if reason.is_empty() else MUTED, 0)
	jump_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jump_btn.disabled = not Game.can_jump(selected)
	jump_btn.tooltip_text = "Jump drive ready" if reason.is_empty() else reason
	jump_btn.pressed.connect(_jump.bind(selected))
	if not reason.is_empty() and selected != Game.current_system:
		var note := _label(_sidebar, reason, 9, RED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(0, 0)
	var gate := Game.jump_gate(selected)
	if not gate.is_empty():
		var gate_text := _label(_sidebar, "TECH GATE  //  %s" % String(gate.get("name", "")), 9, GOLD)
		gate_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gate_text.custom_minimum_size = Vector2(0, 0)
		var gate_btn := _button(_sidebar,
			"OPEN SKILLS" if String(gate.get("kind", "")) == "skill" else "OPEN RESEARCH",
			ACCENT, 0)
		gate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gate_btn.pressed.connect(func():
			if String(gate.get("kind", "")) == "skill":
				_select_page_by_title(Loc.t("tab.skills", "Skills"))
			else:
				_select_page_by_title(Loc.t("tab.research", "Research"))
		)

	_rail_heading("JUMP ROUTE")
	if Game.jump_route_active():
		var route_names := PackedStringArray()
		for i in range(Game.jump_route.size()):
			var route_id := String(Game.jump_route[i])
			var marker := ">" if i == Game.jump_route_index else " "
			route_names.append("%s%d. %s" % [marker, i + 1,
				String(DB.system_data(route_id).get("name", route_id))])
		var route_label := _label(_sidebar, "  ".join(route_names), 9,
			GOLD if Game.autopilot_enabled else MUTED)
		route_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		route_label.custom_minimum_size = Vector2(0, 0)
		_label(_sidebar, "AUTOPILOT %s  //  FLY TO THE PORTAL TO CONTINUE" % [
			"ENGAGED" if Game.autopilot_enabled else "OFF (PRESS P)",
		], 8, GREEN if Game.autopilot_enabled else MUTED)
		var clear_route := _button(_sidebar, "CLEAR JUMP ROUTE", MUTED, 0)
		clear_route.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear_route.pressed.connect(_clear_jump_route)
	else:
		var route_hint := _label(_sidebar, "No waypoints plotted. Add discovered systems and engage autopilot to fly the route.", 9, MUTED)
		route_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		route_hint.custom_minimum_size = Vector2(0, 0)
	var add_route := _button(_sidebar, "ADD TO JUMP ROUTE", ACCENT, 0)
	add_route.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_route.disabled = selected == Game.current_system or selected not in Game.discovered_systems
	add_route.tooltip_text = "Queue this system as the next autopilot waypoint." if not add_route.disabled else "Discover this system before adding it to a route."
	add_route.pressed.connect(_add_jump_route.bind(selected))

	_rail_heading("SYSTEM")
	var ore_names := PackedStringArray()
	for ore in DB.ore_ids_in_system(selected):
		ore_names.append(DB.item_name(String(ore)))
	var ores := _label(_sidebar, "ORES  //  %s" % "  ".join(ore_names), 9, TEXT)
	ores.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ores.custom_minimum_size = Vector2(0, 0)
	var belt_names := PackedStringArray()
	for belt in data.get("belts", []):
		belt_names.append(String(belt.get("name", "Asteroid Belt")))
	var belts := _label(_sidebar, "BELTS  //  %s" % "  //  ".join(belt_names), 9, MUTED)
	belts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	belts.custom_minimum_size = Vector2(0, 0)
	_label(_sidebar, "JUMP %d cr  //  FACTORY %d / %d  //  CLAIMS %d" % [
		int(Game.jump_cost_to(selected)), Game.outpost_count(selected), Game.outpost_limit(), Game.claim_count(selected),
	], 9, GOLD)
	var sys_events := Game.active_events_for(selected)
	if not sys_events.is_empty():
		var event_names := PackedStringArray()
		for e in sys_events:
			event_names.append("%s (%s)" % [
				String(e.get("name", "")), Game.format_time(float(e.get("remaining", 0.0))),
			])
		var events := _label(_sidebar, "EVENTS  //  %s" % "   //   ".join(event_names), 9, Color("#c79cff"))
		events.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		events.custom_minimum_size = Vector2(0, 0)

	_build_starmap_rail_claims(selected, data)
	_build_starmap_rail_factory(selected)
	_build_starmap_rail_outpost(selected)


func _build_starmap_rail_outpost(system_id: String) -> void:
	_rail_heading("NPC OUTPOST")
	var project := Game.npc_project_for(system_id)
	if project.is_empty():
		if Game.npc_project_available(system_id):
			var hint := _label(_sidebar, "Fly to a large asteroid and establish a mining outpost.", 9, MUTED)
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.custom_minimum_size = Vector2(0, 0)
		else:
			_label(_sidebar, "NO PROJECT", 9, MUTED)
		return
	if bool(project.get("built", false)):
		_label(_sidebar, "ONLINE  //  %s SUPPLY" % DB.item_name(String(project.get("ore", ""))).to_upper(), 9, GREEN)
		var line := _label(_sidebar, "Ore prices softened. Nearby stations restocked.", 9, MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(0, 0)
		return
	_label(_sidebar, String(project.get("site_name", "")).to_upper(), 10, TEXT)
	_label(_sidebar, "%d / %d DELIVERIES" % [
		int(project.get("delivered", 0)), int(project.get("goal", 0)),
	], 9, MUTED)
	var item := String(project.get("item", ""))
	var need := maxi(1, int(project.get("amount", 1)))
	_label(_sidebar, "REQUEST  //  %s  %d / %d" % [
		DB.item_name(item).to_upper(), mini(Game.item_count(item), need), need,
	], 9, GOLD)


func _build_starmap_rail_claims(system_id: String, data: Dictionary) -> void:
	_rail_heading("CLAIMS")
	if not Game.can_own_system(system_id):
		_label(_sidebar, "COMMUNAL SPACE  //  NO CLAIMS", 9, MUTED)
		return
	for site in data.get("large_asteroids", []):
		var site_id := String(site.get("id", ""))
		var st := Game.platform_state_for(system_id, site_id)
		var claimed := Game.is_asteroid_claimed(system_id, site_id)
		var site_name := _label(_sidebar, String(site.get("name", site_id)).to_upper(), 10, TEXT)
		site_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		site_name.custom_minimum_size = Vector2(0, 0)
		_label(_sidebar, "%s  //  %s + %s" % [
			"CLAIMED" if claimed else "UNCLAIMED",
			DB.item_name(String(st.get("ore", site.get("ore", "")))),
			DB.item_name(String(st.get("secondary", site.get("secondary", "")))),
		], 9, GREEN if claimed else MUTED)
		var claim_reason := Game.asteroid_claim_reason(system_id, site_id)
		var claim := _cost_button(_sidebar,
			"CLAIMED" if claimed else "CLAIM  //  %d cr" % Game.asteroid_claim_cost(system_id, site_id),
			GREEN if claimed else ACCENT, 0, Game.asteroid_claim_cost(system_id, site_id))
		claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		claim.disabled = claimed or not claim_reason.is_empty()
		claim.tooltip_text = claim_reason if not claim_reason.is_empty() else "Exclusive mining and platform rights."
		claim.pressed.connect(_claim_asteroid.bind(system_id, site_id))


func _build_starmap_rail_factory(system_id: String) -> void:
	_rail_heading("FACTORY")
	if Game.outpost_count(system_id) <= 0:
		_label(_sidebar, "NO PLAYER FACTORY", 9, MUTED)
		return
	_label(_sidebar, "OUTPOST TIER %d  //  SLOTS %d / %d" % [
		Game.outpost_level(system_id), Game.outpost_count(system_id), Game.outpost_limit(),
	], 9, GREEN)
	var summary := Game.factory_summary(system_id)
	_label(_sidebar, "%s  //  MODULES %d  //  POWER %.0f/%.0f" % [
		String(summary["status"]), int(summary["modules"]),
		float(summary["power_produced"]), float(summary["power_used"]),
	], 9, MUTED)


func _build_local_starmap_rail() -> void:
	var sys := _local_system()
	var data := DB.system_data(sys)
	_rail_heading("LOCAL SYSTEM")
	var title := _label(_sidebar, String(data.get("name", sys)).to_upper(), 12, TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(0, 0)
	_label(_sidebar, "%s  //  %s" % [
		"SURVEY VIEW" if sys == Game.current_system else "REMOTE SURVEY  //  JUMP TO DOCK",
		Game.VERSION,
	], 9, MUTED)
	var entries: Array = []
	if _local_map != null and is_instance_valid(_local_map):
		entries = _local_map.entries()
	_rail_heading("CONTENTS")
	var groups := [
		["PLANETS", "planet"],
		["STATIONS", "station"],
		["JUMP POINTS", "jump"],
	]
	for group in groups:
		var names := PackedStringArray()
		for entry in entries:
			var kind := String(entry.get("kind", ""))
			var wanted := String(group[1])
			if kind != wanted:
				continue
			names.append(String(entry.get("name", "")))
		var line := _label(_sidebar, "%s  //  %s" % [
			String(group[0]),
			"  ·  ".join(names) if not names.is_empty() else "none",
		], 9, MUTED if names.is_empty() else TEXT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(0, 0)

	_build_starmap_rail_colonies(sys, data)

	_rail_heading("SELECTION")
	var picked: Dictionary = {}
	for entry in entries:
		if String(entry.get("key", "")) == _local_pick_key:
			picked = entry
	if picked.is_empty():
		var hint := _label(_sidebar, "Tap a station, asteroid or jump point to inspect it.", 9, MUTED)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(0, 0)
		return
	var kind := String(picked.get("kind", ""))
	var picked_title := _label(_sidebar, String(picked.get("name", "")).to_upper(), 11, GOLD)
	picked_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picked_title.custom_minimum_size = Vector2(0, 0)
	_label(_sidebar, kind.replace("_", " ").to_upper(), 9, MUTED)
	var detail := ""
	if kind == "station":
		detail = "TIER %s  //  DOCK HERE WITH F" % String(picked.get("tier", "hub")).to_upper()
	elif kind == "large_asteroid" or kind == "asteroid":
		detail = _asteroid_detail(picked)
	elif kind == "jump":
		detail = "JUMP POINT  //  %s" % ("UNLOCKED" if bool(picked.get("unlocked", true)) else "TECH LOCKED")
	elif kind == "planet":
		detail = "PLANET"
	else:
		detail = "STAR"
	if not detail.is_empty():
		var detail_label := _label(_sidebar, detail, 9, MUTED)
		detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_label.custom_minimum_size = Vector2(0, 0)

	if sys != Game.current_system:
		var sys_dest := String(Game.nav_destination.get("system", "")) == sys
		var set_sys := _button(_sidebar,
			"CLEAR SYSTEM DESTINATION" if sys_dest else "SET SYSTEM DESTINATION",
			GOLD if sys_dest else ACCENT, 0)
		set_sys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		set_sys.pressed.connect(_toggle_system_destination.bind(sys))
		return
	if kind != "station" and kind != "large_asteroid" and kind != "asteroid":
		return
	var is_dest := String(Game.nav_destination.get("id", "")) == String(picked.get("key", ""))
	var dest := _button(_sidebar,
		"CLEAR DESTINATION" if is_dest else "SET DESTINATION",
		GOLD if is_dest else ACCENT, 0)
	dest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dest.pressed.connect(_toggle_local_destination.bind(picked))
	if not is_dest and not Game.nav_destination.is_empty():
		var clear := _button(_sidebar, "CLEAR CURRENT DESTINATION", MUTED, 0)
		clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clear.pressed.connect(_clear_destination)


func _build_starmap_rail_colonies(system_id: String, data: Dictionary) -> void:
	_rail_heading("PLANETARY COLONIES")
	var planets: Array = data.get("planets", [])
	if planets.is_empty():
		_label(_sidebar, "NO COLONY SITES", 9, MUTED)
		return
	var summary := Game.colony_summary(system_id)
	_label(_sidebar, "%d COLONIES  //  %d LEVELS  //  %d SHIPPED" % [
		int(summary.get("count", 0)), int(summary.get("levels", 0)), int(summary.get("delivered", 0)),
	], 9, MUTED)
	for planet in planets:
		var planet_name := String(planet.get("name", ""))
		if planet_name.is_empty():
			continue
		var level := Game.colony_level(system_id, planet_name)
		var ore := Game.colony_ore(system_id, planet_name)
		var title := _label(_sidebar, "%s  //  %s" % [
			planet_name.to_upper(), DB.item_name(ore).to_upper(),
		], 9, TEXT if level > 0 else MUTED)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(0, 0)
		if level <= 0:
			var build_cost := Game.colony_build_cost(system_id, planet_name)
			var build_materials := Game.colony_build_materials(system_id, planet_name)
			_label(_sidebar, "BUILD  //  %s" % _colony_material_text(build_materials), 8, MUTED)
			var reason := Game.colony_reason(system_id, planet_name)
			var btn := _cost_button(_sidebar, "FOUND COLONY  //  %d cr" % build_cost,
				ACCENT, 0, build_cost)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.disabled = not reason.is_empty()
			btn.tooltip_text = reason if not reason.is_empty() else "Establish a surface extraction colony."
			btn.pressed.connect(_found_colony.bind(system_id, planet_name))
		else:
			_label(_sidebar, "LEVEL %d  //  +%d %s / %ds" % [
				level, level, DB.item_name(ore), int(Game.COLONY_CYCLE),
			], 9, GREEN)
			if level < Game.COLONY_MAX_LEVEL:
				var upgrade_cost := Game.colony_upgrade_cost(system_id, planet_name)
				var upgrade_materials := Game.colony_upgrade_materials(system_id, planet_name)
				_label(_sidebar, "UPGRADE  //  %s" % _colony_material_text(upgrade_materials), 8, MUTED)
				var reason := Game.colony_reason(system_id, planet_name, true)
				var btn := _cost_button(_sidebar, "UPGRADE COLONY  //  %d cr" % upgrade_cost,
					ACCENT, 0, upgrade_cost)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.disabled = not reason.is_empty()
				btn.tooltip_text = reason if not reason.is_empty() else "Increase colony output."
				btn.pressed.connect(_upgrade_colony.bind(system_id, planet_name))
			else:
				_label(_sidebar, "MAXIMUM COLONY TIER", 9, GOLD)


func _colony_material_text(materials: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in materials:
		parts.append("%s x%d" % [DB.item_name(String(id)), int(materials[id])])
	return "   ".join(parts)


func _asteroid_detail(entry: Dictionary) -> String:
	if not bool(entry.get("scanned", true)):
		return "UNSCANNED  //  SCAN WITH R TO REVEAL ITS ORE"
	var ores := PackedStringArray()
	for patch in entry.get("patches", []):
		ores.append("%s %d" % [DB.item_name(String(patch.get("ore", ""))),
			int(round(float(patch.get("amount", 0.0))))])
	if ores.is_empty() and not String(entry.get("ore", "")).is_empty():
		ores.append(DB.item_name(String(entry.get("ore", ""))))
	return "ORE: %s  //  SCANNED" % (
		"  ".join(ores) if not ores.is_empty() else "NO ORE PATCHES")


func _pick_local_entry(entry: Dictionary) -> void:
	_local_pick_key = String(entry.get("key", ""))
	_local_pick = entry
	call_deferred("_rebuild")


func _set_local_destination(entry: Dictionary) -> void:
	var raw_pos = entry.get("pos", Vector2.ZERO)
	var pos := Vector2.ZERO
	if raw_pos is Vector2:
		pos = raw_pos
	elif raw_pos is Array and raw_pos.size() >= 2:
		pos = Vector2(float(raw_pos[0]), float(raw_pos[1]))
	Game.set_nav_destination(Game.current_system, String(entry.get("kind", "poi")),
		String(entry.get("key", "")), String(entry.get("name", "")), pos)
	call_deferred("_rebuild")


func _toggle_local_destination(entry: Dictionary) -> void:
	var key := String(entry.get("key", ""))
	if String(Game.nav_destination.get("id", "")) == key:
		_clear_destination()
	else:
		_set_local_destination(entry)


func _clear_destination() -> void:
	Game.clear_nav_destination()
	call_deferred("_rebuild")


func _set_system_destination(system_id: String) -> void:
	Game.set_nav_destination(system_id, "system", system_id,
		String(DB.system_data(system_id).get("name", system_id)))
	call_deferred("_rebuild")


func _toggle_system_destination(system_id: String) -> void:
	if String(Game.nav_destination.get("system", "")) == system_id:
		_clear_destination()
	else:
		_set_system_destination(system_id)


func _add_jump_route(system_id: String) -> void:
	if Game.add_jump_route(system_id):
		Game.toast.emit("Waypoint added: %s" % String(DB.system_data(system_id).get("name", system_id)),
			Color("#4fd1ff"))
	call_deferred("_rebuild")


func _clear_jump_route() -> void:
	Game.clear_jump_route()
	call_deferred("_rebuild")


func _pick_starmap(system_id: String) -> void:
	_starmap_selected = system_id
	call_deferred("_rebuild")


func _set_starmap_local(value: bool) -> void:
	if _starmap_local == value:
		return
	_starmap_local = value
	if value:
		_starmap_local_system = ""
		_local_pick_key = ""
		_local_pick = {}
		_local_zoom = 1.0
		_local_pan = Vector2.ZERO
	call_deferred("_rebuild")


func _claim_asteroid(system_id: String, site_id: String) -> void:
	Game.claim_asteroid(system_id, site_id)
	call_deferred("_rebuild")


func _found_colony(system_id: String, planet_name: String) -> void:
	Game.build_colony(system_id, planet_name)
	call_deferred("_rebuild")


func _upgrade_colony(system_id: String, planet_name: String) -> void:
	Game.upgrade_colony(system_id, planet_name)
	call_deferred("_rebuild")


# ------------------------------------------------------------------ new tabs

func _build_outfitting_tab(v: VBoxContainer) -> void:
	_section(v, "SHIP OUTFITTING", "Modules slot into weapon, shield, engine and utility mounts. Guns, missiles, plasma and drones scale by mount size; every fitted module changes your live stats.")
	_label(v, "WEAPON %s   DAMAGE %.1f   RANGE %d   SHIELD %d   CARGO %d   SPEED x%.2f   SALVAGE x%.2f" % [
		Game.weapon_class_label(), Game.weapon_damage(), int(Game.weapon_range()), int(Game.shield_max),
		Game.cargo_capacity, Game.engine_multiplier(), Game.salvage_multiplier(),
	], 13, GREEN)
	_label(v, "FIRE INTERVAL %.2fs   SALVO %d   SPLASH %.0f   DRONES %d combat / %d mining" % [
		Game.fire_interval(), Game.weapon_salvo(), Game.weapon_splash(),
		Game.combat_drone_count(), Game.mining_drone_count(),
	], 12, MUTED)
	var auto_btn := _button(v, "AUTOPILOT  %s" % ("ON" if Game.autopilot_enabled else "OFF"), ACCENT, 200)
	auto_btn.disabled = not Game.autopilot_available()
	auto_btn.pressed.connect(Game.toggle_autopilot)

	if not _module_preview.is_empty():
		_build_module_preview(v)

	for slot in ["weapon", "shield", "engine", "utility"]:
		_heading(v, "%s SLOTS  %d / %d" % [slot.to_upper(), Game.slot_used(slot), Game.slot_capacity(slot)])
		var fitted: Array = Game.loadout.get(slot, [])
		if fitted.is_empty():
			_label(v, "  Empty.", 12, MUTED)
		for mid in fitted:
			var data := DB.module_data(String(mid))
			var row := _market_row(v, String(data.get("name", mid)), _effects_text(data.get("effects", {})), 0)
			var off := _button(row, "REMOVE", MUTED, 100)
			off.pressed.connect(_unequip_module.bind(String(mid)))

	_heading(v, "AVAILABLE MODULES")
	for id in DB.module_ids():
		var mid := String(id)
		var data := DB.module_data(mid)
		var cls := String(data.get("weapon_class", ""))
		var card := _card(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		card.add_child(h)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		var title := "%s   //   %s %s   //   %d cr" % [
			String(data.get("name", mid)), String(data.get("slot", "utility")).to_upper(),
			String(data.get("size", "s")).to_upper(), Game.module_cost(mid),
		]
		if not cls.is_empty():
			title += "   //   %s" % String(Game.WEAPON_CLASS_LABELS.get(cls, cls.capitalize()))
		_label(left, title, 16, TEXT)
		_label(left, _effects_text(data.get("effects", {})), 12, GREEN)
		var d := _label(left, String(data.get("desc", "")), 12, MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(0, 0)
		if data.has("ore_value"):
			_label(left, "ORE VALUE  //  %s" % _ore_value_text(data.get("ore_value", {})), 11, GOLD)
		_label(left, "Requires: %s   //   fitted %d   stored %d" % [
			_gate_text(data.get("requires", [])), Game.module_equipped_count(mid), Game.stored_module_count(mid),
		], 11, GREEN if Game.module_requirements_met(mid) else MUTED)

		var right := VBoxContainer.new()
		right.add_theme_constant_override("separation", 4)
		h.add_child(right)
		var prev := _button(right, "HIDE PREVIEW" if _module_preview == mid else "PREVIEW", MUTED, 128)
		prev.pressed.connect(_preview_module.bind(mid))
		if Game.stored_module_count(mid) > 0:
			var fit := _button(right, "FIT STORED", ACCENT, 128)
			fit.pressed.connect(_equip_stored.bind(mid))
		var buy := _cost_button(right, "BUY & FIT", GREEN, 128, Game.module_cost(mid))
		buy.disabled = not Game.can_acquire_module(mid)
		buy.pressed.connect(_acquire_module.bind(mid))


func _build_module_preview(v: VBoxContainer) -> void:
	var data := DB.module_data(_module_preview)
	if data.is_empty():
		_module_preview = ""
		return
	_heading(v, "MODULE PREVIEW  //  %s" % String(data.get("name", _module_preview)).to_upper())
	var card := _card(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	card.add_child(top)
	var title := _label(top, "BEFORE  ->  AFTER FITTING", 12, MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := _button(top, "CLEAR", MUTED, 96)
	clear.pressed.connect(_clear_module_preview)
	var rows := Game.module_preview(_module_preview)
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		card.add_child(line)
		var name_label := _label(line, String(row.get("label", "")), 12, TEXT)
		name_label.custom_minimum_size = Vector2(140, 0)
		var values := _label(line, "%s  ->  %s" % [row.get("before", ""), row.get("after", "")], 13, TEXT)
		values.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tone := int(row.get("tone", 0))
		var delta := String(row.get("delta", ""))
		if tone > 0:
			_label(line, "%s   BENEFIT" % delta, 11, GREEN)
		elif tone < 0:
			_label(line, "%s   DRAWBACK" % delta, 11, RED)
		else:
			_label(line, "no change" if delta.is_empty() else delta, 11, MUTED)
	_label(card, "Green rows improve the ship; red rows are the trade-off. Values assume the module is added on top of the current fit.", 11, MUTED)


func _preview_module(id: String) -> void:
	_module_preview = "" if _module_preview == id else id
	call_deferred("_rebuild")


func _clear_module_preview() -> void:
	_module_preview = ""
	call_deferred("_rebuild")


func _preview_factory_summary(state: Dictionary) -> Dictionary:
	var cells: Dictionary = state.get("cells", {})
	var belts: Dictionary = state.get("belts", {})
	var modules := 0
	var processors := 0
	var power_produced := 0.0
	var power_used := 0.0
	var defense := 0.0
	var storage := 0
	var buffer: Dictionary = {}
	for key in cells.keys():
		var data := DB.factory_module_data(String(cells[key]))
		var category := String(data.get("category", ""))
		if category == "belt":
			continue
		modules += 1
		if category == "processor":
			processors += 1
		if category == "power":
			power_produced += float(data.get("power", 0))
		else:
			power_used += float(data.get("power", 0))
		if category == "defense":
			defense += float(data.get("defense", 0))
		storage += int(data.get("storage", 0))
		var buf: Dictionary = state.get("buffers", {}).get(key, {})
		for id in buf.get("in", {}):
			buffer[String(id)] = int(buffer.get(String(id), 0)) + int(buf["in"][id])
		for id in buf.get("out", {}):
			buffer[String(id)] = int(buffer.get(String(id), 0)) + int(buf["out"][id])
	return {
		"modules": modules,
		"processors": processors,
		"ports": 0,
		"inputs": 0,
		"outputs": 0,
		"belts": belts.size(),
		"defense": defense,
		"storage": storage,
		"power_produced": power_produced,
		"power_used": power_used,
		"power_factor": 1.0,
		"ops": 0,
		"ops_per_min": 0,
		"health": 100.0,
		"sold": 0,
		"shipped": 0,
		"buffer": buffer,
		"status": "NPC EXAMPLE // VIEW ONLY",
		"cols": int(state.get("cols", 16)),
		"rows": int(state.get("rows", 9)),
		"damaged": 0,
		"repair_cost": 0,
		"raid_timer": 0.0,
		"raid_wave": 0,
		"raids_repelled": 0,
		"last_raid": "",
	}


func _build_factory_floor_tab(v: VBoxContainer) -> void:
	var readonly := _is_factory_readonly()
	var preview_state: Dictionary = Game.hub_factory_preview() if readonly else {}
	var summary := _preview_factory_summary(preview_state) if readonly else Game.factory_summary()
	var status_color := GOLD if readonly else GREEN
	if not readonly:
		if String(summary["status"]) == "POWER SHORTAGE" or String(summary["status"]) == "PORTS MISSING" or String(summary["status"]) == "RAID DAMAGE":
			status_color = RED
		elif String(summary["status"]) == "IDLE":
			status_color = GOLD

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	root.custom_minimum_size = Vector2(0, 820)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(root)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 7)
	root.add_child(left)

	var right_panel := PanelContainer.new()
	var right_sb := StyleBoxFlat.new()
	right_sb.bg_color = Color(0.03, 0.06, 0.10, 0.96)
	right_sb.border_color = Color(0.18, 0.32, 0.45, 0.55)
	right_sb.set_border_width_all(1)
	right_sb.set_corner_radius_all(7)
	right_sb.content_margin_left = 8
	right_sb.content_margin_right = 8
	right_sb.content_margin_top = 8
	right_sb.content_margin_bottom = 8
	right_panel.add_theme_stylebox_override("panel", right_sb)
	right_panel.custom_minimum_size = Vector2(286, 0)
	root.add_child(right_panel)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right_panel.add_child(right)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	left.add_child(top_row)
	_label(top_row, "NPC FACTORY FLOOR" if readonly else "FACTORY FLOOR", 20, ACCENT)
	if readonly:
		_label(top_row, "VIEW ONLY", 11, GOLD)
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(top_spacer)
	var return_btn := _button(top_row, "◀  BACK TO STATION", GOLD, 224)
	return_btn.add_theme_font_size_override("font_size", 15)
	return_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	return_btn.tooltip_text = "Return to the station overview"
	var back_sb := StyleBoxFlat.new()
	back_sb.bg_color = Color(0.13, 0.21, 0.29, 0.98)
	back_sb.border_color = GOLD
	back_sb.set_border_width_all(1)
	back_sb.set_corner_radius_all(5)
	back_sb.content_margin_left = 12
	back_sb.content_margin_right = 12
	return_btn.add_theme_stylebox_override("normal", back_sb)
	var back_hover: StyleBoxFlat = back_sb.duplicate()
	back_hover.bg_color = Color(0.19, 0.34, 0.44, 0.98)
	back_hover.border_color = ACCENT
	return_btn.add_theme_stylebox_override("hover", back_hover)
	return_btn.add_theme_stylebox_override("pressed", back_hover)
	return_btn.add_theme_stylebox_override("focus", back_hover)
	return_btn.pressed.connect(func(): _select_page_by_title(Loc.t("tab.refine", "Refine")))
	_factory_stats_label = _label(left, "POWER %.0f / %.0f   //   DEFENSE %.0f   //   MODULES %d   //   BELTS %d   //   SIZE %dx%d   //   %s" % [
		float(summary["power_produced"]), float(summary["power_used"]), float(summary["defense"]),
		int(summary["modules"]), int(summary["belts"]), int(summary["cols"]), int(summary["rows"]),
		String(summary["status"]),
	], 13, status_color)
	_factory_ops_label = _label(left, "OPS %d (%d/min)   //   HEALTH %.0f%%   //   SOLD %d cr   //   SHIPPED %d   //   STORAGE +%d   //   DAMAGED %d" % [
		int(summary["ops"]), int(summary.get("ops_per_min", 0)), float(summary.get("health", 100.0)),
		int(summary["sold"]), int(summary["shipped"]), int(summary["storage"]), int(summary["damaged"]),
	], 11, GOLD)

	var view_row := HBoxContainer.new()
	view_row.add_theme_constant_override("separation", 8)
	left.add_child(view_row)
	var toggle := _button(view_row, "2D GRID" if _factory_iso else "3D ISO", ACCENT, 110)
	toggle.pressed.connect(_toggle_factory_view)
	_label(view_row, "3D: wheel zoom / middle-drag orbit. 2D: gamepad cursor. View only: inspect the example layout.", 10, MUTED)

	var iso = null
	if _factory_iso:
		var iso_script: Script = FactoryIsoViewScript
		iso = iso_script.new() if iso_script.can_instantiate() else null
	if iso != null:
		iso.main = main
		iso.station_ui = self
		iso.system_id = Game.current_system
		iso.preview_state = preview_state
		iso.view_only = readonly
		iso.custom_minimum_size = Vector2(640, 480)
		iso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		iso.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_factory_iso_view = iso
		_factory_grid = null
		left.add_child(iso)
	else:
		_factory_iso = false
		var grid_script: Script = FactoryGridScript
		var grid = grid_script.new() if grid_script.can_instantiate() else null
		if grid != null:
			grid.main = main
			grid.station_ui = self
			grid.system_id = Game.current_system
			grid.preview_state = preview_state
			grid.view_only = readonly
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_factory_grid = grid
			_factory_iso_view = null
			left.add_child(grid)
		else:
			_label(left, "FACTORY VIEW UNAVAILABLE  //  Reopen the station to reload the view.", 12, RED)

	if not readonly and _factory_selected_cell.x >= 0:
		_build_machine_config(left)

	if readonly:
		_factory_buttons.clear()
		_build_view_only_factory_panel(right, preview_state, summary)
		return

	# Build list on the right.
	var title := _label(right, "BUILD", 14, GOLD)
	title.add_theme_constant_override("outline_size", 0)
	var palette_scroll := DragScrollScript.new()
	palette_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(palette_scroll)
	var palette := VBoxContainer.new()
	palette.add_theme_constant_override("separation", 5)
	palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	palette_scroll.add_child(palette)
	_factory_buttons.clear()
	if Game.factory_starter_locked() and _factory_tool not in ["delivery_point", "remove", "configure"]:
		_factory_tool = "delivery_point"
	for id in DB.factory_module_ids():
		var mid := String(id)
		var data := DB.factory_module_data(mid)
		var text := "%s  //  %s" % [String(data.get("name", mid)), "FREE" if int(data.get("cost", 0)) == 0 else "%d cr" % int(data.get("cost", 0))]
		var btn := _cost_button(palette, text, ACCENT if _factory_tool == mid else TEXT, 254, int(data.get("cost", 0)))
		var locked := Game.factory_starter_locked() and mid != "delivery_point"
		btn.disabled = locked
		btn.tooltip_text = "Place the free Delivery Point first." if locked else "%s\nMaterials: %s" % [
			String(data.get("desc", "")), _materials_text(data.get("materials", {})),
		]
		btn.pressed.connect(_select_factory_tool.bind(mid))
		_factory_buttons[mid] = btn
	var configure_btn := _button(palette, "CONFIGURE MACHINE", ACCENT if _factory_tool == "configure" else MUTED, 254)
	configure_btn.pressed.connect(_select_factory_tool.bind("configure"))
	_factory_buttons["configure"] = configure_btn
	var remove_btn := _button(palette, "DISMANTLE", RED, 254)
	remove_btn.pressed.connect(_select_factory_tool.bind("remove"))
	_factory_buttons["remove"] = remove_btn
	var focus_btn := _button(palette, "FOCUS GRID  //  GAMEPAD", ACCENT, 254)
	focus_btn.pressed.connect(func():
		if _factory_grid != null and is_instance_valid(_factory_grid):
			_factory_grid.grab_focus()
	)

	var admin := VBoxContainer.new()
	admin.add_theme_constant_override("separation", 4)
	right.add_child(admin)
	_heading(admin, "FLOOR EXPANSION")
	var next_cols := mini(Game.FACTORY_MAX_COLS, int(summary["cols"]) + 4)
	var next_rows := mini(Game.FACTORY_MAX_ROWS, int(summary["rows"]) + 2)
	_factory_expansion_label = _label(admin, "CURRENT %dx%d  //  NEXT %dx%d  //  %d cr  //  %s" % [
		int(summary["cols"]), int(summary["rows"]), next_cols, next_rows,
		Game.factory_expansion_cost(), _materials_text(Game.factory_expansion_materials()),
	], 10, GOLD)
	var expand_reason := Game.factory_expansion_reason()
	var expand_btn := _cost_button(admin, "EXPAND FLOOR", GREEN, 254, Game.factory_expansion_cost())
	expand_btn.disabled = not expand_reason.is_empty()
	expand_btn.tooltip_text = expand_reason
	expand_btn.pressed.connect(_expand_factory)

	_heading(admin, "RAID STATUS")
	_factory_raid_label = _label(admin, _factory_raid_text(summary), 10, RED if int(summary["damaged"]) > 0 else MUTED)
	if int(summary["damaged"]) > 0:
		var repair_btn := _cost_button(admin, "REPAIR ALL  //  %d cr" % int(summary["repair_cost"]), GREEN, 254, int(summary["repair_cost"]))
		repair_btn.disabled = Game.credits < int(summary["repair_cost"])
		repair_btn.pressed.connect(_repair_factory)

	_heading(admin, "OUTPOST TIER")
	if Game.outposts_by_system.has(Game.current_system):
		_label(admin, "TIER %d / 3  //  +180 STORAGE + DEFENSE" % Game.outpost_level(), 10, GOLD)
		var outpost_reason := Game.outpost_upgrade_reason()
		var outpost_btn := _cost_button(admin, "UPGRADE OUTPOST  //  %d cr" % Game.outpost_upgrade_cost(), GREEN, 254, Game.outpost_upgrade_cost())
		outpost_btn.disabled = not outpost_reason.is_empty()
		outpost_btn.tooltip_text = outpost_reason
		outpost_btn.pressed.connect(_upgrade_outpost)
	else:
		_label(admin, "No outpost here.", 10, MUTED)

	_heading(admin, "BUFFERS")
	_factory_buffer_box = VBoxContainer.new()
	_factory_buffer_box.add_theme_constant_override("separation", 1)
	admin.add_child(_factory_buffer_box)
	_fill_factory_buffer(summary["buffer"])


func _build_view_only_factory_panel(right: VBoxContainer, state: Dictionary, summary: Dictionary) -> void:
	_label(right, "NPC EXAMPLE FLOOR", 14, GOLD)
	var note := _label(right, "Communal station factory. Inspect the layout, belts and buffers, then build your own floor at a player-owned outpost.", 10, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(254, 0)
	_heading(right, "LAYOUT")
	var counts: Dictionary = {}
	for key in state.get("cells", {}).keys():
		var mid := String(state["cells"][key])
		counts[mid] = int(counts.get(mid, 0)) + 1
	for id in DB.factory_module_ids():
		var mid := String(id)
		if int(counts.get(mid, 0)) <= 0:
			continue
		var data := DB.factory_module_data(mid)
		_label(right, "%s x%d" % [String(data.get("name", mid)), int(counts[mid])], 10, TEXT)
	_heading(right, "BUFFERS")
	_factory_buffer_box = VBoxContainer.new()
	_factory_buffer_box.add_theme_constant_override("separation", 1)
	right.add_child(_factory_buffer_box)
	_fill_factory_buffer(summary["buffer"])
	_heading(right, "PLAYER OWNERSHIP")
	var own := _label(right, "Factory construction, expansion and upgrades are disabled here. Only player outposts can be edited.", 10, GOLD)
	own.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	own.custom_minimum_size = Vector2(254, 0)


func _build_machine_config(v: VBoxContainer) -> void:
	var at := _factory_selected_cell
	var type := Game.factory_module_at(Game.current_system, at.x, at.y)
	var data := DB.factory_module_data(type)
	if String(data.get("category", "")) != "processor":
		_label(v, "MACHINE CONFIG: select a refinery or fabricator cell.", 11, MUTED)
		return
	_heading(v, "MACHINE CONFIG  //  CELL %d,%d" % [at.x, at.y])
	var recipe := Game.factory_recipe_at(Game.current_system, at.x, at.y)
	var buf := Game.factory_building_buffer(Game.current_system, Game.factory_key(at.x, at.y))
	_factory_machine_label = _label(v, "%s   //   %s   //   IN %d   //   OUT %d" % [
		String(data.get("name", type)), "AUTO" if recipe.is_empty() else String(DB.recipe_by_id(recipe).get("name", recipe)),
		_factory_dict_total(buf.get("in", {})), _factory_dict_total(buf.get("out", {})),
	], 12, ACCENT)
	_factory_recipe_option = OptionButton.new()
	_factory_recipe_option.add_theme_font_size_override("font_size", 13)
	_factory_recipe_option.custom_minimum_size = Vector2(420, 34)
	_factory_recipe_option.add_item("AUTO  //  choose any available recipe", 0)
	_factory_recipe_option.set_item_metadata(0, "auto")
	var index := 0
	var select_index := 0
	for r in Game.factory_recipes_for(Game.current_system, at.x, at.y):
		index += 1
		var rid := String(r.get("id", ""))
		_factory_recipe_option.add_item("%s  //  %s" % [String(r.get("name", rid)), String(r.get("process", ""))], index)
		_factory_recipe_option.set_item_metadata(index, rid)
		if rid == recipe:
			select_index = index
	_factory_recipe_option.select(select_index)
	_factory_recipe_option.item_selected.connect(_set_factory_recipe_from_option)
	v.add_child(_factory_recipe_option)
	_label(v, "AUTO picks the first available unlocked recipe from this machine's input buffer. Manual recipes stay selected until changed.", 10, MUTED)


func _factory_dict_total(d: Dictionary) -> int:
	var total := 0
	for key in d:
		total += int(d[key])
	return total


func _factory_raid_text(summary: Dictionary) -> String:
	if int(summary["modules"]) <= 0:
		return "No active factory modules. Raids only target working floors."
	return "NEXT RAID IN %s   //   WAVE %d   //   REPELLED %d   //   LAST: %s" % [
		Game.format_time(float(summary["raid_timer"])), int(summary["raid_wave"]),
		int(summary["raids_repelled"]), String(summary["last_raid"]) if not String(summary["last_raid"]).is_empty() else "none",
	]


func _toggle_factory_view() -> void:
	_factory_iso = not _factory_iso
	call_deferred("_rebuild")


func _select_factory_tool(tool: String) -> void:
	if _is_factory_readonly():
		return
	_factory_tool = tool
	for id in _factory_buttons:
		var btn = _factory_buttons[id]
		if not is_instance_valid(btn):
			continue
		var is_selected := String(id) == tool
		var color := ACCENT if is_selected else (RED if String(id) == "remove" else TEXT)
		btn.add_theme_color_override("font_color", color)
		btn.modulate = Color(1.15, 1.15, 1.15) if is_selected else Color.WHITE
	if _factory_grid != null and is_instance_valid(_factory_grid):
		_factory_grid.queue_redraw()


func _select_factory_cell(at: Vector2i) -> void:
	_factory_selected_cell = at
	_factory_tool = "configure"
	call_deferred("_rebuild")


func _set_factory_recipe_from_option(index: int) -> void:
	if _factory_recipe_option == null or not is_instance_valid(_factory_recipe_option):
		return
	var rid := String(_factory_recipe_option.get_item_metadata(index))
	if Game.set_factory_recipe(Game.current_system, _factory_selected_cell.x, _factory_selected_cell.y, rid):
		call_deferred("_rebuild")


func _expand_factory() -> void:
	if _is_factory_readonly():
		return
	if Game.expand_factory(Game.current_system):
		call_deferred("_rebuild")


func _repair_factory() -> void:
	if _is_factory_readonly():
		return
	if Game.repair_factory_damage(Game.current_system):
		call_deferred("_rebuild")


func _upgrade_outpost() -> void:
	if _is_factory_readonly():
		return
	if Game.upgrade_outpost(Game.current_system):
		call_deferred("_rebuild")


func _cycle_ui_scale() -> void:
	Game.cycle_ui_scale()
	call_deferred("_rebuild")


func _select_trade_item(index: int) -> void:
	if _trade_option == null or not is_instance_valid(_trade_option):
		return
	_trade_item = String(_trade_option.get_item_metadata(index))
	call_deferred("_rebuild")


func _reset_layout() -> void:
	Game.reset_ui_layout()
	var wr: Array = Game.ui_layout.get("win_rect", [])
	if wr.size() == 4:
		_win_rect = Rect2(float(wr[0]), float(wr[1]), float(wr[2]), float(wr[3]))
	_tab_index = 0
	call_deferred("_rebuild")


func _start_rebind(action: String) -> void:
	_rebinding_action = action
	Game.toast.emit("Press a key to rebind %s" % action.capitalize(), Color("#ffcf6b"))


func _refresh_factory_panel() -> void:
	if _credits_label != null and is_instance_valid(_credits_label):
		_credits_label.text = "%s cr" % _thousands(Game.credits)
	if _is_factory_readonly():
		return
	if _factory_stats_label == null or not is_instance_valid(_factory_stats_label):
		return
	var summary := Game.factory_summary()
	var status_color := GREEN
	if String(summary["status"]) == "POWER SHORTAGE" or String(summary["status"]) == "PORTS MISSING" or String(summary["status"]) == "RAID DAMAGE":
		status_color = RED
	elif String(summary["status"]) == "IDLE":
		status_color = GOLD
	_factory_stats_label.text = "POWER  %.0f / %.0f   //   DEFENSE  %.0f   //   MODULES  %d   //   BELTS  %d   //   SIZE  %dx%d   //   STATUS  %s" % [
		float(summary["power_produced"]), float(summary["power_used"]), float(summary["defense"]),
		int(summary["modules"]), int(summary["belts"]), int(summary["cols"]), int(summary["rows"]),
		String(summary["status"]),
	]
	_factory_stats_label.add_theme_color_override("font_color", status_color)
	if _factory_ops_label != null and is_instance_valid(_factory_ops_label):
		_factory_ops_label.text = "OPS %d (%d/min)   //   HEALTH %.0f%%   //   SOLD %d cr   //   SHIPPED %d   //   STORAGE +%d   //   DAMAGED %d" % [
			int(summary["ops"]), int(summary.get("ops_per_min", 0)), float(summary.get("health", 100.0)),
			int(summary["sold"]), int(summary["shipped"]), int(summary["storage"]), int(summary["damaged"]),
		]
	if _factory_raid_label != null and is_instance_valid(_factory_raid_label):
		_factory_raid_label.text = _factory_raid_text(summary)
		_factory_raid_label.add_theme_color_override("font_color", RED if int(summary["damaged"]) > 0 else MUTED)
	if _factory_machine_label != null and is_instance_valid(_factory_machine_label):
		var at := _factory_selected_cell
		var type := Game.factory_module_at(Game.current_system, at.x, at.y)
		var data := DB.factory_module_data(type)
		if String(data.get("category", "")) == "processor":
			var recipe := Game.factory_recipe_at(Game.current_system, at.x, at.y)
			var buf := Game.factory_building_buffer(Game.current_system, Game.factory_key(at.x, at.y))
			_factory_machine_label.text = "%s   //   %s   //   IN %d   //   OUT %d" % [
				String(data.get("name", type)),
				"AUTO" if recipe.is_empty() else String(DB.recipe_by_id(recipe).get("name", recipe)),
				_factory_dict_total(buf.get("in", {})), _factory_dict_total(buf.get("out", {})),
			]
	_fill_factory_buffer(summary["buffer"])
	if _factory_grid != null and is_instance_valid(_factory_grid):
		_factory_grid.queue_redraw()


func _fill_factory_buffer(buffer: Dictionary) -> void:
	if _factory_buffer_box == null or not is_instance_valid(_factory_buffer_box):
		return
	for child in _factory_buffer_box.get_children():
		_factory_buffer_box.remove_child(child)
		child.queue_free()
	if buffer.is_empty():
		_label(_factory_buffer_box, "  Empty. Place an Ore Input connected to station storage and a generator to start.", 12, MUTED)
		return
	var ids: Array = buffer.keys()
	ids.sort_custom(func(a, b): return String(a) < String(b))
	for id in ids:
		var iid := String(id)
		_label(_factory_buffer_box, "%s   %d" % [DB.item_name(iid), int(buffer[iid])], 11, TEXT)


func _officer_row(v: VBoxContainer, oid: String, hired: bool) -> void:
	var data := DB.officer_by_id(oid)
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	h.add_child(left)
	_label(left, "%s  //  %s" % [String(data.get("name", oid)), String(data.get("role", "Officer"))], 15, TEXT)
	_label(left, _effects_text(data.get("effects", {})), 12, GREEN if hired else ACCENT)
	var note := _label(left, String(data.get("desc", "")), 11, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(0, 0)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(150, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	h.add_child(right)
	_label(right, "ON PAYROLL" if hired else "%d cr" % int(data.get("cost", 0)), 12,
		GREEN if hired else GOLD)
	var btn := _button(right, "DISMISS" if hired else "HIRE", RED if hired else ACCENT, 110)
	btn.disabled = not hired and not Game.can_hire_officer(oid)
	btn.tooltip_text = "Remove this officer from your payroll." if hired else "Hire this officer."
	btn.pressed.connect((_fire_officer if hired else _hire_officer).bind(oid))


func _hauler_row(v: VBoxContainer, hid: String, data: Dictionary) -> void:
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	h.add_child(left)
	_label(left, String(data.get("name", hid)), 15, TEXT)
	_label(left, "capacity %d   //   cycle %ds   //   %d cr" % [
		int(data.get("capacity", 0)), int(data.get("cycle", 0)), int(data.get("cost", 0)),
	], 12, ACCENT)
	var note := _label(left, String(data.get("desc", "")), 11, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(0, 0)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(120, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(right)
	var btn := _cost_button(right, "BUY", GREEN, 104, int(data.get("cost", 0)))
	btn.disabled = not Game.can_buy_hauler(hid)
	btn.pressed.connect(_buy_hauler.bind(hid))


func _build_fleet_tab(v: VBoxContainer) -> void:
	_section(v, Loc.t("section.fleet", "FLEET & OFFICERS"), "Officers add permanent bonuses. Escorts fly with you and engage raiders. Logistics haulers run automated trade lanes and deposit the margin.")
	_label(v, "OFFICERS %d   //   ESCORTS %d / 3   //   HAULERS %d / %d" % [
		Game.officers.size(), Game.escorts.size(), Game.haulers.size(), Game.MAX_HAULERS,
	], 14, GOLD)
	_label(v, "UPKEEP  %d cr / min   //   UNPAID CYCLES  %d   //   EFFICIENCY  %.0f%%" % [
		Game.crew_upkeep(), Game.unpaid_wages, Game.upkeep_penalty() * 100.0,
	], 12, RED if Game.unpaid_wages > 0 else MUTED)

	_heading(v, "HIRED OFFICERS  (%d)" % Game.officers.size())
	if Game.officers.is_empty():
		_label(v, "  No officers on payroll.", 12, MUTED)
	for oid in Game.officers:
		_officer_row(v, String(oid), true)

	var station_name := String(_station.station_name if _station != null else Game.current_station_key)
	_heading(v, "AVAILABLE OFFICERS  //  %s" % station_name.to_upper())
	_label(v, "ROSTER ROTATES IN %s  //  Hired officers leave the local list." % Game.format_time(Game.officer_rotation_seconds_left()), 11, MUTED)
	var available := Game.available_officers()
	if available.is_empty():
		_label(v, "  No officers available here right now. The roster rotates in %s." % Game.format_time(Game.officer_rotation_seconds_left()), 12, MUTED)
	for oid in available:
		_officer_row(v, String(oid), false)

	_heading(v, "ESCORT WING")
	_label(v, "Commission an escort for 3200 cr. Requires Flight Command (command1). Maximum three escorts.", 12, MUTED)
	var formation_btn := _button(v, "FORMATION  //  %s  (CYCLE)" % Game.escort_formation.to_upper(), ACCENT, 0)
	formation_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	formation_btn.tooltip_text = "Cycle wedge, line, echelon and box formations."
	formation_btn.pressed.connect(_cycle_escort_formation)
	var order_btn := _button(v, "STANDING ORDER  //  %s  (CYCLE)" % Game.escort_order.to_upper(), ACCENT, 0)
	order_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_btn.tooltip_text = "Screen: stay close and engage nearby raiders. Attack: hunt hostiles at long range. Hold: fire in place without chasing."
	order_btn.pressed.connect(_cycle_escort_order)
	var escort_btn := _button(v, "COMMISSION ESCORT", ACCENT, 220)
	escort_btn.disabled = not Game.can_commission_escort()
	escort_btn.pressed.connect(_commission_escort)
	for e in Game.escorts:
		_label(v, "  %s  //  damage %.1f" % [String(e.get("name", "Escort")), float(e.get("damage", 0.0))], 12, GREEN)

	_heading(v, "LOGISTICS FLEET")
	for id in DB.hauler_ids():
		var hid := String(id)
		_hauler_row(v, hid, DB.hauler_data(hid))
	for rec in Game.haulers:
		var data := DB.hauler_data(String(rec.get("hauler", "")))
		_label(v, "  %s  //  next run in %s  //  earned %d cr" % [
			String(data.get("name", "Freighter")), Game.format_time(maxf(0.0, float(data.get("cycle", 20.0)) - float(rec.get("timer", 0.0)))),
			int(rec.get("earned", 0)),
		], 12, GREEN)
		var manifest := String(rec.get("manifest", ""))
		if not manifest.is_empty():
			var manifest_label := _label(v, "    MANIFEST: %s" % manifest, 10, MUTED)
			manifest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			manifest_label.custom_minimum_size = Vector2(0, 0)

	if Net.active():
		_heading(v, "ONLINE PLAYERS  //  %d / %d" % [Net.online_count(), Net.MAX_PLAYERS])
		_label(v, "Press T in flight to open chat. Commands: /help  /who  /leaderboard  /w <pilot> <text>  /me <action>", 11, MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for p in Net.players_snapshot():
			_label(v, "  #%d  %s  //  %s  //  %d cr  //  score %d%s" % [
				int(p["peer_id"]), String(p["name"]), String(p["system"]).to_upper(),
				int(p["credits"]), int(p["score"]), "  //  HOST" if bool(p["host"]) else "",
			], 11, GREEN if bool(p["host"]) else TEXT)
		_heading(v, "LEADERBOARD")
		var board := Net.leaderboard(8)
		if board.is_empty():
			_label(v, "  No scored pilots in this session.", 11, MUTED)
		for i in range(board.size()):
			var entry: Dictionary = board[i]
			_label(v, "  %d.  %s  //  %d points  //  %s" % [
				i + 1, String(entry.get("name", "Pilot")), int(entry.get("score", 0)),
				String(entry.get("system", "")).to_upper(),
			], 12, GOLD if i == 0 else TEXT)


func _build_agency_tab(v: VBoxContainer) -> void:
	_section(v, "FRONTIER AGENCY", "Territory control, faction sales taxes, standing and mission reward rates. Tax is deducted at sale and shown as a separate territory line in market and trade quotes.")
	var fid := DB.system_faction(Game.current_system)
	_label(v, "CURRENT SYSTEM  //  %s   //   CONTROLLER %s   //   SALES TAX %d%%" % [
		String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper(),
		DB.faction_name(fid).to_upper(), int(round(DB.faction_sales_tax(fid) * 100.0)),
	], 14, DB.faction_color(fid))
	_label(v, "MISSION REWARD MULTIPLIER x%.2f   //   BOUNTY x%.2f   //   SALVAGE x%.2f" % [
		DB.balance_mult("economy", "contract_reward", 1.0),
		DB.balance_mult("economy", "bounty", 1.0),
		DB.balance_mult("economy", "salvage", 1.0),
	], 12, GOLD)
	_label(v, "COMMODITY SALE TAX = gross local price x (1 - controller tax). Pirate outposts charge their controlling faction's tax.", 11, MUTED)
	_heading(v, "FACTION TERRITORIES & TAXES")
	for f in DB.faction_ids():
		var fid_s := String(f)
		var fdata := DB.faction_data(fid_s)
		if fdata.is_empty():
			continue
		var systems_owned := 0
		for sid in DB.system_ids_sorted():
			if DB.system_faction(String(sid)) == fid_s:
				systems_owned += 1
		var rep := Game.faction_rep(fid_s)
		var card := _card(v)
		_label(card, "%s   //   %s   //   TAX %d%%   //   REP %d (%s)" % [
			DB.faction_name(fid_s).to_upper(),
			String(fdata.get("specialty", "trade")).to_upper(),
			int(round(DB.faction_sales_tax(fid_s) * 100.0)), rep, _standing(rep),
		], 14, DB.faction_color(fid_s))
		_label(card, "SYSTEMS %d   //   TRADE BONUS %.2f%%   //   %s" % [
			systems_owned, float(fdata.get("trade_bonus", 0.0)) * 100.0,
			"PIRATE FACTION" if bool(fdata.get("hostile", false)) else "LAWFUL FACTION",
		], 11, MUTED)
		var desc := _label(card, String(fdata.get("desc", "")), 11, MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(0, 0)
	_heading(v, "KNOWN EXPLORATION SITES")
	var sites := Game.exploration_sites_for(Game.current_system)
	if sites.is_empty():
		_label(v, "  No fixed exploration sites detected in this system. Low-Sec and Null-Sec space hold wreck fields, rich ore caches and abandoned stations.", 11, MUTED)
	for site in sites:
		var row := DB.anomaly_by_id(String(site.get("anomaly_id", "")))
		_label(v, "  DEPTH %d  //  %s  //  %s" % [
			int(site.get("depth", 1)), String(row.get("name", "Site")).to_upper(),
			"SCANNED" if Game.anomaly_scanned(Game.current_system, String(site.get("id", ""))) else "UNRESOLVED",
		], 11, GOLD if not Game.anomaly_scanned(Game.current_system, String(site.get("id", ""))) else MUTED)


func _build_corporation_tab(v: VBoxContainer) -> void:
	_section(v, "NPC CORPORATION", "Found a corporation, recruit fighter and mining pilots, negotiate pay, assign spare hangar hulls and send miners on independent runs. Unhappy crews demand raises or leave; lost pilots and their assigned ships are gone for good.")
	if not Game.corp_founded:
		_label(v, "FOUND A CORPORATION  //  %d cr" % 500, 16, GOLD)
		var intro := _label(v, "A corporation lets you recruit named pilots with their own level, combat style, personality, salary and morale. Founding unlocks the applicant roster at this station.", 12, MUTED)
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intro.custom_minimum_size = Vector2(0, 0)
		var found_btn := _button(v, "FOUND CORPORATION  (%d cr)" % 500, GREEN, 320)
		found_btn.disabled = Game.credits < 500
		found_btn.pressed.connect(_found_corp)
		return
	_label(v, "%s  [%s]  //  LEVEL %d  //  CREW %d / %d  //  FIGHTERS %d / %d" % [
		Game.corp_name.to_upper(), Game.corp_tag, Game.corp_level,
		Game.corporation_crew_count(), Game.corporation_capacity(),
		Game.escorts.size(), Game.corporation_fighter_cap(),
	], 14, GOLD)
	var morale_total := 0.0
	var crew_total := 0
	for rec in Game.escorts + Game.corp_miners:
		if rec is Dictionary:
			morale_total += float(rec.get("morale", 75.0))
			crew_total += 1
	_label(v, "PAYROLL %d cr/min   //   AVG MORALE %d%%   //   UNPAID CYCLES %d   //   UPKEEP %d cr/min" % [
		Game.corporation_payroll(), int(round(morale_total / maxf(1.0, float(crew_total)))),
		Game.unpaid_wages, Game.crew_upkeep(),
	], 12, RED if Game.unpaid_wages > 0 else MUTED)
	var upgrade_cost := Game.corporation_upgrade_cost()
	if upgrade_cost > 0:
		var upgrade_btn := _button(v, "UPGRADE CORPORATION LEVEL %d  (%d cr)" % [
			Game.corp_level + 1, upgrade_cost], Color("#c79cff"), 360)
		upgrade_btn.disabled = not Game.can_upgrade_corporation()
		upgrade_btn.tooltip_text = "Expands crew capacity and fighter wing slots."
		upgrade_btn.pressed.connect(_upgrade_corp)
	else:
		_label(v, "CORPORATION AT MAXIMUM LEVEL", 12, GREEN)

	var station_name := String(_station.station_name if _station != null else Game.current_station_key)
	_heading(v, "APPLICANTS  //  %s" % station_name.to_upper())
	_label(v, "ROSTER ROTATES IN %s  //  Applicants have a minimum acceptable salary; lowball offers may be rejected." % Game.format_time(Game.corporation_applicant_rotation_left()), 11, MUTED)
	var applicants: Array = Game.corporation_applicants()
	if applicants.is_empty():
		_label(v, "  No applicants waiting at this station right now.", 12, MUTED)
	for app in applicants:
		var a: Dictionary = app
		var card := _card(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		_corp_portrait(h, String(a.get("portrait", "vey")))
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", 2)
		h.add_child(left)
		_label(left, "%s  //  %s  //  LV %d" % [
			String(a.get("name", "Applicant")),
			Game.corporation_role_label(String(a.get("role", "fighter"))).to_upper(),
			int(a.get("level", 1)),
		], 15, TEXT)
		_label(left, "STYLE %s   //   PERSONALITY %s   //   ASK %d cr/min   //   MIN %d" % [
			Game.corporation_style_label(String(a.get("combat_style", "gun"))).to_upper(),
			Game.corporation_personality_label(String(a.get("personality", "calm"))).to_upper(),
			int(a.get("salary_ask", 0)), int(a.get("salary_floor", 0)),
		], 11, MUTED)
		var actions := VBoxContainer.new()
		actions.custom_minimum_size = Vector2(180, 0)
		actions.add_theme_constant_override("separation", 4)
		h.add_child(actions)
		var ask := int(a.get("salary_ask", 0))
		var hire_btn := _button(actions, "HIRE  (%d/min)" % ask, GREEN, 176)
		hire_btn.pressed.connect(_hire_applicant.bind(String(a.get("id", "")), ask))
		var offer := Game.corporation_negotiation_offer(a)
		var offer_btn := _button(actions, "OFFER %d  (NEGOTIATE)" % offer,
			GOLD if offer < ask else MUTED, 176)
		offer_btn.tooltip_text = "Counter-offer. Lowball offers can be rejected."
		offer_btn.pressed.connect(_hire_applicant.bind(String(a.get("id", "")), offer))

	_heading(v, "FIGHTER PILOTS  (%d / %d)" % [Game.escorts.size(), Game.corporation_fighter_cap()])
	if Game.escorts.is_empty():
		_label(v, "  No fighter pilots hired.", 12, MUTED)
	for rec in Game.escorts:
		if rec is Dictionary:
			_corp_pilot_card(v, rec, true)
	_heading(v, "MINING PILOTS  (%d)" % Game.corp_miners.size())
	if Game.corp_miners.is_empty():
		_label(v, "  No mining pilots hired. Mining pilots run independent 15-minute cycles and deliver ore to station storage.", 12, MUTED)
	for rec in Game.corp_miners:
		if rec is Dictionary:
			_corp_pilot_card(v, rec, false)

	_heading(v, "CORPORATION LOG")
	var log_lines := Game.corporation_log_entries(6)
	if log_lines.is_empty():
		_label(v, "  No corporation events yet.", 11, MUTED)
	for line in log_lines:
		_label(v, "  " + String(line), 11, MUTED)


func _corp_portrait(parent: Node, portrait_id: String) -> void:
	var path := "res://assets/portraits/%s.svg" % portrait_id
	if ResourceLoader.exists(path):
		var rect := TextureRect.new()
		rect.texture = load(path) as Texture2D
		rect.custom_minimum_size = Vector2(40, 40)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		parent.add_child(rect)
		return
	var fallback := _label(parent, portrait_id.substr(0, 1).to_upper(), 18, ACCENT)
	fallback.custom_minimum_size = Vector2(32, 0)


func _corp_pilot_card(v: VBoxContainer, rec: Dictionary, fighter: bool) -> void:
	var pilot_id := String(rec.get("id", ""))
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	_corp_portrait(h, String(rec.get("portrait", "vey")))
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	h.add_child(left)
	var level := maxi(1, int(rec.get("level", 1)))
	_label(left, "%s  //  %s  //  LV %d  //  %s" % [
		String(rec.get("name", "Pilot")), Game.corporation_role_label(String(rec.get("role", "fighter"))),
		level, Game.corporation_style_label(String(rec.get("combat_style", "gun"))).to_upper(),
	], 15, TEXT)
	var stats := Game.corporation_pilot_stats(rec)
	_label(left, "PERSONALITY %s   //   SALARY %d cr/min   //   MORALE %d%%   //   DAMAGE %.1f   //   HULL %.0f   //   XP %.0f / %d" % [
		Game.corporation_personality_label(String(rec.get("personality", "calm"))).to_upper(),
		int(rec.get("salary", 0)), int(round(float(rec.get("morale", 75.0)))),
		float(stats.get("damage", 0.0)), float(stats.get("hp_max", 0.0)),
		float(rec.get("xp", 0.0)), level * 100,
	], 11, MUTED)
	var ship_name := "NO ASSIGNED SHIP"
	if not String(rec.get("assigned_ship", "")).is_empty():
		ship_name = DB.ship_name(String(rec.get("assigned_ship", ""))).to_upper()
	if fighter:
		var escort_text := "WING ESCORT"
		var miner_id := String(rec.get("assigned_miner", ""))
		if not miner_id.is_empty():
			var miner := Game.corporation_find_pilot(miner_id)
			escort_text = "ESCORTING %s" % String(miner.get("name", "MINER")).to_upper()
		_label(left, "SHIP %s   //   %s" % [ship_name, escort_text], 11, ACCENT)
	else:
		var system_name := String(DB.system_data(String(rec.get("system_id", Game.current_system))).get("name", rec.get("system_id", "")))
		var status := String(rec.get("status", "mining")).to_upper()
		var cargo_text := "CARGO %d %s" % [int(rec.get("cargo_amount", 0)), DB.item_name(String(rec.get("cargo_ore", "hematite")))]
		if bool(rec.get("ambush", false)):
			status = "AMBUSHED  %.0fs" % float(rec.get("ambush_timer", 0.0))
			cargo_text = "PIRATES ON SITE"
		elif status == "MINING":
			status = "MINING  %s" % Game.format_time(maxf(0.0, float(rec.get("cycle_timer", 0.0))))
		_label(left, "SHIP %s   //   %s   //   %s   //   DELIVERED %d" % [
			ship_name, system_name.to_upper(), status, int(rec.get("delivered_total", 0)),
		], 11, RED if bool(rec.get("ambush", false)) else ACCENT)
		_label(left, cargo_text, 10, MUTED)
	if int(rec.get("demand_salary", 0)) > 0:
		_label(left, "PAY DEMAND  //  wants %d cr/min  //  %.0fs before leaving" % [
			int(rec.get("demand_salary", 0)), float(rec.get("demand_timer", 0.0))], 11, RED)

	var actions := VBoxContainer.new()
	actions.custom_minimum_size = Vector2(210, 0)
	actions.add_theme_constant_override("separation", 4)
	h.add_child(actions)
	var spare: Array = Game.corporation_spare_hulls()
	var ship_opt := OptionButton.new()
	ship_opt.add_theme_font_size_override("font_size", 11)
	ship_opt.custom_minimum_size = Vector2(204, 28)
	ship_opt.add_item("NO ASSIGNED SHIP", 0)
	ship_opt.set_item_metadata(0, "")
	ship_opt.select(0)
	for i in range(spare.size()):
		var sid := String(spare[i])
		ship_opt.add_item("ASSIGN %s" % DB.ship_name(sid).to_upper(), i + 1)
		ship_opt.set_item_metadata(i + 1, sid)
		if sid == String(rec.get("assigned_ship", "")):
			ship_opt.select(i + 1)
	if not String(rec.get("assigned_ship", "")).is_empty():
		ship_opt.add_item("UNASSIGN %s" % DB.ship_name(String(rec.get("assigned_ship", ""))).to_upper(), spare.size() + 1)
		ship_opt.set_item_metadata(spare.size() + 1, "")
		ship_opt.select(spare.size() + 1)
	ship_opt.item_selected.connect(func(idx: int):
		Game.corporation_assign_ship(pilot_id, String(ship_opt.get_item_metadata(idx))))
	actions.add_child(ship_opt)
	if fighter and not Game.corp_miners.is_empty():
		var escort_btn := _button(actions, "CYCLE MINER ESCORT", Color("#4fd1ff"), 204)
		escort_btn.tooltip_text = "Cycle wing escort or escort one of your mining pilots."
		escort_btn.pressed.connect(_cycle_pilot_escort.bind(pilot_id))
	if int(rec.get("demand_salary", 0)) > 0:
		var raise_btn := _button(actions, "ACCEPT RAISE (%d/min)" % int(rec.get("demand_salary", 0)), GOLD, 204)
		raise_btn.pressed.connect(_accept_pilot_demand.bind(pilot_id))
	var dismiss_btn := _button(actions, "DISMISS PILOT", MUTED, 204)
	dismiss_btn.tooltip_text = "Returns an assigned hull to the hangar."
	dismiss_btn.pressed.connect(_dismiss_pilot.bind(pilot_id))


func _build_research_tab(v: VBoxContainer) -> void:
	_section(v, Loc.t("section.research", "BLUEPRINT RESEARCH"), "Anomalies and campaign steps award research points. Blueprints unlock recipes, modules and ships that are otherwise gated.")
	if not Game.research_unlocked():
		_locked_progression_card(v, "BLUEPRINT RESEARCH LOCKED", Game.research_unlock_reason(),
			"Research points held: %d" % Game.research_points)
		return
	_label(v, "RESEARCH POINTS  %d      COMPLETED  %d / %d" % [
		Game.research_points, Game.researched_blueprints.size(), DB.blueprints.size(),
	], 15, GOLD)
	var fund_cost := Game.fund_research_cost()
	var fund := _button(v, "FUND RESEARCH  (%d cr -> +1 point)" % fund_cost, Color("#c79cff"), 320)
	fund.disabled = Game.credits < fund_cost
	fund.pressed.connect(_fund_research)

	_heading(v, "BLUEPRINTS")
	for b in DB.blueprints:
		var bid := String(b.get("id", ""))
		var card := _card(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		card.add_child(h)
		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		var researched := Game.blueprint_researched(bid)
		_label(left, "%s   //   %d research + %d cr" % [
			String(b.get("name", bid)), Game.research_point_cost(bid), Game.research_credit_cost(bid),
		], 16, GREEN if researched else TEXT)
		_label(left, "Unlocks: %s" % _blueprint_unlock_text(b), 12, ACCENT)
		var d := _label(left, String(b.get("desc", "")), 12, MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(0, 0)
		_label(left, "Requires: %s" % _gate_text(b.get("requires", [])), 11, MUTED)
		var btn := _button(h, "RESEARCHED" if researched else "RESEARCH", GREEN if researched else ACCENT, 126)
		btn.disabled = researched or not Game.can_research(bid)
		btn.tooltip_text = "Complete" if researched else Game.blueprint_research_reason(bid)
		btn.pressed.connect(_research.bind(bid))


func _build_trade_tab(v: VBoxContainer) -> void:
	_section(v, Loc.t("section.trade", "TRADE PLANNER"), "Live arbitrage between discovered systems. Buy price is what you pay here; sell price is what another market pays. Jump costs are not included.")
	var item_select := OptionButton.new()
	item_select.add_theme_font_size_override("font_size", 13)
	item_select.custom_minimum_size = Vector2(360, 32)
	var items := Game.available_trade_items()
	var selected_index := 0
	for i in range(items.size()):
		var iid := String(items[i])
		item_select.add_item(DB.item_name(iid), i)
		item_select.set_item_metadata(i, iid)
		if iid == _trade_item:
			selected_index = i
	if not items.is_empty() and _trade_item not in items.map(func(x): return String(x)):
		_trade_item = String(items[0])
	item_select.select(selected_index)
	item_select.item_selected.connect(_select_trade_item)
	_trade_option = item_select
	v.add_child(item_select)
	var routes := Game.best_trade_routes(10)
	if routes.is_empty():
		_label(v, "No profitable routes right now. Explore another system or wait for prices to move.", 12, MUTED)
	for r in routes:
		var row := _market_row(v, "%s   %s -> %s" % [
			DB.item_name(String(r["item"])),
			String(DB.system_data(String(r["from"])).get("name", r["from"])),
			String(DB.system_data(String(r["to"])).get("name", r["to"])),
		], "buy %d   sell %d" % [int(r["buy"]), int(r["sell"])], 0)
		_label(row, "+%d cr / unit" % int(r["margin"]), 14, GREEN)

	_heading(v, "REMOTE MARKET BOARD  //  %s" % DB.item_name(_trade_item).to_upper())
	var here_buy := Game.buy_price(_trade_item, 1)
	for sid in Game.discovered_systems:
		var sys_id := String(sid)
		var sys_name := String(DB.system_data(sys_id).get("name", sys_id))
		var local_buy := Game.buy_price(_trade_item, 1, sys_id)
		var local_sell := Game.sell_price(_trade_item, 1, sys_id)
		var stock := Game.market_stock_for(sys_id, _trade_item)
		var trend := Game.price_trend(sys_id, _trade_item)
		var delta := local_sell - here_buy
		var row2 := _market_row(v, sys_name, "buy %d   sell %d   stock %d   %s" % [
			local_buy, local_sell, stock, trend,
		], 0)
		_label(row2, "%+d cr vs here" % delta, 13, GREEN if delta > 0 else (RED if delta < 0 else MUTED))
		if sys_id == Game.current_system:
			_label(row2, "CURRENT", 11, ACCENT)

	_heading(v, "PRICE CHART  //  %s" % DB.item_name(_trade_item).to_upper())
	var chart = PriceChartScript.new()
	chart.history = Game.price_history_for(Game.current_system, _trade_item)
	chart.color = DB.item_color(_trade_item)
	v.add_child(chart)

	_heading(v, "PRICE TRENDS")
	for id in DB.buyable_ids():
		var iid := String(id)
		var history := Game.price_history_for(Game.current_system, iid)
		var trend := Game.price_trend(Game.current_system, iid)
		var last := Game.sell_price(iid, 1)
		var spark := ""
		for v2 in history.slice(maxi(0, history.size() - 6)):
			spark += "%d " % int(v2)
		_label(v, "%s   //   %d cr   //   %s   //   %s" % [
			DB.item_name(iid), last, trend, spark.strip_edges(),
		], 11, GREEN if trend == "UP" else (RED if trend == "DOWN" else MUTED))


# ------------------------------------------------------------------ rows

func _upgrade_row(v: VBoxContainer, data: Dictionary) -> void:
	var key := String(data.get("id", ""))
	var level := Game.upgrade_level(key)
	var cap := Game.max_upgrade_level(key)
	var maxed := level >= cap
	var lock_reason := Game.upgrade_lock_reason(key)
	var cost := Game.upgrade_cost(key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	_label(left, "%s   Mk %d / %d" % [String(data.get("name", key)), level + 1, cap + 1], 15, TEXT)
	_label(left, String(data.get("effect", "")), 11, MUTED)
	if not lock_reason.is_empty():
		_label(left, "LOCKED  //  %s" % lock_reason, 11, RED)

	var btn := _button(row, "LOCKED" if not lock_reason.is_empty() else ("MAXED" if maxed else "%d cr" % cost),
		ACCENT, 110)
	btn.disabled = not lock_reason.is_empty() or maxed or Game.credits < cost
	if not lock_reason.is_empty():
		btn.tooltip_text = lock_reason
	elif maxed:
		btn.tooltip_text = "Maximum level reached"
	elif Game.credits < cost:
		btn.tooltip_text = "Need %d more credits" % (cost - Game.credits)
	btn.pressed.connect(_upgrade.bind(key))


func _recipe_row(v: VBoxContainer, recipe: Dictionary) -> Control:
	var mobile := _mobile()
	var card := _card(v)
	var panel: Control = card.get_parent() as Control
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14 if not mobile else 10)
	card.add_child(h)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2 if not mobile else 4)
	h.add_child(left)

	var title := _label(left, "%s   //   T%d" % [String(recipe["name"]), int(recipe.get("tier", 0))],
		18 if mobile else 16, TEXT)
	title.tooltip_text = "%s\n%s\n\n%s" % [
		String(recipe.get("process", "")), String(recipe.get("desc", "")),
		"Inputs: %s\nOutputs: %s" % [_inputs_text(recipe), _outputs_text(recipe)],
	]
	var io := _label(left, _inputs_text(recipe), 13 if mobile else 12, _io_color(recipe))
	io.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	io.custom_minimum_size = Vector2(0, 0)
	# Make the produced item the loudest line in the card. The old single
	# input -> output line buried it at the end of a long, dim sentence.
	_label(left, "OUTPUT  →  %s" % _outputs_text(recipe), 17 if mobile else 14, GREEN)
	var source_ids: Array = []
	if not mobile:
		for iid in recipe.get("inputs", {}):
			var source := DB.recipe_for_output(String(iid))
			if not source.is_empty() and String(source.get("id", "")) != String(recipe.get("id", "")):
				source_ids.append(String(iid))
	if not source_ids.is_empty():
		var source_row := HFlowContainer.new()
		source_row.add_theme_constant_override("h_separation", 6)
		source_row.add_theme_constant_override("v_separation", 2)
		left.add_child(source_row)
		_label(source_row, "CRAFT INPUTS", 10, MUTED)
		for iid in source_ids:
			var source_recipe := DB.recipe_for_output(String(iid))
			var link := LinkButton.new()
			link.text = "%s (%s)" % [DB.item_name(String(iid)), String(source_recipe.get("name", ""))]
			link.add_theme_font_size_override("font_size", 10)
			link.add_theme_color_override("font_color", ACCENT)
			link.tooltip_text = "Open the %s recipe" % String(source_recipe.get("name", ""))
			link.pressed.connect(_goto_recipe.bind(String(iid)))
			source_row.add_child(link)
	var runs := Game.max_craftable(String(recipe["id"]))
	var quote := Game.craft_plan(recipe)
	var chained := bool(quote.get("chained", false))
	var quote_time := float(quote.get("time", 0.0))
	if quote_time <= 0.0:
		quote_time = Game.recipe_time(recipe)
	var time_text := "TIME  %s" % _duration_text(quote_time)
	if chained:
		time_text += "   ·   MULTISTAGE"
	if runs > 1:
		time_text += "   ·   x%d" % runs
	var fee := int(quote.get("fee", 0))
	if not bool(quote.get("ok", false)) and fee <= 0:
		fee = Game.craft_fee(recipe)
	if fee > 0:
		time_text += "   ·   FEE %d cr" % fee
	_label(left, time_text, 11 if mobile else 10, GOLD)
	if not Game.recipe_unlocked(recipe):
		var req_bp := String(recipe.get("requires_blueprint", ""))
		var link := LinkButton.new()
		link.add_theme_font_size_override("font_size", 12 if mobile else 11)
		link.add_theme_color_override("font_color", RED)
		if not req_bp.is_empty() and not Game.blueprint_researched(req_bp):
			var bp := DB.blueprint_by_id(req_bp)
			link.text = "LOCKED  //  Research %s" % String(bp.get("name", req_bp))
			link.tooltip_text = "Open the Research page and complete the missing blueprint."
			link.pressed.connect(_goto_research.bind(req_bp))
		else:
			var skill_id := String(recipe.get("requires_skill", ""))
			var skill := DB.skill_by_id(skill_id)
			link.text = "LOCKED  //  Learn %s" % String(skill.get("name", "required skill"))
			link.tooltip_text = "Open the Skills page and learn the missing skill."
			link.pressed.connect(_goto_skill.bind(skill_id))
		left.add_child(link)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(200 if mobile else 196, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6 if mobile else 4)
	h.add_child(right)

	var rid := String(recipe["id"])
	var track := CheckBox.new()
	track.text = "TRACK"
	track.button_pressed = Game.tracked_recipe == rid
	track.tooltip_text = "Show this recipe's required items in the mission log."
	track.add_theme_font_size_override("font_size", 14 if mobile else 12)
	track.add_theme_color_override("font_color", TEXT)
	track.add_theme_constant_override("h_separation", 6)
	track.add_theme_icon_override("checked", _checkbox_icon(true))
	track.add_theme_icon_override("unchecked", _checkbox_icon(false))
	track.custom_minimum_size = Vector2(0, 36 if mobile else 22)
	track.toggled.connect(func(on):
		if on and Game.tracked_recipe != rid:
			Game.set_tracked_recipe(rid)
		elif not on and Game.tracked_recipe == rid:
			Game.set_tracked_recipe(rid)
	)
	right.add_child(track)

	var refine_mode := String(recipe.get("category", "")) == "refine"
	var busy := Game.crafting_busy()
	var active_here := busy and String(Game.craft_job.get("recipe_id", "")) == rid
	var queued_here := Game.craft_queue_count(rid)
	var queue_blocked := busy and Game.craft_queue_full() and queued_here <= 0
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	right.add_child(btns)
	var main_label := "REFINE" if refine_mode else "BUILD"
	if queued_here > 0:
		main_label = "ADD RUN"
	elif busy:
		main_label = "QUEUE"
	var btn := _button(btns, main_label, ACCENT, 120 if mobile else 108)
	var can_run := Game.can_craft(recipe) and not queue_blocked
	_set_button_enabled(btn, can_run, ACCENT)
	if fee > 0 and Game.credits < fee:
		btn.tooltip_text = "Crafting fee: need %d more credits" % (fee - Game.credits)
	else:
		btn.tooltip_text = ("Multistage: combines lower-tier steps at 90%% time and fee. " if chained else "") \
			+ ("Adds another item to the queue" if busy else "Ctrl-click to repeat until inputs run out")
	btn.pressed.connect(_craft.bind(rid))
	var all_label := "REFINE ALL" if refine_mode else "BUILD ALL"
	if busy:
		all_label = "QUEUE ALL"
	var all_btn := _button(btns, all_label, GOLD, 112 if mobile else 100)
	_set_button_enabled(all_btn, can_run, GOLD)
	all_btn.tooltip_text = "Repeat until inputs, skill or cargo space run out" if fee <= 0 \
		else "Repeat until inputs, skill, credits or cargo space run out"
	if busy:
		all_btn.tooltip_text = "Queue as many runs as the remaining materials allow"
	if queued_here > 0:
		all_btn.tooltip_text += "  (%d already queued)" % queued_here
	all_btn.pressed.connect(_craft_all.bind(rid))
	return panel


func _goto_skill(skill_id: String) -> void:
	_select_page_by_title(Loc.t("tab.skills", "Skills"))
	var skill := DB.skill_by_id(skill_id)
	Game.toast.emit("Find %s on the Skills page" % String(skill.get("name", skill_id)), Color("#ffcf6b"))


func _goto_research(blueprint_id: String) -> void:
	_select_page_by_title(Loc.t("tab.research", "Research"))
	var bp := DB.blueprint_by_id(blueprint_id)
	Game.toast.emit("Find %s on the Research page" % String(bp.get("name", blueprint_id)), Color("#ffcf6b"))


func _goto_recipe(item_id: String) -> void:
	var source := DB.recipe_for_output(item_id)
	if source.is_empty():
		return
	var category := String(source.get("category", ""))
	if category != "refine" and category != "fabricate":
		return
	_recipe_search[category] = String(source.get("name", ""))
	_select_page_by_title(Loc.t("tab.refine", "Refine") if category == "refine"
		else Loc.t("tab.fabricate", "Fabricate"))
	call_deferred("_rebuild")


func _contract_row(v: VBoxContainer, c: Dictionary, active := true) -> HBoxContainer:
	var mobile := _mobile()
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10 if mobile else 16)
	card.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	_label(left, "%s   [%s]" % [String(c.get("title", "")), String(c.get("type", "")).to_upper()],
		18 if mobile else 16, TEXT)
	var d := _label(left, String(c.get("desc", "")), 12, MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(0, 0)
	d.visible = not mobile
	var danger := Game.contract_danger(c)
	var danger_text := "DANGER  //  %s" % String(danger.get("label", "LOW"))
	if not mobile:
		danger_text += "   (%s)" % String(danger.get("detail", ""))
	_label(left, danger_text, 12 if mobile else 11, Color(String(danger.get("color", "#6ee7a8"))))
	if not String(danger.get("missing_text", "")).is_empty():
		_label(left, "MISSING  //  %s" % String(danger.get("missing_text", "")), 11, RED)
	var p := Game.contract_progress(c)
	var timer := ""
	var bonus := ""
	if active:
		var cid := String(c.get("id", ""))
		var left_s := Game.contract_time_left(cid)
		bonus = "Quick bonus: +%d cr %s" % [
			Game.contract_quick_bonus(cid),
			"if turned in within %s" % Game.format_time(Game.contract_quick_bonus_left(cid))
				if Game.contract_quick_bonus_left(cid) > 0.0 else "(window closed)",
		]
		timer = "   Time left: %s" % Game.format_time(left_s)
	else:
		bonus = "Quick bonus range: %d-%d cr" % [
			int(float(c.get("reward", 0)) * 0.15), int(float(c.get("reward", 0)) * 0.45),
		]
		timer = "   Time limit: %s" % Game.format_time(Game.contract_time_limit(c))
	_label(left, "Target: %s x%d      Reward: %d cr, %d rep%s" % [
		DB.item_name(String(c.get("item", ""))), int(c.get("amount", 0)),
		int(c.get("reward", 0)), int(c.get("rep", 0)), timer,
	], 12, GOLD)
	_label(left, "Progress: %s      %s" % [
		"%d / %d" % [int(p["have"]), int(p["need"])], bonus,
	], 11, GREEN if p["done"] else MUTED)
	return h


func _market_row(v: VBoxContainer, title: String, price: String, have: int) -> HBoxContainer:
	var card := _card(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)

	var name_l := _label(h, title, 16 if _mobile() else 15, TEXT)
	name_l.custom_minimum_size = Vector2(220 if _mobile() else 200, 0)

	var price_l := _label(h, price, 13 if _mobile() else 12, MUTED)
	price_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if have > 0:
		_label(h, "hold %d" % have, 13 if _mobile() else 12, MUTED)
	return h


func _card(v: VBoxContainer) -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := _panel_style(Color(0.045, 0.075, 0.10, 0.94), Color(0.10, 0.20, 0.26, 0.9), 2)
	sb.border_width_left = 2
	sb.content_margin_left = 16 if _mobile() else 14
	sb.content_margin_right = 16 if _mobile() else 14
	sb.content_margin_top = 12 if _mobile() else 9
	sb.content_margin_bottom = 12 if _mobile() else 9
	card.add_theme_stylebox_override("panel", sb)
	v.add_child(card)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5 if _mobile() else 3)
	card.add_child(inner)
	return inner


# ------------------------------------------------------------------ actions

func _craft(id: String) -> void:
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT):
		Game.craft_max(id)
	else:
		Game.craft(id)


func _craft_all(id: String) -> void:
	Game.craft_max(id)


func _buy(id: String, amount: int) -> void:
	Game.buy(id, amount)


func _sell(id: String, amount: int) -> void:
	if amount <= 0:
		amount = Game.item_count(id)
	Game.sell(id, amount)


func _sell_storage(id: String, amount: int) -> void:
	if amount <= 0:
		amount = Game.storage_count(id)
	Game.sell_from_storage(id, amount)


func _refuel() -> void:
	_fuel_credits = 0
	Game.refuel(Game.fuel_max)


func _on_fuel_credits_changed(text: String) -> void:
	_fuel_credits = maxi(0, int(text)) if text.is_valid_int() else 0
	_update_fuel_preview()


func _update_fuel_preview() -> void:
	if _fuel_preview == null or not is_instance_valid(_fuel_preview):
		return
	var price := maxi(1, int(DB.fuel_price))
	var missing := maxf(0.0, Game.fuel_max - Game.fuel)
	var units := minf(missing, floor(float(_fuel_credits) / float(price)))
	var cost := int(ceil(units * float(price)))
	var after := minf(Game.fuel_max, Game.fuel + units)
	var pct := int(round(after / maxf(1.0, Game.fuel_max) * 100.0))
	if _fuel_credits <= 0:
		_fuel_preview.text = "Enter credits to preview the refuel."
	elif units < 0.5:
		_fuel_preview.text = "Not enough credits for a measurable refuel."
	else:
		_fuel_preview.text = "Adds %d fuel  //  tank %d%%  //  cost %d cr" % [int(units), pct, cost]
	if _fuel_spend_btn != null and is_instance_valid(_fuel_spend_btn):
		_fuel_spend_btn.disabled = units < 0.5 or Game.credits < cost


func _refuel_credits() -> void:
	var price := maxi(1, int(DB.fuel_price))
	var missing := maxf(0.0, Game.fuel_max - Game.fuel)
	var units := minf(missing, floor(float(_fuel_credits) / float(price)))
	if Game.refuel(units):
		_fuel_credits = 0
		call_deferred("_rebuild")


func _repair() -> void:
	Game.repair_hull()


func _buy_storage_expansion() -> void:
	if Game.buy_storage_expansion():
		call_deferred("_rebuild")


func _deposit(id: String, amount: int) -> void:
	Game.deposit_item(id, amount)


func _withdraw(id: String, amount: int) -> void:
	Game.withdraw_item(id, amount)


func _upgrade(key: String) -> void:
	Game.buy_upgrade(key)


func _learn(id: String) -> void:
	Game.learn_skill(id)


func _buy_ship(id: String) -> void:
	Game.buy_ship(id)
	call_deferred("_rebuild")


func _construct_ship(id: String) -> void:
	Game.construct_ship(id)
	call_deferred("_rebuild")


func _buy_hull_license(license_id: String) -> void:
	Game.buy_hull_license(license_id)
	call_deferred("_rebuild")


func _select_hull_role(role: String) -> void:
	if role == _hull_role:
		return
	_hull_role = role
	Game.ui_layout["hull_role"] = role
	call_deferred("_rebuild")


func _license_ids_for_role(role: String) -> Array:
	var out: Array = []
	for lid in DB.hull_license_ids():
		var data := DB.hull_license_data(lid)
		if String(data.get("role", "")) == role:
			out.append(String(lid))
	out.sort_custom(func(a, b):
		return Game.module_size_rank(String(DB.hull_license_data(a).get("size", "s"))) \
			< Game.module_size_rank(String(DB.hull_license_data(b).get("size", "s")))
	)
	return out


func _mount_summary(id: String) -> String:
	var mounts := Game.ship_mounts(id)
	var parts := PackedStringArray()
	for slot in ["weapon", "shield", "engine", "utility"]:
		var arr: Array = mounts.get(slot, [])
		if arr.is_empty():
			continue
		var sizes := PackedStringArray()
		for s in arr:
			sizes.append(String(s).to_upper())
		parts.append("%s%d[%s]" % [String(slot).left(1).to_upper(), arr.size(), ",".join(sizes)])
	return "  ".join(parts)


func _component_summary(id: String) -> String:
	var comps := Game.ship_build_components(id)
	if comps.is_empty():
		return "none"
	var parts := PackedStringArray()
	for iid in comps:
		parts.append("%s x%d" % [DB.item_name(String(iid)), int(comps[iid])])
	return ", ".join(parts)


func _buy_insurance() -> void:
	Game.buy_insurance(Game.current_ship)
	call_deferred("_rebuild")


func _select_ship(id: String) -> void:
	Game.select_ship(id)


func _accept_contract(id: String) -> void:
	Game.accept_contract(id)


func _turn_in(id: String) -> void:
	Game.turn_in_contract(id)


func _jump(id: String) -> void:
	if not Game.can_jump(id):
		return
	close()
	if main != null and main.has_method("_start_warp_jump"):
		main._start_warp_jump(id)
	else:
		Game.jump_to(id)


func _acquire_module(id: String) -> void:
	Game.acquire_module(id)


func _unequip_module(id: String) -> void:
	Game.unequip_module(id)


func _equip_stored(id: String) -> void:
	Game.equip_stored_module(id)


func _hire_officer(id: String) -> void:
	Game.hire_officer(id)


func _fire_officer(id: String) -> void:
	Game.fire_officer(id)


func _commission_escort() -> void:
	Game.commission_escort()


func _toggle_cargo_window() -> void:
	set_cargo_window_open(not _cargo_window_open)


func set_cargo_window_open(open: bool) -> void:
	_cargo_window_open = open and not _mobile()
	if _cargo_window != null and is_instance_valid(_cargo_window):
		_cargo_window.set_window_open(_cargo_window_open)
	if _open:
		_request_rebuild()


func _found_corp() -> void:
	Game.found_corporation()


func _upgrade_corp() -> void:
	Game.upgrade_corporation()


func _hire_applicant(applicant_id: String, offer: int) -> void:
	Game.corporation_hire_applicant(Game.current_station_key, applicant_id, offer)


func _cycle_pilot_escort(pilot_id: String) -> void:
	Game.corporation_cycle_miner_assignment(pilot_id)


func _accept_pilot_demand(pilot_id: String) -> void:
	Game.corporation_accept_crew_demand(pilot_id)


func _dismiss_pilot(pilot_id: String) -> void:
	Game.corporation_dismiss_pilot(pilot_id)


func _cycle_escort_formation() -> void:
	Game.cycle_escort_formation()


func _cycle_escort_order() -> void:
	Game.cycle_escort_order()


func _buy_hauler(id: String) -> void:
	Game.buy_hauler(id)


func _research(id: String) -> void:
	Game.research_blueprint(id)


func _fund_research() -> void:
	Game.fund_research()


func _buy_contraband(id: String, amount: int) -> void:
	Game.buy_contraband(id, amount)


func _sell_contraband(id: String, amount: int) -> void:
	if amount <= 0:
		amount = Game.item_count(id)
	Game.sell_contraband(id, amount)


# ------------------------------------------------------------------ helpers

func _section(v: VBoxContainer, title: String, subtitle: String) -> void:
	_label(v, "//  " + title, 18 if _mobile() else 16, TEXT)
	if _mobile():
		return
	var rule := ColorRect.new()
	rule.color = Color(0.33, 0.9, 1.0, 0.24)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)
	var l := _label(v, subtitle, 11, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(0, 0)


func _heading(v: VBoxContainer, title: String) -> void:
	var l := _label(v, "▸  " + title, 12 if _mobile() else 11, ACCENT_DIM)
	l.add_theme_constant_override("outline_size", 0)


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = Loc.localize(text)
	l.add_theme_font_size_override("font_size", (size + 2) if _mobile() else size)
	l.add_theme_color_override("font_color", color)
	if bool(Game.settings.get("high_contrast", false)):
		l.add_theme_constant_override("outline_size", 2)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	# Long readouts and descriptions should wrap inside their row/page rather
	# than forcing the station window or a button outside the content column.
	if l.text.length() > 30:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(0, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _checkbox_icon(checked: bool) -> ImageTexture:
	var px := 18 if _mobile() else 16
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var fill := Color(0.02, 0.05, 0.09, 0.95)
	var edge := Color("#93a6bd")
	var mark := Color("#6ee7a8")
	img.fill_rect(Rect2i(1, 1, px - 2, px - 2), fill)
	img.fill_rect(Rect2i(1, 1, px - 2, 1), edge)
	img.fill_rect(Rect2i(1, px - 2, px - 2, 1), edge)
	img.fill_rect(Rect2i(1, 1, 1, px - 2), edge)
	img.fill_rect(Rect2i(px - 2, 1, 1, px - 2), edge)
	if checked:
		_pixel_line(img, Vector2i(3, int(px * 0.55)), Vector2i(int(px * 0.45), px - 4), mark)
		_pixel_line(img, Vector2i(int(px * 0.45), px - 4), Vector2i(px - 3, 3), mark)
	return ImageTexture.create_from_image(img)


func _pixel_line(img: Image, a: Vector2i, b: Vector2i, color: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(steps + 1):
		var t := float(i) / float(maxi(1, steps))
		var p := Vector2i(
			roundi(lerpf(float(a.x), float(b.x), t)),
			roundi(lerpf(float(a.y), float(b.y), t)))
		for dx in range(2):
			for dy in range(2):
				var x := clampi(p.x + dx, 0, img.get_width() - 1)
				var y := clampi(p.y + dy, 0, img.get_height() - 1)
				img.set_pixel(x, y, color)


func _button_style(color: Color, state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if state == "hover":
		sb.bg_color = Color(0.07, 0.14, 0.18, 0.96)
		sb.border_color = Color(color.r, color.g, color.b, 0.75)
	elif state == "pressed":
		sb.bg_color = Color(color.r, color.g, color.b, 0.20)
		sb.border_color = Color(color.r, color.g, color.b, 0.85)
	elif state == "disabled":
		sb.bg_color = Color(0.03, 0.05, 0.07, 0.85)
		sb.border_color = Color(0.15, 0.22, 0.26, 0.7)
	else:
		sb.bg_color = Color(0.04, 0.08, 0.11, 0.92)
		sb.border_color = Color(color.r, color.g, color.b, 0.35)
	return sb


func _button(parent: Node, text: String, color: Color, width: int = 96) -> Button:
	var b := Button.new()
	var mobile := _mobile()
	b.text = Loc.localize(text)
	b.add_theme_font_size_override("font_size", 16 if mobile else 13)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.18))
	b.add_theme_color_override("font_pressed_color", color)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", _button_style(color, "normal"))
	b.add_theme_stylebox_override("hover", _button_style(color, "hover"))
	b.add_theme_stylebox_override("pressed", _button_style(color, "pressed"))
	b.add_theme_stylebox_override("focus", _button_style(color, "normal"))
	b.add_theme_stylebox_override("disabled", _button_style(color, "disabled"))
	if bool(Game.settings.get("high_contrast", false)):
		b.add_theme_constant_override("outline_size", 2)
		b.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	var final_width := maxi(width, 76) if mobile else width
	b.custom_minimum_size = Vector2(final_width, 44 if mobile else 34)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b


func _set_button_enabled(button: Button, enabled: bool, color: Color) -> void:
	## Disabled recipe buttons must read as greyed out, not just non-clickable.
	button.disabled = not enabled
	button.add_theme_color_override("font_color", color if enabled else MUTED)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.modulate = Color.WHITE if enabled else Color(1, 1, 1, 0.55)


func _cost_button(parent: Node, text: String, color: Color, width: int, cost: int) -> Button:
	var b := _button(parent, text, color, width)
	if Game.credits < cost:
		b.tooltip_text = "Not enough credits: need %d more" % (cost - Game.credits)
	return b


func _inputs_text(recipe: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in recipe["inputs"]:
		var role := DB.item_role(String(id)).to_upper()
		var tag := "[%s] " % role if not role.is_empty() else ""
		var need := int(recipe["inputs"][id])
		var text := "%s%s %d/%d" % [
			tag, DB.item_name(id),
			mini(Game.crafting_item_count_for(recipe, String(id)), need),
			need,
		]
		if String(id) == "coal" and Game.recipe_allows_coke(recipe):
			text += " (or coke %d)" % int(ceil(float(need) * 0.3))
		parts.append(text)
	return "IN:  " + "   ".join(parts)


func _outputs_text(recipe: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in recipe["outputs"]:
		parts.append("%s x%d" % [DB.item_name(id), int(recipe["outputs"][id])])
	return "   ".join(parts)


func _io_color(recipe: Dictionary) -> Color:
	if not Game.recipe_unlocked(recipe):
		return RED.darkened(0.15)
	return GREEN if Game.has_crafting_items_for(recipe, recipe["inputs"]) else RED.darkened(0.15)


func _ore_value_text(values: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in values:
		parts.append("%s %d" % [DB.item_name(String(id)), int(values[id])])
	return "   ".join(parts)


func _effects_text(effects: Dictionary) -> String:
	if effects.is_empty():
		return "no stat change"
	var parts := PackedStringArray()
	var labels := {
		"weapon_damage": "damage",
		"weapon_range": "range",
		"fire_rate": "fire rate",
		"weapon": "damage",
		"weapon_slow": "cycle time",
		"salvo": "salvo",
		"splash": "splash",
		"drone_count": "drones",
		"projectile_speed": "projectile speed",
		"mining": "mining",
		"cargo": "cargo",
		"shield": "shield",
		"speed": "speed",
		"fuel": "fuel",
		"salvage": "salvage",
		"trade": "trade",
		"scan_range": "scan range",
		"craft_speed": "build speed",
		"storage": "storage",
		"platform_yield": "platform yield",
		"defense": "scan defence",
		"repair": "repair cost",
		"auto_repair": "auto-repair",
		"accuracy": "accuracy",
	}
	var percent_keys := ["mining", "speed", "salvage", "trade", "craft_speed",
		"platform_yield", "defense", "fire_rate", "weapon_slow", "accuracy"]
	var integer_keys := ["cargo", "fuel", "salvo", "splash", "drone_count",
		"projectile_speed", "scan_range", "storage"]
	for key in effects:
		var k := String(key)
		var val := float(effects[key])
		if k == "drone_kind":
			continue
		if k == "repair":
			parts.append("repair cost -50%")
			continue
		if k == "autopilot":
			parts.append("autopilot module")
			continue
		if k == "auto_repair":
			val *= 100.0
		if k in percent_keys:
			val *= 100.0
		var suffix := "%" if k in percent_keys else ""
		var value_text := "%+.0f%s" % [val, suffix]
		if k not in percent_keys and k not in integer_keys:
			value_text = "%+.1f" % val
		if labels.has(k):
			parts.append("%s %s" % [String(labels[k]), value_text])
		else:
			parts.append("%s %s" % [k, value_text])
	return "   ".join(parts)


func _materials_text(materials: Dictionary) -> String:
	if materials.is_empty():
		return "none"
	var parts := PackedStringArray()
	for id in materials:
		parts.append("%s %d/%d" % [
			DB.item_name(String(id)),
			mini(Game.crafting_item_count(String(id)), int(materials[id])),
			int(materials[id]),
		])
	return "   ".join(parts)


func _gate_text(reqs) -> String:
	if reqs.is_empty():
		return "none"
	var parts := PackedStringArray()
	for req in reqs:
		var rid := String(req)
		var label := rid
		var skill := DB.skill_by_id(rid)
		var bp := DB.blueprint_by_id(rid)
		if not skill.is_empty():
			label = String(skill.get("name", rid))
		elif not bp.is_empty():
			label = String(bp.get("name", rid))
		parts.append(label + ("  [OK]" if Game.requirement_met(rid) else ""))
	return "  ".join(parts)


func _blueprint_unlock_text(b: Dictionary) -> String:
	if b.has("unlocks_recipe"):
		return DB.recipe_by_id(String(b["unlocks_recipe"])).get("name", String(b["unlocks_recipe"]))
	if b.has("unlocks_module"):
		return String(DB.module_data(String(b["unlocks_module"])).get("name", b["unlocks_module"]))
	if b.has("unlocks_ship"):
		return String(DB.ship_data(String(b["unlocks_ship"])).get("name", b["unlocks_ship"]))
	return "unknown"


func _buy_price_text(id: String) -> String:
	var price := Game.buy_price(id, 1)
	var stock := Game.market_stock_for(Game.current_system, id)
	if _mobile():
		return "%d cr  ·  %d in stock" % [price, stock]
	var mod := Game.local_price_modifier(Game.current_system, id) * Game.faction_buy_modifier(Game.current_system)
	if is_equal_approx(mod, 1.0):
		return "%d cr each  //  stock %d" % [price, stock]
	return "%d cr each  (x%.2f local)  //  stock %d" % [price, mod, stock]


func _sell_price_text(id: String) -> String:
	var price := Game.sell_price(id, 1)
	var gross := Game.sell_price_gross(id, 1)
	var tax_rate := Game.sell_tax_rate()
	if _mobile():
		return "%d cr net  (tax %d%%)" % [price, int(round(tax_rate * 100.0))]
	var mod := Game.local_price_modifier(Game.current_system, id) * Game.faction_sell_modifier(Game.current_system)
	if has_bonus_trade():
		mod *= 1.1
	if not is_equal_approx(mod, 1.0):
		return "%d cr net  (gross %d, tax %d%%, x%.2f local)" % [
			price, gross, int(round(tax_rate * 100.0)), mod]
	return "%d cr net  (gross %d, territory tax %d%%)" % [
		price, gross, int(round(tax_rate * 100.0))]


func _standing(rep: int) -> String:
	if rep >= 30:
		return "ALLIED"
	if rep >= 10:
		return "FRIENDLY"
	if rep <= -20:
		return "HOSTILE"
	if rep <= -5:
		return "WARY"
	return "NEUTRAL"


func has_bonus_trade() -> bool:
	return Game.has_skill("command2")


func _requirement_text(reqs) -> String:
	if reqs.is_empty():
		return "none"
	var names := PackedStringArray()
	for req in reqs:
		var s := DB.skill_by_id(String(req))
		names.append(String(s.get("name", req)) + ("  [OK]" if Game.has_skill(String(req)) else ""))
	return "  ".join(names)


func _duration_text(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	if total < 60:
		return "%ds" % total
	return "%dm %02ds" % [total / 60, total % 60]


func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
