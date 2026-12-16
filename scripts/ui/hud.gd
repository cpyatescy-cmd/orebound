extends CanvasLayer
class_name HUD
## In-flight heads-up display: ship status, objectives, contracts, tracked build,
## prompts, radar, and a notification bar that always renders above station menus.

const ACCENT := Color("#54e6ff")
const GOLD := Color("#ffb454")
const GREEN := Color("#4dffa0")
const RED := Color("#ff5470")
const MUTED := Color("#5d7687")
const TEXT := Color("#d5e9f4")
const FAINT := Color("#314655")
const PANEL_BG := Color(0.03, 0.06, 0.11, 0.82)
const NavHighlightScript := preload("res://scripts/ui/nav_highlight.gd")

const RECENT_OBJECTIVE_TIME := 5.0
const TOAST_HOME_Y := 14.0

var main

var _root: Control
var _system_label: Label
var _pilot_label: Label
var _ship_label: Label
var _credits: Label
var _hull_label: Label
var _hull_bar: ProgressBar
var _hull_fill: StyleBoxFlat
var _shield_label: Label
var _shield_bar: ProgressBar
var _shield_fill: StyleBoxFlat
var _cargo_label: Label
var _cargo_bar: ProgressBar
var _cargo_fill: StyleBoxFlat
var _fuel_label: Label
var _fuel_bar: ProgressBar
var _fuel_fill: StyleBoxFlat
var _fuel_status_label: Label
var _combat_status_label: Label
var _platform_label: Label
var _heat_label: Label
var _event_label: Label
var _contract_label: Label
var _contract_slots_label: Label
var _speed: Label
var _prompt: Label
var _warning: Label
var _objectives_box: VBoxContainer
var _objectives_panel: Control
var _last_log_viewport := Vector2.ZERO
var _minimap: Minimap
var _poi_arrow: Label
var _poi_text: Label
var _ore_markers: Array = []
var _nav_arrow: Label
var _nav_text: Label
var _nav_highlight: Control
var _chat_panel: PanelContainer
var _chat_label: Label
var _chat_input: LineEdit
var _chat_body: VBoxContainer
var _chat_minimize_btn: Button
var _chat_minimized := false

var _track_box: VBoxContainer
var _track_name: Label
var _track_detail: Label
var _track_status: Label

var _log_mode := "objectives"
var _log_dirty := true
var _log_signature := ""
var _objectives_tab: Button
var _contracts_tab: Button
var _campaign_tab: Button
var _story_tab: Button
var _log_progress_label: Label
var _log_timer := 0.0
var _contract_time_labels: Dictionary = {}

var _known_completed: Dictionary = {}
var _recent_completed: Dictionary = {}
var _first_log := true

var _log_layer: CanvasLayer
var _log_root: Control
var _log_title: Label
var _objectives_scroll: ScrollContainer
var _log_toggle: Button
var _log_expanded := true
var _docked_state := false
var _pre_dock_mode := "objectives"
var _personal_button: Button
var _personal_menu: PopupMenu
var _avatar_picker: PopupPanel
var _avatar_picker_buttons: Array = []

var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast: Label
var _toast_queue: Array = []
var _toast_busy := false
var _toast_tween: Tween
var _toast_y := TOAST_HOME_Y
var _toast_width := 800.0
var _status_panel: Control
var _last_touch_ui := false

var _ticker_layer: CanvasLayer
var _ticker_panel: PanelContainer
var _ticker_label: Label
var _ticker_clip: Control
var _ticker_timer := 0.0
var _ticker_scroll := 0.0
var _ticker_text := ""
var _offer_layer: CanvasLayer
var _offer_panel: PanelContainer
var _offer_title: Label
var _offer_text: Label
var _offer_time: Label
var _dialogue_layer: CanvasLayer
var _dialogue_dim: ColorRect
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_role: Label
var _dialogue_text: Label
var _dialogue_count: Label
var _dialogue_continue: Button
var _dialogue_skip: Button
var _dialogue_source := ""
var _dialogue_portrait: TextureRect
var _dialogue_scene: TextureRect
var _dialogue_textures: Dictionary = {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# The mission log lives on its own higher layer so it stays readable above
	# the station window and its dimmed backdrop.
	_log_layer = CanvasLayer.new()
	_log_layer.layer = 45
	add_child(_log_layer)
	_log_root = Control.new()
	_log_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_layer.add_child(_log_root)

	_build_status_panel()
	_build_objectives_panel()
	_build_bottom_bar()
	_build_toast()
	_build_ticker()
	_build_chat()
	_build_npc_offer()
	_build_dialogue()
	_log_expanded = not Game.is_mobile()
	_apply_log_visibility()

	Game.changed.connect(_refresh)
	Game.toast.connect(_on_toast)
	Net.chat_received.connect(_on_chat_received)
	Game.dialogue_changed.connect(_on_dialogue_changed)
	Game.dialogue_finished.connect(_on_dialogue_finished)
	if not Game.dialogue_active.is_empty():
		_on_dialogue_changed(Game.dialogue_active)
	_refresh()
	_refresh_chat()


# ------------------------------------------------------------------ build

func _build_status_panel() -> void:
	var mobile := Game.is_mobile()
	var v := _panel(_root, Vector2(18, 18), Vector2(300 if mobile else 340, 0))
	_status_panel = v.get_parent() as Control

	var title := _label(v, "ORE  BOUND", 20 if mobile else 22, ACCENT)
	title.add_theme_constant_override("outline_size", 0)
	title.visible = not mobile

	_pilot_label = _label(v, "PILOT", 10 if mobile else 11, MUTED)
	_system_label = _label(v, "SOL BELT", 10 if mobile else 11, MUTED)
	_ship_label = _label(v, "KESTREL-7 SURVEYOR", 12 if mobile else 13, TEXT)

	_credits = _label(v, "0 cr", 18 if mobile else 20, GOLD)
	v.add_child(_spacer(4))

	_hull_label = _label(v, "HULL  0 / 0", 11 if mobile else 12, MUTED)
	_hull_bar = _bar(v, Color("#ff6b6b"))
	_hull_fill = _hull_bar.get_theme_stylebox("fill")

	_shield_label = _label(v, "SHIELD  0 / 0", 11 if mobile else 12, MUTED)
	_shield_bar = _bar(v, Color("#4fd1ff"))
	_shield_fill = _shield_bar.get_theme_stylebox("fill")

	_cargo_label = _label(v, "CARGO  0 / 0", 11 if mobile else 12, MUTED)
	_cargo_bar = _bar(v, Color("#4fd1ff"))
	_cargo_fill = _cargo_bar.get_theme_stylebox("fill")

	_fuel_label = _label(v, "FUEL  0 / 0", 11 if mobile else 12, MUTED)
	_fuel_bar = _bar(v, Color("#6ee7a8"))
	_fuel_fill = _fuel_bar.get_theme_stylebox("fill")
	_fuel_status_label = _label(v, "", 10, GREEN)
	_combat_status_label = _label(v, "", 10, RED)
	_combat_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combat_status_label.custom_minimum_size = Vector2(270 if mobile else 300, 0)

	_platform_label = _label(v, "PROPERTY  //  NO CLAIMS  //  NO OUTPOST", 11, MUTED)
	_heat_label = _label(v, "HEAT  0  //  KILLS  0  //  ESCORTS  0", 10, MUTED)
	_event_label = _label(v, "NO ACTIVE SYSTEM EVENTS", 10, MUTED)
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_label.custom_minimum_size = Vector2(270 if mobile else 300, 0)
	# Phones get the compact flight card: hull/shield/cargo/fuel plus the
	# contextual combat line. Property, heat and event prose live in the station
	# and the mission log instead of taking over the top-left corner.
	_platform_label.visible = not mobile
	_heat_label.visible = not mobile
	_event_label.visible = not mobile

	_track_box = VBoxContainer.new()
	_track_box.add_theme_constant_override("separation", 3)
	_track_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_box.visible = false
	v.add_child(_track_box)
	_track_box.add_child(_spacer(5))
	_label(_track_box, "TRACKED BUILD", 10, GOLD)
	_track_name = _label(_track_box, "", 14, TEXT)
	_track_detail = _label(_track_box, "", 11, MUTED)
	_track_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_track_detail.custom_minimum_size = Vector2(270 if mobile else 300, 0)
	_track_status = _label(_track_box, "", 11, GREEN)


func _build_objectives_panel() -> void:
	var mobile := Game.is_mobile()
	var v := _panel(_log_root, Vector2(1224, 18), Vector2(358, 0))
	v.add_theme_constant_override("separation", 7)
	_objectives_panel = v.get_parent() as Control

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	_log_title = _label(head, "MISSION LOG", 13, ACCENT)
	_log_title.visible = not mobile

	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(space)

	_log_toggle = Button.new()
	_log_toggle.flat = true
	_log_toggle.focus_mode = Control.FOCUS_NONE
	_log_toggle.add_theme_font_size_override("font_size", 16)
	_log_toggle.add_theme_color_override("font_color", ACCENT)
	_log_toggle.custom_minimum_size = Vector2(34, 34)
	_log_toggle.tooltip_text = "Expand or collapse the mission log"
	_log_toggle.pressed.connect(_toggle_log)
	_log_toggle.visible = mobile
	head.add_child(_log_toggle)

	var tab_shell := PanelContainer.new()
	tab_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shell_sb := StyleBoxFlat.new()
	shell_sb.bg_color = Color(0.02, 0.05, 0.09, 0.9)
	shell_sb.border_color = Color(0.22, 0.4, 0.55, 0.5)
	shell_sb.set_border_width_all(1)
	shell_sb.set_corner_radius_all(6)
	shell_sb.content_margin_left = 3
	shell_sb.content_margin_right = 3
	shell_sb.content_margin_top = 3
	shell_sb.content_margin_bottom = 3
	tab_shell.add_theme_stylebox_override("panel", shell_sb)
	v.add_child(tab_shell)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 3)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_shell.add_child(tabs)
	_objectives_tab = _tab_button(tabs, "OBJECTIVES", "objectives")
	_contracts_tab = _tab_button(tabs, "CONTRACTS", "contracts")
	_story_tab = _tab_button(tabs, "STORY", "story")

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 236)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(scroll)
	_objectives_scroll = scroll

	_objectives_box = VBoxContainer.new()
	_objectives_box.custom_minimum_size = Vector2(318, 0)
	_objectives_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objectives_box.add_theme_constant_override("separation", 7)
	scroll.add_child(_objectives_box)

	var progress_line := HSeparator.new()
	progress_line.add_theme_constant_override("separation", 1)
	progress_line.modulate = Color(1, 1, 1, 0.15)
	progress_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(progress_line)
	_log_progress_label = _label(v, "IN PROGRESS", 10, GOLD)
	_log_progress_label.tooltip_text = "Current campaign / mission progress. This line stays fixed while the log scrolls."

	var footer := HSeparator.new()
	footer.add_theme_constant_override("separation", 2)
	footer.modulate = Color(1, 1, 1, 0.25)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(footer)
	var personal_row := HBoxContainer.new()
	personal_row.add_theme_constant_override("separation", 8)
	v.add_child(personal_row)
	_personal_button = Button.new()
	_personal_button.icon = load(Game.player_avatar_path()) as Texture2D
	_personal_button.expand_icon = true
	_personal_button.flat = true
	_personal_button.focus_mode = Control.FOCUS_NONE
	_personal_button.custom_minimum_size = Vector2(68, 68)
	_personal_button.tooltip_text = "Personal: Skills, Research, Cargo, Story"
	_personal_button.pressed.connect(_toggle_personal_menu)
	_personal_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	personal_row.add_child(_personal_button)
	_personal_menu = PopupMenu.new()
	_personal_menu.add_item(Loc.t("tab.skills", "Skills"), 0)
	_personal_menu.add_item(Loc.t("tab.research", "Research"), 1)
	_personal_menu.add_item(Loc.t("tab.story", "Story"), 2)
	_personal_menu.add_item("CHANGE AVATAR", 3)
	_personal_menu.id_pressed.connect(_on_personal_menu_id)
	add_child(_personal_menu)
	var personal_info := VBoxContainer.new()
	personal_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	personal_info.add_theme_constant_override("separation", 2)
	personal_row.add_child(personal_info)
	_contract_label = _label(personal_info, "REP 0  ·  PTS 0 unspent", 10, MUTED)
	_contract_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contract_label.tooltip_text = "REP = faction reputation. PTS = unspent skill points."
	_contract_slots_label = _label(personal_info, "CONTRACTS 0 / 0 active slots", 10, GOLD)
	_contract_slots_label.tooltip_text = "Active contracts / available contract slots. Turn-ins pay credits, reputation and skill points."
	_style_log_tabs()


func _log_tab_style(active: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(0.12, 0.25, 0.36, 0.95)
		sb.border_color = ACCENT
	elif hover:
		sb.bg_color = Color(0.08, 0.15, 0.22, 0.9)
		sb.border_color = Color(0.3, 0.5, 0.65, 0.5)
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2 if active else 1
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _toggle_log() -> void:
	_log_expanded = not _log_expanded
	_apply_log_visibility()


func _toggle_personal_menu() -> void:
	if _personal_menu == null or _personal_button == null:
		return
	_personal_menu.position = Vector2i(
		_personal_button.global_position + Vector2(0, _personal_button.size.y + 4))
	_personal_menu.popup()


func _on_personal_menu_id(id: int) -> void:
	if id == 3:
		_open_avatar_picker()
		return
	var titles := [
		Loc.t("tab.skills", "Skills"),
		Loc.t("tab.research", "Research"),
		Loc.t("tab.story", "Story"),
	]
	if id < 0 or id >= titles.size():
		return
	if main != null and main.station_ui != null and main.station_ui.is_open():
		main.station_ui._select_page_by_title(String(titles[id]))
	else:
		Game.toast.emit("Dock at a station to open personal pages", Color("#ffb454"))


func _open_avatar_picker() -> void:
	if _avatar_picker == null:
		_build_avatar_picker()
	_update_avatar_picker_selection()
	_avatar_picker.reset_size()
	_avatar_picker.position = Vector2i(
		_personal_button.global_position + Vector2(-100, _personal_button.size.y + 6))
	_avatar_picker.popup()


func _build_avatar_picker() -> void:
	_avatar_picker = PopupPanel.new()
	add_child(_avatar_picker)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_avatar_picker.add_child(grid)
	_avatar_picker_buttons.clear()
	for i in range(Game.AVATAR_IDS.size()):
		var pid := String(Game.AVATAR_IDS[i])
		var btn := Button.new()
		btn.icon = load(Game.avatar_path(pid)) as Texture2D
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(64, 64)
		btn.tooltip_text = Game.avatar_label(pid)
		btn.pressed.connect(_select_avatar.bind(i))
		grid.add_child(btn)
		_avatar_picker_buttons.append(btn)


func _update_avatar_picker_selection() -> void:
	for i in range(_avatar_picker_buttons.size()):
		var btn: Button = _avatar_picker_buttons[i]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.modulate = Color.WHITE if String(Game.AVATAR_IDS[i]) == Game.player_avatar \
			else Color(0.55, 0.55, 0.6, 1.0)


func _select_avatar(index: int) -> void:
	if index < 0 or index >= Game.AVATAR_IDS.size():
		return
	Game.set_player_avatar(String(Game.AVATAR_IDS[index]))
	if _personal_button != null:
		_personal_button.icon = load(Game.player_avatar_path()) as Texture2D
	_update_avatar_picker_selection()
	if _avatar_picker != null:
		_avatar_picker.hide()
	Game.toast.emit("%s selected" % Game.avatar_label(Game.player_avatar), Color("#54e6ff"))


func _apply_log_visibility() -> void:
	var mobile := Game.is_mobile()
	var body := _log_expanded or not mobile
	if _contract_label != null:
		_contract_label.visible = body
	if _personal_button != null:
		_personal_button.visible = body
	if _contract_slots_label != null:
		_contract_slots_label.visible = body
	if _log_progress_label != null:
		_log_progress_label.visible = body
	if _objectives_scroll != null:
		_objectives_scroll.visible = body
		_objectives_scroll.custom_minimum_size = Vector2(330, 320 if mobile else 236)
	if _objectives_panel != null:
		# While expanded on a phone the log sits over the action cluster; block
		# touches from falling through to the buttons underneath it.
		_objectives_panel.mouse_filter = Control.MOUSE_FILTER_STOP \
			if mobile and _log_expanded else Control.MOUSE_FILTER_IGNORE
	if _log_toggle != null:
		_log_toggle.text = "▾" if _log_expanded else "▸"
		_log_toggle.visible = mobile
	_last_log_viewport = Vector2.ZERO
	_update_log_panel_position()


func _build_bottom_bar() -> void:
	_prompt = Label.new()
	_prompt.position = Vector2(380, 688)
	_prompt.size = Vector2(840, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.add_theme_color_override("font_color", TEXT)
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.92))
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt)

	_warning = Label.new()
	_warning.position = Vector2(380, 720)
	_warning.size = Vector2(840, 26)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_font_size_override("font_size", 15)
	_warning.add_theme_color_override("font_color", RED)
	_warning.add_theme_constant_override("outline_size", 4)
	_warning.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.92))
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_warning)

	_minimap = Minimap.new()
	_minimap.main = main
	_minimap.position = Vector2(1600 - 298, 900 - 316)
	_root.add_child(_minimap)

	_speed = Label.new()
	_speed.position = Vector2(1600 - 298, 900 - 30)
	_speed.size = Vector2(200, 20)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed.add_theme_font_size_override("font_size", 12)
	_speed.add_theme_color_override("font_color", MUTED)
	_root.add_child(_speed)


func _build_ticker() -> void:
	_ticker_layer = CanvasLayer.new()
	_ticker_layer.layer = 55
	add_child(_ticker_layer)
	_ticker_panel = PanelContainer.new()
	_ticker_panel.position = Vector2(350, 854)
	_ticker_panel.size = Vector2(900, 34)
	_ticker_panel.custom_minimum_size = Vector2(900, 34)
	_ticker_panel.visible = false
	_ticker_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.95)
	sb.border_color = Color(0.75, 0.35, 0.9, 0.7)
	sb.border_width_top = 2
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_ticker_panel.add_theme_stylebox_override("panel", sb)
	_ticker_layer.add_child(_ticker_panel)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticker_panel.add_child(row)
	var live := Label.new()
	live.text = "◉ LIVE"
	live.add_theme_font_size_override("font_size", 10)
	live.add_theme_color_override("font_color", Color("#ff6b6b"))
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(live)
	var clip := Control.new()
	clip.clip_contents = true
	clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip.custom_minimum_size = Vector2(0, 22)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(clip)
	_ticker_clip = clip
	_ticker_label = Label.new()
	_ticker_label.add_theme_font_size_override("font_size", 12)
	_ticker_label.add_theme_color_override("font_color", Color("#e0c4ff"))
	_ticker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticker_label.position = Vector2(0, 2)
	clip.add_child(_ticker_label)


func _build_chat() -> void:
	_chat_panel = PanelContainer.new()
	_chat_panel.position = Vector2(18, 700)
	_chat_panel.custom_minimum_size = Vector2(420, 150)
	_chat_panel.visible = false
	_chat_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.92)
	sb.border_color = Color(0.28, 0.55, 0.75, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	_chat_panel.add_theme_stylebox_override("panel", sb)
	_log_root.add_child(_chat_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_chat_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	v.add_child(head)
	_label(head, "SECTOR CHAT", 11, ACCENT)
	var hint := _label(head, "T to talk", 10, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_minimize_btn = Button.new()
	_chat_minimize_btn.text = "-"
	_chat_minimize_btn.flat = true
	_chat_minimize_btn.focus_mode = Control.FOCUS_NONE
	_chat_minimize_btn.custom_minimum_size = Vector2(24, 20)
	_chat_minimize_btn.add_theme_font_size_override("font_size", 13)
	_chat_minimize_btn.add_theme_color_override("font_color", MUTED)
	_chat_minimize_btn.tooltip_text = "Minimize sector chat"
	_chat_minimize_btn.pressed.connect(_toggle_chat_minimized)
	head.add_child(_chat_minimize_btn)

	_chat_body = VBoxContainer.new()
	_chat_body.add_theme_constant_override("separation", 4)
	v.add_child(_chat_body)
	_chat_label = Label.new()
	_chat_label.custom_minimum_size = Vector2(330, 92)
	_chat_label.add_theme_font_size_override("font_size", 11)
	_chat_label.add_theme_color_override("font_color", TEXT)
	_chat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_label.clip_text = true
	_chat_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_body.add_child(_chat_label)

	_chat_input = LineEdit.new()
	_chat_input.visible = false
	_chat_input.placeholder_text = "Message  //  Enter sends  //  Esc cancels"
	_chat_input.custom_minimum_size = Vector2(330, 26)
	_chat_input.add_theme_font_size_override("font_size", 12)
	_chat_input.text_submitted.connect(_submit_chat)
	_chat_input.focus_exited.connect(_close_chat_input)
	_chat_body.add_child(_chat_input)


func _toggle_chat_minimized() -> void:
	_chat_minimized = not _chat_minimized
	if _chat_body != null and is_instance_valid(_chat_body):
		_chat_body.visible = not _chat_minimized
	if _chat_minimize_btn != null and is_instance_valid(_chat_minimize_btn):
		_chat_minimize_btn.text = "+" if _chat_minimized else "-"
		_chat_minimize_btn.tooltip_text = "Expand sector chat" if _chat_minimized else "Minimize sector chat"
	if _chat_panel != null and is_instance_valid(_chat_panel):
		_chat_panel.custom_minimum_size = Vector2(0, 34 if _chat_minimized else 150)
	_last_log_viewport = Vector2.ZERO
	_update_log_panel_position()


func _build_npc_offer() -> void:
	var mobile := Game.is_mobile()
	_offer_layer = CanvasLayer.new()
	_offer_layer.layer = 48
	add_child(_offer_layer)
	_offer_panel = PanelContainer.new()
	_offer_panel.position = Vector2(380, 96)
	_offer_panel.custom_minimum_size = Vector2(820, 0)
	_offer_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.11, 0.97)
	sb.border_color = Color(0.72, 0.56, 0.28, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 16 if mobile else 14
	sb.content_margin_right = 16 if mobile else 14
	sb.content_margin_top = 12 if mobile else 9
	sb.content_margin_bottom = 12 if mobile else 9
	_offer_panel.add_theme_stylebox_override("panel", sb)
	_offer_layer.add_child(_offer_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8 if mobile else 5)
	_offer_panel.add_child(v)
	_offer_title = _label(v, "NPC HAIL", 13 if mobile else 11, GOLD)
	_offer_text = _label(v, "", 14 if mobile else 12, TEXT)
	_offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_text.custom_minimum_size = Vector2(780, 0)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_offer_time = _label(row, "EXPIRES", 12 if mobile else 10, MUTED)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var accept := Button.new()
	accept.text = "ACCEPT"
	accept.custom_minimum_size = Vector2(150 if mobile else 120, 44 if mobile else 30)
	accept.add_theme_font_size_override("font_size", 15 if mobile else 12)
	accept.add_theme_color_override("font_color", GREEN)
	accept.pressed.connect(func():
		Game.accept_npc_offer()
		_update_npc_offer_panel()
	)
	row.add_child(accept)
	var decline := Button.new()
	decline.text = "DECLINE"
	decline.custom_minimum_size = Vector2(140 if mobile else 110, 44 if mobile else 30)
	decline.add_theme_font_size_override("font_size", 15 if mobile else 12)
	decline.add_theme_color_override("font_color", MUTED)
	decline.pressed.connect(func():
		Game.decline_npc_offer()
		_update_npc_offer_panel()
	)
	row.add_child(decline)


func _build_dialogue() -> void:
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.layer = 80
	add_child(_dialogue_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(root)

	_dialogue_dim = ColorRect.new()
	_dialogue_dim.color = Color(0.0, 0.0, 0.0, 0.55)
	_dialogue_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_dim.visible = false
	root.add_child(_dialogue_dim)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.position = Vector2(248, 430)
	_dialogue_panel.custom_minimum_size = Vector2(940, 0)
	_dialogue_panel.visible = false
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.09, 0.98)
	sb.border_color = Color(0.72, 0.56, 0.28, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_dialogue_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_dialogue_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(v)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	_dialogue_portrait = TextureRect.new()
	_dialogue_portrait.custom_minimum_size = Vector2(104, 128)
	_dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dialogue_portrait.clip_contents = true
	_dialogue_portrait.visible = false
	body.add_child(_dialogue_portrait)
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 5)
	body.add_child(text_col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	text_col.add_child(head)
	_dialogue_speaker = _label(head, "COMMS", 18, GOLD)
	_dialogue_role = _label(head, "", 10, MUTED)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_dialogue_count = _label(head, "", 10, MUTED)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	text_col.add_child(content)
	_dialogue_text = _label(content, "", 14, TEXT)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size = Vector2(540, 0)
	_dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_scene = TextureRect.new()
	_dialogue_scene.custom_minimum_size = Vector2(200, 118)
	_dialogue_scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dialogue_scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_dialogue_scene.clip_contents = true
	_dialogue_scene.visible = false
	content.add_child(_dialogue_scene)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	v.add_child(footer)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	_dialogue_skip = Button.new()
	_dialogue_skip.text = "SKIP INTRO"
	_dialogue_skip.custom_minimum_size = Vector2(130, 32)
	_dialogue_skip.add_theme_font_size_override("font_size", 12)
	_dialogue_skip.add_theme_color_override("font_color", MUTED)
	_dialogue_skip.visible = false
	_dialogue_skip.pressed.connect(Game.clear_dialogue)
	footer.add_child(_dialogue_skip)
	_dialogue_continue = Button.new()
	_dialogue_continue.text = "CONTINUE"
	_dialogue_continue.custom_minimum_size = Vector2(140, 32)
	_dialogue_continue.add_theme_font_size_override("font_size", 12)
	_dialogue_continue.add_theme_color_override("font_color", GREEN)
	_dialogue_continue.pressed.connect(Game.advance_dialogue)
	footer.add_child(_dialogue_continue)


func _on_dialogue_changed(line: Dictionary) -> void:
	if _dialogue_panel == null:
		return
	if line.is_empty():
		_dialogue_source = ""
		_refresh_dialogue_visibility()
		return
	_dialogue_panel.visible = _root.visible and not line.is_empty()
	var color := Color(String(line.get("speaker_color", "#ffcf6b")))
	_dialogue_speaker.text = String(line.get("speaker_name", "COMMS")).to_upper()
	_dialogue_speaker.add_theme_color_override("font_color", color)
	_dialogue_role.text = String(line.get("speaker_role", "Incoming transmission"))
	var portrait := _dialogue_texture(String(line.get("speaker_portrait", "")))
	_dialogue_portrait.texture = portrait
	_dialogue_portrait.visible = portrait != null
	var scene_texture := _dialogue_texture(String(line.get("scene", "")))
	_dialogue_scene.texture = scene_texture
	_dialogue_scene.visible = scene_texture != null
	_dialogue_text.text = String(line.get("text", ""))
	var total := Game.dialogue_queue.size() + 1
	_dialogue_count.text = "TRANSMISSION  //  %d REMAINING" % total
	_dialogue_source = String(line.get("dialogue_source", ""))
	_dialogue_skip.visible = _dialogue_source == "intro"
	_dialogue_continue.text = "CLOSE" if Game.dialogue_queue.is_empty() else "CONTINUE"
	if _dialogue_continue.visible and _dialogue_continue.is_inside_tree():
		_dialogue_continue.grab_focus()
	var sb := _dialogue_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = color
	var vp := get_viewport().get_visible_rect().size
	_dialogue_panel.position = Vector2(
		minf(maxf(18.0, (vp.x - 940.0) * 0.5), maxf(18.0, vp.x - 394.0 - 940.0 - 18.0)),
		maxf(70.0, vp.y - 470.0))
	_refresh_dialogue_visibility()


func _dialogue_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _dialogue_textures.has(path):
		return _dialogue_textures[path] as Texture2D
	var texture: Texture2D = load(path) as Texture2D
	_dialogue_textures[path] = texture
	return texture


func _on_dialogue_finished(_source: String) -> void:
	_dialogue_source = ""
	_refresh_dialogue_visibility()
	if main != null and main.station_ui != null and main.station_ui.is_open():
		main.station_ui.restore_focus()


func _refresh_dialogue_visibility() -> void:
	if _dialogue_panel == null:
		return
	var active := _root.visible and not Game.dialogue_active.is_empty()
	_dialogue_panel.visible = active
	if _dialogue_dim != null:
		_dialogue_dim.visible = active
	if not active:
		# A hidden CONTINUE button must not keep keyboard/gamepad focus after
		# the transmission ends, or the station's menu cannot be navigated.
		if _dialogue_continue != null:
			_dialogue_continue.release_focus()
		if _dialogue_skip != null:
			_dialogue_skip.release_focus()
	# Treat a transmission as a modal: clear the top status, mission log and
	# minimap so the portrait panel never fights the flight chrome for space.
	if _status_panel != null:
		_status_panel.visible = not active
	if _objectives_panel != null:
		_objectives_panel.visible = not active and not (_docked_state and Game.is_mobile())
	if _minimap != null:
		_minimap.visible = not active and not (Game.is_mobile() and _log_expanded)
	if _speed != null:
		_speed.visible = not active and not (Game.is_mobile() and _log_expanded)
	if _prompt != null:
		_prompt.visible = not active and not Game.touch_controls_visible()
	if _warning != null:
		_warning.visible = not active


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible or Game.dialogue_active.is_empty():
		return
	if event.is_action_pressed("ui_accept"):
		Game.advance_dialogue()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _dialogue_source == "intro":
		Game.clear_dialogue()
		get_viewport().set_input_as_handled()


func _update_npc_offer_panel() -> void:
	if _offer_panel == null or not is_instance_valid(_offer_panel):
		return
	var show := not Game.npc_offer.is_empty() and _root.visible
	_offer_panel.visible = show
	if not show:
		return
	_offer_title.text = "NPC HAIL  //  %s" % String(Game.npc_offer.get("from_name", "Faction Ship")).to_upper()
	_offer_text.text = String(Game.npc_offer.get("text", ""))
	_offer_time.text = "EXPIRES %ds" % int(ceil(Game.npc_offer_remaining))


func _update_fuel_status() -> void:
	if _fuel_status_label == null or _fuel_bar == null or _fuel_label == null:
		return
	_fuel_bar.max_value = Game.fuel_max
	_fuel_bar.value = Game.fuel
	_fuel_label.text = "FUEL  %d / %d" % [int(Game.fuel), int(Game.fuel_max)]
	_fuel_fill.bg_color = Color("#ff6b6b") if Game.fuel < Game.fuel_max * 0.2 else Color("#6ee7a8")
	var parts := PackedStringArray()
	if Game.fuel <= 0.0:
		parts.append("EMERGENCY ION DRIVE  //  10% MAX SPEED")
	elif Game.fuel < Game.fuel_max * 0.5:
		parts.append("LOW FUEL  //  %d%%  //  REFUEL AT STATION" % int(round(
			Game.fuel / maxf(1.0, Game.fuel_max) * 100.0)))
	if Game.fuel_regen_rate > 0.01:
		parts.append("SOLAR COLLECTION  //  +%.1f FUEL/S" % Game.fuel_regen_rate)
	_fuel_status_label.text = "   ".join(parts)
	_fuel_status_label.add_theme_color_override("font_color",
		GOLD if Game.fuel <= 0.0 or Game.fuel < Game.fuel_max * 0.5 else GREEN)


func _update_poi_direction() -> void:
	if main == null or not is_instance_valid(main.ship) or _root == null:
		return
	if _poi_arrow == null:
		_poi_arrow = Label.new()
		_poi_arrow.text = "▲"
		_poi_arrow.add_theme_font_size_override("font_size", 26)
		_poi_arrow.add_theme_color_override("font_color", GOLD)
		_poi_arrow.add_theme_constant_override("outline_size", 4)
		_poi_arrow.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		_poi_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_poi_arrow)
		_poi_text = Label.new()
		_poi_text.add_theme_font_size_override("font_size", 10)
		_poi_text.add_theme_color_override("font_color", GOLD)
		_poi_text.add_theme_constant_override("outline_size", 3)
		_poi_text.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		_poi_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_poi_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_poi_text)
	if not main.has_method("nearest_anomaly") or _minimap == null:
		_poi_arrow.visible = false
		_poi_text.visible = false
		return
	var reveal := float(_minimap.anomaly_reveal_range())
	var poi = main.nearest_anomaly(reveal)
	if poi == null or not is_instance_valid(poi):
		_poi_arrow.visible = false
		_poi_text.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var ship_pos: Vector2 = main.ship.get_global_transform_with_canvas().origin
	var poi_pos: Vector2 = poi.get_global_transform_with_canvas().origin
	if Rect2(Vector2(48, 48), vp - Vector2(96, 96)).has_point(poi_pos):
		_poi_arrow.visible = false
		_poi_text.visible = false
		return
	var dir := (poi_pos - ship_pos)
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var half := vp * 0.5 - Vector2(96, 96)
	var edge := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var at := vp * 0.5 + dir * edge
	_poi_arrow.visible = true
	_poi_arrow.position = at - Vector2(13, 16)
	_poi_arrow.rotation = dir.angle() + PI * 0.5
	var dist := ship_pos.distance_to(poi_pos)
	_poi_text.visible = true
	_poi_text.text = "%s  //  %s" % [
		String(poi.display_name).to_upper(), _compact_distance(dist)]
	_poi_text.position = at - Vector2(110, -22)
	_poi_text.size = Vector2(220, 16)


func _compact_distance(pixels: float) -> String:
	var metres := maxf(1.0, pixels)
	if metres >= 1000.0:
		return "%.1f km" % (metres / 1000.0)
	return "%d m" % int(round(metres))


func _update_nav_destination() -> void:
	if main == null or _root == null:
		return
	if _nav_highlight == null or not is_instance_valid(_nav_highlight):
		_nav_highlight = NavHighlightScript.new()
		_nav_highlight.main = main
		_root.add_child(_nav_highlight)
		_root.move_child(_nav_highlight, 0)
	if _nav_arrow == null:
		_nav_arrow = Label.new()
		_nav_arrow.text = "▲"
		_nav_arrow.add_theme_font_size_override("font_size", 28)
		_nav_arrow.add_theme_color_override("font_color", ACCENT)
		_nav_arrow.add_theme_constant_override("outline_size", 4)
		_nav_arrow.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		_nav_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_nav_arrow)
		_nav_text = Label.new()
		_nav_text.add_theme_font_size_override("font_size", 11)
		_nav_text.add_theme_color_override("font_color", ACCENT)
		_nav_text.add_theme_constant_override("outline_size", 3)
		_nav_text.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		_nav_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_nav_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_nav_text)
	if Game.nav_destination.is_empty() or not is_instance_valid(main.ship):
		_nav_arrow.visible = false
		_nav_text.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var name := Game.nav_destination_name()
	var system := String(Game.nav_destination.get("system", ""))
	if system != Game.current_system:
		_nav_arrow.visible = false
		_nav_text.visible = true
		_nav_text.text = "DESTINATION  //  %s  //  OTHER SYSTEM" % name.to_upper()
		_nav_text.position = Vector2(vp.x * 0.5 - 180.0, 22.0)
		_nav_text.size = Vector2(360, 18)
		return
	var target: Vector2
	if main.has_method("nav_destination_screen_position"):
		target = main.nav_destination_screen_position()
	else:
		var world = main.get("world_root")
		if not (world is CanvasItem):
			_nav_arrow.visible = false
			_nav_text.visible = false
			return
		target = (world as CanvasItem).get_global_transform_with_canvas() * Game.nav_destination_pos()
	var ship_pos: Vector2 = main.ship.get_global_transform_with_canvas().origin
	if Rect2(Vector2(48, 48), vp - Vector2(96, 96)).has_point(target):
		_nav_arrow.visible = false
		_nav_text.visible = true
		_nav_text.text = "DESTINATION  //  %s  //  %s" % [
			name.to_upper(), _compact_distance(ship_pos.distance_to(target))]
		_nav_text.position = target - Vector2(180, 68)
		_nav_text.size = Vector2(360, 18)
		return
	var dir := (target - ship_pos)
	if dir.length() < 0.001:
		return
	dir = dir.normalized()
	var half := vp * 0.5 - Vector2(96, 96)
	var edge := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var at := vp * 0.5 + dir * edge
	_nav_arrow.visible = true
	_nav_arrow.position = at - Vector2(14, 18)
	_nav_arrow.rotation = dir.angle() + PI * 0.5
	_nav_text.visible = true
	_nav_text.text = "DESTINATION  //  %s  //  %s" % [
		name.to_upper(), _compact_distance(ship_pos.distance_to(target))]
	_nav_text.position = at - Vector2(180, -26)
	_nav_text.size = Vector2(360, 18)


func _update_tracked_ore_markers() -> void:
	if main == null or not is_instance_valid(main.ship) or _root == null:
		return
	var recipe := Game.tracked_recipe_data()
	if recipe.is_empty() or String(recipe.get("category", "")) != "refine":
		_hide_ore_markers()
		return
	var wanted := Game.tracked_recipe_base_ores()
	if wanted.is_empty():
		_hide_ore_markers()
		return
	var matches := _tracked_ore_matches(wanted)
	if matches.is_empty():
		_hide_ore_markers()
		return
	while _ore_markers.size() < 3:
		var arrow := Label.new()
		arrow.text = "▲"
		arrow.add_theme_font_size_override("font_size", 22)
		arrow.add_theme_color_override("font_color", GOLD)
		arrow.add_theme_constant_override("outline_size", 4)
		arrow.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(arrow)
		var text := Label.new()
		text.add_theme_font_size_override("font_size", 10)
		text.add_theme_color_override("font_color", GOLD)
		text.add_theme_constant_override("outline_size", 3)
		text.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(text)
		_ore_markers.append({ "arrow": arrow, "text": text })
	var vp := get_viewport().get_visible_rect().size
	var ship_screen: Vector2 = main.ship.get_global_transform_with_canvas().origin
	for i in range(_ore_markers.size()):
		var marker: Dictionary = _ore_markers[i]
		var arrow: Label = marker.get("arrow")
		var text: Label = marker.get("text")
		if i >= matches.size():
			arrow.visible = false
			text.visible = false
			continue
		var match: Dictionary = matches[i]
		var node = match.get("node")
		var ore := String(match.get("ore", ""))
		if node == null or not is_instance_valid(node):
			arrow.visible = false
			text.visible = false
			continue
		var target: Vector2 = node.get_global_transform_with_canvas().origin
		var dist := ship_screen.distance_to(target)
		var label_text := "TRACKED  %s  //  %s" % [DB.item_name(ore).to_upper(), _compact_distance(dist)]
		if Rect2(Vector2(48, 48), vp - Vector2(96, 96)).has_point(target):
			arrow.visible = false
			text.visible = true
			text.text = label_text
			text.position = target - Vector2(110, 44)
			text.size = Vector2(220, 16)
			continue
		var dir := target - ship_screen
		if dir.length() < 0.001:
			arrow.visible = false
			text.visible = false
			continue
		dir = dir.normalized()
		var half := vp * 0.5 - Vector2(96, 96)
		var edge := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var at := vp * 0.5 + dir * edge
		arrow.visible = true
		arrow.position = at - Vector2(11, 14)
		arrow.rotation = dir.angle() + PI * 0.5
		text.visible = true
		text.text = label_text
		text.position = at - Vector2(110, -20)
		text.size = Vector2(220, 16)


func _tracked_ore_matches(wanted: Array) -> Array:
	var out: Array = []
	for a in get_tree().get_nodes_in_group("asteroids"):
		if not is_instance_valid(a):
			continue
		var ore := ""
		for patch in a.patches:
			var pid := String((patch as Dictionary).get("ore", ""))
			if float(patch.get("remaining", 0.0)) > 0.01 and wanted.has(pid):
				ore = pid
				break
		if not ore.is_empty():
			out.append({ "node": a, "ore": ore })
	for rock in get_tree().get_nodes_in_group("large_asteroids"):
		if not is_instance_valid(rock):
			continue
		if wanted.has(String(rock.ore_id)):
			out.append({ "node": rock, "ore": String(rock.ore_id) })
		elif wanted.has(String(rock.secondary_id)):
			out.append({ "node": rock, "ore": String(rock.secondary_id) })
	if main != null and is_instance_valid(main.ship):
		var ship_pos: Vector2 = main.ship.global_position
		out.sort_custom(func(a, b):
			var na = a.get("node")
			var nb = b.get("node")
			return ship_pos.distance_squared_to(na.global_position) < ship_pos.distance_squared_to(nb.global_position)
		)
	return out


func _hide_ore_markers() -> void:
	for marker in _ore_markers:
		var arrow = marker.get("arrow")
		var text = marker.get("text")
		if arrow != null and is_instance_valid(arrow):
			arrow.visible = false
		if text != null and is_instance_valid(text):
			text.visible = false


func _update_combat_status() -> void:
	if _combat_status_label == null:
		return
	var parts := PackedStringArray()
	if Game.in_combat:
		parts.append("COMBAT ACTIVE  //  DOCKING LOCKED  //  %ds" % int(ceil(Game.combat_timer)))
	if Game.sensor_disruption_active():
		parts.append("SENSOR DISRUPTION  //  WEAPON RANGE CUT")
	if Game.ship_slow_active():
		parts.append("ENGINE TETHER  //  SPEED CUT")
	if Game.war_active():
		parts.append("WAR FRONT  //  %d%% INTENSITY" % int(round(Game.war_intensity() * 100.0)))
	var worst := Game.station_worst_need()
	if not worst.is_empty() and float(worst.get("value", 0.0)) > 0.82:
		parts.append("STATION SHORTAGE  //  %s" % String(worst.get("key", "")).to_upper())
	_combat_status_label.text = "   ".join(parts)
	_combat_status_label.add_theme_color_override("font_color", RED if Game.in_combat else GOLD)


func _refresh_chat() -> void:
	if _chat_label == null:
		return
	var lines := Net.chat_lines(7)
	if lines.is_empty():
		lines = ["No chat activity yet. Press T to open a channel."]
	_chat_label.text = "\n".join(lines)


func _on_chat_received(_from_name: String, _text: String, _channel: String) -> void:
	_refresh_chat()


func _update_chat_visibility() -> void:
	if _chat_panel == null:
		return
	var should_show := Net.active() and not Game.ui_menu_open and not Game.dialogue_busy()
	if _chat_panel.visible != should_show:
		_chat_panel.visible = should_show
		if should_show:
			_refresh_chat()
			_last_log_viewport = Vector2.ZERO
			_update_log_panel_position()
	if not should_show and _chat_input != null and _chat_input.visible:
		_close_chat_input()


func _open_chat() -> void:
	if _chat_input == null or not Net.active():
		return
	_chat_input.visible = true
	_chat_input.grab_focus()
	Game.ui_capture_text = true


func _close_chat_input() -> void:
	if _chat_input == null or not _chat_input.visible:
		return
	_chat_input.visible = false
	_chat_input.release_focus()
	Game.ui_capture_text = false


func _submit_chat(text: String) -> void:
	var clean := Net.sanitize_chat(text)
	if not clean.is_empty():
		Net.send_chat(clean)
	_chat_input.clear()
	_close_chat_input()


func _ticker_lane_width() -> float:
	if _ticker_clip != null and _ticker_clip.size.x > 20.0:
		return _ticker_clip.size.x
	return 820.0


func _process_ticker(delta: float) -> void:
	if _ticker_label == null:
		return
	_ticker_timer -= delta
	if _ticker_timer <= 0.0:
		_ticker_timer = 0.5
		var next := Game.event_ticker_text()
		if next != _ticker_text:
			var was_empty := _ticker_text.is_empty()
			_ticker_text = next
			_ticker_label.text = next
			if was_empty or not _ticker_panel.visible:
				_ticker_scroll = 0.0
				_ticker_label.position.x = _ticker_lane_width()
	if _ticker_text.is_empty():
		_ticker_panel.visible = false
		_ticker_scroll = 0.0
		return
	# The thumb controls own the bottom edge on phones; the event ticker would
	# sit underneath them, so hide it and let the status panel carry event state.
	_ticker_panel.visible = Game.current_station_key.is_empty() and not Game.touch_controls_visible()
	var lane := _ticker_lane_width()
	_ticker_scroll += delta * 65.0
	var text_width := _ticker_label.get_combined_minimum_size().x
	_ticker_label.position.x = lane - _ticker_scroll
	if _ticker_label.position.x < -text_width:
		_ticker_scroll = 0.0
		_ticker_label.position.x = lane


func _build_toast() -> void:
	# A dedicated CanvasLayer on top of everything (station UI included).
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 200
	add_child(_toast_layer)

	_toast_panel = PanelContainer.new()
	_toast_panel.position = Vector2(400, _toast_y)
	_toast_panel.size = Vector2(800, 44)
	_toast_panel.custom_minimum_size = Vector2(800, 44)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.12, 0.96)
	sb.border_color = Color(0.31, 0.56, 0.75, 0.85)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_toast_panel.add_theme_stylebox_override("panel", sb)
	_toast_panel.modulate.a = 0.0
	_toast_layer.add_child(_toast_panel)

	_toast = Label.new()
	_toast.text = ""
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast)


# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	_process_ticker(delta)
	_update_chat_visibility()
	var touch_ui := Game.touch_controls_visible()
	if touch_ui != _last_touch_ui:
		_last_touch_ui = touch_ui
		_last_log_viewport = Vector2.ZERO
	_update_docked_state()
	_update_log_panel_position()
	var desired_toast_y := _toast_home_y()
	if not is_equal_approx(desired_toast_y, _toast_y):
		_toast_y = desired_toast_y
		if not _toast_busy and _toast_panel != null:
			_toast_panel.position = Vector2(_toast_home_x(), _toast_y)
	_update_npc_offer_panel()
	_update_fuel_status()
	_update_poi_direction()
	_update_nav_destination()
	_update_tracked_ore_markers()
	_update_combat_status()
	if Net.active() and Input.is_action_just_pressed("chat") and _chat_input != null and not _chat_input.visible \
			and not Game.ui_menu_open and not Game.dialogue_busy() and not Game.ui_capture_text:
		_open_chat()
	if _chat_input != null and _chat_input.visible and Input.is_action_just_pressed("ui_cancel"):
		_close_chat_input()
	if main != null and is_instance_valid(main.ship):
		_speed.text = "%d m/s" % int(main.ship.velocity.length())

	# Continuous flight stats (fuel burn and shield regeneration do not raise the
	# state-change signal every frame).
	if _shield_bar != null:
		_shield_bar.value = Game.shield
		_shield_label.text = "%s  %d / %d" % [Loc.t("hud.shield", "SHIELD"), int(Game.shield), int(Game.shield_max)]
		_shield_fill.bg_color = Color("#ff6b6b") if Game.shield <= 0.0 else Color("#4fd1ff")
	if _fuel_bar != null:
		_fuel_bar.value = Game.fuel
		_fuel_label.text = "%s  %d / %d" % [Loc.t("hud.fuel", "FUEL"), int(Game.fuel), int(Game.fuel_max)]
		_fuel_fill.bg_color = Color("#ff6b6b") if Game.fuel < Game.fuel_max * 0.2 else Color("#6ee7a8")

	# completed objectives linger briefly, then drop off the log
	if not _recent_completed.is_empty():
		var expired := false
		for id in _recent_completed.keys():
			_recent_completed[id] = float(_recent_completed[id]) - delta
			if float(_recent_completed[id]) <= 0.0:
				_recent_completed.erase(id)
				expired = true
		if expired:
			_log_dirty = true

	_log_timer += delta
	if _log_timer >= 0.25:
		_log_timer = 0.0
		_update_contract_times()
		_update_event_line()
	if _log_dirty:
		_refresh_log(true)


func _update_event_line() -> void:
	if _event_label == null:
		return
	_event_label.text = Game.event_summary()
	_event_label.add_theme_color_override("font_color",
		Color("#c79cff") if not Game.active_events_for(Game.current_system).is_empty() else MUTED)


func _refresh() -> void:
	if _credits == null:
		return
	_credits.text = "%s cr" % _thousands(Game.credits)

	var sys := DB.system_data(Game.current_system)
	_system_label.text = String(sys.get("name", Game.current_system)).to_upper()
	if _pilot_label != null and is_instance_valid(_pilot_label):
		_pilot_label.text = "PILOT  //  %s" % Game.player_name.to_upper()
	var ship := DB.ship_data(Game.current_ship)
	_ship_label.text = "%s  //  %s" % [
		String(ship.get("name", Game.current_ship)).to_upper(),
		String(ship.get("class", "VESSEL")).to_upper(),
	]

	_hull_label.text = "%s  %d / %d" % [Loc.t("hud.hull", "HULL"), int(Game.hull), int(Game.hull_max)]
	_hull_bar.max_value = maxf(1.0, Game.hull_max)
	_hull_bar.value = Game.hull
	_hull_fill.bg_color = Color("#ff6b6b") if Game.hull < Game.hull_max * 0.3 else Color("#e0a06b")

	_shield_label.text = "%s  %d / %d" % [Loc.t("hud.shield", "SHIELD"), int(Game.shield), int(Game.shield_max)]
	_shield_bar.max_value = maxf(1.0, Game.shield_max)
	_shield_bar.value = Game.shield
	_shield_fill.bg_color = Color("#ff6b6b") if Game.shield <= 0.0 else Color("#4fd1ff")

	var used := Game.cargo_used()
	_cargo_label.text = "CARGO  %d / %d" % [used, Game.cargo_capacity]
	_cargo_bar.max_value = maxf(1.0, float(Game.cargo_capacity))
	_cargo_bar.value = float(used)
	_cargo_fill.bg_color = Color("#ff9f43") if used >= Game.cargo_capacity else Color("#4fd1ff")

	_fuel_label.text = "FUEL  %d / %d" % [int(Game.fuel), int(Game.fuel_max)]
	_fuel_bar.max_value = Game.fuel_max
	_fuel_bar.value = Game.fuel
	_fuel_fill.bg_color = Color("#ff6b6b") if Game.fuel < Game.fuel_max * 0.2 else Color("#6ee7a8")

	var platforms := Game.platform_summary(Game.current_system)
	_platform_label.text = "PROPERTY  //  OUTPOST %d/%d  //  CLAIMS %d  //  PLATFORMS %d ONLINE  //  %d SHIPPED" % [
		Game.outpost_count(Game.current_system), Game.outpost_limit(), Game.claim_count(Game.current_system),
		int(platforms["online"]), int(platforms["delivered"]),
	]
	_platform_label.add_theme_color_override("font_color",
		GREEN if Game.outpost_count(Game.current_system) > 0 or int(platforms["online"]) > 0 else (
			GOLD if Game.claim_count(Game.current_system) > 0 else MUTED))

	_heat_label.text = "HEAT %d  //  DEF %.0f  //  KILLS %d  //  ESCORTS %d  //  HAULERS %d" % [
		int(Game.heat_for(Game.current_system)), Game.base_defense(Game.current_system),
		Game.kills, Game.escorts.size(), Game.haulers.size(),
	]
	_heat_label.add_theme_color_override("font_color",
		RED if Game.heat_for(Game.current_system) > 40.0 else MUTED)

	_contract_label.text = "REP %d  ·  PTS %d unspent" % [
		Game.reputation, Game.skill_points,
	]
	_contract_slots_label.text = "CONTRACTS %d / %d active slots" % [
		Game.active_contracts.size(), Game.contract_slots(),
	]
	_contract_slots_label.add_theme_color_override("font_color",
		GOLD if not Game.active_contracts.is_empty() else MUTED)

	_refresh_tracked()
	_note_completions()
	_refresh_log(false)


func _refresh_tracked() -> void:
	var recipe := Game.tracked_recipe_data()
	_track_box.visible = not recipe.is_empty()
	if recipe.is_empty():
		return
	var unlocked := Game.recipe_unlocked(recipe)
	_track_name.text = String(recipe.get("name", Game.tracked_recipe))
	var lines := PackedStringArray()
	for id in recipe.get("inputs", {}):
		var need := int(recipe["inputs"][id])
		var have := Game.crafting_item_count_for(recipe, String(id))
		lines.append("  %s   %d/%d" % [DB.item_name(String(id)), mini(have, need), need])
	var outputs := PackedStringArray()
	for id in recipe.get("outputs", {}):
		outputs.append("%s x%d" % [DB.item_name(String(id)), int(recipe["outputs"][id])])
	_track_detail.text = "IN\n%s\nOUT  %s" % ["\n".join(lines), "   ".join(outputs)]
	var ore_names := PackedStringArray()
	for ore in Game.tracked_recipe_base_ores():
		ore_names.append(DB.item_name(String(ore)).to_upper())
	if not ore_names.is_empty():
		_track_detail.text += "\nORES  %s" % "   ".join(ore_names)
	if not unlocked:
		var skill := DB.skill_by_id(String(recipe.get("requires_skill", "")))
		_track_status.text = "LOCKED  //  %s" % String(skill.get("name", "skill required"))
		_track_status.add_theme_color_override("font_color", RED)
	elif Game.can_craft(recipe):
		_track_status.text = "READY TO BUILD AT A STATION"
		_track_status.add_theme_color_override("font_color", GREEN)
	else:
		_track_status.text = "GATHERING MATERIALS"
		_track_status.add_theme_color_override("font_color", GOLD)


func _note_completions() -> void:
	if _first_log:
		for id in Game.completed:
			_known_completed[String(id)] = true
		_first_log = false
		return
	for id in Game.completed:
		var key := String(id)
		if _known_completed.has(key):
			continue
		_known_completed[key] = true
		_recent_completed[key] = RECENT_OBJECTIVE_TIME
		_log_dirty = true


func _set_log_mode(mode: String) -> void:
	if _log_mode == mode:
		return
	_log_mode = mode
	_log_signature = ""
	_style_log_tabs()
	_refresh_log(true)


func _style_log_tabs() -> void:
	var tabs := [
		[_objectives_tab, "objectives"],
		[_contracts_tab, "contracts"],
		[_story_tab, "story"],
	]
	var remaining := 0
	var part := Game.current_objective_part()
	for o in Game.objectives_for_part(part):
		if String(o.get("id", "")) not in Game.completed:
			remaining += 1
	remaining = mini(remaining, 4)
	for pair in tabs:
		var tab = pair[0]
		if tab == null:
			continue
		var active := _log_mode == String(pair[1])
		tab.add_theme_stylebox_override("normal", _log_tab_style(active, false))
		tab.add_theme_stylebox_override("hover", _log_tab_style(active, true))
		tab.add_theme_stylebox_override("pressed", _log_tab_style(true, false))
		tab.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		tab.add_theme_color_override("font_color", TEXT if active else MUTED)
		tab.add_theme_color_override("font_hover_color", ACCENT)
		tab.add_theme_color_override("font_pressed_color", TEXT)
		tab.add_theme_color_override("font_focus_color", TEXT)
	if _objectives_tab != null:
		_objectives_tab.text = "%s %d" % [Loc.localize("OBJECTIVES"), remaining]
	if _contracts_tab != null:
		_contracts_tab.text = "%s %d" % [Loc.localize("CONTRACTS"), Game.active_contracts.size()]
	if _story_tab != null:
		_story_tab.text = Loc.localize("STORY")


func _update_log_panel_position() -> void:
	if _objectives_panel == null or not is_instance_valid(_objectives_panel):
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0:
		return
	if vp == _last_log_viewport:
		return
	_last_log_viewport = vp
	var safe := Game.display_safe_insets(vp)
	var mobile := Game.is_mobile()
	var touch := Game.touch_controls_visible()
	var dialogue := Game.dialogue_busy()
	var left := 18.0 + safe.x
	var top := 18.0 + safe.y
	var right := 18.0 + safe.z
	var bottom := 18.0 + safe.w
	var width := maxf(_objectives_panel.size.x,
		_objectives_panel.get_combined_minimum_size().x)
	if width <= 1.0:
		width = 358.0
	width = maxf(width, 358.0)
	# Top-left status, top-right mission log in flight; docked mission log moves
	# to the left column with sector chat below it.
	if _status_panel != null and is_instance_valid(_status_panel):
		_status_panel.position = Vector2(left, top)
	var docked := not Game.current_station_key.is_empty()
	var log_top := top
	if docked:
		_objectives_panel.position = Vector2(left, log_top)
	else:
		_objectives_panel.position = Vector2(maxf(left, vp.x - width - right), top)
	if _prompt != null and is_instance_valid(_prompt):
		var prompt_w := 600.0 if touch else 840.0
		_prompt.size.x = prompt_w
		_prompt.position = Vector2((vp.x - prompt_w) * 0.5, vp.y - 212.0 - bottom)
		_prompt.visible = not touch and not dialogue
	if _warning != null and is_instance_valid(_warning):
		var warn_w := 600.0 if touch else 840.0
		_warning.size.x = warn_w
		_warning.position = Vector2((vp.x - warn_w) * 0.5, vp.y - (330.0 if touch else 180.0) - bottom)
		_warning.visible = not dialogue
	if _ticker_panel != null and is_instance_valid(_ticker_panel):
		_ticker_panel.position = Vector2((vp.x - 900.0) * 0.5, vp.y - 46.0 - bottom)
	if _toast_panel != null and is_instance_valid(_toast_panel):
		_toast_width = 600.0 if mobile else 800.0
		_toast_panel.custom_minimum_size = Vector2(_toast_width, 44)
		_toast_panel.size.x = _toast_width
		_toast_panel.position.x = (vp.x - _toast_width) * 0.5
		if _toast != null:
			_toast.add_theme_font_size_override("font_size", 16 if mobile else 18)
		if not _toast_busy:
			_toast_y = _toast_home_y()
			_toast_panel.position.y = _toast_y
	if _chat_panel != null and is_instance_valid(_chat_panel):
		var chat_w := minf(358.0 if docked else (420.0 if not mobile else 560.0),
			maxf(240.0, vp.x - left - right))
		var chat_h := 34.0 if _chat_minimized else 150.0
		_chat_panel.custom_minimum_size = Vector2(chat_w, chat_h)
		_chat_panel.size.x = chat_w
		# Station UI keeps its mission log top-left; chat stays anchored to the
		# bottom-left corner in both flight and docked layouts.
		_chat_panel.position = Vector2(left, vp.y - chat_h - bottom)
	if _offer_panel != null and is_instance_valid(_offer_panel):
		if mobile:
			var ow := minf(620.0, vp.x - 48.0)
			_offer_panel.custom_minimum_size = Vector2(ow, 0)
			_offer_panel.size.x = ow
			_offer_text.custom_minimum_size = Vector2(ow - 40.0, 0)
			_offer_panel.position = Vector2((vp.x - ow) * 0.5, vp.y - 360.0 - bottom)
		else:
			_offer_panel.position = Vector2((vp.x - 840.0) * 0.5, 96.0 + safe.y)
	if _dialogue_panel != null and is_instance_valid(_dialogue_panel):
		if mobile:
			var dw := minf(940.0, vp.x - 48.0)
			_dialogue_panel.custom_minimum_size.x = dw
			_dialogue_panel.position = Vector2((vp.x - dw) * 0.5, vp.y - 440.0 - bottom)
		else:
			_dialogue_panel.position = Vector2((vp.x - 1104.0) * 0.5, vp.y - 470.0 - bottom)
	# On phones the thumb controls own the bottom corners. Put the minimap in the
	# top-right corner, below the collapsed mission-log header, so it is out of
	# the flight path and away from the stick.
	if mobile:
		if Game.current_station_key.is_empty():
			var log_h := 60.0
			var map_x := vp.x - 218.0 - safe.z
			var map_y := top + log_h + 8.0
			_minimap.position = Vector2(map_x, map_y)
			_speed.position = Vector2(map_x, map_y + 204.0)
			_minimap.visible = not _log_expanded and not dialogue
			_speed.visible = not _log_expanded and not dialogue
		else:
			_minimap.visible = false
			_speed.visible = false
	elif touch:
		var status_w: float = _status_panel.size.x if _status_panel != null else 340.0
		var map_x := left + maxf(360.0, status_w + 12.0)
		var map_y := top + 56.0
		_minimap.position = Vector2(map_x, map_y)
		_speed.position = Vector2(map_x, map_y + 204.0)
		_minimap.visible = not dialogue
		_speed.visible = not dialogue
	else:
		_minimap.position = Vector2(vp.x - 298.0 - safe.z, vp.y - 316.0 - safe.w)
		_speed.position = Vector2(vp.x - 298.0 - safe.z, vp.y - 30.0 - safe.w)
		_minimap.visible = not dialogue
		_speed.visible = not dialogue


func _update_docked_state() -> void:
	var docked := not Game.current_station_key.is_empty()
	if docked == _docked_state:
		return
	_docked_state = docked
	# Phones/tablets give the station the full safe-area width and hide the
	# persistent mission log while docked. The station's own tabs carry the
	# objectives/contracts/story information.
	if _objectives_panel != null and is_instance_valid(_objectives_panel):
		_objectives_panel.visible = not (docked and Game.is_mobile())
	if docked:
		_log_expanded = not Game.is_mobile()
		if _log_title != null:
			_log_title.text = "MISSION LOG  //  DOCKED"
		if _objectives_scroll != null:
			_objectives_scroll.custom_minimum_size = Vector2(330, 300)
	else:
		_log_expanded = not Game.is_mobile()
		if _log_title != null:
			_log_title.text = "MISSION LOG"
		if _objectives_scroll != null:
			_objectives_scroll.custom_minimum_size = Vector2(330, 320 if Game.is_mobile() else 236)
	if _log_mode == "docked":
		_log_mode = "objectives"
	for tab in [_objectives_tab, _contracts_tab, _story_tab]:
		if tab != null:
			tab.visible = true
	_log_dirty = true
	_style_log_tabs()
	_apply_log_visibility()
	_refresh_log(true)
	_refresh_dialogue_visibility()


func _refresh_log(force: bool) -> void:
	if _objectives_box == null:
		return
	var sig := _log_mode + "|"
	if _log_mode == "objectives":
		for id in _recent_completed:
			sig += String(id) + ","
		var part := Game.current_objective_part()
		sig += "part:%s," % part
		sig += "active:%s," % Game.active_objective
		for o in Game.objectives_for_part(part):
			var p := Game.objective_progress(o)
			sig += "%s:%d/%d:%s," % [String(o["id"]), int(p["have"]), int(p["need"]),
				str(String(o["id"]) in Game.completed)]
	elif _log_mode == "docked":
		for id in _recent_completed:
			sig += String(id) + ","
		var docked_part := Game.current_objective_part()
		sig += "part:%s," % docked_part
		sig += "active:%s," % Game.active_objective
		for o in Game.objectives_for_part(docked_part):
			var p := Game.objective_progress(o)
			sig += "%s:%d/%d:%s," % [String(o["id"]), int(p["have"]), int(p["need"]),
				str(String(o["id"]) in Game.completed)]
		for cid in Game.active_contracts:
			var c := DB.contract_by_id(String(cid))
			var p := Game.contract_progress(c)
			sig += "%s:%d/%d:%s," % [cid, int(p["have"]), int(p["need"]), str(Game.can_turn_in_contract(c))]
		sig += "campaign:%d" % Game.campaign_index
	elif _log_mode == "contracts":
		for cid in Game.active_contracts:
			var c := DB.contract_by_id(String(cid))
			var p := Game.contract_progress(c)
			sig += "%s:%d/%d:%s," % [cid, int(p["have"]), int(p["need"]), str(Game.can_turn_in_contract(c))]
	elif _log_mode == "campaign":
		sig += "campaign:%d:%s," % [Game.campaign_index, str(Game.campaign_goal_met())]
	elif _log_mode == "story":
		var active_row := _next_story_mission()
		if not active_row.is_empty():
			var prog: Dictionary = active_row.get("progress", {})
			sig += "%s:%d:%d/%d:%s:%s," % [active_row.get("id", ""),
				int(active_row.get("index", 0)), int(prog.get("have", 0)),
				int(prog.get("need", 0)), str(active_row.get("active", false)),
				str(active_row.get("can_accept", false))]
		for front in Game.war_fronts():
			sig += "front:%s:%d:%s," % [front.get("system", ""),
				int(round(float(front.get("intensity", 0.0)) * 100.0)),
				str(front.get("active", false))]
	else:
		sig += "campaign:%d" % Game.campaign_index
	if not force and sig == _log_signature:
		return
	_log_signature = sig
	_log_dirty = false
	_style_log_tabs()

	for c in _objectives_box.get_children():
		_objectives_box.remove_child(c)
		c.queue_free()
	_contract_time_labels.clear()

	if _log_mode == "objectives":
		if _fill_objective_log() == 0:
			_log_label("All objectives complete.", 12, GREEN)
	elif _log_mode == "docked":
		_fill_docked_log()
	elif _log_mode == "contracts":
		_fill_contract_log()
	elif _log_mode == "campaign":
		_fill_campaign_log()
	else:
		_fill_story_log()
	_update_log_progress_label()


func _fill_docked_log() -> void:
	if _fill_objective_log() == 0:
		_log_label("All objectives complete.", 12, GREEN)
	_log_label("CONTRACTS", 11, GOLD)
	_fill_contract_log(true)
	_log_label("STORY MISSION", 11, GOLD)
	_fill_story_log()
	_update_log_progress_label()


func _fill_objective_log() -> int:
	var before := _objectives_box.get_child_count()
	_fill_campaign_header()
	var part := Game.current_objective_part()
	if part.is_empty():
		_log_label("ALL OBJECTIVES COMPLETE", 11, GREEN)
		return _objectives_box.get_child_count() - before
	var part_objs := Game.objectives_for_part(part)
	var part_title := ""
	var part_done := 0
	for o in part_objs:
		if String(o["id"]) in Game.completed:
			part_done += 1
		if part_title.is_empty():
			part_title = String(o.get("part_title", ""))
	var active_part := mini(part_objs.size() - part_done, 4)
	_log_label("PART %s  //  %s   [%d DONE · %d ACTIVE]" % [
		part, part_title.to_upper(), part_done, active_part,
	], 10, GOLD)
	var active_id := String(Game.active_objective_data().get("id", ""))
	var active_in_part := false
	for o in part_objs:
		if String(o["id"]) == active_id and String(o["id"]) not in Game.completed:
			active_in_part = true
	if not active_in_part:
		active_id = ""
	var ordered: Array = []
	for o in part_objs:
		if String(o["id"]) == active_id and String(o["id"]) not in Game.completed:
			ordered.append(o)
	for o in part_objs:
		if String(o["id"]) in Game.completed or String(o["id"]) == active_id:
			continue
		ordered.append(o)
	var shown := 0
	for o in ordered:
		if shown >= 4:
			break
		var id := String(o["id"])
		var active := id == active_id or (active_id.is_empty() and shown == 0)
		var text := ("▸  " if active else "·  ") + String(o["text"])
		var progress := Game.objective_progress(o)
		if int(progress["need"]) > 0:
			text += "   [%d / %d]" % [int(progress["have"]), int(progress["need"])]
		var btn := Button.new()
		btn.flat = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = Loc.localize(text)
		btn.add_theme_font_size_override("font_size", 14 if Game.is_mobile() else 12)
		btn.add_theme_color_override("font_color", ACCENT if active else MUTED)
		btn.add_theme_color_override("font_hover_color", ACCENT)
		btn.custom_minimum_size = Vector2(318, 0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = "Select this objective"
		btn.pressed.connect(Game.set_active_objective.bind(id))
		_objectives_box.add_child(btn)
		if active:
			var required := Game.objective_required_resources(o)
			if not required.is_empty():
				for req in required:
					var req_id := String(req.get("id", ""))
					var req_have := int(req.get("have", 0))
					var req_need := int(req.get("need", 0))
					var req_lbl := _log_label("   %s   %d / %d" % [
						DB.item_name(req_id), mini(req_have, req_need), req_need,
					], 10, GREEN if req_have >= req_need else MUTED)
					req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					req_lbl.custom_minimum_size = Vector2(318, 0)
			else:
				var hint := String(o.get("hint", ""))
				if not hint.is_empty():
					var hint_lbl := _log_label("   " + hint, 10, MUTED)
					hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					hint_lbl.custom_minimum_size = Vector2(318, 0)
		shown += 1
	for o in part_objs:
		var id := String(o["id"])
		if id not in Game.completed or not _recent_completed.has(id):
			continue
		var lbl := _log_label("✓  " + String(o["text"]), 12, GREEN)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(318, 0)
	return _objectives_box.get_child_count() - before


func _fill_contract_log(docked: bool = false) -> void:
	if Game.active_contracts.is_empty():
		_log_label("No active contracts.", 12, MUTED)
		if not docked:
			_log_label("Dock at a station and open the Contracts tab.", 11, MUTED)
		return
	for cid in Game.active_contracts:
		var c := DB.contract_by_id(String(cid))
		if c.is_empty():
			continue
		var p := Game.contract_progress(c)
		var ready := Game.can_turn_in_contract(c)
		var title := "%s  [%s]" % [
			String(c.get("title", cid)),
			"READY" if ready else String(c.get("type", "")).to_upper(),
		]
		_log_label(title, 12, GREEN if ready else TEXT)

		var time := Game.contract_time_left(String(cid))
		var bonus := Game.contract_quick_bonus(String(cid))
		var bonus_live := Game.contract_quick_bonus_left(String(cid)) > 0.0
		var progress := "%d / %d" % [int(p["have"]), int(p["need"])]
		var time_lbl := _log_label("  %s   %s   quick +%d cr %s" % [
			progress, Game.format_time(time), bonus, "(live)" if bonus_live else "(missed)",
		], 11, GOLD if bonus_live else MUTED)
		_contract_time_labels[String(cid)] = time_lbl
		var note := _log_label("  "+String(c.get("desc", "")), 10, MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(318, 0)


func _next_story_mission() -> Dictionary:
	var rows := Game.story_overview()
	for row in rows:
		if bool(row.get("locked", false)) or bool(row.get("completed", false)):
			continue
		if bool(row.get("active", false)):
			return row
	for row in rows:
		if bool(row.get("locked", false)) or bool(row.get("completed", false)):
			continue
		if bool(row.get("can_accept", false)):
			return row
	return {}


func _fill_story_log() -> void:
	var row := _next_story_mission()
	if row.is_empty():
		_log_label("No active story mission.", 12, MUTED)
		_log_label("Unlocked storylines appear here once triggered.", 10, MUTED)
		return
	var color := Color(String(row.get("color", "#c79cff")))
	var status := "AVAILABLE"
	if bool(row.get("active", false)):
		status = "ACTIVE"
	_log_label("%s  //  %s" % [String(row.get("name", "")).to_upper(), status], 12, color)
	_log_label("CHAPTER %d/%d  //  %s" % [
		int(row.get("index", 0)) + 1, int(row.get("total", 0)),
		String(row.get("chapter_name", "")),
	], 10, MUTED)
	var body := _log_label(String(row.get("chapter_text", "")), 10, TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(318, 0)
	var prog: Dictionary = row.get("progress", {})
	_log_label("%s   %d / %d" % [String(row.get("objective", "")),
		int(prog.get("have", 0)), int(prog.get("need", 0))], 10, GOLD)
	if not (row.get("choices", []) as Array).is_empty():
		_log_label("DECISION READY  //  choose at a station Story tab", 10, GREEN)
	elif bool(row.get("active", false)):
		_log_label("TURN IN AT A STATION" if bool(prog.get("done", false)) else "IN PROGRESS", 10,
			GREEN if bool(prog.get("done", false)) else MUTED)
	else:
		_log_label("ACCEPT AT A STATION  //  STORY OR CONTRACT BOARD", 10, GOLD)
	var fronts := Game.war_fronts()
	var active_fronts: Array = fronts.filter(func(f): return bool(f.get("active", false)))
	if not active_fronts.is_empty():
		_log_label("WAR FRONTS", 11, GOLD)
		for front in active_fronts:
			_log_label("%s  //  %s  //  %d%%" % [
				String(front.get("name", "")), String(front.get("controller", "contest")).to_upper(),
				int(round(float(front.get("intensity", 0.0)) * 100.0)),
			], 10, RED)


func _update_log_progress_label() -> void:
	if _log_progress_label == null:
		return
	var text := ""
	var color := GOLD
	match _log_mode:
		"story":
			var row := _next_story_mission()
			if row.is_empty():
				text = "NO ACTIVE STORY MISSION"
				color = MUTED
			else:
				var prog: Dictionary = row.get("progress", {})
				text = "%s  //  %s  //  %d / %d" % [
					"IN PROGRESS" if bool(row.get("active", false)) else "NEXT MISSION",
					String(row.get("name", "")), int(prog.get("have", 0)), int(prog.get("need", 0)),
				]
		"contracts":
			var ready := 0
			for cid in Game.active_contracts:
				if Game.can_turn_in_contract(DB.contract_by_id(String(cid))):
					ready += 1
			text = "IN PROGRESS  //  %d ACTIVE  //  %d READY" % [
				Game.active_contracts.size(), ready]
			color = GREEN if ready > 0 else (GOLD if not Game.active_contracts.is_empty() else MUTED)
		"objectives":
			var o := Game.active_objective_data()
			if o.is_empty():
				text = "ALL OBJECTIVES COMPLETE"
				color = GREEN
			else:
				var p := Game.objective_progress(o)
				text = "IN PROGRESS  //  %s  //  %d / %d" % [
					String(o.get("text", "")), int(p.get("have", 0)), int(p.get("need", 0))]
		_:
			var step := Game.campaign_current()
			if step.is_empty():
				text = "CAMPAIGN COMPLETE"
				color = GREEN
			else:
				text = "%s  //  %s" % [
					"READY TO TURN IN" if Game.campaign_goal_met() else "IN PROGRESS",
					String(step.get("name", "")),
				]
				color = GREEN if Game.campaign_goal_met() else GOLD
	_log_progress_label.text = text
	_log_progress_label.add_theme_color_override("font_color", color)


func _fill_campaign_header() -> void:
	var step := Game.campaign_current()
	if step.is_empty():
		_log_label("CAMPAIGN  //  COMPLETE", 10, GREEN)
		return
	_log_label("CAMPAIGN  //  STEP %d  //  %s" % [
		Game.campaign_index + 1, String(step.get("name", "")).to_upper(),
	], 10, ACCENT)
	var body := _log_label(String(step.get("text", "")), 10, TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(318, 0)
	_log_label("READY TO TURN IN" if Game.campaign_goal_met() else "OBJECTIVE IN PROGRESS",
		9, GREEN if Game.campaign_goal_met() else GOLD)


func _fill_campaign_log() -> void:
	var step := Game.campaign_current()
	if step.is_empty():
		_log_label("Campaign complete.", 12, GREEN)
		_log_label("The rim is yours. Keep building.", 11, MUTED)
		return
	_log_label("%d. %s" % [Game.campaign_index + 1, String(step.get("name", ""))], 13, ACCENT)
	var body := _log_label(String(step.get("text", "")), 11, TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(318, 0)
	var reward: Dictionary = step.get("reward", {})
	_log_label("Reward: %d cr   %d research   %d skill" % [
		int(reward.get("credits", 0)), int(reward.get("research", 0)), int(reward.get("skill", 0)),
	], 10, MUTED)
	if Game.campaign_index > 0:
		_log_label("Completed steps: %d" % Game.campaign_index, 10, MUTED)


func _update_contract_times() -> void:
	if _log_mode != "contracts" and _log_mode != "docked":
		return
	for cid in _contract_time_labels:
		var lbl: Label = _contract_time_labels[cid]
		if not is_instance_valid(lbl):
			continue
		var c := DB.contract_by_id(String(cid))
		var p := Game.contract_progress(c)
		var bonus := Game.contract_quick_bonus(String(cid))
		var bonus_live := Game.contract_quick_bonus_left(String(cid)) > 0.0
		lbl.text = "  %d / %d   %s   quick +%d cr %s" % [
			int(p["have"]), int(p["need"]), Game.format_time(Game.contract_time_left(String(cid))),
			bonus, "(live)" if bonus_live else "(missed)",
		]
		lbl.add_theme_color_override("font_color", GOLD if bonus_live else MUTED)


func flash_system() -> void:
	if _system_label == null:
		return
	var tw := create_tween()
	tw.tween_property(_system_label, "modulate", Color(1.8, 1.8, 1.8), 0.12)
	tw.tween_property(_system_label, "modulate", Color.WHITE, 0.6)


func set_hud_visible(value: bool) -> void:
	_root.visible = value
	_log_layer.visible = value
	_toast_layer.visible = value
	if _offer_layer != null:
		_offer_layer.visible = value
	if _ticker_layer != null:
		_ticker_layer.visible = value
	_refresh_dialogue_visibility()


func set_mining_mode(enabled: bool) -> void:
	_root.visible = not enabled
	if _log_layer != null:
		# The mission log stays readable while mining; only the flight chrome hides.
		_log_layer.visible = true
	# Keep the toast layer visible: cargo-full and volatile warnings must show
	# above the mining view.
	if _ticker_layer != null:
		_ticker_layer.visible = not enabled
	if _offer_layer != null:
		_offer_layer.visible = not enabled
	if _dialogue_layer != null:
		_dialogue_layer.visible = not enabled
	_refresh_dialogue_visibility()


func set_factory_mode(enabled: bool) -> void:
	_root.visible = not enabled
	_log_layer.visible = not enabled
	if _offer_layer != null:
		_offer_layer.visible = not enabled
	if _ticker_layer != null:
		_ticker_layer.visible = not enabled
	_refresh_dialogue_visibility()
	_toast_layer.visible = true
	_toast_y = _toast_bottom_y() if enabled else _toast_home_y()
	if _toast_panel != null:
		if _toast_tween != null:
			_toast_tween.kill()
		_toast_panel.position = Vector2(_toast_home_x(), _toast_y)
		if _toast_panel.modulate.a > 0.01:
			_toast_tween = create_tween()
			_toast_tween.tween_interval(2.8)
			_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
			_toast_tween.tween_callback(_next_toast)


func _toast_home_x() -> float:
	return (get_viewport().get_visible_rect().size.x - _toast_width) * 0.5


func _toast_home_y() -> float:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	if not Game.current_station_key.is_empty():
		return vp.y - 62.0 - safe.w
	if Game.touch_controls_visible():
		return vp.y - 260.0 - safe.w
	return TOAST_HOME_Y


func _toast_bottom_y() -> float:
	var vp := get_viewport().get_visible_rect().size
	var safe := Game.display_safe_insets(vp)
	return vp.y - 62.0 - safe.w


func set_prompt(text: String) -> void:
	var localized := Loc.localize(text)
	if _prompt.text != localized:
		_prompt.text = localized


func set_warning(text: String) -> void:
	var localized := Loc.localize(text)
	if _warning.text != localized:
		_warning.text = localized


# ------------------------------------------------------------------ notifications

func _on_toast(text: String, color: Color) -> void:
	_toast_queue.append({ "text": Loc.localize(text), "color": color })
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Dictionary = _toast_queue.pop_front()
	_toast.text = String(item["text"])
	_toast.add_theme_color_override("font_color", item["color"])
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_panel.modulate.a = 0.0
	_toast_panel.position.y = _toast_y - 10.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.12)
	_toast_tween.parallel().tween_property(_toast_panel, "position:y", _toast_y, 0.16)
	_toast_tween.tween_interval(2.8 if bool(Game.settings.get("captions", true)) else 1.2)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_next_toast)


# ------------------------------------------------------------------ widgets

func _panel(parent: Control, pos: Vector2, min_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = Color(0.25, 0.45, 0.62, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.position = pos
	panel.custom_minimum_size = min_size

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	return v


func _tab_button(parent: Node, text: String, mode: String) -> Button:
	var b := Button.new()
	var mobile := Game.is_mobile()
	b.text = Loc.localize(text)
	b.flat = false
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 11 if mobile else 9)
	b.add_theme_color_override("font_color", MUTED)
	b.custom_minimum_size = Vector2(0, 32 if mobile else 26)
	b.pressed.connect(_set_log_mode.bind(mode))
	parent.add_child(b)
	return b


func _log_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = Loc.localize(text)
	l.add_theme_font_size_override("font_size", (size + 2) if Game.is_mobile() else size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(318, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(Game.settings.get("high_contrast", false)):
		l.add_theme_constant_override("outline_size", 2)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_objectives_box.add_child(l)
	return l


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = Loc.localize(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bool(Game.settings.get("high_contrast", false)):
		l.add_theme_constant_override("outline_size", 2)
		l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	parent.add_child(l)
	return l


func _bar(parent: Node, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	b.max_value = 1.0
	b.value = 0.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.13, 0.19)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	parent.add_child(b)
	return b


func _spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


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
