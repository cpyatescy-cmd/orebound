extends Node2D
## Main - builds the active star system procedurally, spawns the player, wires
## the UI and runs the flight loop. The world is rebuilt when you jump systems.

const WORLD_BOUND := 6200.0
const STAR_CORONA_RADIUS := 520.0
const STAR_FUEL_RADIUS := 2400.0
const ASTEROID_SPECIAL_CLEARANCE := 520.0
const SPECIAL_SITE_CLEARANCE := 420.0
const ASTEROID_SPACING_MULT := 1.5
const ASTEROID_SPACING_PAD := 80.0
const ASTEROID_PLACEMENT_ATTEMPTS := 192
const SPECIAL_PLACEMENT_ATTEMPTS := 96
const WARP_SPOOL_SECONDS := 2.0
const WARP_TUNNEL_SECONDS := 1.2
const WARP_EXIT_DISTANCE := 3000.0
const WARP_ARRIVAL_SECONDS := 30.0
const SHIP_CLEARANCE := { "s": 24.0, "m": 32.0, "l": 44.0, "xl": 56.0 }
const STAR_FUEL_RATE_MIN := 1.5
const STAR_FUEL_RATE_MAX := 5.0
const ACCENT := Color("#4fd1ff")
const GREEN := Color("#6ee7a8")
const RED := Color("#ff6b6b")

const LargeAsteroidScript := preload("res://scripts/world/large_asteroid.gd")
const NpcShipScript := preload("res://scripts/world/npc_ship.gd")
const CombatShipScript := preload("res://scripts/world/combat_ship.gd")
const AnomalyScript := preload("res://scripts/world/anomaly.gd")
const JumpPortalScript := preload("res://scripts/world/jump_portal.gd")
const PiratePoiScript := preload("res://scripts/world/pirate_poi.gd")
const SignalNodeScript := preload("res://scripts/world/signal_node.gd")
const CargoCanisterScript := preload("res://scripts/world/cargo_canister.gd")
const LogisticsShipScript := preload("res://scripts/world/logistics_ship.gd")
const CorpMinerShipScript := preload("res://scripts/world/corp_miner_ship.gd")
const NavDestinationMarkerScript := preload("res://scripts/world/nav_destination_marker.gd")
const DebrisPieceScript := preload("res://scripts/world/debris_piece.gd")
const BeltRingScript := preload("res://scripts/world/belt_ring.gd")
const RemoteShipScript := preload("res://scripts/world/remote_ship.gd")
const Flight3DViewScript := preload("res://scripts/world/flight3d_view.gd")
const StarMapScript := preload("res://scripts/ui/star_map.gd")
const SystemMapScript := preload("res://scripts/ui/system_map.gd")
const TouchControlsScript := preload("res://scripts/ui/touch_controls.gd")
const MiningViewScript := preload("res://scripts/ui/mining_view.gd")
const LocalMapOverlayScript := preload("res://scripts/ui/local_map_overlay.gd")
const LoadingSplashScript := preload("res://scripts/ui/loading_splash.gd")
const WarpOverlayScript := preload("res://scripts/ui/warp_overlay.gd")
const ModLoaderScript := preload("res://scripts/services/mod_loader.gd")
const ContentValidatorScript := preload("res://scripts/services/content_validator.gd")

var world_root: Node2D
var flight3d: Node3D
var world_bound := WORLD_BOUND
var world_scale := 1.0
var ship: Ship
var hud: HUD
var station_ui: StationUI
var _touch_layer: CanvasLayer
var touch_controls
var _mining_layer: CanvasLayer
var _mining_view: Control
var _local_map_layer: CanvasLayer
var _local_map_view: Control
var _loading_layer: CanvasLayer
var _loading_splash: Control
var _jump_layer: CanvasLayer
var _jump_root: Control
var _jump_open := false
var _jump_portals: Array = []
var camera: Camera2D

var asteroids: Array[Asteroid] = []
var large_asteroids: Array = []
var npcs: Array = []
var stations: Array[Station] = []
var anomalies: Array = []
var _anomaly_audio_source: Node2D
var _anomaly_audio_active := false
var cargo_drops: Array = []
var pirate_pois: Array = []
var signal_nodes: Array = []
var combat_ships: Array = []
var escorts: Array = []
var corp_miner_nodes: Dictionary = {}
var corp_ambush_hostiles: Dictionary = {}
var logistics_ships: Array = []
var debris_nodes: Array = []
var asteroid_catalog: Dictionary = {}

var claim_pos := Vector2(-3650, 3050)
var claim_beacon: Cosmetics.Beacon
var outpost_deployed := false
var _pirate_spawn_timer := 25.0
var _micro_jump: Dictionary = {}
var _clearance_check_timer := 1.0
var _hostile_contacts: Dictionary = {}
var _pirate_outpost_cache: Dictionary = {}
var _pirate_outpost_seed := -1
var _warp_layer: CanvasLayer
var _warp_overlay: Control
var _warp_phase := ""
var _warp_timer := 0.0
var _warp_duration := 1.0
var _warp_destination := ""
var _warp_destination_name := ""
var _warp_destination_point := Vector2.ZERO
var _warp_exit_point := Vector2.ZERO
var _warp_fade := 0.0
var _warp_effect := 0.0

var _hub: Station
var _nav_marker: Node2D
var _corona_tick := 0.0

var _shot_mode := false
var _selftest_checks := 0
var _shot_dock := false
var _shot_factory := false
var _shot_shipyard := false
var _shot_upgrades := false
var _shot_fleet := false
var _shot_ledger := false
var _shot_menu := false
var _shot_pause := false
var _shot_starmap := false
var _shot_npc_factory := false
var _shot_market := false
var _shot_fabricate := false
var _shot_contracts := false
var _shot_cargo := false
var _shot_npc_offer := false
var _shot_intro := false
var _shot_story := false
var _shot_mining := false
var _shot_belt := false
var _shot_hub := false
var _shot_combat := false
var _shot_gallery := false
var _shot_ships := false
var _shot_frames := 0
var _shot_saved := false
var _game_started := false
var _menu_layer: CanvasLayer
var _menu_root: Control
var _menu_options: VBoxContainer
var _dev_menu: PopupMenu
var _dev_system_menu: PopupMenu
var _remote_ships: Dictionary = {}
var _npc_offer_timer := 16.0
var _support_repair_timer := 0.0
var _net_layer: CanvasLayer
var _net_panel: PanelContainer
var _net_label: Label
var _menu_name_edit: LineEdit
var _menu_seed_edit: LineEdit
var _menu_invite_edit: LineEdit
var _menu_net_status: Label
var _menu_avatar := "pilot_01"
var _menu_pilot_name := "Pilot"
var _menu_avatar_buttons: Array = []
var _new_game_overlay: Control
var _new_game_name_edit: LineEdit
var _join_overlay: Control
var _join_name_edit: LineEdit
var _join_status: Label
var _menu_notice := ""
var _pause_layer: CanvasLayer
var _pause_root: Control
var _pause_options: VBoxContainer
var _pause_options_open := false
var _pause_was_paused := false
var _pause_status: Label
var _report_layer: CanvasLayer
var _report_root: Control
var _report_text: TextEdit
var _report_type: OptionButton
var _report_status: Label
var _report_shot_check: CheckBox
var _report_logs_check: CheckBox
var _report_submit: Button
var _report_open_issue: Button
var _report_pending_shot := ""
var _report_issue_url := ""
var _report_submitted := false
var _report_prev_capture := false
var _update_dialog: AcceptDialog
var _update_info: Dictionary = {}
var _credits_dialog: AcceptDialog


func _ready() -> void:
	get_tree().auto_accept_quit = false
	Game.force_mobile = _has_flag("--mobile")
	if not Game.is_mobile():
		get_window().min_size = Vector2i(1280, 720)
	Game.apply_ui_scale()
	if Game.is_mobile():
		Engine.max_fps = 60
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	if _has_flag("--selftest"):
		_run_selftest()
		return
	if _has_flag("--server"):
		var server_port := int(_arg_value("--port", str(Net.DEFAULT_PORT)))
		var server_seed := int(_arg_value("--seed", "0"))
		var server_name := _arg_value("--server-name", "Orebound Dedicated")
		var log_file := _arg_value("--log-file", "")
		Net.start_dedicated_server(server_name, server_port, server_seed, log_file)
		return
	_shot_mode = _has_flag("--screenshot")
	_shot_dock = _has_flag("--dock")
	_shot_factory = _has_flag("--factory")
	_shot_shipyard = _has_flag("--shipyard")
	_shot_upgrades = _has_flag("--upgrades")
	_shot_fleet = _has_flag("--fleet")
	_shot_ledger = _has_flag("--ledger")
	_shot_menu = _has_flag("--menu")
	_shot_pause = _has_flag("--pausemenu")
	_shot_starmap = _has_flag("--starmap")
	_shot_npc_factory = _has_flag("--npc-factory")
	_shot_market = _has_flag("--market")
	_shot_fabricate = _has_flag("--fabricate")
	_shot_contracts = _has_flag("--contracts")
	_shot_cargo = _has_flag("--cargo")
	_shot_npc_offer = _has_flag("--npc-offer")
	_shot_intro = _has_flag("--intro")
	_shot_story = _has_flag("--story")
	_shot_mining = _has_flag("--mining")
	_shot_belt = _has_flag("--belt")
	_shot_hub = _has_flag("--hub")
	_shot_combat = _has_flag("--combat")
	_shot_gallery = _has_flag("--gallery")
	_shot_ships = _has_flag("--ships")
	if _has_flag("--flight3d"):
		Game.settings["flight_3d"] = true
	if _shot_mode:
		process_mode = Node.PROCESS_MODE_ALWAYS
	if not _shot_mode and DisplayServer.get_name() != "headless":
		await _show_fmod_splash()

	_connect_network_signals()
	Game.system_changed.connect(_on_system_changed)
	Game.ship_changed.connect(_on_ship_changed)
	Game.ship_lost.connect(_on_ship_lost)
	Game.factory_raid_alert.connect(_on_factory_raid_alert)
	Game.shipment_dispatched.connect(_on_shipment_dispatched)
	Game.pirate_ambush.connect(_on_pirate_ambush)
	Game.pirate_clearance_requested.connect(_on_pirate_clearance_requested)
	Game.asteroid_respawned.connect(_on_asteroid_respawned)
	Game.corp_miner_ambushed.connect(_on_corp_miner_ambushed)
	Game.corp_roster_changed.connect(_on_corp_roster_changed)
	Game.dialogue_finished.connect(_on_dialogue_finished)
	UpdateService.update_available.connect(_on_update_available)
	UpdateService.update_none.connect(_on_update_none)
	UpdateService.update_ready.connect(_on_update_ready)
	UpdateService.update_error.connect(_on_update_error)
	UpdateService.download_progress.connect(_on_update_progress)

	if _shot_mode and _shot_menu:
		_build_main_menu()
	elif _shot_intro:
		_start_game(true)
	elif _shot_mode or _has_flag("--autostart") or Game.autostart_after_reload:
		Game.autostart_after_reload = false
		_start_game(false)
	else:
		_build_main_menu()
	_setup_dev_menu()
	if not _shot_mode and not OS.has_feature("editor"):
		UpdateService.check_for_updates.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		DebugLog.mark_clean_exit("window_close_request")
		get_tree().quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_mobile_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if Game.is_mobile() and _game_started and not _shot_mode:
			Game.save_game()


func _handle_mobile_back() -> void:
	if _report_layer != null:
		_close_bug_report()
		return
	if station_ui != null and is_instance_valid(station_ui) and station_ui.is_open():
		station_ui.close()
		return
	if Game.dialogue_busy():
		Game.advance_dialogue()
		return
	if _pause_layer != null:
		_close_pause_menu()
		return
	if _game_started:
		_toggle_pause_menu()


func _start_game(fresh: bool, seed_value: int = -1) -> void:
	if _game_started:
		return
	if _menu_layer != null and is_instance_valid(_menu_layer):
		_menu_layer.queue_free()
		_menu_layer = null
	if fresh:
		Game.reset_run()
		if Game.is_valid_avatar(_menu_avatar):
			Game.player_avatar = _menu_avatar
		else:
			Game.player_avatar = Game.random_avatar_id()
		Game.player_name = Game.sanitize_pilot_name(_menu_pilot_name)
		if seed_value >= 0:
			Game.new_galaxy(seed_value)
		elif not _shot_mode and not _has_flag("--autostart"):
			Game.new_galaxy(randi() % 100000000)
	_build_world()
	_spawn_ship()
	_build_ui()
	_build_net_overlay()
	_apply_flight3d()
	_game_started = true
	Game.ui_menu_open = false
	if fresh and Game.start_intro_dialogue():
		get_tree().paused = true
	Net.players_changed.emit(Net.players)
	Game.check_delivery_contracts()
	Game.bump()


func _show_fmod_splash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 220
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("#05070d")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/branding/fmod_logo.svg")
	logo.custom_minimum_size = Vector2(420.0, 110.0)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(logo)
	var caption := Label.new()
	caption.text = "FMOD SOUND SYSTEM"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", Color("#7f9bb5"))
	box.add_child(caption)
	var hold_until := Time.get_ticks_msec() + 2200
	while Time.get_ticks_msec() < hold_until:
		await get_tree().process_frame
	var fade_start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - fade_start < 350:
		var alpha := 1.0 - float(Time.get_ticks_msec() - fade_start) / 350.0
		bg.modulate.a = alpha
		center.modulate.a = alpha
		await get_tree().process_frame
	layer.queue_free()


func _build_main_menu() -> void:
	# The title screen is also a global pause: no economy, event or timer ticks
	# run until the player starts a game.
	Game.ui_menu_open = true
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 100
	add_child(_menu_layer)
	_menu_root = Control.new()
	_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(_menu_root)
	var bg := ColorRect.new()
	bg.color = Color(0.008, 0.018, 0.035)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_root.add_child(bg)
	var starfield := Starfield.new()
	starfield.factor = 0.5
	starfield.star_count = 260
	starfield.tint = Color(0.55, 0.75, 1.0)
	starfield.seed_value = 99
	_menu_root.add_child(starfield)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.94)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	var menu_vp := get_viewport().get_visible_rect().size
	var menu_safe := Game.display_safe_insets(menu_vp)
	var menu_h := clampf(menu_vp.y - menu_safe.y - menu_safe.w - 48.0, 360.0, 640.0)
	var menu_y := menu_safe.y + maxf(12.0, (menu_vp.y - menu_h - 48.0 - menu_safe.y - menu_safe.w) * 0.5)
	panel.position = Vector2(
		maxf(menu_safe.x + 16.0, (menu_vp.x - 536.0) * 0.5),
		menu_y)
	panel.custom_minimum_size = Vector2(480, 0)
	_menu_root.add_child(panel)
	var menu_scroll := ScrollContainer.new()
	menu_scroll.custom_minimum_size = Vector2(480, menu_h)
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	menu_scroll.follow_focus = true
	panel.add_child(menu_scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	menu_scroll.add_child(v)
	_menu_label(v, "ORE  BOUND", 44, Color("#4fd1ff"))
	_menu_label(v, "Industrial space sandbox  //  %s" % Game.VERSION, 14, Color("#7f90a8"))
	v.add_child(HSeparator.new())
	var new_btn := _menu_button(v, "NEW GAME", Color("#4fd1ff"))
	new_btn.pressed.connect(_open_new_game_picker)
	var continue_btn := _menu_button(v, "CONTINUE", Color("#6ee7a8") if FileAccess.file_exists(Game.save_path) else Color("#7f90a8"))
	continue_btn.disabled = not FileAccess.file_exists(Game.save_path)
	continue_btn.pressed.connect(func():
		if Game.load_game():
			_start_game(false)
	)
	var load_btn := _menu_button(v, "RESTORE CLONE BACKUP", Color("#ffcf6b") if Game.has_clone_backup() else Color("#7f90a8"))
	load_btn.disabled = not Game.has_clone_backup()
	load_btn.pressed.connect(func():
		if Game.load_clone_backup():
			_start_game(false)
	)
	var options_btn := _menu_button(v, "OPTIONS", Color("#c79cff"))
	_menu_options = VBoxContainer.new()
	_menu_options.visible = false
	_menu_options.add_theme_constant_override("separation", 6)
	v.add_child(_menu_options)
	_refresh_menu_options()
	options_btn.pressed.connect(func():
		_menu_options.visible = not _menu_options.visible
	)
	var report_btn := _menu_button(v, "REPORT A BUG", Color("#ffcf6b"))
	report_btn.pressed.connect(_open_bug_report)
	var menu_credits := _menu_button(v, "CREDITS", Color("#7f90a8"))
	menu_credits.pressed.connect(_open_credits)
	if Reports.pending_count() > 0:
		var pending := _menu_label(v, "QUEUED REPORTS  //  %d waiting to upload" % Reports.pending_count(), 10, Color("#ffcf6b"))
		pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_multiplayer_menu(v)
	var quit_btn := _menu_button(v, "QUIT", Color("#ff6b6b"))
	quit_btn.pressed.connect(func():
		DebugLog.mark_clean_exit("menu_quit")
		get_tree().quit()
	)
	var hint := _menu_label(v, "F10 opens the developer menu in debug builds. Multiplayer invite codes work over LAN or a forwarded port.", 10, Color("#7f90a8"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not DB.mods.is_empty():
		var mod_names := PackedStringArray()
		for mod in DB.mods:
			mod_names.append(String(mod.get("name", mod.get("id", "mod"))))
		var mod_label := _menu_label(v, "MODS // %s" % ", ".join(mod_names), 10, Color("#6ee7a8"))
		mod_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_multiplayer_menu(v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	_menu_label(v, "MULTIPLAYER  //  UP TO 8 PLAYERS", 12, Color("#6ee7a8"))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	v.add_child(name_row)
	var name_label := _menu_label(name_row, "CALLSIGN", 10, Color("#7f90a8"))
	name_label.custom_minimum_size = Vector2(150, 0)
	_menu_name_edit = LineEdit.new()
	_menu_name_edit.text = "Pilot"
	_menu_name_edit.max_length = 20
	_menu_name_edit.custom_minimum_size = Vector2(0, 30)
	_menu_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_menu_name_edit)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	v.add_child(seed_row)
	var seed_label := _menu_label(seed_row, "GALAXY SEED", 10, Color("#7f90a8"))
	seed_label.custom_minimum_size = Vector2(150, 0)
	_menu_seed_edit = LineEdit.new()
	_menu_seed_edit.placeholder_text = "random"
	_menu_seed_edit.custom_minimum_size = Vector2(0, 30)
	_menu_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_menu_seed_edit)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override("separation", 8)
	v.add_child(host_row)
	var host_btn := _menu_button(host_row, "HOST SESSION", Color("#4fd1ff"))
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(_host_network)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	v.add_child(join_row)
	_menu_invite_edit = LineEdit.new()
	_menu_invite_edit.placeholder_text = "paste OB1- invite code"
	_menu_invite_edit.custom_minimum_size = Vector2(0, 30)
	_menu_invite_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_menu_invite_edit)
	var join_btn := _menu_button(join_row, "JOIN", Color("#6ee7a8"))
	join_btn.custom_minimum_size = Vector2(90, 30)
	join_btn.pressed.connect(_join_network)

	_menu_net_status = _menu_label(v, _menu_notice if not _menu_notice.is_empty() else "Create a host session to generate an invite code.", 10,
		Color("#ff6b6b") if not _menu_notice.is_empty() else Color("#7f90a8"))
	_menu_notice = ""
	_menu_net_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _menu_seed() -> int:
	var text := _menu_seed_edit.text.strip_edges() if _menu_seed_edit != null else ""
	if text.is_valid_int():
		return int(text)
	return randi() % 100000000


func _menu_callsign() -> String:
	if _menu_name_edit == null:
		return "Pilot"
	return Net.sanitize_name(_menu_name_edit.text)


func _host_network() -> void:
	var seed_value := _menu_seed()
	var callsign := _menu_callsign()
	Game.player_avatar = _menu_avatar if Game.is_valid_avatar(_menu_avatar) else String(Game.AVATAR_IDS[0])
	Game.player_name = Game.sanitize_pilot_name(callsign)
	Game.new_galaxy(seed_value)
	if not Net.host_game(callsign, Net.DEFAULT_PORT, Game.player_avatar):
		if _menu_net_status != null:
			_menu_net_status.text = Net.last_error
		return
	if not Net.invite_code.is_empty():
		DisplayServer.clipboard_set(Net.invite_code)
	if _menu_net_status != null:
		_menu_net_status.text = "HOSTING  //  invite code copied to clipboard. PVP is enabled in tier %d+ systems. Starting game..." % Net.PVP_MIN_TIER
		_menu_net_status.add_theme_color_override("font_color", Color("#6ee7a8"))
	_start_game(true, seed_value)
	Game.toast.emit("Invite code copied to clipboard", Color("#6ee7a8"))


func _join_network() -> void:
	_open_join_picker()


func _confirm_join() -> void:
	var code := _menu_invite_edit.text if _menu_invite_edit != null else ""
	var callsign := Net.sanitize_name(_join_name_edit.text if _join_name_edit != null else _menu_callsign())
	if callsign.is_empty():
		callsign = "Pilot"
	Game.player_name = Game.sanitize_pilot_name(callsign)
	if not Net.join_game(code, callsign, _menu_avatar):
		if _join_status != null:
			_join_status.text = Net.last_error
			_join_status.add_theme_color_override("font_color", Color("#ff6b6b"))
		return
	if _join_status != null:
		_join_status.text = "CONNECTINGΓÇª"
		_join_status.add_theme_color_override("font_color", Color("#ffcf6b"))
	if _menu_net_status != null:
		_menu_net_status.text = "CONNECTINGΓÇª"
		_menu_net_status.add_theme_color_override("font_color", Color("#ffcf6b"))


func _open_join_picker() -> void:
	if _menu_root == null or not is_instance_valid(_menu_root):
		return
	if _menu_invite_edit == null or _menu_invite_edit.text.strip_edges().is_empty():
		if _menu_net_status != null:
			_menu_net_status.text = "Paste an invite code first."
			_menu_net_status.add_theme_color_override("font_color", Color("#ff6b6b"))
		return
	_close_join_picker()
	_menu_avatar = Game.player_avatar if Game.is_valid_avatar(Game.player_avatar) else String(Game.AVATAR_IDS[0])
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.z_index = 50
	_join_overlay = shade
	_menu_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.98)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	_menu_label(v, "JOIN SESSION", 28, Color("#4fd1ff"))
	_menu_label(v, "Choose a callsign and pilot portrait. Callsigns must be unique on the server.", 12, Color("#7f90a8"))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	v.add_child(name_row)
	var name_label := _menu_label(name_row, "CALLSIGN", 10, Color("#7f90a8"))
	name_label.custom_minimum_size = Vector2(150, 0)
	_join_name_edit = LineEdit.new()
	_join_name_edit.text = _menu_callsign()
	_join_name_edit.max_length = 20
	_join_name_edit.custom_minimum_size = Vector2(0, 30)
	_join_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_join_name_edit)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	_menu_avatar_buttons.clear()
	for i in range(Game.AVATAR_IDS.size()):
		var pick := _menu_avatar_button(grid, String(Game.AVATAR_IDS[i]), i)
		pick.custom_minimum_size = Vector2(96, 96)
		_menu_avatar_buttons.append(pick)
	_refresh_menu_avatar()
	_join_status = _menu_label(v, "", 11, Color("#ffcf6b"))
	_join_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	v.add_child(actions)
	var connect := _menu_button(actions, "CONNECT", Color("#4fd1ff"))
	connect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect.pressed.connect(_confirm_join)
	var back := _menu_button(actions, "BACK", Color("#7f90a8"))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close_join_picker)


func _close_join_picker() -> void:
	if _join_overlay != null and is_instance_valid(_join_overlay):
		_join_overlay.queue_free()
	_join_overlay = null
	_join_name_edit = null
	_join_status = null
	_menu_avatar_buttons.clear()


func _refresh_menu_options() -> void:
	if _menu_options == null:
		return
	for child in _menu_options.get_children():
		child.queue_free()
	var music := _menu_button(_menu_options, "MUSIC: %s" % ("ON" if bool(Game.settings.get("music", true)) else "OFF"), Color("#6ee7a8"))
	music.pressed.connect(func():
		Game.toggle_music()
		_refresh_menu_options()
	)
	var language := _menu_button(_menu_options, "LANGUAGE: %s" % Loc.language.to_upper(), Color("#c79cff"))
	language.pressed.connect(func():
		Loc.set_language("es" if Loc.language == "en" else "en")
		_refresh_menu_options()
	)
	var fullscreen := _menu_button(_menu_options, "DISPLAY: %s" % ("FULLSCREEN" if get_window().mode == Window.MODE_FULLSCREEN else "WINDOWED"), Color("#4fd1ff"))
	fullscreen.pressed.connect(func():
		get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		_refresh_menu_options()
	)
	var scale_btn := _menu_button(_menu_options, "UI SCALE: %d%%" % int(float(Game.settings.get("ui_scale", 1.0)) * 100.0), Color("#ffcf6b"))
	scale_btn.pressed.connect(func():
		Game.cycle_ui_scale()
		_refresh_menu_options()
	)
	var visual_btn := _menu_button(_menu_options, "VISUALS: %s" % _visual_quality_label(), Color("#c79cff"))
	visual_btn.pressed.connect(func():
		Game.cycle_visual_quality()
		Visuals.refresh()
		_refresh_menu_options()
	)
	var view_btn := _menu_button(_menu_options, "VIEW: %s" % _flight3d_label(), Color("#6ee7a8"))
	view_btn.pressed.connect(_toggle_flight3d)
	var updates_btn := _menu_button(_menu_options, "CHECK FOR UPDATES", Color("#6ee7a8"))
	updates_btn.pressed.connect(func(): UpdateService.check_for_updates(true))
	var credits_btn := _menu_button(_menu_options, "CREDITS", Color("#7f90a8"))
	credits_btn.pressed.connect(_open_credits)
	var crash_btn := _menu_button(_menu_options,
		"AUTO CRASH REPORTS: %s" % ("ON" if Reports.auto_crash_enabled() else "OFF"),
		Color("#ffcf6b") if Reports.auto_crash_enabled() else Color("#7f90a8"))
	crash_btn.pressed.connect(func():
		Reports.set_auto_crash(not Reports.auto_crash_enabled())
		_refresh_menu_options()
	)
	var log_btn := _menu_button(_menu_options,
		"REPORT LOGS: %s" % ("ON" if Reports.include_logs_default() else "OFF"),
		Color("#4fd1ff") if Reports.include_logs_default() else Color("#7f90a8"))
	log_btn.pressed.connect(func():
		Reports.set_include_logs(not Reports.include_logs_default())
		_refresh_menu_options()
	)


func _open_credits() -> void:
	if _credits_dialog == null or not is_instance_valid(_credits_dialog):
		_credits_dialog = AcceptDialog.new()
		_credits_dialog.title = "CREDITS"
		_credits_dialog.ok_button_text = "CLOSE"
		_credits_dialog.dialog_autowrap = true
		add_child(_credits_dialog)
	_credits_dialog.dialog_text = "\n".join([
		"ORE BOUND",
		"",
		"Design and code: Orebound contributors",
		"",
		"Audio middleware",
		"FMOD Sound System",
		"Copyright \u00a9 Firelight Technologies Pty, Ltd.",
		"https://www.fmod.com",
		"",
		"3D models",
		"AI-generated ship, station and environment packs (Tripo3D),",
		"split and processed for Orebound.",
		"",
		"Placeholder audio",
		"Procedurally synthesized in tools/fmod/generate_audio.js",
		"and authored with FMOD Studio.",
	])
	_credits_dialog.popup_centered(Vector2i(640, 460))


func _on_update_available(info: Dictionary) -> void:
	_update_info = info
	if _update_dialog == null or not is_instance_valid(_update_dialog):
		_update_dialog = AcceptDialog.new()
		_update_dialog.title = "UPDATE AVAILABLE"
		_update_dialog.ok_button_text = "INSTALL UPDATE"
		_update_dialog.add_button("RELEASE PAGE", true, "release")
		_update_dialog.confirmed.connect(func(): UpdateService.download_and_install())
		_update_dialog.custom_action.connect(func(action):
			if action == "release":
				OS.shell_open(String(_update_info.get("release_url", "")))
		)
		add_child(_update_dialog)
	var platform := String(info.get("platform", OS.get_name()))
	_update_dialog.ok_button_text = "DOWNLOAD" if platform == "Android" or platform == "iOS" else "INSTALL UPDATE"
	_update_dialog.get_ok_button().disabled = String(info.get("asset_url", "")).is_empty()
	var notes := String(info.get("notes", "")).strip_edges()
	if notes.length() > 1400:
		notes = notes.substr(0, 1400) + "\n[...]"
	_update_dialog.dialog_text = "Orebound %s is available.\nYou have %s.\n\n%s\n\n%s" % [
		String(info.get("version", "?")), Game.VERSION, notes,
		"Android/iOS: the download opens in your browser." if platform == "Android" or platform == "iOS" else "The update is verified against the release checksum.",
	]
	_update_dialog.popup_centered(Vector2i(680, 480))


func _on_update_none(message: String) -> void:
	Game.toast.emit(message, Color("#6ee7a8"))


func _on_update_ready(message: String) -> void:
	Game.toast.emit(message, Color("#4fd1ff"))
	if _update_dialog != null and is_instance_valid(_update_dialog):
		_update_dialog.dialog_text = message


func _on_update_error(message: String) -> void:
	Game.toast.emit(message, Color("#ff6b6b"))
	if _update_dialog != null and is_instance_valid(_update_dialog):
		_update_dialog.dialog_text = "Update failed.\n\n%s" % message


func _on_update_progress(downloaded: int, total: int) -> void:
	if _update_dialog == null or not is_instance_valid(_update_dialog):
		return
	var pct := 0
	if total > 0:
		pct = clampi(int(round(float(downloaded) / float(total) * 100.0)), 0, 100)
	_update_dialog.dialog_text = "Downloading %s...\n\n%d%%  //  %.1f / %.1f MB" % [
		String(_update_info.get("asset_name", "update")), pct,
		float(downloaded) / 1048576.0, float(total) / 1048576.0,
	]


func _menu_button(parent: Node, text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 38)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", color)
	parent.add_child(b)
	return b


func _visual_quality_label() -> String:
	var mode := String(Game.settings.get("visual_quality", "auto"))
	if mode == "auto":
		return "AUTO (%s)" % Game.resolved_visual_quality().to_upper()
	return mode.to_upper()


func _flight3d_label() -> String:
	return "3D" if bool(Game.settings.get("flight_3d", true)) else "2D"


func _apply_flight3d() -> void:
	var enabled := bool(Game.settings.get("flight_3d", true)) \
		and DisplayServer.get_name() != "headless"
	if enabled and is_instance_valid(ship) and world_root != null:
		if flight3d == null or not is_instance_valid(flight3d):
			flight3d = Flight3DViewScript.new()
			add_child(flight3d)
			flight3d.setup(self)
		else:
			flight3d.rebuild()
		world_root.visible = false
		ship.visible = false
		Visuals.set_flight3d(true)
	else:
		if flight3d != null and is_instance_valid(flight3d):
			flight3d.queue_free()
		flight3d = null
		if world_root != null:
			world_root.visible = true
		if is_instance_valid(ship):
			ship.visible = true
		Visuals.set_flight3d(false)
		if camera != null and is_instance_valid(camera):
			camera.make_current()


func _toggle_flight3d() -> void:
	Game.toggle_flight_3d()
	_apply_flight3d()
	_refresh_menu_options()
	if _pause_options != null and is_instance_valid(_pause_options):
		_refresh_pause_menu()


func _menu_label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _menu_avatar_button(parent: Node, pid: String, index: int) -> Button:
	var b := Button.new()
	b.icon = load(Game.avatar_path(pid)) as Texture2D
	b.expand_icon = true
	b.flat = true
	b.custom_minimum_size = Vector2(56, 56)
	b.tooltip_text = Game.avatar_label(pid)
	b.pressed.connect(_select_menu_avatar.bind(index))
	parent.add_child(b)
	return b


func _open_new_game_picker() -> void:
	if _menu_root == null or not is_instance_valid(_menu_root):
		return
	_close_new_game_picker()
	_menu_avatar = Game.random_avatar_id()
	_menu_pilot_name = Game.random_pilot_name()
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.z_index = 50
	_new_game_overlay = shade
	_menu_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.98)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(544, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	_menu_label(v, "CHOOSE YOUR PILOT", 28, Color("#4fd1ff"))
	_menu_label(v, "Enter a pilot name and choose a portrait before the new run begins.", 12, Color("#7f90a8"))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	v.add_child(name_row)
	var name_label := _menu_label(name_row, "PILOT NAME", 10, Color("#7f90a8"))
	name_label.custom_minimum_size = Vector2(120, 0)
	_new_game_name_edit = LineEdit.new()
	_new_game_name_edit.text = _menu_pilot_name
	_new_game_name_edit.placeholder_text = "Enter pilot name"
	_new_game_name_edit.max_length = 24
	_new_game_name_edit.custom_minimum_size = Vector2(0, 32)
	_new_game_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_game_name_edit.select_all_on_focus = true
	name_row.add_child(_new_game_name_edit)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	_menu_avatar_buttons.clear()
	for i in range(Game.AVATAR_IDS.size()):
		var pick := _menu_avatar_button(grid, String(Game.AVATAR_IDS[i]), i)
		pick.custom_minimum_size = Vector2(96, 96)
		_menu_avatar_buttons.append(pick)
	_refresh_menu_avatar()
	v.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	v.add_child(actions)
	var start := _menu_button(actions, "START RUN", Color("#4fd1ff"))
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(_confirm_new_game)
	var back := _menu_button(actions, "BACK", Color("#7f90a8"))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_close_new_game_picker)


func _confirm_new_game() -> void:
	if _loading_layer != null and is_instance_valid(_loading_layer):
		return
	if _new_game_name_edit != null and is_instance_valid(_new_game_name_edit):
		_menu_pilot_name = _new_game_name_edit.text
	var seed_value := _menu_seed()
	_close_new_game_picker()
	_begin_loading_splash(true, seed_value)


func _begin_loading_splash(fresh: bool, seed_value: int) -> void:
	if _loading_layer != null and is_instance_valid(_loading_layer):
		return
	_loading_layer = CanvasLayer.new()
	_loading_layer.name = "LoadingSplashLayer"
	_loading_layer.layer = 180
	_loading_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_loading_layer)
	var splash: Control = LoadingSplashScript.new()
	_loading_layer.add_child(splash)
	splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var avatar := _menu_avatar if Game.is_valid_avatar(_menu_avatar) else Game.random_avatar_id()
	splash.setup(_menu_pilot_name, avatar, seed_value, fresh)
	_loading_splash = splash
	splash.finished.connect(_on_loading_splash_finished.bind(fresh, seed_value))
	splash.closed.connect(_on_loading_splash_closed)


func _on_loading_splash_finished(fresh: bool, seed_value: int) -> void:
	if not _game_started:
		_start_game(fresh, seed_value)
	if _loading_splash != null and is_instance_valid(_loading_splash):
		_loading_splash.dismiss()


func _on_loading_splash_closed() -> void:
	if _loading_layer != null and is_instance_valid(_loading_layer):
		_loading_layer.queue_free()
	_loading_layer = null
	_loading_splash = null


func _close_new_game_picker() -> void:
	if _new_game_overlay != null and is_instance_valid(_new_game_overlay):
		_new_game_overlay.queue_free()
	_new_game_overlay = null
	_new_game_name_edit = null
	_menu_avatar_buttons.clear()


func _select_menu_avatar(index: int) -> void:
	if index < 0 or index >= Game.AVATAR_IDS.size():
		return
	_menu_avatar = String(Game.AVATAR_IDS[index])
	_refresh_menu_avatar()


func _refresh_menu_avatar() -> void:
	for i in range(_menu_avatar_buttons.size()):
		var btn: Button = _menu_avatar_buttons[i]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.modulate = Color.WHITE if String(Game.AVATAR_IDS[i]) == _menu_avatar \
			else Color(0.55, 0.55, 0.6, 1.0)


# ---------------------------------------------------------------- pause menu

func _open_pause_menu() -> void:
	if not _game_started or _pause_layer != null:
		return
	_pause_was_paused = get_tree().paused
	_pause_options_open = false
	Game.ui_menu_open = true
	# The in-game menu is a global pause: freeze the world and every background
	# timer, not just the ship controls.
	get_tree().paused = true
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 120
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	_pause_root = Control.new()
	_pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.add_child(_pause_root)
	_refresh_pause_menu()


func _toggle_pause_menu() -> void:
	if _pause_layer != null:
		_close_pause_menu()
	else:
		_open_pause_menu()


func _refresh_pause_menu() -> void:
	if _pause_root == null:
		return
	_pause_options = null
	_pause_status = null
	for child in _pause_root.get_children():
		child.queue_free()

	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.97)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(470, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	_menu_label(v, "MAIN MENU", 34, Color("#4fd1ff"))
	_menu_label(v, "%s  //  %s" % [
		String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper(),
		DB.ship_data(Game.current_ship).get("name", Game.current_ship),
	], 12, Color("#7f90a8"))
	if not Game.current_station_key.is_empty():
		_menu_label(v, "DOCKED  //  THE STATION VIEW REMAINS PAUSED", 10, Color("#6ee7a8"))
	elif Game.dialogue_busy():
		_menu_label(v, "COMMS PAUSE  //  THE OPENING TRANSMISSION IS WAITING", 10, Color("#6ee7a8"))
	else:
		_menu_label(v, "GAME PAUSED  //  SIMULATION AND SHIP CONTROLS ARE FROZEN", 10, Color("#6ee7a8"))
	_pause_status = _menu_label(v, "SAVE FILE  //  %s" % (
		"LOCAL SAVE READY" if FileAccess.file_exists(Game.save_path) else "NONE YET"), 10, Color("#ffcf6b"))
	v.add_child(HSeparator.new())

	var resume := _menu_button(v, "RESUME", Color("#6ee7a8"))
	resume.pressed.connect(_close_pause_menu)

	var save := _menu_button(v, "SAVE GAME", Color("#4fd1ff"))
	save.pressed.connect(func():
		var saved := Game.save_game()
		_refresh_pause_menu()
		if saved and _pause_status != null:
			_pause_status.text = "SAVE FILE  //  SAVED %s" % Time.get_time_string_from_system()
			_pause_status.add_theme_color_override("font_color", Color("#6ee7a8"))
	)
	var load_saved := _menu_button(v, "LOAD SAVED GAME", Color("#ffcf6b") if FileAccess.file_exists(Game.save_path) else Color("#7f90a8"))
	load_saved.disabled = not FileAccess.file_exists(Game.save_path)
	load_saved.pressed.connect(_load_from_pause_menu.bind(false))

	var backup_ready := Game.has_clone_backup()
	var clone := _menu_button(v, "CLONE BACKUP", Color("#6ee7a8"))
	clone.pressed.connect(func():
		Game.clone_backup()
		_refresh_pause_menu()
	)
	var restore := _menu_button(v, "RESTORE BACKUP", Color("#ffcf6b") if backup_ready else Color("#7f90a8"))
	restore.disabled = not backup_ready
	restore.pressed.connect(_load_from_pause_menu.bind(true))

	v.add_child(HSeparator.new())
	var options := _menu_button(v, "OPTIONS  %s" % ("-" if _pause_options_open else "+"), Color("#c79cff"))
	options.pressed.connect(func():
		_pause_options_open = not _pause_options_open
		_refresh_pause_menu()
	)
	if _pause_options_open:
		_build_pause_options(v)

	v.add_child(HSeparator.new())
	var report := _menu_button(v, "REPORT A BUG", Color("#ffcf6b"))
	report.pressed.connect(_open_bug_report)
	if Reports.pending_count() > 0:
		var pending := _menu_label(v, "QUEUED REPORTS  //  %d waiting to upload" % Reports.pending_count(), 10, Color("#ffcf6b"))
		pending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(HSeparator.new())
	var quit_menu := _menu_button(v, "QUIT TO TITLE SCREEN", Color("#ff6b6b"))
	quit_menu.pressed.connect(_quit_to_main_menu)
	var hint := _menu_label(v, "ESC toggles this menu in flight or while docked. The station header MENU button also works.", 10, Color("#7f90a8"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_pause_options(v: VBoxContainer) -> void:
	_pause_options = VBoxContainer.new()
	_pause_options.add_theme_constant_override("separation", 6)
	v.add_child(_pause_options)
	var music := _menu_button(_pause_options, "MUSIC: %s" % ("ON" if bool(Game.settings.get("music", true)) else "OFF"), Color("#6ee7a8"))
	music.pressed.connect(func():
		Game.toggle_music()
		_refresh_pause_menu()
	)
	var update_btn := _menu_button(_pause_options, "CHECK FOR UPDATES", Color("#4fd1ff"))
	update_btn.pressed.connect(func(): UpdateService.check_for_updates(true))
	var language := _menu_button(_pause_options, "LANGUAGE: %s" % Loc.language.to_upper(), Color("#c79cff"))
	language.pressed.connect(func():
		Loc.set_language("es" if Loc.language == "en" else "en")
		_refresh_pause_menu()
	)
	var fullscreen := _menu_button(_pause_options, "DISPLAY: %s" % ("FULLSCREEN" if get_window().mode == Window.MODE_FULLSCREEN else "WINDOWED"), Color("#4fd1ff"))
	fullscreen.pressed.connect(func():
		get_window().mode = Window.MODE_WINDOWED if get_window().mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		_refresh_pause_menu()
	)
	var scale_btn := _menu_button(_pause_options, "UI SCALE: %d%%" % int(float(Game.settings.get("ui_scale", 1.0)) * 100.0), Color("#ffcf6b"))
	scale_btn.pressed.connect(func():
		Game.cycle_ui_scale()
		_refresh_pause_menu()
	)
	var visual_btn := _menu_button(_pause_options, "VISUALS: %s" % _visual_quality_label(), Color("#c79cff"))
	visual_btn.pressed.connect(func():
		Game.cycle_visual_quality()
		Visuals.refresh()
		_refresh_pause_menu()
	)
	var view_btn := _menu_button(_pause_options, "VIEW: %s" % _flight3d_label(), Color("#6ee7a8"))
	view_btn.pressed.connect(_toggle_flight3d)
	var crash_btn := _menu_button(_pause_options,
		"AUTO CRASH REPORTS: %s" % ("ON" if Reports.auto_crash_enabled() else "OFF"),
		Color("#ffcf6b") if Reports.auto_crash_enabled() else Color("#7f90a8"))
	crash_btn.pressed.connect(func():
		Reports.set_auto_crash(not Reports.auto_crash_enabled())
		_refresh_pause_menu()
	)
	var log_btn := _menu_button(_pause_options,
		"REPORT LOGS: %s" % ("ON" if Reports.include_logs_default() else "OFF"),
		Color("#4fd1ff") if Reports.include_logs_default() else Color("#7f90a8"))
	log_btn.pressed.connect(func():
		Reports.set_include_logs(not Reports.include_logs_default())
		_refresh_pause_menu()
	)


func _open_bug_report() -> void:
	if _report_layer != null:
		return
	_report_pending_shot = _capture_report_screenshot()
	_report_issue_url = ""
	_report_submitted = false
	_report_prev_capture = Game.ui_capture_text
	Game.ui_capture_text = true
	_report_layer = CanvasLayer.new()
	_report_layer.layer = 140
	_report_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_report_layer)
	_report_root = Control.new()
	_report_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_report_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_report_layer.add_child(_report_root)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_report_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_report_root.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.98)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	var vp := get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(640.0, vp.x - 32.0), 0)
	center.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(640.0, vp.x - 32.0), clampf(vp.y - 120.0, 320.0, 620.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	panel.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	_menu_label(v, "REPORT A BUG OR FEATURE", 28, Color("#ffcf6b"))
	var intro := _menu_label(v,
		"Choose a report type, then describe it. Orebound attaches tech info, the debug-log tail and the screenshot captured when this panel opened. Reports are filed as GitHub issues.",
		11, Color("#7f90a8"))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_label(v, "REPORT TYPE", 12, Color("#7f90a8"))
	_report_type = OptionButton.new()
	_report_type.add_item("Bug report", 0)
	_report_type.add_item("Feature request", 1)
	_report_type.custom_minimum_size = Vector2(0, 40)
	v.add_child(_report_type)
	_report_text = TextEdit.new()
	_report_text.placeholder_text = "What happened, what you expected, and what you were doing..."
	_report_text.custom_minimum_size = Vector2(0, 170)
	_report_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_report_text.add_theme_font_size_override("font_size", 14)
	v.add_child(_report_text)

	_report_shot_check = CheckBox.new()
	_report_shot_check.text = "Attach screenshot%s" % ("" if _report_pending_shot.is_empty() else " (%s)" % _report_pending_shot.get_file())
	_report_shot_check.button_pressed = not _report_pending_shot.is_empty()
	_report_shot_check.disabled = _report_pending_shot.is_empty()
	_report_shot_check.add_theme_font_size_override("font_size", 13)
	v.add_child(_report_shot_check)
	_report_logs_check = CheckBox.new()
	_report_logs_check.text = "Attach last %d debug-log lines" % Reports.max_log_lines()
	_report_logs_check.button_pressed = Reports.include_logs_default()
	_report_logs_check.add_theme_font_size_override("font_size", 13)
	v.add_child(_report_logs_check)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_report_submit = _menu_button(row, "SUBMIT REPORT", Color("#6ee7a8"))
	_report_submit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report_submit.pressed.connect(_on_report_submit)
	_report_open_issue = _menu_button(row, "OPEN ISSUE", Color("#4fd1ff"))
	_report_open_issue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report_open_issue.visible = false
	_report_open_issue.pressed.connect(_open_report_issue_url)
	var cancel := _menu_button(row, "CANCEL", Color("#ff6b6b"))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_close_bug_report)

	_report_status = _menu_label(v, "Transport: %s. Reports are stored locally first." % Reports.transport_mode().to_upper(), 10, Color("#7f90a8"))
	_report_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_report_text.grab_focus()


func _capture_report_screenshot() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var viewport := get_viewport()
	if viewport == null:
		return ""
	var texture := viewport.get_texture()
	if texture == null:
		return ""
	var image := texture.get_image()
	if image == null:
		return ""
	return Reports.save_screenshot(image, "bug")


func _on_report_submit() -> void:
	if _report_submitted:
		_close_bug_report()
		return
	if _report_layer == null or _report_text == null:
		return
	var text := _report_text.text.strip_edges()
	if text.length() < 3:
		_report_status.text = "Please describe the problem before submitting."
		_report_status.add_theme_color_override("font_color", Color("#ff6b6b"))
		_report_text.grab_focus()
		return
	var shot := ""
	if _report_shot_check != null and _report_shot_check.button_pressed:
		shot = _report_pending_shot
	var include_logs := _report_logs_check != null and _report_logs_check.button_pressed
	var kind := "feature" if _report_type != null and _report_type.get_selected_id() == 1 else "bug"
	_report_submit.disabled = true
	_report_submit.text = "SUBMITTING..."
	_report_status.text = "Packing tech info, log tail and screenshot..."
	_report_status.add_theme_color_override("font_color", Color("#7f90a8"))
	var result: Dictionary = await Reports.submit_manual(text, shot, include_logs, kind)
	_report_submit.disabled = false
	_report_issue_url = String(result.get("url", ""))
	if bool(result.get("ok", false)):
		_report_submitted = true
		_close_bug_report()
		Game.toast.emit("%s submitted" % ("Feature request" if kind == "feature" else "Bug report"), Color("#6ee7a8"))
		return
	if bool(result.get("queued", false)):
		_report_status.text = "REPORT SAVED LOCALLY  //  %s" % String(result.get("error", "No transport configured."))
		_report_status.add_theme_color_override("font_color", Color("#ffcf6b"))
		if not _report_issue_url.is_empty():
			var opened := OS.shell_open(_report_issue_url)
			if opened == OK:
				_report_submitted = true
				_close_bug_report()
				Game.toast.emit("Opened GitHub; press Submit to file the report.", Color("#ffcf6b"))
				return
			if _report_open_issue != null:
				_report_open_issue.visible = true
				_report_open_issue.text = "OPEN GITHUB ISSUE"
	else:
		_report_submit.text = "RETRY"
		_report_status.text = "REPORT FAILED  //  %s" % String(result.get("error", "Unknown error."))
		_report_status.add_theme_color_override("font_color", Color("#ff6b6b"))


func _open_report_issue_url() -> void:
	if not _report_issue_url.is_empty():
		OS.shell_open(_report_issue_url)


func _close_bug_report() -> void:
	var discard_shot := _report_pending_shot if not _report_submitted else ""
	if _report_layer != null and is_instance_valid(_report_layer):
		_report_layer.queue_free()
	_report_layer = null
	_report_root = null
	_report_text = null
	_report_type = null
	_report_status = null
	_report_shot_check = null
	_report_logs_check = null
	_report_submit = null
	_report_open_issue = null
	_report_pending_shot = ""
	_report_issue_url = ""
	_report_submitted = false
	Game.ui_capture_text = _report_prev_capture
	if not discard_shot.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(discard_shot))


func _close_pause_menu(force_unpause: bool = false) -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
	_pause_layer = null
	_pause_root = null
	_pause_options = null
	_pause_status = null
	_pause_options_open = false
	Game.ui_menu_open = false
	get_tree().paused = false if force_unpause else _pause_was_paused


func _load_from_pause_menu(from_backup: bool) -> void:
	var loaded := Game.load_clone_backup() if from_backup else Game.load_game()
	if not loaded:
		_refresh_pause_menu()
		return
	if station_ui != null and station_ui._open:
		station_ui.close()
	_close_pause_menu(true)
	Game.bump()


func _quit_to_main_menu() -> void:
	get_tree().paused = false
	Game.current_station_key = ""
	Game.ui_menu_open = false
	Game.ui_capture_text = false
	get_tree().reload_current_scene()


func _setup_dev_menu() -> void:
	if not OS.is_debug_build() and not _has_flag("--dev"):
		return
	_dev_menu = PopupMenu.new()
	add_child(_dev_menu)
	_dev_menu.add_check_item("Invulnerable", 1)
	_dev_menu.add_item("Add 10,000 credits", 2)
	_dev_menu.add_separator()
	_dev_menu.add_item("Add ore resources", 3)
	_dev_menu.add_item("Add component resources", 4)
	_dev_menu.add_item("Add all resources", 5)
	_dev_menu.add_separator()
	_dev_menu.add_item("Spawn pirate", 6)
	_dev_menu.add_item("Spawn patrol", 7)
	_dev_menu.add_item("Deploy outpost", 8)
	_dev_menu.add_item("Spawn station here", 9)
	_dev_system_menu = PopupMenu.new()
	for i in range(DB.system_ids_sorted().size()):
		_dev_system_menu.add_item(String(DB.system_data(String(DB.system_ids_sorted()[i])).get("name", "System")), 100 + i)
	_dev_menu.add_submenu_node_item("Change system", _dev_system_menu)
	_dev_menu.id_pressed.connect(_on_dev_menu)
	_dev_system_menu.id_pressed.connect(_on_dev_system)


func _unhandled_input(event: InputEvent) -> void:
	if _report_layer != null and event.is_action_pressed("pause"):
		_close_bug_report()
		get_viewport().set_input_as_handled()
		return
	if _dev_menu != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		_dev_menu.set_item_checked(_dev_menu.get_item_index(1), Game.debug_invulnerable)
		_dev_menu.position = Vector2i(get_viewport().get_mouse_position())
		_dev_menu.popup()
		get_viewport().set_input_as_handled()
		return
	if _game_started and not Game.ui_capture_text:
		if event.is_action_pressed("map"):
			if _local_map_layer != null and is_instance_valid(_local_map_layer):
				close_local_map_view()
			elif _pause_layer == null and _jump_layer == null and _report_layer == null:
				open_local_map_view()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("save_game"):
			Game.save_game()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("load_game"):
			if Game.load_game():
				Game.autostart_after_reload = true
				get_tree().reload_current_scene()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("help"):
			Game.toast.emit("W/S thrust  A/D turn  E mine  R scan  F dock  J jump  M map  SPACE fire  WHEEL zoom  P autopilot  ESC menu", Color("#4fd1ff"))
			get_viewport().set_input_as_handled()
			return
	if _jump_open and event.is_action_pressed("pause"):
		_close_jump_dialog()
		get_viewport().set_input_as_handled()
		return
	if _pause_layer != null and event.is_action_pressed("pause"):
		_close_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if _game_started and not get_tree().paused and not Game.ui_capture_text and event.is_action_pressed("pause"):
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()


func _on_dev_menu(id: int) -> void:
	match id:
		1:
			Game.debug_invulnerable = not Game.debug_invulnerable
			Game.toast.emit("Invulnerability %s" % ("ON" if Game.debug_invulnerable else "OFF"), Color("#c79cff"))
		2:
			Game.credits += 10000
			Game.toast.emit("+10,000 credits", Color("#ffcf6b"))
		3:
			_debug_add_resources(["hematite", "coal", "quartz", "chalcopyrite", "bauxite", "ice", "rutile", "ilmenite"])
		4:
			_debug_add_resources(["steel", "circuit", "hull_plate", "thruster", "battery", "superconductor", "fuel_cell"])
		5:
			_debug_add_resources(DB.items.keys())
		6:
			_debug_spawn_combat("hostile")
		7:
			_debug_spawn_combat("patrol")
		8:
			_debug_deploy_outpost()
		9:
			_debug_spawn_station()
	Game.bump()


func _on_dev_system(id: int) -> void:
	var ids := DB.system_ids_sorted()
	var index := id - 100
	if index < 0 or index >= ids.size():
		return
	Game.current_system = String(ids[index])
	if not Game.discovered_systems.has(Game.current_system):
		Game.discovered_systems.append(Game.current_system)
	Game.system_changed.emit(Game.current_system)
	Game.bump()


func _debug_add_resources(ids: Array) -> void:
	for id in ids:
		if DB.has_item(String(id)):
			Game.add_item_force(String(id), 100)
	Game.toast.emit("Debug resources added", Color("#6ee7a8"))


func _debug_spawn_combat(role: String) -> void:
	if not is_instance_valid(ship):
		return
	var node: Variant = CombatShipScript.new()
	node.configure(self, role, DB.system_faction(Game.current_system), Game.current_system, int(DB.system_data(Game.current_system).get("tier", 0)))
	node.position = ship.global_position + Vector2(randf_range(-300, 300), randf_range(-300, 300))
	combat_ships.append(node)
	world_root.add_child(node)


func _debug_deploy_outpost() -> void:
	if not Game.mark_outpost(Game.current_system, true):
		return
	var count := Game.outpost_count(Game.current_system)
	_make_station(claim_pos + Vector2(float(count - 1) * 260.0, float(count - 1) * 120.0) * world_scale,
		"Debug Outpost %d" % count, "outpost", Game.current_system)
	Game.toast.emit("Debug outpost deployed", Color("#6ee7a8"))


func _debug_spawn_station() -> void:
	var pos := ship.global_position + Vector2(300, 120) if is_instance_valid(ship) else Vector2.ZERO
	_make_station(pos, "Debug Station", "hub", Game.current_system)
	Game.toast.emit("Debug station spawned", Color("#4fd1ff"))


func admin_spawn_ship(kind: String, tier: int = -1) -> String:
	if not is_instance_valid(ship) or world_root == null:
		return "spawn failed: no active game world"
	var k := kind.strip_edges().to_lower()
	var t := tier if tier >= 0 else int(DB.system_data(Game.current_system).get("tier", 0))
	var faction := DB.system_faction(Game.current_system)
	var node: Variant = null
	match k:
		"pirate", "hostile":
			node = CombatShipScript.new()
			node.configure(self, "hostile", faction, Game.current_system, t, "", "m", 1.0)
			combat_ships.append(node)
		"patrol":
			node = CombatShipScript.new()
			node.configure(self, "patrol", faction, Game.current_system, t)
			combat_ships.append(node)
		"escort":
			node = CombatShipScript.new()
			node.configure(self, "escort", "", Game.current_system, t)
			combat_ships.append(node)
		"trader", "miner", "fabricator":
			node = NpcShipScript.new()
			node.configure(self, faction, k, Game.current_system)
			npcs.append(node)
		_:
			return "usage: spawn ship pirate|patrol|escort|trader|miner|fabricator [tier]"
	node.position = ship.global_position + Vector2(320, 180)
	world_root.add_child(node)
	return "spawned %s ship (tier %d) near the pilot" % [k, t]


func admin_spawn_station(tier: String = "hub", station_name: String = "") -> String:
	if not is_instance_valid(ship) or world_root == null:
		return "spawn failed: no active game world"
	var t := tier.strip_edges().to_lower()
	if not t in ["hub", "commerce", "mining", "outpost"]:
		t = "hub"
	var name := station_name.strip_edges()
	if name.is_empty():
		name = "Admin %s Station" % t.capitalize()
	var st := _make_station(ship.global_position + Vector2(460, 220), name, t, Game.current_system)
	st.role = t
	st.description = "Admin-spawned station."
	return "spawned %s station '%s' near the pilot" % [t, name]


func admin_spawn_pod(item_id: String, amount: int, credits: int = 0) -> String:
	if not is_instance_valid(ship) or world_root == null:
		return "spawn failed: no active game world"
	var iid := item_id.strip_edges().to_lower()
	if iid in ["credits", "creds", "cr"]:
		credits += maxi(0, amount)
		iid = ""
		amount = 0
	if iid.is_empty() and credits <= 0:
		return "usage: spawn pod <item|credits> <amount> [credits]"
	if not iid.is_empty() and not DB.has_item(iid):
		return "unknown item: %s" % iid
	var pod: Variant = CargoCanisterScript.new()
	pod.configure(iid, maxi(0, amount), "ADMIN", maxi(0, credits))
	pod.position = ship.global_position + Vector2(randf_range(-90.0, 90.0), randf_range(-90.0, 90.0))
	cargo_drops.append(pod)
	world_root.add_child(pod)
	var parts := PackedStringArray()
	if not iid.is_empty():
		parts.append("%d %s" % [amount, DB.item_name(iid)])
	if credits > 0:
		parts.append("%d credits" % credits)
	return "spawned cargo pod with %s" % " and ".join(parts)


func admin_grant(item_id: String, amount: int) -> String:
	if amount <= 0:
		return "usage: give <item|credits> <positive amount>"
	var iid := item_id.strip_edges().to_lower()
	if iid in ["credits", "creds", "cr"]:
		Game.credits += amount
		return "granted %d credits" % amount
	if not DB.has_item(iid):
		return "unknown item: %s" % iid
	Game.add_item_force(iid, amount)
	return "granted %d %s" % [amount, DB.item_name(iid)]


func _has_flag(flag: String) -> bool:
	# Works with or without the "--" separator, which some shells swallow.
	return flag in OS.get_cmdline_args() or flag in OS.get_cmdline_user_args()


func _arg_value(flag: String, fallback: String) -> String:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for i in range(args.size()):
		if String(args[i]) == flag and i + 1 < args.size():
			return String(args[i + 1])
		var arg := String(args[i])
		if arg.begins_with(flag + "="):
			return arg.substr(flag.length() + 1)
	return fallback


func _connect_network_signals() -> void:
	Net.welcome_received.connect(_on_net_welcome)
	Net.players_changed.connect(_on_net_players_changed)
	Net.remote_state.connect(_on_net_remote_state)
	Net.remote_left.connect(_on_net_remote_left)
	Net.notice.connect(_on_net_notice)
	Net.invite_ready.connect(_on_net_invite_ready)
	Net.disconnected.connect(_on_net_disconnected)
	Net.mod_activated.connect(_on_net_mod_activated)
	Net.mod_deactivated.connect(_on_net_mod_deactivated)


func _on_net_welcome(seed_value: int, _game_mode: String) -> void:
	if _game_started:
		return
	var me = Net.players.get(Net.local_peer_id(), {})
	if me is Dictionary and Game.is_valid_avatar(String(me.get("avatar", ""))):
		Game.player_avatar = String(me.get("avatar", Game.player_avatar))
	_start_game(true, seed_value)


func _on_net_notice(text: String) -> void:
	if _game_started:
		Game.toast.emit(text, Color("#6ee7a8"))
	if _menu_net_status != null and is_instance_valid(_menu_net_status):
		_menu_net_status.text = text


func _on_net_invite_ready(code: String) -> void:
	if _menu_net_status != null and is_instance_valid(_menu_net_status):
		_menu_net_status.text = "INVITE: %s" % code
		_menu_net_status.tooltip_text = code
	if OS.get_environment("TERM") != "":
		print("[NET] invite code: %s" % code)


func _on_net_players_changed(_roster: Dictionary) -> void:
	_refresh_net_overlay()
	for peer_id in _remote_ships.keys():
		if not Net.players.has(int(peer_id)):
			_remove_remote_ship(int(peer_id))
	for peer_id in _remote_ships.keys():
		var node = _remote_ships[peer_id]
		if node != null and is_instance_valid(node):
			node.set_identity(_net_player_name(int(peer_id)), _net_pvp_hostile(int(peer_id)))


func _on_net_remote_state(peer_id: int, pos: Vector2, rot: float, system_id: String, _credits: int) -> void:
	if int(peer_id) == 1 and Net.is_host:
		return
	if int(peer_id) == multiplayer.get_unique_id():
		return
	if system_id != Game.current_system:
		_remove_remote_ship(peer_id)
		return
	var node = _remote_ships.get(peer_id)
	if node == null or not is_instance_valid(node):
		node = RemoteShipScript.new()
		node.configure(peer_id, _net_player_name(peer_id), Color("#4fd1ff"), _net_pvp_hostile(peer_id))
		_remote_ships[peer_id] = node
		if world_root != null:
			world_root.add_child(node)
	if world_root == null or node.get_parent() != world_root:
		return
	node.set_identity(_net_player_name(peer_id), _net_pvp_hostile(peer_id))
	node.global_position = pos
	node.rotation = rot


func _on_net_remote_left(peer_id: int) -> void:
	_remove_remote_ship(peer_id)


func _on_net_disconnected() -> void:
	for peer_id in _remote_ships.keys():
		_remove_remote_ship(int(peer_id))
	_refresh_net_overlay()
	if not _game_started and _join_status != null and is_instance_valid(_join_status):
		_join_status.text = Net.last_error if not Net.last_error.is_empty() else "Connection closed"
		_join_status.add_theme_color_override("font_color", Color("#ff6b6b"))
	if _game_started:
		_menu_notice = Net.last_error if not Net.last_error.is_empty() else "Session ended"
		Game.ui_menu_open = false
		Game.current_station_key = ""
		Game.clear_combat()
		Game.clear_dialogue()
		get_tree().paused = false
		get_tree().call_deferred("reload_current_scene")


func _on_net_mod_activated(_package: Dictionary) -> void:
	var tint := String(DB.balance.get("npc_ship_color", ""))
	if tint.is_empty():
		return
	var npc_color := Color(tint)
	for node in combat_ships:
		if is_instance_valid(node) and node.has_method("set_npc_color"):
			node.set_npc_color(npc_color)
	for node in get_tree().get_nodes_in_group("npc_ships"):
		if is_instance_valid(node) and node.has_method("set_npc_color"):
			node.set_npc_color(npc_color)


func _on_net_mod_deactivated(_id: String) -> void:
	for node in combat_ships:
		if is_instance_valid(node) and node.has_method("reset_npc_color"):
			node.reset_npc_color()
	for node in get_tree().get_nodes_in_group("npc_ships"):
		if is_instance_valid(node) and node.has_method("reset_npc_color"):
			node.reset_npc_color()


func _remove_remote_ship(peer_id: int) -> void:
	if _remote_ships.has(peer_id):
		var node = _remote_ships[peer_id]
		if node != null and is_instance_valid(node):
			node.queue_free()
		_remote_ships.erase(peer_id)


func _net_player_name(peer_id: int) -> String:
	var rec: Dictionary = Net.players.get(peer_id, {})
	return String(rec.get("name", "Pilot %d" % peer_id))


func _net_pvp_hostile(peer_id: int) -> bool:
	return int(peer_id) != Net.local_peer_id() and Net.pvp_allowed(Game.current_system)


func _tick_npc_requests(delta: float) -> void:
	if not is_instance_valid(ship):
		return
	_npc_offer_timer -= delta
	if _npc_offer_timer > 0.0:
		return
	if not Game.npc_offer.is_empty():
		_npc_offer_timer = 2.0
		return
	var npc = _nearest_npc(900.0)
	if npc == null:
		_npc_offer_timer = 6.0
		return
	if Game.generate_npc_offer(String(npc.display_name), String(npc.faction_id),
			String(npc.role), Game.current_system):
		_npc_offer_timer = randf_range(45.0, 85.0)
	else:
		_npc_offer_timer = 8.0


func _tick_support_repair(delta: float) -> void:
	## Optional support mod: repair nearby friendly NPC hulls and pay the pilot
	## for the service. All tuning comes from the balance patch.
	if not bool(DB.balance.get("support_repair_enabled", false)):
		return
	_support_repair_timer -= delta
	if _support_repair_timer > 0.0:
		return
	var interval := maxf(0.5, float(DB.balance.get("support_repair_interval", 2.0)))
	_support_repair_timer = interval
	if not is_instance_valid(ship):
		return
	var radius := maxf(0.0, float(DB.balance.get("support_repair_radius", 900.0)))
	var amount := maxf(0.0, float(DB.balance.get("support_repair_amount", 6.0)))
	var pay_rate := maxf(0.0, float(DB.balance.get("support_repair_credits", 3.0)))
	if amount <= 0.0 or radius <= 0.0:
		return
	var repaired := 0.0
	var center := ship.global_position
	for node in get_tree().get_nodes_in_group("npc_ships"):
		repaired += _repair_support_target(node, center, radius, amount)
	for node in combat_ships:
		if not is_instance_valid(node) or String(node.role) == "hostile":
			continue
		repaired += _repair_support_target(node, center, radius, amount)
	if repaired <= 0.0:
		return
	var payout := int(round(repaired * pay_rate))
	if payout > 0:
		Game.credits += payout
	Game.toast.emit("SUPPORT REPAIR  //  +%d HULL  //  +%d cr" % [int(round(repaired)), payout], Color("#6ee7a8"))


func _repair_support_target(node, center: Vector2, radius: float, amount: float) -> float:
	if node == null or not is_instance_valid(node):
		return 0.0
	if node.global_position.distance_to(center) > radius:
		return 0.0
	var current_hp := float(node.get("hp"))
	var max_hp := float(node.get("hp_max"))
	if current_hp >= max_hp or max_hp <= 0.0:
		return 0.0
	var healed := minf(amount, max_hp - current_hp)
	node.set("hp", current_hp + healed)
	if node.has_method("queue_redraw"):
		node.queue_redraw()
	return healed


func _nearest_npc(max_range: float = 900.0):
	var best = null
	var best_d := max_range * max_range
	for node in npcs:
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _build_net_overlay() -> void:
	if Net.mode == "off":
		return
	_net_layer = CanvasLayer.new()
	_net_layer.layer = 62
	add_child(_net_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 420)
	panel.custom_minimum_size = Vector2(340, 0)
	_net_panel = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.9)
	sb.border_color = Color(0.25, 0.7, 0.6, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", sb)
	_net_layer.add_child(panel)
	_net_label = Label.new()
	_net_label.add_theme_font_size_override("font_size", 10)
	_net_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_net_label)
	_refresh_net_overlay()


func _refresh_net_overlay() -> void:
	if _net_label == null or not is_instance_valid(_net_label):
		return
	if _net_panel != null:
		_net_panel.visible = Net.mode != "off" and Game.current_station_key.is_empty()
	if Net.mode == "off":
		_net_label.text = ""
		return
	var lines := PackedStringArray()
	lines.append("ONLINE  //  %d/%d  //  SEED %d%s" % [
		Net.online_count(), Net.MAX_PLAYERS, Game.galaxy_seed,
		"  //  PVP ZONE" if Net.pvp_allowed(Game.current_system) else "",
	])
	var names := PackedStringArray()
	for p in Net.players_snapshot():
		names.append("%s%s" % [String(p["name"]), " *" if bool(p["host"]) else ""])
	if not names.is_empty():
		lines.append("  ".join(names))
	if Net.is_host and not Net.invite_code.is_empty():
		lines.append("INVITE %s" % Net.invite_code)
		_net_label.tooltip_text = Net.invite_code
	_net_label.text = "\n".join(lines)


# ------------------------------------------------------------------ world

func _clear_world() -> void:
	if _local_map_layer != null and is_instance_valid(_local_map_layer):
		_local_map_layer.queue_free()
	_local_map_layer = null
	_local_map_view = null
	asteroids.clear()
	large_asteroids.clear()
	npcs.clear()
	stations.clear()
	anomalies.clear()
	cargo_drops.clear()
	pirate_pois.clear()
	signal_nodes.clear()
	combat_ships.clear()
	_jump_portals.clear()
	_micro_jump = {}
	escorts.clear()
	corp_miner_nodes.clear()
	corp_ambush_hostiles.clear()
	logistics_ships.clear()
	debris_nodes.clear()
	asteroid_catalog.clear()
	_hub = null
	_nav_marker = null
	claim_beacon = null
	if world_root != null:
		remove_child(world_root)
		world_root.queue_free()
		world_root = null


func _build_world() -> void:
	_clear_world()
	world_root = Node2D.new()
	add_child(world_root)
	_nav_marker = NavDestinationMarkerScript.new()
	_nav_marker.name = "NavDestinationMarker"
	_nav_marker.visible = false
	world_root.add_child(_nav_marker)

	var data := DB.system_data(Game.current_system)
	if data.is_empty():
		data = DB.system_data("sol")
	Visuals.attach(self)
	_pirate_spawn_timer = _initial_pirate_delay()

	world_scale = Game.system_scale()
	world_bound = WORLD_BOUND
	for belt_data in data.get("belts", []):
		var center := _vec(belt_data.get("center", [0, 0])) * world_scale
		world_bound = maxf(world_bound, center.length() + float(belt_data.get("outer", 0.0)) * world_scale)
	for planet_def in data.get("planets", []):
		world_bound = maxf(world_bound, _vec(planet_def.get("pos", [0, 0])).length() * world_scale
			+ float(planet_def.get("radius", 300.0)) * 1.45)
	for station_def in data.get("stations", []):
		world_bound = maxf(world_bound, _vec(station_def.get("pos", [0, 0])).length() * world_scale + 300.0)
	world_bound = maxf(world_bound, 6200.0) * 1.08

	var far := Starfield.new()
	far.factor = 0.3
	far.star_count = 420
	far.tint = Color(0.7, 0.8, 1.0)
	far.brightness = 1.35
	far.seed_value = 7
	world_root.add_child(far)

	var near := Starfield.new()
	near.factor = 0.65
	near.star_count = 140
	near.tint = Color(1.0, 0.96, 0.9)
	near.brightness = 1.1
	near.seed_value = 21
	world_root.add_child(near)

	var star := Cosmetics.Star.new()
	star.radius = float(data.get("star_radius", 340.0)) * 1.35
	star.core = Color(String(data.get("star_color", "#fff0c0")))
	world_root.add_child(star)

	var planets: Array = data.get("planets", [])
	if planets.is_empty() and not data.get("planet", {}).is_empty():
		planets = [data.get("planet")]
	for planet_data in planets:
		var planet := Cosmetics.Planet.new()
		planet.radius = float(planet_data.get("radius", 380.0)) * 1.45
		planet.position = _vec(planet_data.get("pos", [1700, -1000])) * world_scale
		planet.base = Color(String(planet_data.get("base", "#2c5478")))
		planet.accent = Color(String(planet_data.get("accent", "#4f89b8")))
		planet.system_id = Game.current_system
		planet.planet_name = String(planet_data.get("name", ""))
		world_root.add_child(planet)

	var station_defs: Array = data.get("stations", [])
	if station_defs.is_empty() and not data.get("station", {}).is_empty():
		station_defs = [data.get("station")]
	_hub = null
	for station_data in station_defs:
		var station_tier := String(station_data.get("tier", "hub"))
		var station := _make_station(_vec(station_data.get("pos", [2320, -810])) * world_scale,
			String(station_data.get("name", "Station")), station_tier, Game.current_system)
		station.role = String(station_data.get("role", station_tier))
		station.visual = String(station_data.get("visual", ""))
		if _hub == null and station_tier == "hub":
			_hub = station
	if _hub == null and not stations.is_empty():
		_hub = stations[0]

	var beacon_data: Dictionary = data.get("beacon", {})
	claim_pos = _vec(beacon_data.get("pos", [-3650, 3050])) * world_scale
	outpost_deployed = Game.outpost_count(Game.current_system) > 0

	# Static ore bodies are platform sites, not ship-mineable rocks.
	for site in data.get("large_asteroids", []):
		var scaled_site: Dictionary = site.duplicate(true)
		scaled_site["pos"] = _vec(site.get("pos", [0, 0])) * world_scale
		scaled_site["radius"] = float(site.get("radius", 200.0)) * 1.4
		var rock: Variant = LargeAsteroidScript.new()
		rock.configure(scaled_site, Game.current_system)
		rock.position = scaled_site["pos"]
		large_asteroids.append(rock)
		world_root.add_child(rock)

	var outpost_total := Game.outpost_count(Game.current_system)
	for i in range(outpost_total):
		var offset := Vector2(float(i) * 260.0, float(i) * 120.0) * world_scale
		_make_station(claim_pos + offset, "Frontier Outpost" if i == 0 else "Frontier Outpost %d" % (i + 1), "outpost", Game.current_system)
	if outpost_total < Game.outpost_limit():
		claim_beacon = Cosmetics.Beacon.new()
		claim_beacon.position = claim_pos
		world_root.add_child(claim_beacon)

	# Place special sites before asteroid fields so both sides reserve clear space.
	_spawn_pirate_outposts(data)
	_spawn_jump_portal(data)
	_spawn_signal_nodes(data)
	_spawn_anomalies(data)
	_spawn_clearance_sites(data)

	var belt_index := 0
	for belt in data.get("belts", []):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s:belt:%d" % [Game.current_system, belt_index])
		var belt_center := _vec(belt.get("center", [0, 0])) * world_scale
		var inner := float(belt.get("inner", 1300.0)) * world_scale
		var outer := float(belt.get("outer", 1900.0)) * world_scale
		_spawn_belt(
			inner,
			outer,
			int(belt.get("count", 20)),
			belt.get("weights", {}),
			rng,
			belt_index,
			Game.current_system,
			belt_center
		)
		_add_belt_ring(belt_center, inner, outer, String(belt.get("name", "Asteroid Belt")), belt.get("weights", {}))
		belt_index += 1

	_spawn_debris(data)
	_spawn_faction_ships()
	_spawn_patrols(data)
	_spawn_escorts()
	_sync_corp_miner_nodes()
	_spawn_logistics_ships()
	_spawn_npc_outpost_stations()
	Visuals.apply_system(Game.current_system, data)


func hub_station() -> Station:
	return _hub


func outpost_count() -> int:
	return Game.outpost_count(Game.current_system)


func _spawn_debris(data: Dictionary) -> void:
	if world_root == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("debris:%s:%d" % [Game.current_system, Game.galaxy_seed])
	var kinds := ["chunk", "panel", "plate", "strut", "tank"]
	var wreck_ids := ["derelict_freighter", "unstable_wreck", "hulk_cluster", "wreck_field",
		"abandoned_station"]
	for site in anomalies:
		if not is_instance_valid(site):
			continue
		if String(site.anomaly_id) not in wreck_ids:
			continue
		var count := rng.randi_range(3, 5)
		for i in range(count):
			var kind := String(kinds[rng.randi() % kinds.size()])
			var radius := rng.randf_range(18.0, 36.0)
			var chosen := Vector2.ZERO
			var placed := false
			for _attempt in range(32):
				var angle := rng.randf() * TAU
				var candidate: Vector2 = site.position \
					+ Vector2(cos(angle), sin(angle)) * rng.randf_range(86.0, 220.0)
				if _cosmetic_position_clear(candidate, radius):
					chosen = candidate
					placed = true
					break
			if not placed:
				continue
			var piece: Variant = DebrisPieceScript.new()
			piece.configure(kind, radius, rng.randi())
			piece.position = chosen
			debris_nodes.append(piece)
			world_root.add_child(piece)
	var belts: Array = data.get("belts", [])
	for belt_index in range(belts.size()):
		if not (belts[belt_index] is Dictionary):
			continue
		var belt: Dictionary = belts[belt_index]
		var center := _vec(belt.get("center", [0, 0])) * world_scale
		var inner := float(belt.get("inner", 1300.0)) * world_scale
		var outer := float(belt.get("outer", 1900.0)) * world_scale
		for i in range(rng.randi_range(2, 3)):
			var kind := String(kinds[rng.randi() % kinds.size()])
			var radius := rng.randf_range(14.0, 30.0)
			var chosen := Vector2.ZERO
			var placed := false
			for _attempt in range(48):
				var angle := rng.randf() * TAU
				var candidate: Vector2 = center + Vector2(cos(angle), sin(angle)) * rng.randf_range(inner, outer)
				if _cosmetic_position_clear(candidate, radius):
					chosen = candidate
					placed = true
					break
			if not placed:
				continue
			var piece: Variant = DebrisPieceScript.new()
			piece.configure(kind, radius, rng.randi())
			piece.position = chosen
			debris_nodes.append(piece)
			world_root.add_child(piece)


func _cosmetic_position_clear(pos: Vector2, piece_radius: float) -> bool:
	## Cosmetic scrap must not spawn inside solid structures, planets, stars,
	## anomalies, gates or other debris.
	if pos.length() < STAR_CORONA_RADIUS + piece_radius + 60.0:
		return false
	var data := DB.system_data(Game.current_system)
	var planets: Array = data.get("planets", [])
	if planets.is_empty() and not data.get("planet", {}).is_empty():
		planets = [data.get("planet")]
	for planet_data in planets:
		var planet_pos := _vec(planet_data.get("pos", [0, 0])) * world_scale
		var planet_radius := float(planet_data.get("radius", 300.0)) * 1.45
		if pos.distance_to(planet_pos) < planet_radius + piece_radius + 20.0:
			return false
	if claim_pos != Vector2.ZERO and pos.distance_to(claim_pos) < 90.0 + piece_radius:
		return false
	for station in stations:
		if not is_instance_valid(station):
			continue
		if pos.distance_to(station.position) < station.collision_radius() + piece_radius + 12.0:
			return false
	for rock in large_asteroids:
		if is_instance_valid(rock) and pos.distance_to(rock.position) \
				< float(rock.radius) * 0.82 + piece_radius + 12.0:
			return false
	for asteroid in asteroids:
		if is_instance_valid(asteroid) and pos.distance_to(asteroid.position) \
				< float(asteroid.radius) * 0.9 + piece_radius + 10.0:
			return false
	for node in anomalies:
		if is_instance_valid(node) and pos.distance_to(node.position) \
				< float(node.radius) * 0.95 + piece_radius + 10.0:
			return false
	for node in signal_nodes:
		if is_instance_valid(node) and pos.distance_to(node.position) < 46.0 + piece_radius + 10.0:
			return false
	for portal in _jump_portals:
		if is_instance_valid(portal) and pos.distance_to(portal.position) < 165.0 + piece_radius + 10.0:
			return false
	for node in debris_nodes:
		if is_instance_valid(node) and pos.distance_to(node.position) \
				< float(node.radius) * 0.8 + piece_radius + 6.0:
			return false
	return true


func _spawn_faction_ships() -> void:
	if _hub == null:
		return
	var faction_id := DB.system_faction(Game.current_system)
	var data := DB.faction_data(faction_id)
	if data.is_empty():
		return
	var roster: Dictionary = data.get("ships", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:faction:%s" % [Game.current_system, faction_id])
	for role in roster:
		var count := int(roster[role])
		for i in range(count):
			var npc: Variant = NpcShipScript.new()
			npc.configure(self, faction_id, String(role), Game.current_system)
			var a := rng.randf() * TAU
			npc.position = _hub.position + Vector2(cos(a), sin(a)) * rng.randf_range(280.0, 460.0) * world_scale
			world_root.add_child(npc)
			npcs.append(npc)


func anomaly_spawn_seed(system_id: String) -> int:
	return hash("%s:anomalies:%d" % [system_id, Game.galaxy_seed])


func _spawn_anomalies(data: Dictionary) -> void:
	if DB.anomalies.is_empty():
		return
	var tier := int(data.get("tier", 0))
	var count := clampi(3 + tier, 3, 6)
	var rng := RandomNumberGenerator.new()
	# Anomaly type and position are stable within a save but randomised per galaxy
	# seed, so the unstable wreck is not always in the same place every new game.
	rng.seed = anomaly_spawn_seed(Game.current_system)
	var wreck_ids := ["derelict_freighter", "unstable_wreck", "hulk_cluster"]
	var wreck_pool: Array = []
	for entry in DB.anomalies:
		if String(entry.get("id", "")) in wreck_ids:
			wreck_pool.append(entry)
	for i in range(count):
		var site_id := "site_%d" % i
		if Game.anomaly_scanned(Game.current_system, site_id):
			continue
		var pool: Array = []
		for entry in DB.anomalies:
			if float(entry.get("weight", 1)) > 0.0:
				pool.append(entry)
		if pool.is_empty():
			continue
		var total := 0.0
		for entry in pool:
			total += float(entry.get("weight", 1))
		var roll := rng.randf() * total
		var pick: Dictionary = pool[0]
		for entry in pool:
			roll -= float(entry.get("weight", 1))
			if roll <= 0.0:
				pick = entry
				break
		if i == 0 and not wreck_pool.is_empty():
			pick = wreck_pool[rng.randi() % wreck_pool.size()]
		var node: Variant = AnomalyScript.new()
		node.configure(pick, Game.current_system, site_id)
		# Alternate a nearer search band with a deep band so the first wreck is
		# findable without a long empty sweep, keeping clear of other sites.
		var near := i % 2 == 0
		var min_dist := (1750.0 if near else 3400.0) * world_scale
		var max_dist := (3200.0 if near else 5800.0) * world_scale
		var max_bound := world_bound * 0.90
		min_dist = minf(min_dist, max_bound)
		max_dist = minf(max_dist, max_bound)
		var site_radius := maxf(140.0, float(node.radius) * 2.2)
		node.position = _find_special_position(Vector2.ZERO, min_dist, max_dist, rng,
			site_radius, max_bound)
		anomalies.append(node)
		world_root.add_child(node)

	# Planets seed a survey cache in nearby orbit. Positions are randomised per
	# galaxy seed and the sites are one-shot.
	var research_data := DB.anomaly_by_id("planetary_research")
	if not research_data.is_empty():
		var planet_index := 0
		for planet in data.get("planets", []):
			planet_index += 1
			var site_id := "research_%d" % planet_index
			if Game.anomaly_scanned(Game.current_system, site_id):
				continue
			var research: Variant = AnomalyScript.new()
			research.configure(research_data, Game.current_system, site_id)
			var planet_pos := _vec(planet.get("pos", [0, 0])) * world_scale
			var research_radius := maxf(140.0, float(research.radius) * 2.2)
			var research_pos := planet_pos
			var research_placed := false
			for _attempt in range(SPECIAL_PLACEMENT_ATTEMPTS):
				var pang := rng.randf() * TAU
				var pdist := float(planet.get("radius", 300.0)) * 1.45 \
					+ rng.randf_range(280.0, 620.0)
				var candidate := planet_pos + Vector2(cos(pang), sin(pang)) * pdist
				if _special_site_position_clear(candidate, research_radius, ["planet"]):
					research_pos = candidate
					research_placed = true
					break
			if not research_placed:
				var fallback_pang := rng.randf() * TAU
				var fallback_pdist := float(planet.get("radius", 300.0)) * 1.45 \
					+ rng.randf_range(280.0, 620.0)
				research_pos = planet_pos \
					+ Vector2(cos(fallback_pang), sin(fallback_pang)) * fallback_pdist
			research.position = research_pos
			anomalies.append(research)
			world_root.add_child(research)

	# A rare micro-jump rift opens a one-way deep-space pirate encounter.
	var micro_data := DB.anomaly_by_id("micro_jump")
	var micro_site := "microjump_%d" % (absi(hash("micro:%s" % Game.current_system)) % 100000)
	if not micro_data.is_empty() and not Game.anomaly_scanned(Game.current_system, micro_site) \
			and rng.randf() < 0.3:
		var rift: Variant = AnomalyScript.new()
		rift.configure(micro_data, Game.current_system, micro_site)
		var rift_radius := maxf(140.0, float(rift.radius) * 2.2)
		rift.position = _find_special_position(Vector2.ZERO, world_bound * 0.62,
			world_bound * 0.82, rng, rift_radius, world_bound * 0.90)
		anomalies.append(rift)
		world_root.add_child(rift)

	# Fixed risk-banded exploration sites in Low-Sec / Null-Sec systems.
	var explore_rng := RandomNumberGenerator.new()
	explore_rng.seed = hash("%s:explore:%d" % [Game.current_system, Game.galaxy_seed])
	for site in Game.exploration_sites_for(Game.current_system):
		var site_id := String(site.get("id", ""))
		if site_id.is_empty() or Game.anomaly_scanned(Game.current_system, site_id):
			continue
		var anomaly_id := String(site.get("anomaly_id", ""))
		var data_row := DB.anomaly_by_id(anomaly_id)
		if data_row.is_empty():
			continue
		var depth := int(site.get("depth", 1))
		var node: Variant = AnomalyScript.new()
		node.configure(data_row, Game.current_system, site_id)
		node.display_name = "%s [D%d]" % [String(data_row.get("name", "Site")), depth]
		node.set_meta("exploration_depth", depth)
		var min_d := world_bound * clampf(0.34 + 0.10 * float(depth - 1), 0.30, 0.76)
		var max_d := minf(world_bound * 0.90, min_d + world_bound * 0.15)
		var site_radius := maxf(140.0, float(node.radius) * 2.2)
		node.position = _find_special_position(Vector2.ZERO, min_d, max_d, explore_rng,
			site_radius, world_bound * 0.90)
		anomalies.append(node)
		world_root.add_child(node)


func _spawn_signal_nodes(_data: Dictionary) -> void:
	if world_root == null:
		return
	for site in Game.signal_sites_for(Game.current_system):
		if bool(site.get("scanned", false)):
			continue
		var node: Variant = SignalNodeScript.new()
		node.configure(site)
		node.position = Vector2(float(site.get("x", 0.0)), float(site.get("y", 0.0))) * world_scale
		signal_nodes.append(node)
		world_root.add_child(node)
		if Game.story_has_flag("quiet_signal_lattice") and String(site.get("system", "")) != "sol":
			var guard: Variant = CombatShipScript.new()
			var archetype := "warden" if String(site.get("system", "")).begins_with("silent_") else "echo_drone"
			if randf() < 0.3:
				archetype = "signal_wraith"
			guard.configure(self, "hostile", DB.system_faction(Game.current_system), Game.current_system,
				int(DB.system_data(Game.current_system).get("tier", 0)), archetype)
			var angle := randf() * TAU
			guard.position = node.position + Vector2(cos(angle), sin(angle)) * randf_range(240.0, 420.0)
			combat_ships.append(guard)
			world_root.add_child(guard)


func nearest_signal_node(max_range: float):
	if not is_instance_valid(ship):
		return null
	var best = null
	var best_d := max_range * max_range
	for node in signal_nodes:
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _hostile_count() -> int:
	var count := 0
	for node in combat_ships:
		if is_instance_valid(node) and String(node.role) == "hostile" and float(node.hp) > 0.0:
			count += 1
	return count


func _spawn_config() -> Dictionary:
	return DB.balance.get("spawns", {})


func _player_power_ratio() -> float:
	## Ambient traffic scales off the hull the player is flying. A starter
	## Kestrel sees light raiders; a capital hull draws capital packs.
	return clampf(Game.ship_power() / 1.0, 1.0, 16.0)


func _capability_cap_bonus() -> int:
	var spawns := _spawn_config()
	if not bool(spawns.get("scale_with_capability", true)):
		return 0
	var ratio := _player_power_ratio()
	return int(floor((ratio - 1.0) * float(spawns.get("cap_per_power", 0.35))))


func _pirate_size_choices() -> Array:
	var ratio := _player_power_ratio()
	if ratio < 1.7:
		return ["s", "s", "s", "m"]
	if ratio < 4.0:
		return ["s", "m", "m", "m", "l"]
	if ratio < 8.0:
		return ["m", "m", "l", "l", "xl"]
	return ["l", "l", "xl", "xl", "xl"]


func _pirate_power_for_size(size_id: String) -> float:
	return { "s": 1.4, "m": 2.6, "l": 6.0, "xl": 12.0 }.get(size_id, 1.4)


func _pirate_profile(rng: RandomNumberGenerator) -> Dictionary:
	var choices := _pirate_size_choices()
	var size_id := String(choices[rng.randi() % choices.size()])
	return { "size": size_id, "power": _pirate_power_for_size(size_id) }


func _is_starter_system() -> bool:
	return bool(DB.system_data(Game.current_system).get("starter", false))


func _pirate_interval(core: bool) -> Vector2:
	var spawns := _spawn_config()
	var key := "starter_interval" if _is_starter_system() else ("core_interval" if core else "frontier_interval")
	var interval: Array = spawns.get(key, [90.0, 180.0])
	return Vector2(float(interval[0]), float(interval[1]))


func _pirate_cap(core: bool) -> int:
	var spawns := _spawn_config()
	var key := "starter_cap" if _is_starter_system() else ("core_cap" if core else "frontier_cap")
	var base := int(spawns.get(key, 6))
	return clampi(base + _capability_cap_bonus(), 1, 16)


func _pirate_double_chance(core: bool) -> float:
	var spawns := _spawn_config()
	var key := "starter_double_chance" if _is_starter_system() else ("core_double_chance" if core else "frontier_double_chance")
	var chance := float(spawns.get(key, 0.0))
	# Bigger hulls attract group spawns rather than lone raiders.
	return clampf(chance + (_player_power_ratio() - 1.0) * 0.04, 0.0, 0.75)


func _initial_pirate_delay() -> float:
	return _pirate_interval(bool(DB.system_data(Game.current_system).get("core", false))).x


func _tick_pirate_spawns(delta: float) -> void:
	_pirate_spawn_timer -= delta
	if _pirate_spawn_timer > 0.0:
		return
	var data := DB.system_data(Game.current_system)
	var core := bool(data.get("core", false))
	var spawns := _spawn_config()
	var war := Game.war_active(Game.current_system)
	var cap := _pirate_cap(core)
	if war:
		cap += int(spawns.get("war_cap_bonus", 3))
	if _hostile_count() < cap:
		var count := 1
		if randf() < _pirate_double_chance(core):
			count = 2
		if war and randf() < 0.45:
			count += 1
		_spawn_ambient_pirates(count)
	if war:
		var war_interval: Array = spawns.get("war_interval", [35.0, 60.0])
		_pirate_spawn_timer = randf_range(float(war_interval[0]), float(war_interval[1]))
	else:
		var interval := _pirate_interval(core)
		_pirate_spawn_timer = randf_range(interval.x, interval.y)


func _spawn_ambient_pirates(count: int) -> void:
	var data := DB.system_data(Game.current_system)
	var tier := int(data.get("tier", 0))
	var anchor := ship.global_position if is_instance_valid(ship) else Vector2.ZERO
	var archetype := _war_archetype()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(maxi(1, count)):
		var node: Variant = CombatShipScript.new()
		var profile := _pirate_profile(rng)
		node.configure(self, "hostile", DB.system_faction(Game.current_system), Game.current_system, tier,
			archetype, String(profile["size"]), float(profile["power"]))
		var angle := randf() * TAU
		var pos := anchor + Vector2(cos(angle), sin(angle)) * randf_range(1000.0, 1600.0)
		if pos.length() < STAR_CORONA_RADIUS + 120.0:
			pos = pos.normalized() * (STAR_CORONA_RADIUS + 120.0)
		node.position = pos
		node.set_meta("identified", false)
		combat_ships.append(node)
		world_root.add_child(node)


func _war_archetype() -> String:
	var faction := DB.system_faction(Game.current_system)
	if faction == "rustjaw":
		return ["rustjaw_raider", "cinder_corvette", "saboteur_drone"][randi() % 3]
	if faction == "hollow":
		return ["hollow_stalker", "echo_drone", "cinder_corvette"][randi() % 3]
	if not Game.war_active(Game.current_system):
		return ""
	match faction:
		"syndicate":
			return ["cinder_corvette", "saboteur_drone", "echo_drone"][randi() % 3]
		"concord":
			return ["sentinel_patrol", "cinder_corvette"][randi() % 2]
	return ["cinder_corvette", "echo_drone", "saboteur_drone"][randi() % 3]


func _spawn_clearance_sites(_data: Dictionary = {}) -> void:
	if world_root == null:
		return
	for cid in Game.active_contracts:
		var id := String(cid)
		var c := DB.contract_by_id(id)
		if String(c.get("type", "")) != "bounty":
			continue
		var site := Game.ensure_clearance_site(id, Game.current_system)
		if String(site.get("system_id", "")) != Game.current_system:
			continue
		if _pirate_poi_for(id) != null:
			continue
		var poi: Variant = PiratePoiScript.new()
		poi.configure(id, String(c.get("title", "Pirate Clearance")), 360.0)
		var site_pos := Vector2(float(site.get("x", 0.0)), float(site.get("y", 0.0)))
		var poi_radius := maxf(220.0, float(poi.spawn_radius) * 0.8)
		if not _special_site_position_clear(site_pos, poi_radius):
			var relocate_rng := RandomNumberGenerator.new()
			relocate_rng.seed = hash("clearance_relocate:%s:%s:%d" % [
				id, Game.current_system, Game.galaxy_seed])
			site_pos = _find_special_position(Vector2.ZERO, 2800.0, 5200.0,
				relocate_rng, poi_radius)
			Game.set_clearance_site_position(id, site_pos.x, site_pos.y)
		poi.position = site_pos
		pirate_pois.append(poi)
		world_root.add_child(poi)
		if not bool(site.get("spawned", false)):
			_spawn_clearance_pack(poi, c)
			Game.mark_clearance_spawned(id)


func _spawn_clearance_pack(poi, contract: Dictionary) -> void:
	if poi == null or not is_instance_valid(poi):
		return
	var cid := String(contract.get("id", poi.contract_id))
	var amount := maxi(2, int(contract.get("amount", 1)) + 1)
	var count := clampi(amount, 2, 6)
	var tier := int(DB.system_data(Game.current_system).get("tier", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("clearance_pack:%s:%d" % [cid, Game.galaxy_seed])
	for i in range(count):
		var node: Variant = CombatShipScript.new()
		var profile := _pirate_profile(rng)
		node.configure(self, "hostile", DB.system_faction(Game.current_system), Game.current_system, tier,
			"", String(profile["size"]), float(profile["power"]))
		var angle := rng.randf() * TAU
		node.position = poi.position + Vector2(cos(angle), sin(angle)) * rng.randf_range(180.0, 520.0)
		node.set_meta("clearance_id", cid)
		combat_ships.append(node)
		world_root.add_child(node)


func _pirate_poi_for(contract_id: String):
	for poi in pirate_pois:
		if is_instance_valid(poi) and String(poi.contract_id) == contract_id:
			return poi
	return null


func _on_pirate_clearance_requested(contract_id: String, system_id: String, _amount: int) -> void:
	var site := Game.ensure_clearance_site(contract_id, system_id)
	if String(site.get("system_id", "")) != Game.current_system:
		return
	_spawn_clearance_sites()
	var c := DB.contract_by_id(contract_id)
	Game.toast.emit("PIRATE CLEARANCE MARKED  //  %s" % String(c.get("title", contract_id)), Color("#ff6b6b"))


func _tick_clearance_sites(delta: float) -> void:
	_clearance_check_timer -= delta
	if _clearance_check_timer > 0.0:
		return
	_clearance_check_timer = 1.0
	for i in range(pirate_pois.size() - 1, -1, -1):
		var poi = pirate_pois[i]
		if not is_instance_valid(poi):
			pirate_pois.remove_at(i)
			continue
		if String(poi.contract_id) not in Game.active_contracts:
			pirate_pois.remove_at(i)
			poi.queue_free()


func _pirate_outpost_sites(system_id: String) -> Array:
	if _pirate_outpost_seed != int(Game.galaxy_seed):
		_pirate_outpost_cache.clear()
		_pirate_outpost_seed = int(Game.galaxy_seed)
	if _pirate_outpost_cache.is_empty():
		var eligible: Array = []
		for sid in DB.system_ids_sorted():
			var row := DB.system_data(String(sid))
			if int(row.get("tier", 0)) >= 2:
				eligible.append(String(sid))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("pirate_outposts:%d" % int(Game.galaxy_seed))
		for i in range(eligible.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = eligible[i]
			eligible[i] = eligible[j]
			eligible[j] = tmp
		var count := mini(10, eligible.size())
		var rustjaw_names := ["Rustjaw Anchorage", "Rustjaw Scrapyard", "Rustjaw Freeport",
			"Rustjaw Slagworks", "Rustjaw Drydock"]
		var hollow_names := ["Hollow Anchorage", "Hollow Blind", "Hollow Reliquary",
			"Hollow Blackdock", "Hollow Redoubt"]
		for i in range(count):
			var sid := String(eligible[i])
			var faction := "rustjaw" if i % 2 == 0 else "hollow"
			var pool: Array = rustjaw_names if faction == "rustjaw" else hollow_names
			_pirate_outpost_cache[sid] = [{
				"id": "pirate_outpost_%d" % i,
				"name": String(pool[(i / 2) % pool.size()]),
				"faction": faction,
			}]
	return _pirate_outpost_cache.get(system_id, [])


func _spawn_pirate_outposts(_data: Dictionary) -> void:
	for site in _pirate_outpost_sites(Game.current_system):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("pirate_outpost_pos:%s:%s:%d" % [
			Game.current_system, String(site.get("id", "")), int(Game.galaxy_seed)])
		var pos := _find_special_position(Vector2.ZERO, world_bound * 0.48,
			world_bound * 0.80, rng, 320.0, world_bound * 0.88)
		var station := Station.new()
		station.station_name = String(site.get("name", "Pirate Outpost"))
		station.tier = "pirate"
		station.role = "pirate_outpost"
		station.visual = "outpost"
		station.system_id = Game.current_system
		station.accent = DB.faction_color(String(site.get("faction", "rustjaw")))
		station.description = "A pirate anchorage operated by %s. Dock, repair and trade under their territory tax." % DB.faction_name(String(site.get("faction", "rustjaw")))
		station.docking_radius = 260.0
		station.position = pos
		station.set_meta("pirate_faction", String(site.get("faction", "rustjaw")))
		station.enable_collision()
		stations.append(station)
		world_root.add_child(station)
		Visuals.decorate_station(station)


func _ensure_warp_overlay() -> void:
	if _warp_layer != null and is_instance_valid(_warp_layer):
		return
	_warp_layer = CanvasLayer.new()
	_warp_layer.name = "WarpLayer"
	_warp_layer.layer = 5
	_warp_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_warp_layer)
	_warp_overlay = WarpOverlayScript.new()
	_warp_layer.add_child(_warp_overlay)


func _update_warp_overlay(phase_name: String, progress: float, alpha: float,
		streaks: float) -> void:
	_ensure_warp_overlay()
	if _warp_overlay == null or not is_instance_valid(_warp_overlay):
		return
	_warp_overlay.visible = alpha > 0.001 or streaks > 0.001
	_warp_overlay.phase = phase_name
	_warp_overlay.progress = clampf(progress, 0.0, 1.0)
	_warp_overlay.alpha = clampf(alpha, 0.0, 1.0)
	_warp_overlay.streaks = clampf(streaks, 0.0, 1.0)
	_warp_overlay.queue_redraw()


func _cancel_warp() -> void:
	_warp_phase = ""
	_warp_fade = 0.0
	_warp_effect = 0.0
	_warp_destination_point = Vector2.ZERO
	if _warp_overlay != null and is_instance_valid(_warp_overlay):
		_warp_overlay.visible = false
	if is_instance_valid(ship):
		ship.set_physics_process(true)
	if hud != null:
		hud.set_warning("")


func _start_warp_jump(destination: String) -> bool:
	if not _warp_phase.is_empty():
		return false
	if destination.is_empty() or destination == Game.current_system:
		return false
	if not Game.can_jump(destination):
		Game.toast.emit(Game.jump_reason(destination), Color("#ff6b6b"))
		return false
	if get_tree() != null and get_tree().paused:
		return false
	if Game.ui_menu_open or _mining_view != null or _local_map_layer != null:
		return false
	if not is_instance_valid(ship):
		return false
	_ensure_warp_overlay()
	_warp_phase = "spool"
	_warp_timer = WARP_SPOOL_SECONDS
	_warp_duration = WARP_SPOOL_SECONDS
	_warp_destination = destination
	_warp_destination_name = String(DB.system_data(destination).get("name", destination))
	_warp_destination_point = Vector2.ZERO
	_warp_fade = 0.0
	_warp_effect = 0.0
	ship.set_physics_process(false)
	ship.velocity = Vector2.ZERO
	ship.set("thrusting", false)
	if is_instance_valid(Audio):
		Audio.play("warp_spool")
	if hud != null:
		hud.set_warning("WARP SPOOLING  //  %s" % _warp_destination_name.to_upper())
	return true


func _tick_warp(delta: float) -> void:
	if _warp_phase.is_empty():
		if _warp_effect > 0.0:
			_warp_effect = move_toward(_warp_effect, 0.0, delta * 2.0)
			if flight3d != null and is_instance_valid(flight3d) \
					and flight3d.has_method("set_warp_effect"):
				flight3d.set_warp_effect(_warp_effect)
		if _warp_overlay != null and is_instance_valid(_warp_overlay):
			_warp_overlay.visible = false
		return
	if _warp_phase in ["spool", "tunnel"] and not is_instance_valid(ship):
		_cancel_warp()
		return
	if _warp_phase == "spool":
		_warp_timer -= delta
		var p := clampf(1.0 - _warp_timer / maxf(0.01, _warp_duration), 0.0, 1.0)
		_warp_fade = 0.10 + 0.22 * p
		_warp_effect = 0.15 * p
		_update_warp_overlay("spool", p, _warp_fade, 0.12 + 0.32 * p)
		if hud != null:
			hud.set_warning("WARP SPOOLING  //  %s  //  %d%%" % [
				_warp_destination_name.to_upper(), int(round(p * 100.0))])
		if _warp_timer <= 0.0:
			_warp_phase = "tunnel"
			_warp_timer = WARP_TUNNEL_SECONDS
			_warp_duration = WARP_TUNNEL_SECONDS
	elif _warp_phase == "tunnel":
		_warp_timer -= delta
		var p := clampf(1.0 - _warp_timer / maxf(0.01, _warp_duration), 0.0, 1.0)
		_warp_fade = 0.32 + 0.60 * p
		_warp_effect = 0.15 + 0.85 * p
		_update_warp_overlay("tunnel", p, _warp_fade, 0.45 + 0.55 * p)
		if is_instance_valid(ship):
			var forward := Vector2.RIGHT.rotated(ship.rotation)
			var warp_speed := 7200.0 + 2800.0 * p
			ship.global_position += forward * warp_speed * delta
			ship.velocity = forward * warp_speed
		if hud != null:
			hud.set_warning("WARP TRANSIT  //  %s" % _warp_destination_name.to_upper())
		if _warp_timer <= 0.0:
			_complete_warp_jump()
	elif _warp_phase == "arrival":
		_warp_timer -= delta
		_warp_fade = move_toward(_warp_fade, 0.0, delta * 1.25)
		_warp_effect = move_toward(_warp_effect, 0.0, delta * 2.2)
		_update_warp_overlay("arrival", _warp_fade, _warp_fade, _warp_fade)
		var arrived := false
		if is_instance_valid(ship) and _warp_destination_point != Vector2.ZERO:
			arrived = ship.global_position.distance_to(_warp_destination_point) <= 320.0
		if _warp_timer <= 0.0 or not is_instance_valid(ship) or (arrived and _warp_fade <= 0.05):
			_warp_phase = ""
			_warp_fade = 0.0
			_warp_effect = 0.0
			if _warp_overlay != null and is_instance_valid(_warp_overlay):
				_warp_overlay.visible = false
	if flight3d != null and is_instance_valid(flight3d) and flight3d.has_method("set_warp_effect"):
		flight3d.set_warp_effect(_warp_effect)


func _complete_warp_jump() -> void:
	var destination := _warp_destination
	_warp_phase = ""
	_warp_fade = 0.0
	_warp_effect = 0.0
	if _warp_overlay != null and is_instance_valid(_warp_overlay):
		_warp_overlay.visible = false
	if not Game.jump_to(destination):
		if is_instance_valid(ship):
			ship.set_physics_process(true)
		if hud != null:
			hud.set_warning("")
		return
	_setup_warp_arrival()


func warp_exit_position(dest_point: Vector2) -> Vector2:
	## Warp arrivals resolve WARP_EXIT_DISTANCE simulation units short of the
	## destination hub, nudged sideways if the direct exit falls in the star's
	## corona, and clamped inside the system boundary.
	var radial := dest_point.normalized() if dest_point.length() > 1.0 else Vector2.RIGHT
	var exit_pos := dest_point - radial * WARP_EXIT_DISTANCE
	if exit_pos.length() < STAR_CORONA_RADIUS + 500.0:
		var alt_dir := radial.rotated(PI * 0.5)
		var alt_exit := dest_point - alt_dir * WARP_EXIT_DISTANCE
		if alt_exit.length() > exit_pos.length():
			exit_pos = alt_exit
	if exit_pos.length() > world_bound * 0.96:
		exit_pos = exit_pos.normalized() * world_bound * 0.96
	return exit_pos


func _setup_warp_arrival() -> void:
	if not is_instance_valid(ship):
		return
	var dest_point := _hub.position if _hub != null and is_instance_valid(_hub) \
		else Vector2(-400.0, 0.0) * world_scale
	var exit_pos := warp_exit_position(dest_point)
	var radial := dest_point.normalized() if dest_point.length() > 1.0 else Vector2.RIGHT
	var dir := dest_point - exit_pos
	if dir.length() < 1.0:
		dir = radial
	dir = dir.normalized()
	ship.global_position = exit_pos
	ship.rotation = dir.angle()
	var top_speed := maxf(120.0, float(ship.max_speed) * Game.engine_multiplier()
		* Game.speed_multiplier())
	ship.velocity = dir * top_speed
	ship.set_physics_process(true)
	_warp_destination_point = dest_point
	_warp_exit_point = exit_pos
	_warp_phase = "arrival"
	_warp_timer = WARP_ARRIVAL_SECONDS
	_warp_duration = WARP_ARRIVAL_SECONDS
	_warp_fade = 1.0
	_warp_effect = 1.0
	_update_warp_overlay("arrival", 1.0, _warp_fade, _warp_fade)
	if flight3d != null and is_instance_valid(flight3d) and flight3d.has_method("set_warp_effect"):
		flight3d.set_warp_effect(1.0)
	if hud != null:
		hud.set_warning("")


func _spawn_jump_portal(data: Dictionary) -> void:
	var direction := Game.jump_portal_direction(Game.current_system)
	var portal_pos := direction * world_bound * 0.84
	var portal: Variant = JumpPortalScript.new()
	portal.configure(Game.current_system)
	portal.position = portal_pos
	_jump_portals.append(portal)
	world_root.add_child(portal)

	var side := Vector2(-direction.y, direction.x)
	var bastion_pos := portal_pos - direction * 360.0 + side * 210.0
	var bastion := _make_station(bastion_pos, "Bastion", "commerce", Game.current_system)
	bastion.role = "commerce"
	bastion.description = "A fortified Concord bastion watching the jump portal."
	bastion.accent = Color("#ffcf6b")

	var tier := int(data.get("tier", 0))
	var faction := DB.system_faction(Game.current_system)
	for i in range(2):
		var guard: Variant = CombatShipScript.new()
		guard.configure(self, "patrol", faction, Game.current_system, tier)
		guard.position = portal_pos + side * (260.0 + 120.0 * float(i)) - direction * 80.0
		var route: Array = []
		for k in range(4):
			var a := TAU * float(k) / 4.0 + float(i) * 0.7
			route.append(portal_pos + Vector2(cos(a), sin(a)) * (280.0 + 60.0 * float(i)))
		guard.patrol_route = route
		guard.patrol_waypoint = i % route.size()
		combat_ships.append(guard)
		world_root.add_child(guard)


func _spawn_patrols(data: Dictionary) -> void:
	if _hub == null:
		return
	var faction_id := DB.system_faction(Game.current_system)
	if faction_id.is_empty():
		return
	var tier := int(data.get("tier", 0))
	var count := clampi(1 + tier / 2, 1, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:patrols" % Game.current_system)
	var route := _belt_patrol_route(data, rng)
	for i in range(count):
		var node: Variant = CombatShipScript.new()
		node.configure(self, "patrol", faction_id, Game.current_system, tier)
		node.patrol_route = route
		node.patrol_waypoint = i % maxi(1, route.size())
		if route.is_empty():
			var ang := rng.randf() * TAU
			node.position = _hub.position + Vector2(cos(ang), sin(ang)) * rng.randf_range(430.0, 620.0) * world_scale
		else:
			node.position = Vector2(route[i % route.size()])
		combat_ships.append(node)
		world_root.add_child(node)


func _belt_patrol_route(data: Dictionary, rng: RandomNumberGenerator) -> Array:
	var route: Array = []
	var belts: Array = data.get("belts", [])
	if belts.is_empty():
		return route
	for i in range(4):
		var belt: Dictionary = belts[i % belts.size()]
		var center := _vec(belt.get("center", [0, 0])) * world_scale
		var inner := float(belt.get("inner", 1300.0)) * world_scale
		var outer := float(belt.get("outer", 1900.0)) * world_scale
		var angle := rng.randf() * TAU
		route.append(center + Vector2(cos(angle), sin(angle)) * rng.randf_range(inner, outer))
	return route


func _spawn_escorts() -> void:
	for i in range(Game.escorts.size()):
		var rec: Dictionary = Game.escorts[i]
		_spawn_escort_node(rec, i)


func _spawn_escort_node(rec: Dictionary, index: int) -> Node2D:
	var node: Variant = CombatShipScript.new()
	var size_id := "s"
	var assigned := String(rec.get("assigned_ship", ""))
	if not assigned.is_empty():
		size_id = String(DB.ship_data(assigned).get("size", "s"))
	node.configure(self, "escort", "", Game.current_system, 0, "", size_id, 1.0)
	node.apply_pilot_record(rec)
	node.set_meta("pilot_id", String(rec.get("id", "")))
	var anchor := _hub.position if _hub != null else Vector2.ZERO
	if _hub == null and is_instance_valid(ship):
		anchor = ship.global_position
	node.position = anchor + Vector2(-280.0 - float(index) * 48.0, 150.0 + float(index) * 44.0) * world_scale
	escorts.append(node)
	combat_ships.append(node)
	world_root.add_child(node)
	return node


func _sync_escort_nodes() -> void:
	if world_root == null:
		return
	var live_ids: Dictionary = {}
	for rec in Game.escorts:
		if rec is Dictionary:
			live_ids[String(rec.get("id", ""))] = rec
	for i in range(escorts.size() - 1, -1, -1):
		var node = escorts[i]
		if not is_instance_valid(node):
			escorts.remove_at(i)
			continue
		var pid := String(node.get("pilot_id"))
		if not pid.is_empty() and not live_ids.has(pid):
			escorts.remove_at(i)
			combat_ships.erase(node)
			node.queue_free()
	var present: Dictionary = {}
	for node in escorts:
		if is_instance_valid(node):
			present[String(node.get("pilot_id"))] = true
	for i in range(Game.escorts.size()):
		var rec = Game.escorts[i]
		if not (rec is Dictionary):
			continue
		var pid := String(rec.get("id", ""))
		if present.has(pid):
			for node in escorts:
				if is_instance_valid(node) and String(node.get("pilot_id")) == pid:
					node.apply_pilot_record(rec)
					break
		elif pid not in [""]:
			_spawn_escort_node(rec, i)


func _on_corp_roster_changed() -> void:
	if not _game_started:
		return
	_sync_escort_nodes()
	_sync_corp_miner_nodes()


func _sync_corp_miner_nodes() -> void:
	if world_root == null:
		return
	var active: Dictionary = {}
	for rec in Game.corp_miners:
		if not (rec is Dictionary):
			continue
		var id := String(rec.get("id", ""))
		if id.is_empty() or String(rec.get("system_id", Game.current_system)) != Game.current_system:
			continue
		active[id] = rec
		var node = corp_miner_nodes.get(id)
		if node != null and is_instance_valid(node):
			node.set_ambush(bool(rec.get("ambush", false)))
			continue
		var anchor := _hub.position if _hub != null else Vector2.ZERO
		var belt_pos := _corp_miner_site_position(rec)
		var ship_node: Variant = CorpMinerShipScript.new()
		ship_node.configure(self, rec, anchor, belt_pos)
		corp_miner_nodes[id] = ship_node
		world_root.add_child(ship_node)
	for id in corp_miner_nodes.keys():
		if active.has(id):
			continue
		var node = corp_miner_nodes[id]
		if is_instance_valid(node):
			node.queue_free()
		corp_miner_nodes.erase(id)


func _corp_miner_site_position(rec: Dictionary) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("corp_miner_site:%s:%s:%d" % [
		String(rec.get("id", "")), String(rec.get("system_id", Game.current_system)), Game.galaxy_seed])
	var data := DB.system_data(String(rec.get("system_id", Game.current_system)))
	var belts: Array = data.get("belts", [])
	if not belts.is_empty() and belts[0] is Dictionary:
		var belt: Dictionary = belts[0]
		var center := _vec(belt.get("center", [0, 0])) * world_scale
		var inner := float(belt.get("inner", 1300.0)) * world_scale
		var outer := float(belt.get("outer", 1900.0)) * world_scale
		var ang := rng.randf() * TAU
		return center + Vector2(cos(ang), sin(ang)) * rng.randf_range(inner, outer)
	return Vector2(rng.randf_range(-1200.0, 1200.0), rng.randf_range(-900.0, 900.0))


func _on_corp_miner_ambushed(miner_id: String, system_id: String, count: int) -> void:
	if system_id != String(Game.current_system) or world_root == null:
		return
	_sync_corp_miner_nodes()
	var node = corp_miner_nodes.get(miner_id)
	var origin := _hub.position if _hub != null else Vector2.ZERO
	if node != null and is_instance_valid(node):
		node.set_ambush(true)
		origin = node.position
	var data := DB.system_data(system_id)
	var tier := int(data.get("tier", 1))
	var faction := DB.system_faction(system_id)
	var ambush_archetype := ""
	if faction == "rustjaw":
		ambush_archetype = "rustjaw_raider"
	elif faction == "hollow":
		ambush_archetype = "hollow_stalker"
	var pack: Array = []
	var total := clampi(count, 1, 4)
	for i in range(total):
		var hostile: Variant = CombatShipScript.new()
		hostile.configure(self, "hostile", faction, system_id, tier, ambush_archetype)
		hostile.set_meta("corp_miner_id", miner_id)
		var angle := TAU * float(i) / float(total) + 0.6
		hostile.position = origin + Vector2(cos(angle), sin(angle)) * (260.0 + 70.0 * float(i))
		combat_ships.append(hostile)
		world_root.add_child(hostile)
		pack.append(hostile)
	corp_ambush_hostiles[miner_id] = pack
	if hud != null:
		hud.set_warning("CORP MINER AMBUSH  //  %s  //  %d HOSTILE%s" % [
			_corp_miner_name(miner_id).to_upper(), total, "" if total == 1 else "S"])
	if is_instance_valid(Audio):
		Audio.play("scan")


func _corp_miner_name(miner_id: String) -> String:
	var rec := Game.corporation_find_pilot(miner_id)
	return String(rec.get("name", "Corp Miner"))


func _sync_corp_miner_ambushes() -> void:
	if corp_ambush_hostiles.is_empty():
		return
	for miner_id in corp_ambush_hostiles.keys():
		var pack: Array = corp_ambush_hostiles[miner_id]
		var alive := false
		for hostile in pack:
			if is_instance_valid(hostile) and float(hostile.get("hp")) > 0.0:
				alive = true
				break
		var rec := Game.corporation_find_pilot(String(miner_id))
		if not alive and not rec.is_empty() and bool(rec.get("ambush", false)):
			Game.corporation_resolve_miner_ambush(String(miner_id), true)
			corp_ambush_hostiles.erase(miner_id)
		elif rec.is_empty() or not bool(rec.get("ambush", false)):
			for hostile in pack:
				if is_instance_valid(hostile):
					combat_ships.erase(hostile)
					hostile.queue_free()
			corp_ambush_hostiles.erase(miner_id)
			_sync_combat_clear()


func corp_miner_position(miner_id: String) -> Vector2:
	var node = corp_miner_nodes.get(miner_id)
	if node != null and is_instance_valid(node):
		return node.position
	if _hub != null:
		return _hub.position
	return Vector2.ZERO


func nearest_hostile_near(anchor: Vector2, max_range: float):
	var best = null
	var best_d := max_range * max_range
	for node in get_tree().get_nodes_in_group("hostiles"):
		if not is_instance_valid(node) or float(node.get("hp")) <= 0.0:
			continue
		var d: float = node.global_position.distance_squared_to(anchor)
		if d < best_d:
			best_d = d
			best = node
	return best


func _sync_combat_clear() -> void:
	## The last hostile going down immediately releases the combat lock so the
	## player can dock or enter the mining view without waiting out the hold timer.
	if Game.in_combat and not _has_live_hostiles():
		Game.clear_combat()
		Game.toast.emit("COMBAT CLEAR  //  AREA SECURE", Color("#6ee7a8"))


func _has_live_hostiles() -> bool:
	for node in combat_ships:
		if not is_instance_valid(node):
			continue
		if String(node.get("role")) == "hostile" and float(node.get("hp")) > 0.0:
			return true
	return false


func remove_combat_ship(node) -> void:
	combat_ships.erase(node)
	var pilot_id := String(node.get("pilot_id")) if node.get("pilot_id") != null else ""
	if node in escorts:
		escorts.erase(node)
	if not pilot_id.is_empty():
		Game.corporation_report_pilot_lost(pilot_id, "destroyed in battle")
		return
	if node.get("role") == "escort":
		for i in range(Game.escorts.size() - 1, -1, -1):
			if String(Game.escorts[i].get("name", "")) == String(node.display_name):
				Game.escorts.remove_at(i)
				Game.bump()
				break
	elif String(node.get("role")) == "hostile":
		_sync_combat_clear()


func _spawn_logistics_ships() -> void:
	if _hub == null:
		return
	var count := 0
	for rec in Game.haulers:
		if count >= 4:
			break
		if String(rec.get("system_id", "")) != Game.current_system:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("hauler:%s:%s" % [Game.current_system, rec.get("id", count)])
		var angle := rng.randf() * TAU
		var point := _hub.position + Vector2(cos(angle), sin(angle)) * rng.randf_range(900.0, 2600.0) * world_scale
		var node: Variant = LogisticsShipScript.new()
		node.configure(self, _hub.position + Vector2(-270.0, 150.0), point,
			String(rec.get("manifest", DB.hauler_data(String(rec.get("hauler", ""))).get("name", "Freighter"))), Color("#6ee7a8"), true)
		node.add_to_group("player_logistics")
		logistics_ships.append(node)
		world_root.add_child(node)
		count += 1
	# Platforms and factories also generate a little visible traffic.
	var sites: Dictionary = Game.platform_state.get(Game.current_system, {})
	for id in sites:
		if count >= 4:
			break
		var st: Dictionary = sites[id]
		if not bool(st.get("deployed", false)):
			continue
		var rock = null
		for candidate in large_asteroids:
			if is_instance_valid(candidate) and candidate.site_id == String(id):
				rock = candidate
				break
		if rock == null:
			continue
		var node2: Variant = LogisticsShipScript.new()
		node2.configure(self, _hub.position + Vector2(260.0, -150.0), rock.global_position,
			"ORE BARGE", Color("#4fd1ff"), true)
		node2.add_to_group("player_logistics")
		logistics_ships.append(node2)
		world_root.add_child(node2)
		count += 1


func _on_factory_raid_alert(system_id: String, count: int) -> void:
	if system_id != Game.current_system or _hub == null:
		return
	var tier := int(DB.system_data(system_id).get("tier", 0))
	for i in range(clampi(count, 1, 4)):
		var node: Variant = CombatShipScript.new()
		node.configure(self, "hostile", DB.system_faction(system_id), system_id, tier)
		var angle := randf() * TAU
		node.position = _hub.position + Vector2(cos(angle), sin(angle)) * randf_range(520.0, 780.0)
		combat_ships.append(node)
		world_root.add_child(node)
	if hud != null:
		hud.set_warning("FACTORY RAID  //  BASE DEFENSES ENGAGED")


func _on_pirate_ambush(system_id: String, count: int) -> void:
	if system_id != Game.current_system or _hub == null:
		return
	var tier := int(DB.system_data(system_id).get("tier", 0))
	for i in range(clampi(count, 1, 5)):
		var node: Variant = CombatShipScript.new()
		node.configure(self, "hostile", DB.system_faction(system_id), system_id, tier)
		var angle := randf() * TAU
		node.position = _hub.position + Vector2(cos(angle), sin(angle)) * randf_range(620.0, 940.0)
		combat_ships.append(node)
		world_root.add_child(node)
	if hud != null:
		hud.set_warning("BLOCKADE AMBUSH  //  HOSTILES INBOUND")


func _on_shipment_dispatched(system_id: String, item_id: String, amount: int, destination: String) -> void:
	if system_id != Game.current_system or _hub == null:
		return
	var angle := hash("%s:%s:%d" % [destination, item_id, amount]) % 628 / 100.0
	var target := _hub.position + Vector2(cos(angle), sin(angle)) * 5200.0
	var label := "%s x%d -> %s" % [DB.item_name(item_id), amount, String(DB.system_data(destination).get("name", destination))]
	var node: Variant = LogisticsShipScript.new()
	node.configure(self, _hub.position + Vector2(270.0, -150.0), target, label, Color("#ffcf6b"), false)
	node.add_to_group("player_logistics")
	logistics_ships.append(node)
	world_root.add_child(node)


func nearest_hostile(max_range: float = 999999.0):
	if not is_instance_valid(ship):
		return null
	var best = null
	var best_d := max_range * max_range
	for node in get_tree().get_nodes_in_group("hostiles"):
		if not is_instance_valid(node) or node.hp <= 0.0:
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func nearest_pvp_target(max_range: float = 999999.0):
	## Player proxies are only valid targets where the system tier allows PVP.
	if not is_instance_valid(ship) or not Net.pvp_allowed(Game.current_system):
		return null
	var best = null
	var best_d := max_range * max_range
	for peer_id in _remote_ships.keys():
		if int(peer_id) == Net.local_peer_id():
			continue
		var node = _remote_ships[peer_id]
		if node == null or not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func nearest_anomaly(max_range: float = 999999.0):
	if not is_instance_valid(ship):
		return null
	var best = null
	var best_d := max_range * max_range
	for node in anomalies:
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func drop_cargo(item_id: String, amount: int) -> bool:
	if not is_instance_valid(ship):
		return false
	var record := Game.jettison_item(item_id, amount)
	if record.is_empty():
		Game.toast.emit("No cargo to drop", Color("#ff6b6b"))
		return false
	var canister: Variant = CargoCanisterScript.new()
	canister.configure(String(record["item"]), int(record["amount"]), Net.players.get(Net.local_peer_id(), {}).get("name", "Pilot"))
	canister.position = ship.global_position - Vector2.RIGHT.rotated(ship.rotation) * 90.0
	canister.drift = -Vector2.RIGHT.rotated(ship.rotation) * 14.0
	cargo_drops.append(canister)
	if world_root != null:
		world_root.add_child(canister)
	Game.toast.emit("Jettisoned %d %s" % [int(record["amount"]), DB.item_name(String(record["item"]))], Color("#ffcf6b"))
	return true


func nearest_cargo_drop(max_range: float = 160.0):
	if not is_instance_valid(ship):
		return null
	var best = null
	var best_d := max_range * max_range
	for node in cargo_drops:
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func spawn_salvage_overflow(items: Dictionary, pos: Vector2) -> int:
	## Spawns recoverable cargo pods for hostile salvage that did not fit in the
	## hold, so a full cargo bay never silently deletes a kill reward.
	if items.is_empty():
		return 0
	var ids: Array = []
	for id in items:
		if int(items[id]) > 0:
			ids.append(String(id))
	var spawned := 0
	for i in range(ids.size()):
		var item_id := String(ids[i])
		var pod: Variant = CargoCanisterScript.new()
		pod.configure(item_id, int(items[item_id]), "SALVAGE")
		pod.ttl = 300.0
		var angle := TAU * float(i) / float(maxi(1, ids.size())) + 0.4
		var radius := 56.0 if ids.size() <= 1 else 66.0
		pod.position = pos + Vector2(cos(angle), sin(angle)) * radius
		pod.drift = Vector2(cos(angle), sin(angle)) * 4.0
		cargo_drops.append(pod)
		if world_root != null and is_instance_valid(world_root):
			world_root.add_child(pod)
		spawned += 1
	return spawned


func _collect_cargo_drop(drop) -> void:
	if drop == null or not is_instance_valid(drop):
		return
	var item_id := String(drop.item_id)
	var amount := int(drop.amount)
	var credits := int(drop.get("credits"))
	if item_id.is_empty() and credits <= 0:
		return
	var accepted := 0
	if not item_id.is_empty() and amount > 0:
		accepted = Game.add_item(item_id, amount)
		if accepted <= 0:
			Game.toast.emit("Cargo hold is full", Color("#ff6b6b"))
		else:
			drop.amount = amount - accepted
			Game.toast.emit("Recovered %d %s" % [accepted, DB.item_name(item_id)], Color("#6ee7a8"))
	if credits > 0:
		Game.credits += credits
		drop.credits = 0
		Game.toast.emit("Recovered %d credits" % credits, Color("#6ee7a8"))
	if int(drop.amount) <= 0 and int(drop.get("credits")) <= 0:
		cargo_drops.erase(drop)
		drop.queue_free()
	else:
		drop.queue_redraw()


func _vec(v) -> Vector2:
	var arr: Array = v
	if arr.size() < 2:
		return Vector2.ZERO
	return Vector2(float(arr[0]), float(arr[1]))


func _make_station(pos: Vector2, station_name: String, tier: String, system_id: String) -> Station:
	var s := Station.new()
	s.station_name = station_name
	s.tier = tier
	s.system_id = system_id
	s.position = pos
	s.enable_collision()
	if tier == "outpost":
		s.visual = "habitat"
	stations.append(s)
	world_root.add_child(s)
	Visuals.decorate_station(s)
	return s


func _special_keepout_sites() -> Array:
	var out: Array = []
	var data := DB.system_data(Game.current_system)
	var planets: Array = data.get("planets", [])
	if planets.is_empty() and not data.get("planet", {}).is_empty():
		planets = [data.get("planet")]
	for planet_data in planets:
		out.append({
			"kind": "planet",
			"pos": _vec(planet_data.get("pos", [0, 0])) * world_scale,
			"radius": float(planet_data.get("radius", 300.0)) * 1.45,
		})
	for station in stations:
		if is_instance_valid(station):
			out.append({"kind": "station", "pos": station.position, "radius": 320.0})
	for rock in large_asteroids:
		if is_instance_valid(rock):
			out.append({"kind": "large", "pos": rock.position,
				"radius": float(rock.radius) * 1.25})
	for node in anomalies:
		if is_instance_valid(node):
			out.append({"kind": "anomaly", "pos": node.position,
				"radius": maxf(140.0, float(node.radius) * 2.2)})
	for node in signal_nodes:
		if is_instance_valid(node):
			out.append({"kind": "signal", "pos": node.position,
				"radius": maxf(140.0, float(node.radius) * 2.2)})
	for poi in pirate_pois:
		if is_instance_valid(poi):
			out.append({"kind": "poi", "pos": poi.position,
				"radius": maxf(220.0, float(poi.spawn_radius) * 0.8)})
	for portal in _jump_portals:
		if is_instance_valid(portal):
			out.append({"kind": "portal", "pos": portal.position,
				"radius": maxf(220.0, float(portal.radius) * 1.5)})
	if claim_pos != Vector2.ZERO:
		out.append({"kind": "beacon", "pos": claim_pos, "radius": 180.0})
	return out


func _special_site_position_clear(pos: Vector2, self_radius: float,
		ignore_kinds: Array = []) -> bool:
	for site in _special_keepout_sites():
		if String(site.get("kind", "")) in ignore_kinds:
			continue
		var site_pos: Vector2 = site.get("pos", Vector2.ZERO)
		var need: float = self_radius + float(site.get("radius", 100.0)) + SPECIAL_SITE_CLEARANCE
		if pos.distance_to(site_pos) < need:
			return false
	return true


func _find_special_position(origin: Vector2, min_distance: float, max_distance: float,
		rng: RandomNumberGenerator, self_radius: float,
		max_radial_distance: float = 0.0) -> Vector2:
	var fallback := origin + Vector2.RIGHT * min_distance
	var best_margin := -INF
	for _attempt in range(SPECIAL_PLACEMENT_ATTEMPTS):
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(min_distance, max_distance)
		if max_radial_distance > 0.0:
			dist = minf(dist, max_radial_distance)
		var candidate := origin + Vector2(cos(ang), sin(ang)) * dist
		var margin := INF
		for site in _special_keepout_sites():
			var site_pos: Vector2 = site.get("pos", Vector2.ZERO)
			var need: float = self_radius + float(site.get("radius", 100.0)) + SPECIAL_SITE_CLEARANCE
			margin = minf(margin, candidate.distance_to(site_pos) - need)
		if margin > best_margin:
			best_margin = margin
			fallback = candidate
		if margin >= 0.0:
			return candidate
	return fallback


func _spawn_belt(inner: float, outer: float, count: int, weights: Dictionary,
		rng: RandomNumberGenerator, belt_index: int, system_id: String,
		center: Vector2 = Vector2.ZERO) -> void:
	var keepouts := _special_keepout_sites()
	for i in range(count):
		var id := absi(hash("%s:%d:%d" % [system_id, belt_index, i])) & 0x7fffffff
		var patch_specs := _make_patch_specs(weights, rng)
		var ore := "hematite"
		if not patch_specs.is_empty():
			ore = String(patch_specs[0].get("ore", "hematite"))
		var total_richness := 0.0
		for spec in patch_specs:
			total_richness += float(spec.get("amount", 0.0))
		var patch_count := patch_specs.size()
		var density := clampf(total_richness / 100.0, 0.0, 1.0)
		var rock_radius := (26.0 + 16.0 * float(patch_count) + 14.0 * density) * 1.05
		var best_pos := center + Vector2.RIGHT * inner
		var best_margin := -INF
		for _attempt in range(ASTEROID_PLACEMENT_ATTEMPTS):
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(inner, outer)
			var candidate := center + Vector2(cos(ang), sin(ang)) * dist
			var margin: float = candidate.length() - (STAR_CORONA_RADIUS + rock_radius + 180.0)
			for station in stations:
				if is_instance_valid(station):
					margin = minf(margin, candidate.distance_to(station.position)
						- 520.0 * world_scale)
			for other_key in asteroid_catalog:
				var other: Dictionary = asteroid_catalog[other_key]
				var other_pos: Vector2 = other.get("pos", Vector2.ZERO)
				var other_radius := float(other.get("radius", 30.0))
				margin = minf(margin, candidate.distance_to(other_pos)
					- ((rock_radius + other_radius) * ASTEROID_SPACING_MULT + ASTEROID_SPACING_PAD))
			for site in keepouts:
				var site_pos: Vector2 = site.get("pos", Vector2.ZERO)
				var site_radius := float(site.get("radius", 100.0))
				margin = minf(margin, candidate.distance_to(site_pos)
					- (rock_radius + site_radius + ASTEROID_SPECIAL_CLEARANCE))
			if margin > best_margin:
				best_margin = margin
				best_pos = candidate
			if margin >= 0.0:
				best_pos = candidate
				break
		var pos := best_pos
		var entry := {
			"id": id,
			"system_id": system_id,
			"pos": pos,
			"ore": ore,
			"patches": patch_specs,
			"richness": total_richness,
			"radius": rock_radius,
			"seed": hash("%d:%s" % [id, ore]),
		}
		asteroid_catalog[id] = entry
		if Game.is_asteroid_depleted(system_id, id):
			continue
		_add_asteroid_from_catalog(entry)


func _make_patch_specs(weights: Dictionary, rng: RandomNumberGenerator) -> Array:
	## One patch = small rock, two = medium, three = large. Ore types are
	## distinct and the deposits are spread out so each one is a separate target.
	var pool: Array = weights.keys()
	if pool.is_empty():
		pool = ["hematite"]
	var roll := rng.randf()
	var count := 1
	if pool.size() >= 4 and roll > 0.90:
		count = 4
	elif pool.size() >= 3 and roll > 0.70:
		count = 3
	elif pool.size() >= 2 and roll > 0.42:
		count = 2
	count = mini(count, pool.size())
	var chosen: Array = []
	var working: Dictionary = weights.duplicate()
	for i in range(count):
		var pick := _pick_ore(working, rng)
		chosen.append(pick)
		working.erase(pick)
	var total := rng.randf_range(28.0, 62.0) * 1.35 * 1.25
	total *= 1.0 + 0.28 * float(count - 1)
	total *= DB.balance_mult("mining", "patch_richness", 1.0)
	var raw: Array = []
	var raw_sum := 0.0
	for i in range(count):
		var w := rng.randf_range(0.72, 1.28)
		raw.append(w)
		raw_sum += w
	var specs: Array = []
	var angle := rng.randf() * TAU
	for i in range(count):
		var amount := maxf(7.0, total * float(raw[i]) / maxf(raw_sum, 0.001))
		var pos := Vector2.ZERO
		var patch_radius := 0.46
		if count == 2:
			pos = Vector2(cos(angle + PI * float(i)), sin(angle + PI * float(i))) * 0.40
			patch_radius = 0.30
		elif count == 3:
			pos = Vector2(cos(angle + TAU * float(i) / 3.0), sin(angle + TAU * float(i) / 3.0)) * 0.43
			patch_radius = 0.24
		elif count >= 4:
			pos = Vector2(cos(angle + TAU * float(i) / 4.0), sin(angle + TAU * float(i) / 4.0)) * 0.48
			patch_radius = 0.19
		specs.append({
			"ore": String(chosen[i]),
			"amount": amount,
			"pos": [pos.x, pos.y],
			"radius": patch_radius,
		})
	return specs


func _add_asteroid_from_catalog(entry: Dictionary) -> Asteroid:
	var a := Asteroid.new()
	var specs = entry.get("patches", [])
	if specs is Array and not (specs as Array).is_empty():
		a.configure_patches(
			specs,
			float(entry.get("radius", 30.0)),
			int(entry.get("seed", 0)),
			int(entry.get("id", -1)),
			false
		)
	else:
		a.configure(
			String(entry.get("ore", "hematite")),
			float(entry.get("richness", 40.0)),
			float(entry.get("radius", 30.0)),
			int(entry.get("seed", 0)),
			int(entry.get("id", -1))
		)
	a.position = entry.get("pos", Vector2.ZERO)
	var system_id := String(entry.get("system_id", Game.current_system))
	var aid := int(entry.get("id", -1))
	if aid != -1 and Game.asteroid_scanned(system_id, aid):
		a.apply_scan_snapshot(Game.asteroid_scan_data(system_id, aid))
	a.depleted.connect(_on_asteroid_depleted)
	asteroids.append(a)
	world_root.add_child(a)
	return a


func resource_ship_count() -> int:
	# Total active traffic pressure in the system: the player, remote players,
	# and every faction ship. Busier systems recover depleted belt rocks faster.
	var count := 0
	if is_instance_valid(ship):
		count += 1
	for npc in npcs:
		if is_instance_valid(npc):
			count += 1
	for peer_id in _remote_ships.keys():
		if is_instance_valid(_remote_ships[peer_id]):
			count += 1
	return maxi(1, count)


func _on_asteroid_respawned(system_id: String, asteroid_id: int) -> void:
	if system_id != Game.current_system:
		return
	var entry: Dictionary = asteroid_catalog.get(asteroid_id, {})
	if entry.is_empty():
		return
	for a in asteroids:
		if is_instance_valid(a) and a.asteroid_id == asteroid_id:
			return
	_add_asteroid_from_catalog(entry)


func _add_belt_ring(center: Vector2, inner: float, outer: float, belt_name: String, weights: Dictionary) -> void:
	var tint := Color(0.45, 0.6, 0.75)
	var total := 0.0
	var acc := Color(0, 0, 0, 0)
	for key in weights.keys():
		var w := float(weights[key])
		acc += DB.item_color(String(key)) * w
		total += w
	if total > 0.0:
		tint = Color(acc.r / total, acc.g / total, acc.b / total).lightened(0.15)
	var ring: Variant = BeltRingScript.new()
	ring.configure(inner, outer, belt_name, tint)
	ring.position = center
	world_root.add_child(ring)


func _pick_ore(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return String(k)
	var keys := weights.keys()
	return String(keys[0]) if not keys.is_empty() else "hematite"


func _on_asteroid_depleted(a: Asteroid) -> void:
	asteroids.erase(a)
	if a != null and a.asteroid_id != -1:
		Game.mark_asteroid_depleted(Game.current_system, a.asteroid_id, resource_ship_count())


# ------------------------------------------------------------------ ship

func _spawn_ship() -> void:
	ship = Ship.new()
	ship.configure(Game.current_ship)
	add_child(ship)
	Visuals.decorate_ship(ship)
	_place_ship_near_station()
	if _shot_mode and _shot_belt:
		_place_ship_near_belt()
	elif _shot_mode and _shot_hub:
		_place_ship_near_hub()
	elif _shot_mode and _shot_combat:
		_place_ship_near_combat()
	elif _shot_mode and _shot_gallery:
		_place_ship_in_station_gallery()
	elif _shot_mode and _shot_ships:
		_place_ship_lineup()

	camera = Camera2D.new()
	camera.ignore_rotation = true
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.zoom = Vector2(0.62, 0.62)
	ship.add_child(camera)
	camera.make_current()


func _place_ship_near_station() -> void:
	if not is_instance_valid(ship):
		return
	var pos := Vector2(-400.0, 0.0) * world_scale
	if _hub != null:
		pos = _hub.position + Vector2(-340, 60) * world_scale
	ship.global_position = pos
	ship.velocity = Vector2.ZERO


func _place_ship_near_belt() -> void:
	## Screenshot preset: park inside the first belt so rocks fill the frame.
	if not is_instance_valid(ship):
		return
	var data := DB.system_data(Game.current_system)
	var belts: Array = data.get("belts", [])
	if belts.is_empty():
		return
	var belt: Dictionary = belts[0]
	var center := _vec(belt.get("center", [0, 0])) * world_scale
	var inner := float(belt.get("inner", 1300.0)) * world_scale
	var outer := float(belt.get("outer", 1900.0)) * world_scale
	ship.global_position = center + Vector2((inner + outer) * 0.5, 0.0)
	ship.velocity = Vector2.ZERO


func _place_ship_near_hub() -> void:
	## Screenshot preset: frame the station itself rather than the UI.
	if not is_instance_valid(ship) or _hub == null:
		return
	ship.global_position = _hub.position + Vector2(-260, 0)
	ship.velocity = Vector2.ZERO
	if camera != null:
		camera.zoom = Vector2(1.0, 1.0)


func _place_ship_near_combat() -> void:
	## Screenshot preset: one of each pirate size class in frame.
	if not is_instance_valid(ship):
		return
	var anchor := Vector2.ZERO
	if _hub != null:
		anchor = _hub.position + Vector2(-520, 0)
	ship.global_position = anchor
	ship.velocity = Vector2.ZERO
	if camera != null:
		camera.zoom = Vector2(1.0, 1.0)
	var sizes := ["s", "m", "l", "xl"]
	for i in range(sizes.size()):
		var pirate := CombatShipScript.new()
		pirate.configure(self, "hostile", "syndicate", Game.current_system, 3, "", sizes[i], 1.0)
		var angle := TAU * float(i) / float(sizes.size()) + 0.35
		pirate.position = anchor + Vector2(cos(angle), sin(angle)) * 250.0
		pirate.rotation = angle + PI
		combat_ships.append(pirate)
		world_root.add_child(pirate)


func _place_ship_in_station_gallery() -> void:
	## Screenshot preset: all six station archetypes staged in one frame.
	if not is_instance_valid(ship):
		return
	var anchor := Vector2(-4200, 2600)
	var visuals := ["transit", "bastion", "refinery", "research", "habitat", "shipyard"]
	var names := ["TRANSIT HUB", "DEFENCE BASTION", "REFINERY DEPOT",
		"RESEARCH ARRAY", "HABITAT RING", "SHIPYARD"]
	var accents := [Color("#4fd1ff"), Color("#ff6b6b"), Color("#ffcf6b"),
		Color("#5ce0c0"), Color("#6ee7a8"), Color("#c79cff")]
	for i in range(visuals.size()):
		var station := Station.new()
		station.station_name = names[i]
		station.tier = "hub"
		station.visual = visuals[i]
		station.accent = accents[i]
		var column := i % 2
		var row := i / 2
		station.position = anchor + Vector2(
			(float(column) - 0.5) * 560.0,
			(float(row) - 1.0) * 320.0)
		world_root.add_child(station)
		stations.append(station)
		Visuals.decorate_station(station)
	ship.global_position = anchor
	ship.velocity = Vector2.ZERO
	if camera != null:
		camera.zoom = Vector2(0.75, 0.75)


func _place_ship_lineup() -> void:
	## Screenshot preset: one hull of each size class, at its data scale.
	if not is_instance_valid(ship):
		return
	var anchor := Vector2(-5200, 3400)
	ship.global_position = anchor
	ship.velocity = Vector2.ZERO
	if camera != null:
		camera.zoom = Vector2(0.65, 0.65)
	var specs := [
		{ "id": "kestrel", "label": "S  //  KESTREL-7 SURVEYOR" },
		{ "id": "wayfarer", "label": "M  //  WAYFARER COURIER" },
		{ "id": "odyssey", "label": "L  //  ODYSSEY EXPLORER" },
		{ "id": "sovereign", "label": "XL  //  SOVEREIGN CAPITAL" },
	]
	var lineup := anchor + Vector2(100, -240)
	var spacing := 310.0
	for i in range(specs.size()):
		var ship_key := String(specs[i]["id"])
		var data := DB.ship_data(ship_key)
		var view := ShipView.new()
		view.position = lineup + Vector2((float(i) - 1.5) * spacing, 0)
		view.scale = Vector2.ONE * float(data.get("scale", 1.0))
		world_root.add_child(view)
		view.apply_state({
			"ship_id": ship_key,
			"visual": String(data.get("visual", "")),
			"hull_color": Color(String(data.get("hull_color", "#dbe7f3"))),
			"accent": Color(String(data.get("accent", "#4fd1ff"))),
			"thrusting": false,
			"t": 0.0,
		})
		var label := Label.new()
		label.text = String(specs[i]["label"])
		label.position = lineup + Vector2((float(i) - 1.5) * spacing - 150.0, -150.0)
		label.size = Vector2(300, 20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color("#dbe7f3"))
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
		world_root.add_child(label)


func _on_system_changed(_system_id: String) -> void:
	if not _game_started:
		return
	if _jump_open:
		_close_jump_dialog()
	Game.clear_npc_offer()
	Game.fuel_regen_rate = 0.0
	Game.clear_combat()
	_clearance_check_timer = 1.0
	_npc_offer_timer = 8.0
	for peer_id in _remote_ships.keys():
		_remove_remote_ship(int(peer_id))
	_build_world()
	if not is_instance_valid(ship):
		_spawn_ship()
	else:
		_place_ship_near_station()
	if flight3d != null and is_instance_valid(flight3d):
		_apply_flight3d()
	if hud != null and _hub != null:
		hud.flash_system()
	Game.check_delivery_contracts()
	Game.bump()


func _on_ship_changed(_ship_id: String) -> void:
	if not _game_started:
		return
	if is_instance_valid(ship):
		ship.queue_free()
	ship = null
	_spawn_ship()
	if flight3d != null and is_instance_valid(flight3d):
		_apply_flight3d()


func _on_ship_lost() -> void:
	if not _game_started:
		return
	if is_instance_valid(ship):
		ship.velocity = Vector2.ZERO
		_place_ship_near_station()


# ------------------------------------------------------------------ ui

func _build_ui() -> void:
	hud = HUD.new()
	hud.main = self
	add_child(hud)

	_touch_layer = CanvasLayer.new()
	_touch_layer.layer = 20
	add_child(_touch_layer)
	touch_controls = TouchControlsScript.new()
	touch_controls.main = self
	touch_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.add_child(touch_controls)

	_mining_layer = CanvasLayer.new()
	_mining_layer.layer = 30
	_mining_layer.visible = false
	add_child(_mining_layer)

	station_ui = StationUI.new()
	station_ui.main = self
	add_child(station_ui)


func _enter_mining_mode(target: Asteroid) -> void:
	if _mining_view != null or target == null or not is_instance_valid(target):
		return
	if Game.in_combat:
		Game.toast.emit("Mining view unavailable during combat", Color("#ff6b6b"))
		return
	if nearest_hostile(1200.0) != null:
		Game.toast.emit("Mining view unavailable with hostiles nearby", Color("#ff6b6b"))
		return
	if not Game.current_station_key.is_empty():
		return
	var view: Variant = MiningViewScript.new()
	view.main = self
	view.asteroid = target
	_mining_layer.add_child(view)
	_mining_layer.visible = true
	_mining_view = view
	if hud != null:
		hud.set_mining_mode(true)
	if ship != null:
		ship.velocity = Vector2.ZERO
		ship.is_mining = false
	get_tree().paused = true


func exit_mining_mode() -> void:
	if _mining_view != null and is_instance_valid(_mining_view):
		_mining_view.queue_free()
	_mining_view = null
	if _mining_layer != null and is_instance_valid(_mining_layer):
		_mining_layer.visible = false
	if hud != null:
		hud.set_mining_mode(false)
	get_tree().paused = false
	Game._notify()


func open_local_map_view() -> void:
	if _local_map_layer != null and is_instance_valid(_local_map_layer):
		return
	if not _game_started or _mining_view != null:
		return
	if station_ui != null and is_instance_valid(station_ui) and station_ui.is_open():
		return
	_local_map_layer = CanvasLayer.new()
	_local_map_layer.name = "LocalMapLayer"
	_local_map_layer.layer = 85
	_local_map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_local_map_layer)
	var overlay: Control = LocalMapOverlayScript.new()
	overlay.main = self
	_local_map_layer.add_child(overlay)
	_local_map_view = overlay
	if hud != null:
		hud.set_prompt("")
	get_tree().paused = true


func close_local_map_view() -> void:
	if _local_map_layer != null and is_instance_valid(_local_map_layer):
		_local_map_layer.queue_free()
	_local_map_layer = null
	_local_map_view = null
	if is_instance_valid(flight3d) and flight3d.has_method("on_local_map_closed"):
		flight3d.on_local_map_closed()
	if get_tree() != null:
		get_tree().paused = false


# ------------------------------------------------------------------ loop

func _update_anomaly_audio() -> void:
	if not is_instance_valid(Audio) or not Audio.fmod_available():
		return
	if not is_instance_valid(ship):
		return
	var nearest: Node2D
	var nearest_distance := 650.0
	for node in anomalies:
		if not is_instance_valid(node):
			continue
		var distance := ship.global_position.distance_to(node.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = node
	if nearest != null:
		if not _anomaly_audio_active or nearest != _anomaly_audio_source:
			Audio.stop_loop("anomaly")
			Audio.start_loop("anomaly", nearest.global_position)
			_anomaly_audio_active = true
			_anomaly_audio_source = nearest
	elif _anomaly_audio_active and nearest_distance > 900.0:
		Audio.stop_loop("anomaly")
		_anomaly_audio_active = false
		_anomaly_audio_source = null


func _process(delta: float) -> void:
	# Drop freed visual logistics nodes so the arrays do not grow forever.
	logistics_ships = logistics_ships.filter(func(n): return is_instance_valid(n))
	combat_ships = combat_ships.filter(func(n): return is_instance_valid(n))
	cargo_drops = cargo_drops.filter(func(n): return is_instance_valid(n))
	if _shot_mode:
		_shot_tick()
	if get_tree().paused:
		return
	if not is_instance_valid(ship):
		return
	_tick_warp(delta)
	if _warp_phase == "spool" or _warp_phase == "tunnel":
		return
	_resolve_ship_overlaps()
	_update_nav_marker()
	_update_anomaly_audio()
	Game.playtime += delta
	Game.set_system_ship_count(Game.current_system, resource_ship_count())
	Game.contract_tick()
	_tick_npc_requests(delta)
	_tick_support_repair(delta)
	_tick_pirate_spawns(delta)
	_tick_micro_jump()
	_sync_corp_miner_ambushes()
	_tick_clearance_sites(delta)
	_update_autopilot_route()

	# camera pulls back as speed rises
	var speed := ship.velocity.length()
	var target := lerpf(0.68, 0.46, clampf(speed / 900.0, 0.0, 1.0))
	camera.zoom = camera.zoom.lerp(Vector2(target, target), clampf(delta * 2.0, 0.0, 1.0))
	_keep_in_bounds()
	_apply_star_corona(delta)
	_apply_star_fuel_regeneration(delta)
	_update_hostile_contacts(delta)
	_update_combat_warning()
	_apply_base_defense(delta)

	ship.mining_target = _nearest_asteroid()
	if Game.ui_menu_open:
		hud.set_prompt("")
	elif not Game.ui_capture_text:
		if Input.is_action_just_pressed("scan"):
			_scan_nearby()
		_update_prompt()
	else:
		hud.set_prompt("CHAT INPUT  //  ENTER TO SEND  //  ESC TO CANCEL")


func _keep_in_bounds() -> void:
	var d := ship.global_position.length()
	if d > world_bound:
		ship.global_position = ship.global_position.normalized() * world_bound
		ship.velocity *= 0.4


func ship_clearance_radius(node) -> float:
	if node == null or not is_instance_valid(node):
		return 24.0
	if node is Ship:
		var sid := String(DB.ship_data(String(node.get("ship_id"))).get("size", "s"))
		return float(SHIP_CLEARANCE.get(sid, 24.0))
	var raw_size = node.get("size_id")
	if raw_size is String and SHIP_CLEARANCE.has(String(raw_size)):
		return float(SHIP_CLEARANCE[String(raw_size)])
	if node.is_in_group("logistics_ships"):
		return 34.0
	if node.is_in_group("corp_miners"):
		return 26.0
	var role_value = node.get("role")
	if role_value is String and String(role_value) in ["trader", "fabricator"]:
		return 32.0
	if role_value is String and String(role_value) == "miner":
		return 24.0
	return 28.0


func _push_out_of_circle(pos: Vector2, center: Vector2, min_dist: float) -> Vector2:
	var diff := pos - center
	var d := diff.length()
	if d >= min_dist:
		return pos
	var normal := diff / d if d > 0.001 else Vector2.RIGHT
	return center + normal * min_dist


func keep_clear_of_obstacles(pos: Vector2, radius: float) -> Vector2:
	## Keeps ships and other objects outside solid hulls, rocks and anomalies so
	## 3D models do not visually clip through one another.
	var p := pos
	for _pass in range(2):
		for station in stations:
			if is_instance_valid(station):
				p = _push_out_of_circle(p, station.position, station.collision_radius() + radius)
		for rock in large_asteroids:
			if is_instance_valid(rock):
				p = _push_out_of_circle(p, rock.position, float(rock.radius) * 0.82 + radius)
		for asteroid in asteroids:
			if is_instance_valid(asteroid):
				p = _push_out_of_circle(p, asteroid.position, float(asteroid.radius) * 0.9 + radius)
		for node in anomalies:
			if is_instance_valid(node):
				p = _push_out_of_circle(p, node.position, maxf(24.0, float(node.radius) * 0.95) + radius)
	return p


func _resolve_ship_overlaps() -> void:
	var movers: Array = []
	for node in combat_ships:
		if is_instance_valid(node):
			movers.append(node)
	for node in npcs:
		if is_instance_valid(node):
			movers.append(node)
	for node in logistics_ships:
		if is_instance_valid(node):
			movers.append(node)
	for node in corp_miner_nodes.values():
		if is_instance_valid(node):
			movers.append(node)
	var actors: Array = movers.duplicate()
	if is_instance_valid(ship):
		actors.append(ship)
	for _pass in range(2):
		for node in movers:
			if not is_instance_valid(node):
				continue
			var radius := ship_clearance_radius(node)
			var pos: Vector2 = node.global_position
			var resolved := keep_clear_of_obstacles(pos, radius)
			if resolved != pos:
				node.global_position = resolved
		for i in range(actors.size()):
			var a = actors[i]
			if not is_instance_valid(a):
				continue
			var ar := ship_clearance_radius(a)
			for j in range(i + 1, actors.size()):
				var b = actors[j]
				if not is_instance_valid(b):
					continue
				var br := ship_clearance_radius(b)
				var diff: Vector2 = a.global_position - b.global_position
				var dist := diff.length()
				var min_dist := ar + br
				if dist >= min_dist:
					continue
				var normal := diff / dist if dist > 0.001 else Vector2.RIGHT
				if dist <= 0.001:
					var angle := float((i * 67 + j * 131) % 360) * PI / 180.0
					normal = Vector2(cos(angle), sin(angle))
				var overlap := min_dist - dist
				var a_player: bool = a == ship
				var b_player: bool = b == ship
				if a_player and not b_player:
					b.global_position -= normal * overlap
				elif b_player and not a_player:
					a.global_position += normal * overlap
				else:
					a.global_position += normal * overlap * 0.5
					b.global_position -= normal * overlap * 0.5
		# If a pair ended up inside a hull, the outer static pass on the next
		# iteration clears it.


func _apply_star_corona(delta: float) -> void:
	var d := ship.global_position.length()
	if d < STAR_CORONA_RADIUS:
		var out := ship.global_position.normalized()
		if out == Vector2.ZERO:
			out = Vector2.RIGHT
		ship.velocity += out * (STAR_CORONA_RADIUS - d) * 25.0 * delta
		_corona_tick += delta
		if _corona_tick >= 0.5:
			Game.damage_hull(6.0 * _corona_tick)
			_corona_tick = 0.0
		if hud != null:
			hud.set_warning("STAR CORONA  -  HULL TEMPERATURE CRITICAL")
	else:
		_corona_tick = 0.0
		if hud != null:
			hud.set_warning("")


func _apply_star_fuel_regeneration(delta: float) -> void:
	if not is_instance_valid(ship):
		Game.fuel_regen_rate = 0.0
		return
	var rate := star_fuel_regen_rate(ship.global_position.length())
	if rate > 0.0 and Game.fuel < Game.fuel_max:
		Game.add_fuel(rate * delta)
	else:
		rate = 0.0
	Game.fuel_regen_rate = rate


func star_fuel_regen_rate(distance: float) -> float:
	if distance <= STAR_CORONA_RADIUS or distance >= STAR_FUEL_RADIUS:
		return 0.0
	var closeness := clampf(1.0 - (distance - STAR_CORONA_RADIUS) / (STAR_FUEL_RADIUS - STAR_CORONA_RADIUS), 0.0, 1.0)
	return lerpf(STAR_FUEL_RATE_MIN, STAR_FUEL_RATE_MAX, closeness)


func _update_nav_marker() -> void:
	if _nav_marker == null or not is_instance_valid(_nav_marker):
		return
	var active := Game.nav_destination_local() and _mining_view == null
	_nav_marker.visible = active
	if active:
		_nav_marker.position = Game.nav_destination_pos()


func nav_destination_screen_position() -> Vector2:
	## Projects the selected local destination into screen space for both the
	## 2D camera and the 3D chase camera.
	var world_pos := Game.nav_destination_pos()
	if flight3d != null and is_instance_valid(flight3d) \
			and flight3d.camera != null and is_instance_valid(flight3d.camera):
		var cam3: Camera3D = flight3d.camera
		var world3 := Vector3(world_pos.x, 0.0, world_pos.y) * Flight3DViewScript.WORLD_SCALE
		var ship_screen := cam3.unproject_position(Vector3(ship.global_position.x, 0.0, ship.global_position.y)
			* Flight3DViewScript.WORLD_SCALE) if is_instance_valid(ship) \
			else get_viewport().get_visible_rect().size * 0.5
		if not cam3.is_position_behind(world3):
			return cam3.unproject_position(world3)
		var local := cam3.global_transform.affine_inverse() * world3
		var dir := Vector2(local.x, -local.y)
		if dir.length() < 0.001:
			dir = Vector2(0.0, 1.0)
		return ship_screen + dir.normalized() * 2000.0
	if world_root != null and is_instance_valid(world_root):
		return world_root.get_global_transform_with_canvas() * world_pos
	return get_viewport().get_visible_rect().size * 0.5


func _update_hostile_contacts(delta: float) -> void:
	if not is_instance_valid(ship):
		return
	var scan_reach := (Ship.SCAN_RANGE + Game.scan_range_bonus()) * 1.15
	var seen: Dictionary = {}
	for node in combat_ships:
		if not is_instance_valid(node) or String(node.get("role")) != "hostile" \
				or float(node.get("hp")) <= 0.0:
			continue
		var id: int = int(node.get_instance_id())
		seen[id] = true
		var rec: Dictionary = _hostile_contacts.get(id, { "age": 0.0, "identified": false })
		rec["age"] = float(rec.get("age", 0.0)) + delta
		var dist: float = ship.global_position.distance_to(node.global_position)
		var identified := bool(rec.get("identified", false))
		if not identified and (dist <= scan_reach or float(rec["age"]) >= 14.0):
			identified = true
		rec["identified"] = identified
		rec["distance"] = dist
		_hostile_contacts[id] = rec
		node.set_meta("identified", identified)
	for id in _hostile_contacts.keys():
		if not seen.has(id):
			_hostile_contacts.erase(id)


func identify_nearest_hostile_contact(max_range: float) -> bool:
	if not is_instance_valid(ship):
		return false
	var best = null
	var best_d := max_range * max_range
	for node in get_tree().get_nodes_in_group("hostiles"):
		if not is_instance_valid(node) or float(node.get("hp")) <= 0.0:
			continue
		if bool(node.get_meta("identified", false)):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	if best == null:
		return false
	best.set_meta("identified", true)
	var id: int = int(best.get_instance_id())
	var rec: Dictionary = _hostile_contacts.get(id, { "age": 0.0 })
	rec["identified"] = true
	_hostile_contacts[id] = rec
	Game.toast.emit("CONTACT IDENTIFIED  //  %s  //  %s" % [
		String(best.display_name).to_upper(),
		DB.faction_name(String(best.get("faction_id"))).to_upper()], Color("#ffcf6b"))
	if is_instance_valid(Audio):
		Audio.play("scan")
	return true


func _update_combat_warning() -> void:
	if hud == null:
		return
	if ship.global_position.length() < 520.0:
		return
	if Game.in_combat:
		hud.set_warning("COMBAT ACTIVE  //  DOCKING LOCKED  //  %ds" % int(ceil(Game.combat_timer)))
		return
	var hostile = nearest_hostile(760.0)
	if hostile != null:
		var identified := bool(hostile.get_meta("identified", true))
		if identified:
			var faction_id := String(hostile.get("faction_id"))
			hud.set_warning("HOSTILE CONTACT  //  %s  //  %s  //  SPACE TO FIRE" % [
				String(hostile.display_name).to_upper(),
				DB.faction_name(faction_id).to_upper() if not faction_id.is_empty() else "RAIDERS"])
		else:
			var dist: float = ship.global_position.distance_to(hostile.global_position)
			hud.set_warning("UNKNOWN CONTACT  //  %d m  //  PRESS R TO IDENTIFY" % int(dist))
	else:
		hud.set_warning("")


func _apply_base_defense(delta: float) -> void:
	var defense := Game.base_defense(Game.current_system)
	if defense <= 0.0:
		return
	for hostile in get_tree().get_nodes_in_group("hostiles"):
		if not is_instance_valid(hostile):
			continue
		for station in stations:
			if not is_instance_valid(station):
				continue
			if hostile.global_position.distance_to(station.global_position) <= 620.0:
				hostile.take_damage(defense * delta * 0.55)
				break


func _nearest_asteroid() -> Asteroid:
	var best: Asteroid = null
	var best_d := INF
	for a in asteroids:
		if not is_instance_valid(a):
			continue
		var d := ship.global_position.distance_squared_to(a.global_position)
		if d < best_d:
			best_d = d
			best = a
	return best


func _nearest_station() -> Station:
	var best: Station = null
	var best_d := INF
	for s in stations:
		if not is_instance_valid(s):
			continue
		var d := ship.global_position.distance_squared_to(s.global_position)
		if d < best_d:
			best_d = d
			best = s
	return best


func _nearest_large_asteroid():
	var best = null
	var best_d := INF
	for rock in large_asteroids:
		if not is_instance_valid(rock):
			continue
		var d := ship.global_position.distance_squared_to(rock.global_position)
		if d < best_d:
			best_d = d
			best = rock
	return best


func _scan_nearby() -> void:
	var scan_reach := Ship.SCAN_RANGE + Game.scan_range_bonus()
	if scan_special_priority():
		return
	if identify_nearest_hostile_contact(scan_reach * 1.6):
		return
	if _scan_nearby_asteroids(scan_reach):
		return
	var t: Asteroid = ship.mining_target
	if t == null or not is_instance_valid(t):
		_scan_large_asteroid()
		return
	var d := ship.global_position.distance_to(t.global_position)
	if d > scan_reach:
		_scan_large_asteroid()
		return
	if not t.scanned:
		t.mark_scanned()
		Game.mark_asteroid_scanned(Game.current_system, t.asteroid_id, t.scan_snapshot())
		Game.toast.emit("SCAN COMPLETE  //  %s  //  %s" % [
			String(DB.system_data(Game.current_system).get("name", Game.current_system)).to_upper(),
			t.patch_summary(),
		], ACCENT)
		if is_instance_valid(Audio):
			Audio.play("scan")
		return
	var text := "SCAN  %s  |  %s  |  hardness %.2f" % [
		"SCANNED", t.patch_summary(), t.hardness,
	]
	if t.has_volatile():
		var blast := t.burst_damage_at(ship.global_position.distance_to(t.global_position))
		text += "  |  VOLATILE  ~%d HULL AT THIS RANGE" % int(ceil(blast))
	Game.toast.emit(text, ACCENT)


func scan_special_priority() -> bool:
	## Signals, cargo and anomalies take precedence over asteroid scans. This is
	## also used by the mining view, where R would otherwise only scan the rock.
	if not is_instance_valid(ship):
		return false
	var scan_reach := Ship.SCAN_RANGE + Game.scan_range_bonus()
	var signal_node = nearest_signal_node(scan_reach)
	if signal_node != null and is_instance_valid(signal_node):
		_scan_signal_node(signal_node)
		return true
	var drop = nearest_cargo_drop(160.0)
	if drop != null and is_instance_valid(drop):
		_collect_cargo_drop(drop)
		return true
	var site = nearest_anomaly(scan_reach + 10.0)
	if site != null and is_instance_valid(site):
		_resolve_anomaly(site)
		return true
	return false


func _scan_nearby_asteroids(scan_reach: float) -> bool:
	var candidates: Array = []
	for asteroid in asteroids:
		if not is_instance_valid(asteroid) or asteroid.scanned:
			continue
		var distance: float = ship.global_position.distance_to(asteroid.global_position) - asteroid.radius
		if distance <= scan_reach:
			candidates.append({ "node": asteroid, "distance": distance })
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(a, b): return float(a["distance"]) < float(b["distance"]))
	var scanned := 0
	for entry in candidates:
		if scanned >= 3:
			break
		var asteroid = entry["node"]
		if not is_instance_valid(asteroid):
			continue
		asteroid.mark_scanned()
		Game.mark_asteroid_scanned(Game.current_system, asteroid.asteroid_id,
			asteroid.scan_snapshot())
		scanned += 1
	if scanned <= 0:
		return false
	Game.toast.emit("SCAN COMPLETE  //  %d ASTEROID%s  //  BASIC ORE DATA SYNCED" % [
		scanned, "" if scanned == 1 else "S"], ACCENT)
	if is_instance_valid(Audio):
		Audio.play("scan")
	return true


func _scan_signal_node(node) -> void:
	if node == null or not is_instance_valid(node):
		return
	Game.scan_signal_node(String(node.node_id))
	signal_nodes.erase(node)
	node.mark_resolved()
	if is_instance_valid(Audio):
		Audio.play("scan")


func _resolve_anomaly(site) -> void:
	if site == null or not is_instance_valid(site):
		return
	if Game.anomaly_scanned(Game.current_system, site.site_id):
		anomalies.erase(site)
		site.queue_free()
		return
	var site_position: Vector2 = site.global_position
	var result := Game.scan_anomaly(Game.current_system, site.site_id, site.anomaly_id)
	anomalies.erase(site)
	site.mark_resolved()
	if is_instance_valid(Audio):
		Audio.play("scan")
	if bool(result.get("micro_jump", false)):
		_begin_micro_jump(site_position)


func resolve_anomaly_site(site_id: String) -> void:
	for node in anomalies:
		if is_instance_valid(node) and String(node.site_id) == site_id:
			anomalies.erase(node)
			node.mark_resolved()
			break


func _begin_micro_jump(origin: Vector2) -> void:
	if not _micro_jump.is_empty() or not is_instance_valid(ship):
		return
	var tier := int(DB.system_data(Game.current_system).get("tier", 0))
	var angle := float(absi(hash("micro:%s:%d" % [Game.current_system, Game.kills])) % 360) * PI / 180.0
	var dest := Vector2(cos(angle), sin(angle)) * world_bound * 0.94
	ship.global_position = dest
	ship.velocity = Vector2.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("micro:%s:%d" % [Game.current_system, Game.kills])
	var pirates: Array = []
	var count := 2 + (1 if tier >= 2 else 0)
	for i in range(count):
		var npc: Variant = CombatShipScript.new()
		var profile := _pirate_profile(rng)
		npc.configure(self, "hostile", DB.system_faction(Game.current_system), Game.current_system,
			tier + 1, "", String(profile["size"]), float(profile["power"]))
		var a := rng.randf() * TAU
		npc.position = dest + Vector2(cos(a), sin(a)) * rng.randf_range(380.0, 680.0)
		combat_ships.append(npc)
		world_root.add_child(npc)
		pirates.append(npc)
	_micro_jump = { "pirates": pirates, "return": origin }
	Game.toast.emit("MICRO-JUMP  //  DEEP-SPACE PIRATES  //  CLEAR THEM FOR TECH LOOT", Color("#c79cff"))


func _tick_micro_jump() -> void:
	if _micro_jump.is_empty():
		return
	for node in _micro_jump.get("pirates", []):
		if is_instance_valid(node) and float(node.hp) > 0.0:
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("micro-loot:%s:%d" % [Game.current_system, Game.kills])
	var pool := ["advanced_circuit", "superconductor", "titanium_sheet", "reactor_core", "ion_drive"]
	var item := String(pool[rng.randi() % pool.size()])
	Game.add_item_force(item, 1)
	var credits := rng.randi_range(450, 1100)
	Game.credits += credits
	Game.credits_earned += credits
	var research := rng.randi_range(1, 3)
	Game.research_points += research
	Game.toast.emit("MICRO-JUMP CLEARED  //  %s x1  //  +%d cr  //  +%d research" % [
		DB.item_name(item).to_upper(), credits, research,
	], Color("#5ce0c0"))
	if is_instance_valid(ship):
		ship.global_position = Vector2(_micro_jump.get("return", Vector2.ZERO))
		ship.velocity = Vector2.ZERO
	_micro_jump = {}


func _interact_npc_outpost(site) -> void:
	if site == null or not is_instance_valid(site):
		return
	var project := Game.npc_project_for(Game.current_system)
	if project.is_empty():
		var started := Game.npc_project_start(Game.current_system, String(site.site_id),
			String(site.display_name), String(site.ore_id), String(site.secondary_id))
		if not started.is_empty():
			Game.toast.emit("NPC MINING OUTPOST FOUNDED  //  %s  //  %d DELIVERIES TO GO" % [
				String(site.display_name).to_upper(), int(started.get("goal", 0)),
			], Color("#6ee7a8"))
			if is_instance_valid(Audio):
				Audio.play("scan")
		return
	var result := Game.npc_project_deliver(Game.current_system, String(site.site_id))
	if not bool(result.get("ok", false)):
		var reason := String(result.get("reason", ""))
		if not reason.is_empty():
			Game.toast.emit(reason, Color("#ff6b6b"))
		return
	if is_instance_valid(Audio):
		Audio.play("scan")
	if bool(result.get("completed", false)):
		Game.toast.emit("NPC MINING OUTPOST ONLINE  //  %s  //  +%d cr  //  +1 research" % [
			String(site.display_name).to_upper(), int(result.get("reward", 0)) + int(result.get("bonus", 0)),
		], Color("#6ee7a8"))
		_spawn_npc_outpost_stations()
	else:
		Game.toast.emit("OUTPOST DELIVERY %d/%d  //  +%d cr  //  NEXT: %s x%d" % [
			int(result.get("delivered", 0)), int(result.get("goal", 0)), int(result.get("reward", 0)),
			DB.item_name(String(result.get("next_item", ""))).to_upper(), int(result.get("next_amount", 0)),
		], Color("#6ee7a8"))


func _spawn_npc_outpost_stations() -> void:
	var project := Game.npc_project_for(Game.current_system)
	if project.is_empty() or not bool(project.get("built", false)):
		return
	var site_id := String(project.get("site_id", ""))
	for station in stations:
		if is_instance_valid(station) and String(station.station_name) == "NPC Mining Outpost":
			return
	for rock in large_asteroids:
		if not is_instance_valid(rock) or String(rock.site_id) != site_id:
			continue
		var outpost := _make_station(rock.position + Vector2(rock.radius + 220.0, 0.0),
			"NPC Mining Outpost", "mining", Game.current_system)
		outpost.description = "An NPC-operated mining outpost. Its ore production supplies nearby stations and softens local ore prices."
		return


func _scan_large_asteroid() -> void:
	var site = _nearest_large_asteroid()
	if site == null or not is_instance_valid(site):
		Game.toast.emit("SCAN: no asteroid in range", ACCENT)
		return
	var d: float = ship.global_position.distance_to(site.global_position)
	if d > site.radius + Ship.SCAN_RANGE + Game.scan_range_bonus():
		Game.toast.emit("SCAN: no asteroid in range", ACCENT)
		return
	Game.toast.emit("SCAN  %s  |  STATIC ORE BODY  |  %s %d units  |  %s" % [
		site.display_name.to_upper(),
		DB.item_name(site.ore_id).to_upper(),
		Game.platform_reserve(Game.current_system, site.site_id),
		"PLATFORM ONLINE" if Game.platform_deployed(Game.current_system, site.site_id) else "PLATFORM SITE",
	], ACCENT)


func _update_prompt() -> void:
	if Game.ui_capture_text:
		hud.set_prompt("CHAT INPUT  //  ENTER TO SEND  //  ESC TO CANCEL")
		return
	if _warp_phase == "arrival" and is_instance_valid(ship) and _warp_destination_point != Vector2.ZERO:
		var distance := ship.global_position.distance_to(_warp_destination_point)
		if distance > 320.0:
			hud.set_prompt("WARP ARRIVAL  //  %s  //  %d m  //  TOP SPEED" % [
				_warp_destination_name.to_upper(), int(distance)])
			return
	var station := _nearest_station()
	if station != null and ship.global_position.distance_to(station.global_position) <= station.docking_radius:
		if not Game.can_dock():
			hud.set_prompt("DOCKING DENIED  //  COMBAT ACTIVE  -  %ds" % int(ceil(Game.combat_timer)))
			if Input.is_action_just_pressed("dock"):
				Game.toast.emit("Docking locked until combat clears", Color("#ff6b6b"))
			return
		hud.set_prompt("PRESS   F   TO DOCK  -  " + station.station_name.to_upper())
		if Input.is_action_just_pressed("dock"):
			_dock(station)
		return

	var signal_node = nearest_signal_node(Ship.SCAN_RANGE + Game.scan_range_bonus())
	if signal_node != null and is_instance_valid(signal_node):
		hud.set_prompt("R   SCAN SIGNAL ECHO   -   %s" % signal_node.display_name.to_upper())
		return

	var anomaly = nearest_anomaly(Ship.SCAN_RANGE + Game.scan_range_bonus())
	if anomaly != null and is_instance_valid(anomaly):
		hud.set_prompt("R   SALVAGE FROM SHIP   -   %s" % anomaly.display_name.to_upper())
		return

	var cargo_drop = nearest_cargo_drop(160.0)
	if cargo_drop != null and is_instance_valid(cargo_drop):
		hud.set_prompt("R   RECOVER CARGO   -   %s x%d" % [
			DB.item_name(String(cargo_drop.item_id)).to_upper(), int(cargo_drop.amount),
		])
		return

	var portal = _nearest_jump_portal(300.0)
	if portal != null and is_instance_valid(portal):
		var destination := String(Game.nav_destination.get("system", ""))
		if not destination.is_empty() and destination != Game.current_system:
			hud.set_prompt("J   JUMP TO %s" % String(DB.system_data(destination).get("name", destination)).to_upper())
		else:
			hud.set_prompt("J   CHOOSE JUMP DESTINATION   -   %s" % String(portal.display_name).to_upper())
		if Input.is_action_just_pressed("jump"):
			_try_portal_jump()
		return

	var site = _nearest_large_asteroid()
	if site != null and is_instance_valid(site):
		var site_d: float = ship.global_position.distance_to(site.global_position)
		if site_d <= site.radius + 250.0:
			if not Game.platform_deployed(Game.current_system, site.site_id):
				var npc_prompt := Game.npc_project_prompt(Game.current_system, String(site.site_id), String(site.display_name))
				if not npc_prompt.is_empty():
					hud.set_prompt(npc_prompt)
					if Input.is_action_just_pressed("mine"):
						_interact_npc_outpost(site)
					return
			if Game.platform_deployed(Game.current_system, site.site_id):
				hud.set_prompt("%s  //  PLATFORM ONLINE  //  %d ORE LEFT  //  %d SHIPPED" % [
					site.display_name.to_upper(),
					Game.platform_reserve(Game.current_system, site.site_id),
					Game.platform_delivered(Game.current_system, site.site_id),
				])
				return
			var txt: String = "PRESS   B   TO ANCHOR MINING PLATFORM  -  " + site.display_name.to_upper()
			if Game.item_count("mining_platform") <= 0:
				txt += "    (NO PLATFORM ABOARD)"
			var claim_reason := Game.platform_claim_reason(Game.current_system, site.site_id)
			if not claim_reason.is_empty():
				txt = "CLAIM THIS ASTEROID FIRST  -  %s" % site.display_name.to_upper()
			hud.set_prompt(txt)
			if Input.is_action_just_pressed("deploy"):
				_try_deploy_platform(site)
			return

	if Game.outpost_count(Game.current_system) < Game.outpost_limit() and Game.can_own_system(Game.current_system) and ship.global_position.distance_to(claim_pos) <= 430.0 * world_scale:
		var txt := "PRESS   B   TO DEPLOY OUTPOST  (%d / %d)" % [Game.outpost_count(Game.current_system), Game.outpost_limit()]
		if Game.item_count("outpost_kit") <= 0:
			txt += "    (NO KIT ABOARD)"
		hud.set_prompt(txt)
		if Input.is_action_just_pressed("deploy"):
			_try_deploy()
		return

	var target: Asteroid = ship.mining_target
	if target != null and is_instance_valid(target):
		var reach := Ship.MINING_RANGE + target.radius * target.scale.x
		if ship.global_position.distance_to(target.global_position) <= reach:
			if not target.scanned:
				hud.set_prompt("R   SCAN COMPOSITION      E   ENTER MINING VIEW   -   UNKNOWN ROCK")
			else:
				hud.set_prompt("E   ENTER MINING VIEW   -   %s" % target.patch_summary())
			if Input.is_action_just_pressed("mine"):
				_enter_mining_mode(target)
			return

	hud.set_prompt("")


func _nearest_jump_portal(max_range: float):
	if not is_instance_valid(ship):
		return null
	var best = null
	var best_d := max_range * max_range
	for node in _jump_portals:
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_squared_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _update_autopilot_route() -> void:
	if not (Game.autopilot_enabled and Game.autopilot_available() and Game.jump_route_active()):
		Game.autopilot_route_target_valid = false
		return
	var portal = _nearest_jump_portal(world_bound * 3.0)
	if portal == null or not is_instance_valid(portal):
		Game.autopilot_route_target_valid = false
		return
	Game.autopilot_route_target = portal.global_position
	Game.autopilot_route_target_valid = true
	if ship.global_position.distance_to(portal.global_position) <= portal.radius + 120.0:
		var next := Game.jump_route_next()
		if not next.is_empty() and Game.can_jump(next):
			_start_warp_jump(next)


func _jump_destinations() -> Array:
	var out: Array = []
	for sid in DB.system_ids_sorted():
		var id := String(sid)
		if id == Game.current_system:
			continue
		out.append({
			"id": id,
			"name": String(DB.system_data(id).get("name", id)),
			"reason": Game.jump_reason(id),
			"cost": Game.jump_cost_to(id),
		})
	return out


func _try_portal_jump() -> void:
	if _jump_open:
		return
	var destination := String(Game.nav_destination.get("system", ""))
	if not destination.is_empty() and destination != Game.current_system:
		if Game.can_jump(destination):
			_start_warp_jump(destination)
			return
		var reason := Game.jump_reason(destination)
		if not reason.is_empty():
			Game.toast.emit(reason, Color("#ff6b6b"))
	_open_jump_dialog()


func _open_jump_dialog() -> void:
	if _jump_open:
		return
	_jump_open = true
	Game.ui_menu_open = true
	_jump_layer = CanvasLayer.new()
	_jump_layer.layer = 130
	_jump_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_jump_layer)
	_jump_root = Control.new()
	_jump_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jump_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_jump_layer.add_child(_jump_root)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_jump_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jump_root.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, 0.98)
	sb.border_color = Color(0.25, 0.5, 0.7, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	_menu_label(v, "SELECT JUMP DESTINATION", 26, Color("#4fd1ff"))
	_menu_label(v, "Choose a charted system. Locked routes show the missing requirement.", 11, Color("#7f90a8"))
	var destinations := _jump_destinations()
	if destinations.is_empty():
		_menu_label(v, "NO CHARTED DESTINATIONS", 13, Color("#7f90a8"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(560.0, 62.0 * float(maxi(1, destinations.size()))))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for row in destinations:
		var id := String(row.get("id", ""))
		var label := "%s   //   %d cr" % [String(row.get("name", id)).to_upper(), int(row.get("cost", 0))]
		var reason := String(row.get("reason", ""))
		var button := _menu_button(list, label, Color("#4fd1ff") if reason.is_empty() else Color("#7f90a8"))
		button.disabled = not reason.is_empty()
		button.tooltip_text = reason if not reason.is_empty() else "Jump to %s" % String(row.get("name", id))
		if reason.is_empty():
			button.pressed.connect(_choose_jump_destination.bind(id))
		elif not reason.is_empty():
			_menu_label(list, "  " + reason, 10, Color("#ff6b6b"))
	var close := _menu_button(v, "CANCEL", Color("#7f90a8"))
	close.pressed.connect(_close_jump_dialog)


func _choose_jump_destination(system_id: String) -> void:
	_close_jump_dialog()
	if Game.can_jump(system_id):
		_start_warp_jump(system_id)
	else:
		var reason := Game.jump_reason(system_id)
		if not reason.is_empty():
			Game.toast.emit(reason, Color("#ff6b6b"))


func _close_jump_dialog() -> void:
	if _jump_layer != null and is_instance_valid(_jump_layer):
		_jump_layer.queue_free()
	_jump_layer = null
	_jump_root = null
	_jump_open = false
	Game.ui_menu_open = false


func _dock(station: Station) -> void:
	if not Game.can_dock() and not _shot_mode:
		Game.toast.emit("Docking locked until combat clears", Color("#ff6b6b"))
		return
	Game.clear_combat()
	ship.velocity = Vector2.ZERO
	Game.clear_npc_offer()
	Game.fuel_regen_rate = 0.0
	get_tree().paused = true
	station_ui.open(station)
	if is_instance_valid(Audio):
		Audio.start_loop("station", station.global_position)
	Game.check_delivery_contracts()
	if _net_panel != null:
		_net_panel.visible = false
	if not _shot_mode:
		Game.on_docked(Game.current_system)


func on_station_closed() -> void:
	get_tree().paused = false
	if is_instance_valid(Audio):
		Audio.stop_loop("station")
	_refresh_net_overlay()


func _on_dialogue_finished(source: String) -> void:
	if source == "intro" and Game.current_station_key.is_empty():
		get_tree().paused = false


# ------------------------------------------------------------------ screenshot

func _shot_tick() -> void:
	_shot_frames += 1
	if _shot_starmap and _shot_frames == 38 and not Game.generated_systems.is_empty():
		var preview_system := String(Game.generated_systems.keys()[0])
		if preview_system not in Game.discovered_systems:
			Game.discovered_systems.append(preview_system)
		var preview_sites: Array = DB.system_data(preview_system).get("large_asteroids", [])
		if not preview_sites.is_empty():
			var preview_site: Dictionary = preview_sites[0]
			Game.credits = maxi(Game.credits, 100000)
			Game.register_platform_site(preview_system, preview_site)
			Game.claim_asteroid(preview_system, String(preview_site.get("id", "")))
		Game.mark_outpost(preview_system, true)
		Game.starmap_pins = [{"pos": [0.35, -0.42], "label": "NAV 1"}]
		if station_ui != null:
			station_ui._starmap_selected = preview_system
	if _shot_mining and _shot_frames == 34 and _mining_view == null:
		var mining_preview := _nearest_asteroid()
		if mining_preview != null:
			mining_preview.mark_scanned()
			_enter_mining_mode(mining_preview)
			if _mining_view != null:
				# Show the MINE beam and impact feedback in the mining preview.
				_mining_view._mouse_firing = true
				_mining_view._beam_glow = 1.0
				_mining_view._aim = _mining_view._asteroid_center()
	if _shot_combat and _shot_frames == 40 and is_instance_valid(ship):
		var hostile = null
		for candidate in combat_ships:
			if is_instance_valid(candidate) and String(candidate.get("role")) == "hostile":
				hostile = candidate
				break
		if hostile != null:
			ship.set("_shot_time", 1.2)
			ship.set("_shot_target", hostile.global_position)
			hostile.set("_beam_timer", 1.2)
			hostile.set("_beam_target", ship.global_position)
	if _shot_combat and _shot_frames == 80:
		for candidate in combat_ships:
			if is_instance_valid(candidate) and String(candidate.get("role")) == "hostile":
				candidate.take_damage(99999.0)
				break
	if _shot_dock and _shot_frames == 38 and not _shot_npc_factory:
		# Give the preview an active timed build so the progress UI is visible.
		Game.add_item_force("coal", 12)
		if _shot_cargo:
			Game.add_item_force("hematite", 18)
			Game.add_item_force("steel", 8)
			Game.add_item_force("circuit", 3)
			Game.add_item_force("thruster", 2)
		if _shot_market:
			Game.force_event("military_buildup", "sol", 540.0)
			_seed_preview_prices()
		if _shot_fleet:
			Game.credits = maxi(Game.credits, 8000)
			Game.hire_officer("o_rine")
		Game.start_craft("coke", 3)
		if _shot_factory:
			_seed_preview_factory()
	if _shot_dock and _shot_frames == 45:
		# Preview captures can start while the intro dialogue has paused the tree;
		# clear it so the station page is visible in the screenshot.
		if get_tree().paused:
			Game.clear_dialogue()
			get_tree().paused = false
		if _shot_factory and station_ui != null:
			station_ui._tab_index = 2
		elif _shot_market and station_ui != null:
			station_ui._tab_index = 3
		elif _shot_fabricate and station_ui != null:
			station_ui._tab_index = 1
		elif _shot_contracts and station_ui != null:
			station_ui._tab_index = 4
		elif _shot_cargo and station_ui != null:
			station_ui._tab_index = 9
		elif _shot_shipyard and station_ui != null:
			station_ui._tab_index = 11
		elif _shot_upgrades and station_ui != null:
			station_ui._tab_index = 13
		elif _shot_fleet and station_ui != null:
			station_ui._tab_index = 14
		elif _shot_ledger and station_ui != null:
			station_ui._tab_index = 5
		_dock(_hub)
		if _shot_starmap and station_ui != null:
			station_ui._select_page_by_title(Loc.t("tab.starmap", "Star Map"))
		if _shot_npc_factory and station_ui != null:
			station_ui._select_page_by_title(Loc.t("tab.factory", "Factory Floor"))
		if _shot_story and station_ui != null:
			station_ui._select_page_by_title(Loc.t("tab.story", "Story"))
	if _shot_pause and _shot_frames == 55 and not get_tree().paused:
		Game.add_item_force("hematite", 18)
		Game.credits = maxi(Game.credits, 12500)
		_open_pause_menu()
	if _shot_npc_offer and _shot_frames == 40:
		Game.npc_offer = {
			"kind": "trade", "trade": "buy", "item": "hematite", "amount": 8,
			"price": 9, "total": 72, "faction": "concord", "system": "sol",
			"from_name": "Concord Trader",
			"text": "Concord Trader wants to buy 8 Hematite at 9 cr each (72 cr total).",
		}
		Game.npc_offer_remaining = 38.0
	if _shot_frames >= 110 and not _shot_saved:
		_shot_saved = true
		_capture()


func _seed_preview_prices() -> void:
	# Preview-only: give the candle chart a readable series on a fresh run.
	var sid := Game.current_system
	var series: Dictionary = {}
	for id in DB.buyable_ids():
		var iid := String(id)
		var price := float(maxi(1, Game.sell_price(iid, 1)))
		var row: Array = []
		var seed_value: int = absi(iid.hash()) % 97
		for i in range(24):
			seed_value = (seed_value * 37 + 13) % 101
			var drift := (float(seed_value) / 100.0 - 0.46) * maxf(1.0, price * 0.06)
			price = maxf(1.0, price + drift)
			row.append(int(round(price)))
		series[iid] = row
	Game.price_history[sid] = series


func _seed_preview_factory() -> void:
	Game.debug_player_station = true
	var st := Game.factory_for("sol")
	st["cells"] = {
		"1,3": "delivery_point",
		"2,3": "ore_input",
		"3,3": "conveyor",
		"4,3": "refinery",
		"5,3": "conveyor",
		"6,3": "fabricator",
		"7,3": "conveyor",
		"8,3": "market_output",
		"2,5": "generator",
		"5,5": "turret",
		"7,5": "shield",
		"9,5": "storage",
	}
	st["buffers"] = {
		"1,3": { "in": {}, "out": {} },
		"2,3": { "in": {}, "out": { "hematite": 6, "coal": 4 } },
		"4,3": { "in": { "hematite": 8, "coal": 6 }, "out": { "coke": 3, "iron": 4 } },
		"6,3": { "in": { "iron": 4, "coke": 2 }, "out": { "steel": 2 } },
		"8,3": { "in": {}, "out": {} },
		"2,5": { "in": {}, "out": {} },
		"5,5": { "in": {}, "out": {} },
		"7,5": { "in": {}, "out": {} },
		"9,5": { "in": {}, "out": {} },
	}
	st["belts"] = {
		"3,3": { "items": { "hematite": 2, "coal": 1 }, "dir": 0 },
		"5,3": { "items": { "iron": 2, "coke": 1 }, "dir": 0 },
		"7,3": { "items": { "steel": 2 }, "dir": 0 },
	}
	st["recipes"] = { "6,3": "steel" }
	st["progress"] = { "4,3": 1.5, "6,3": 2.0 }
	st["jobs"] = { "4,3": "iron", "6,3": "steel" }
	st["damaged"] = {}
	st["cols"] = 16
	st["rows"] = 9
	st["raid_timer"] = 96.0
	st["raid_wave"] = 0
	st["raids_repelled"] = 2
	st["last_raid"] = "Repelled a raid (defense 28 vs threat 24)"
	st["ops"] = 24
	st["sold"] = 1840
	st["shipped"] = 36
	var store := Game._storage_for("sol")
	store["hematite"] = int(store.get("hematite", 0)) + 80
	store["coal"] = int(store.get("coal", 0)) + 40
	if _hub != null:
		for i in range(2):
			var ls: Variant = LogisticsShipScript.new()
			var offset := Vector2(cos(2.1 + float(i) * 2.0), sin(2.1 + float(i) * 2.0))
			ls.configure(self, _hub.position + Vector2(-120.0, 70.0), _hub.position + offset * 700.0,
				"ORE BARGE" if i == 0 else "STEEL RUN", Color("#6ee7a8") if i == 0 else Color("#ffcf6b"), true)
			logistics_ships.append(ls)
			world_root.add_child(ls)


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var target := "res://_shot.png"
	if _shot_mining:
		target = "res://_shot_mining.png"
	elif _shot_menu:
		target = "res://_shot_menu.png"
	elif _shot_npc_factory and _shot_dock:
		target = "res://_shot_npc_factory.png"
	elif _shot_market and _shot_dock:
		target = "res://_shot_market.png"
	elif _shot_fabricate and _shot_dock:
		target = "res://_shot_fabricate.png"
	elif _shot_contracts and _shot_dock:
		target = "res://_shot_contracts.png"
	elif _shot_cargo and _shot_dock:
		target = "res://_shot_cargo.png"
	elif _shot_npc_offer:
		target = "res://_shot_npc_offer.png"
	elif _shot_intro:
		target = "res://_shot_intro.png"
	elif _shot_story and _shot_dock:
		target = "res://_shot_story.png"
	elif _shot_factory and _shot_dock:
		target = "res://_shot_factory.png"
	elif _shot_shipyard and _shot_dock:
		target = "res://_shot_shipyard.png"
	elif _shot_upgrades and _shot_dock:
		target = "res://_shot_upgrades.png"
	elif _shot_fleet and _shot_dock:
		target = "res://_shot_fleet.png"
	elif _shot_ledger and _shot_dock:
		target = "res://_shot_ledger.png"
	elif _shot_starmap and _shot_dock:
		target = "res://_shot_starmap.png"
	elif _shot_belt:
		target = "res://_shot_belt.png"
	elif _shot_hub:
		target = "res://_shot_hub.png"
	elif _shot_combat:
		target = "res://_shot_combat.png"
	elif _shot_gallery:
		target = "res://_shot_gallery.png"
	elif _shot_ships:
		target = "res://_shot_ships.png"
	elif _shot_dock:
		target = "res://_shot_station.png"
	var path := ProjectSettings.globalize_path(target)
	img.save_png(path)
	print("[shot] saved ", path)
	DebugLog.mark_clean_exit("screenshot_capture")
	get_tree().quit()


func _try_deploy() -> void:
	var reason := Game.outpost_deploy_reason(Game.current_system)
	if not reason.is_empty():
		Game.toast.emit(reason, RED)
		return
	if ship.global_position.distance_to(claim_pos) > 430.0 * world_scale:
		Game.toast.emit("Fly closer to the survey beacon", RED)
		return

	Game.remove_item("outpost_kit", 1)
	if not Game.mark_outpost(Game.current_system):
		return
	var count := Game.outpost_count(Game.current_system)
	var offset := Vector2(float(count - 1) * 260.0, float(count - 1) * 120.0) * world_scale
	_make_station(claim_pos + offset, "Frontier Outpost" if count == 1 else "Frontier Outpost %d" % count, "outpost", Game.current_system)
	outpost_deployed = true
	if count >= Game.outpost_limit() and claim_beacon != null:
		claim_beacon.queue_free()
		claim_beacon = null
	Game.bump()
	Game.toast.emit("Outpost established. Refinery and storage online.", GREEN)


func _try_deploy_platform(site) -> void:
	if site == null or not is_instance_valid(site):
		return
	if Game.platform_deployed(Game.current_system, site.site_id):
		return
	if Game.item_count("mining_platform") <= 0:
		Game.toast.emit("No mining platform aboard", RED)
		return
	if ship.global_position.distance_to(site.global_position) > site.radius + 250.0:
		Game.toast.emit("Fly closer to the asteroid", RED)
		return
	if not Game.deploy_platform(Game.current_system, site.site_id):
		return
	Game.remove_item("mining_platform", 1)
	Game.toast.emit("Platform anchored. Delivery route set to %s." % Game.factory_station_name(), GREEN)
	Game.bump()


# ------------------------------------------------------------------ test

func _run_selftest() -> void:
	var failures := 0
	_selftest_checks = 0
	Game.use_test_save_paths()
	Reports.use_test_paths()
	Game.debug_unlock_progression = true
	print("=== OREBOUND SELFTEST ===")

	failures += _expect(DB.items.size() >= 46, "items loaded (%d)" % DB.items.size())
	failures += _expect(DB.recipes.size() >= 24, "recipes loaded (%d)" % DB.recipes.size())
	failures += _expect(DB.objectives.size() >= 19, "objectives loaded (%d)" % DB.objectives.size())
	var recipe_cap_ok := true
	var recipe_roles_ok := true
	for recipe in DB.recipes:
		var inputs: Dictionary = recipe.get("inputs", {})
		if inputs.size() > 4:
			recipe_cap_ok = false
		var seen_roles: Dictionary = {}
		for iid in inputs:
			var role := DB.item_role(String(iid))
			if role.is_empty() or seen_roles.has(role):
				recipe_roles_ok = false
			seen_roles[role] = true
	failures += _expect(recipe_cap_ok, "every recipe has at most four ingredients")
	failures += _expect(recipe_roles_ok, "every recipe uses one metal, mineral, catalyst and special slot")
	failures += _expect(int(DB.recipe_by_id("hull_plate").get("tier", -1)) == 0
		and int(DB.recipe_by_id("circuit").get("tier", -1)) == 0
		and int(DB.recipe_by_id("thruster").get("tier", -1)) == 0,
		"tier 0 ends with the larger-ship component chain")
	failures += _expect(int(DB.recipe_by_id("outpost_kit").get("tier", -1)) == 1
		and String(DB.recipe_by_id("outpost_kit").get("requires_skill", "")) == "fabrication1",
		"outpost kits sit in the middle of tier 1")
	var t0_role_set: Dictionary = {}
	for ore in Game.T0_BASE_ORES:
		t0_role_set[DB.item_role(String(ore))] = true
	failures += _expect(t0_role_set.has("metal") and t0_role_set.has("mineral")
		and t0_role_set.has("catalyst") and t0_role_set.has("special"),
		"tier-0 belts contain every ore role")
	var intro_order := [
		"coal_first", "hematite_first", "special_first", "first_haul", "coke_first",
		"iron_will", "steel_yourself", "hull_materials", "hull_plate_first", "circuit_first", "thruster_first",
		"cargo_upgrade", "mining_upgrade", "weapon_upgrade", "license_choice",
		"resource_run", "market_presence", "new_ship", "mining_specialty",
		"combat_specialty", "jump_skill", "charted", "first_contract", "flat_pack", "frontier",
	]
	var intro_ids: Array = []
	for o in DB.objectives:
		intro_ids.append(String(o.get("id", "")))
	var intro_sequence_ok := true
	var last_index := -1
	for id in intro_order:
		var idx := intro_ids.find(id)
		if idx <= last_index:
			intro_sequence_ok = false
		last_index = idx
	failures += _expect(intro_sequence_ok,
		"intro objectives walk from ore to refining, fabrication, contracts and deployment")
	var intro_hints_ok := true
	for o in DB.objectives:
		if String(o.get("id", "")) in intro_order and String(o.get("hint", "")).is_empty():
			intro_hints_ok = false
	failures += _expect(intro_hints_ok, "every intro objective explains its station step")
	var special_named := false
	for o in DB.objectives:
		if String(o.get("id", "")) == "special_first" \
				and String(o.get("text", "")).contains("Rutile"):
			special_named = true
	failures += _expect(special_named, "special-ore objective names rutile")
	var hull_materials_objective := {}
	for o in DB.objectives:
		if String(o.get("id", "")) == "hull_materials":
			hull_materials_objective = o
	failures += _expect(not hull_materials_objective.is_empty(),
		"intro adds a hull plate material gathering step")
	var hull_saved_items := Game.items.duplicate(true)
	var hull_saved_storage := Game.station_storage.duplicate(true)
	Game.items = {}
	Game.station_storage = {}
	var hull_progress := Game.objective_progress(hull_materials_objective)
	failures += _expect(int(hull_progress.get("have", -1)) == 0 and int(hull_progress.get("need", 0)) == 3,
		"hull material step tracks all three components")
	Game.add_item_force("steel", 4)
	Game.add_item_force("ceramic_insulator", 1)
	hull_progress = Game.objective_progress(hull_materials_objective)
	failures += _expect(int(hull_progress.get("have", 0)) == 2,
		"hull material step waits for the missing composite")
	Game.add_item_force("carbon_composite", 1)
	hull_progress = Game.objective_progress(hull_materials_objective)
	failures += _expect(int(hull_progress.get("have", 0)) == 3,
		"hull material step completes after every input is gathered")
	Game.items = hull_saved_items
	Game.station_storage = hull_saved_storage
	var coal_objective := {}
	for o in DB.objectives:
		if String(o.get("id", "")) == "coal_first":
			coal_objective = o
	var objective_items_saved := Game.items.duplicate(true)
	var objective_storage_saved := Game.station_storage.duplicate(true)
	Game.items = {}
	Game.station_storage = { "sol": { "coal": 7 } }
	var storage_progress := Game.objective_progress(coal_objective)
	failures += _expect(int(storage_progress.get("have", 0)) == 7,
		"objective progress counts station storage")
	var coal_requirements := Game.objective_required_resources(coal_objective)
	failures += _expect(coal_requirements.size() == 1
		and String(coal_requirements[0].get("id", "")) == "coal"
		and int(coal_requirements[0].get("have", 0)) == 7
		and int(coal_requirements[0].get("need", 0)) == 10,
		"objective requirement list includes station storage")
	Game.add_item_force("coal", 3)
	storage_progress = Game.objective_progress(coal_objective)
	failures += _expect(int(storage_progress.get("have", 0)) == 10
		and int(storage_progress.get("need", 0)) == 10,
		"objective progress combines cargo and station storage")
	Game.items = objective_items_saved
	Game.station_storage = objective_storage_saved
	failures += _expect(DB.systems.size() >= 5 and DB.core_system_ids().size() >= 5, "systems loaded (%d total, %d core)" % [DB.systems.size(), DB.core_system_ids().size()])
	failures += _expect(DB.ships.size() == 16, "ships loaded (%d)" % DB.ships.size())
	failures += _expect(DB.skills.size() >= 20, "skills loaded (%d)" % DB.skills.size())
	failures += _expect(DB.contracts.size() >= 12, "contracts loaded (%d)" % DB.contracts.size())
	failures += _expect((DB.npc_requests.get("trades", []) as Array).size() >= 2
		and (DB.npc_requests.get("contracts", []) as Array).size() >= 2,
		"NPC request templates loaded")
	failures += _expect(DB.factions.size() >= 3, "factions loaded (%d)" % DB.factions.size())
	failures += _expect(DB.events.size() >= 8, "system events loaded (%d)" % DB.events.size())
	failures += _expect(DB.modules.size() >= 8, "ship modules loaded (%d)" % DB.modules.size())
	failures += _expect(DB.blueprints.size() >= 6, "blueprints loaded (%d)" % DB.blueprints.size())
	failures += _expect(DB.haulers.size() >= 2, "logistics haulers loaded (%d)" % DB.haulers.size())
	failures += _expect(DB.officers.size() >= 4, "officers loaded (%d)" % DB.officers.size())
	failures += _expect(DB.anomalies.size() >= 4, "anomalies loaded (%d)" % DB.anomalies.size())
	failures += _expect(DB.campaign.size() >= 6, "campaign steps loaded (%d)" % DB.campaign.size())
	failures += _expect(DB.contraband.size() >= 2, "contraband types loaded (%d)" % DB.contraband.size())
	failures += _expect(DB.factory_modules.size() >= 10, "factory modules loaded (%d)" % DB.factory_modules.size())
	failures += _expect(DB.salvage.size() >= 3, "bounty salvage tiers loaded")
	failures += _expect(DB.hull_upgrades.size() >= 10, "hull upgrade lines loaded (%d)" % DB.hull_upgrades.size())
	failures += _expect(DB.hull_licenses.size() == 16, "hull licenses loaded (%d)" % DB.hull_licenses.size())
	var role_sizes := {}
	for sid in DB.ship_ids():
		var sd := DB.ship_data(String(sid))
		var key := "%s:%s" % [String(sd.get("role", "")), String(sd.get("size", ""))]
		role_sizes[key] = true
	failures += _expect(role_sizes.size() == 16, "hull matrix covers 4 roles x 4 sizes (%d cells)" % role_sizes.size())
	var upgrade_sizes := {}
	for row in DB.hull_upgrades:
		upgrade_sizes[String(row.get("size", ""))] = true
	failures += _expect(upgrade_sizes.has("s") and upgrade_sizes.has("m")
		and upgrade_sizes.has("l") and upgrade_sizes.has("xl"),
		"hull upgrades are rated for every hull size")
	failures += _expect(DB.content_valid() and DB.content_hash.length() == 64,
		"content registry validates and hashes")
	var music_sample: Vector2 = Audio._music_sample()
	failures += _expect(absf(music_sample.x) < 1.0 and absf(music_sample.y) < 1.0,
		"ambient score produces bounded stereo samples")
	failures += _expect(DebugLog.log_path.ends_with("orebound_debug.log"),
		"debug log path is configured")
	DebugLog.log_debug("selftest debug marker")
	DebugLog.heartbeat()
	var debug_snapshot := DebugLog.snapshot()
	failures += _expect(debug_snapshot.has("system") and debug_snapshot.has("credits")
		and debug_snapshot.has("cargo_units"), "debug snapshot includes run state")
	failures += _expect(FileAccess.file_exists(DebugLog.log_path)
		and FileAccess.file_exists(DebugLog.session_path),
		"debug log and crash heartbeat files are written")
	# crash and bug reporting
	Reports.clear_pending()
	failures += _expect(Reports.is_prerelease() and Reports.channel() == "alpha",
		"alpha build is marked as a prerelease")
	var auto_before := Reports.auto_crash_enabled()
	Reports.set_auto_crash(false)
	failures += _expect(not Reports.auto_crash_enabled(), "automatic crash reports can be disabled")
	Reports.set_auto_crash(true)
	failures += _expect(Reports.auto_crash_enabled(), "automatic crash reports can be re-enabled")
	Reports.set_auto_crash(auto_before)
	var crash_session := {
		"started": "2026-01-01 00:00:00", "last_heartbeat": "2026-01-01 00:05:00",
		"heartbeat_count": 12, "clean": false,
		"state": { "system": "sol", "ship": "kestrel", "credits": 321 },
	}
	var crash_report := Reports.build_crash_report(crash_session)
	var crash_body := Reports.build_issue_body(crash_report, "")
	failures += _expect(String(crash_report.get("kind", "")) == "crash"
		and String(crash_report.get("title", "")).begins_with("[Crash]"),
		"crash report builds a GitHub issue title")
	failures += _expect(crash_body.contains("Automatic crash report")
		and crash_body.contains("Tech info") and crash_body.contains("Session snapshot"),
		"crash report includes tech info and session snapshot")
	var resampled := crash_session.duplicate(true)
	resampled["heartbeat_count"] = 99
	resampled["last_heartbeat"] = "2026-01-01 00:09:00"
	failures += _expect(Reports.session_id(crash_session) == Reports.session_id(resampled),
		"crash session identity ignores heartbeat churn")
	var dead_session := crash_session.duplicate(true)
	dead_session["pid"] = 2147483000
	failures += _expect(not Reports.session_is_live(dead_session)
		and Reports.should_report_session(dead_session),
		"a crashed session with a dead process is reported")
	var sleeper_pid := 0
	if OS.get_name() == "Windows":
		sleeper_pid = OS.create_process("cmd.exe", ["/c", "ping -n 8 127.0.0.1 > nul"])
	else:
		sleeper_pid = OS.create_process("/bin/sh", ["-c", "sleep 6"])
	var live_session := crash_session.duplicate(true)
	live_session["pid"] = sleeper_pid
	failures += _expect(sleeper_pid > 0 and Reports.session_is_live(live_session)
		and not Reports.should_report_session(live_session),
		"a still-running session is not reported as a crash")
	if sleeper_pid > 0:
		OS.kill(sleeper_pid)
	var shot_image := Image.create(48, 32, false, Image.FORMAT_RGBA8)
	shot_image.fill(Color(0.1, 0.25, 0.4, 1.0))
	var shot_path := Reports.save_screenshot(shot_image, "selftest")
	failures += _expect(not shot_path.is_empty() and FileAccess.file_exists(shot_path),
		"bug report screenshot is captured to disk")
	var manual_report := {
		"id": "test_manual", "kind": "bug", "title": "[Bug] Test report",
		"description": "The docking prompt overlapped the HUD.",
		"include_logs": false, "screenshot": shot_path, "context": Reports.tech_context(),
		"session": {}, "attempts": 0,
	}
	failures += _expect(Reports.build_issue_body(manual_report, "").contains("Manual bug report"),
		"manual report builds a GitHub issue body")
	failures += _expect(Reports.issue_url(manual_report).begins_with("https://github.com/"),
		"manual report has a prefilled GitHub issue URL")
	var feature_report := Reports._new_report("feature", "Add a cargo filter.", "", false)
	failures += _expect(String(feature_report.get("title", "")).begins_with("[Feature]")
		and Reports.build_issue_body(feature_report, "").contains("Manual feature request"),
		"feature requests build a feature issue body")
	Reports._queue_report(manual_report)
	failures += _expect(Reports.pending_count() >= 1, "report is queued locally before upload")
	Reports.clear_pending()
	failures += _expect(Reports.pending_count() == 0, "report queue clears after upload")
	if not shot_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(shot_path))
	failures += _expect(bool(DB.system_data("sol").get("core", false)), "core systems are data-driven")
	failures += _expect(is_equal_approx(float(DB.skill_by_id("mining1").get("effects", {}).get("mining", 0.0)), 0.25),
		"skills expose data-driven effects")
	var content_validator := ContentValidatorScript.new()
	var bad_content := {
		"items": { "test_ore": { "name": "Test Ore", "cat": "ore" } },
		"recipes": [{
			"id": "bad_recipe", "category": "refine",
			"inputs": { "missing_ore": 1 }, "outputs": { "test_ore": 1 },
		}],
	}
	var bad_warnings := content_validator.validate(bad_content)
	failures += _expect(not bad_warnings.is_empty() and String(bad_warnings[0]).contains("missing"),
		"content validator catches broken references")
	var bad_starter_content := {
		"items": { "ore_a": { "cat": "ore" }, "out": { "cat": "refined" } },
		"systems": { "test_sol": { "starter": true, "belts": [{ "weights": { "ore_a": 1 } }] } },
		"market": { "buy": [] },
		"recipes": [{
			"id": "t0_unreachable", "category": "refine", "tier": 0,
			"inputs": { "missing_ore": 2 }, "outputs": { "out": 1 },
		}],
	}
	var starter_warnings := content_validator.validate(bad_starter_content)
	failures += _expect(starter_warnings.any(func(w): return String(w).contains("tier 0 refinery recipe")),
		"content validator checks starter tier 0 refining")
	var hash_a := content_validator.content_hash({ "items": { "a": { "cat": "ore" } } })
	var hash_b := content_validator.content_hash({ "items": { "a": { "cat": "refined" } } })
	failures += _expect(hash_a != hash_b and hash_a.length() == 64, "content hash changes with data")
	failures += _expect(Game.VERSION == "0.4alpha9"
		and String(ProjectSettings.get_setting("application/config/version", "")) == "0.4alpha9",
		"game version marker is 0.4alpha9")
	failures += _expect(FileAccess.get_file_as_string("res://VERSION").strip_edges() == Game.VERSION,
		"VERSION file matches the game version")
	var update_old := "0.4" + "alpha" + "1"
	var update_new := "0.4" + "alpha" + "2"
	failures += _expect(UpdateService.is_newer("v" + update_new, update_old)
		and not UpdateService.is_newer(update_new, update_new)
		and UpdateService.is_newer("0.5beta1", "0.4alpha9"),
		"update service compares alpha/beta release versions")
	failures += _expect(UpdateService.asset_suffix("Windows") == "-windows.exe"
		and UpdateService.asset_suffix("Android") == "-android.apk",
		"update service selects a platform asset")
	var checksum := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
	var sums_text := "%s  Orebound-test-windows.exe\n" % checksum
	failures += _expect(UpdateService.checksum_for(sums_text, "Orebound-test-windows.exe") == checksum,
		"update service parses SHA256SUMS")

	Game.reset_run()
	var seeded_history := Game.price_history_for("sol", "food")
	failures += _expect(seeded_history.size() >= 2, "new game seeds price history")
	var avatar_before := Game.player_avatar
	Game.cycle_player_avatar()
	failures += _expect(Game.player_avatar != avatar_before, "cycling the pilot avatar changes it")
	Game.set_player_avatar("rine")
	failures += _expect(Game.player_avatar == "rine", "avatar picker sets the pilot portrait")
	Game.player_avatar = "vey"
	var portrait_pool_ok := Game.AVATAR_IDS.size() == 12
	for portrait_id in Game.AVATAR_IDS:
		var portrait_path := Game.avatar_path(String(portrait_id))
		if not portrait_path.ends_with(".png") or not ResourceLoader.exists(portrait_path):
			portrait_pool_ok = false
	failures += _expect(portrait_pool_ok, "random pilot portrait pool uses rendered PNG portraits")
	failures += _expect(Game.is_valid_avatar("vey") and Game.avatar_path("vey").ends_with(".svg"),
		"legacy pilot portraits remain valid fallbacks")
	var suggested_name := Game.random_pilot_name()
	failures += _expect(Game.sanitize_pilot_name("  Ada   Lovelace  ") == "Ada Lovelace"
		and Game.sanitize_pilot_name("   ") == "Pilot"
		and not suggested_name.is_empty() and suggested_name.contains(" "),
		"pilot names are prompted, sanitized and defaulted")
	Game.set_player_name("Nova Reyes")
	var pilot_name_save := Game.to_dict()
	Game.reset_run()
	failures += _expect(Game.player_name == "Pilot", "reset restores the default pilot name")
	Game.from_dict(pilot_name_save)
	failures += _expect(Game.player_name == "Nova Reyes",
		"save/load roundtrip restores the pilot name")
	Game.player_name = "Pilot"
	Game.player_avatar = "pilot_01"
	# loading splash for new runs
	var loading_probe: Variant = LoadingSplashScript.new()
	add_child(loading_probe)
	loading_probe.setup("Nova Reyes", "pilot_01", 4242, true)
	var loading_state := [false, false]
	loading_probe.finished.connect(func(): loading_state[0] = true)
	loading_probe.closed.connect(func(): loading_state[1] = true)
	loading_probe._process(2.0)
	failures += _expect(bool(loading_state[0]) and loading_probe.progress >= 0.999
		and loading_probe.pilot_name == "Nova Reyes",
		"new-run loading splash completes and carries pilot identity")
	loading_probe.dismiss()
	loading_probe._process(1.0)
	failures += _expect(bool(loading_state[1]), "new-run loading splash fades out and closes")
	if is_instance_valid(loading_probe) and loading_probe.is_inside_tree():
		loading_probe.queue_free()
	var objective_before := Game.next_objective()
	Game.set_active_objective(String(objective_before.get("id", "")))
	failures += _expect(String(Game.active_objective_data().get("id", ""))
		== String(objective_before.get("id", "")),
		"objective selection sets the active objective")
	var start_credits := int(DB.balance.get("economy", {}).get("starting_credits", 250))
	failures += _expect(Game.credits == start_credits, "starting credits %d" % start_credits)
	failures += _expect(Game.skill_points == 1, "starting skill point")
	var raw_wayfarer := int(DB.ships.get("wayfarer", {}).get("cost", 0))
	var raw_license := int(DB.hull_licenses.get("license_general_m", {}).get("cost", 0))
	var raw_skill := int(DB.skill_by_id("mining1").get("cost", 1))
	var raw_bp := DB.blueprint_by_id("bp_stainless")
	failures += _expect(Game.ship_cost("wayfarer") > raw_wayfarer,
		"shipyard purchase costs increased")
	failures += _expect(Game.hull_license_cost("license_general_m") > raw_license,
		"hull license costs increased")
	failures += _expect(Game.skill_point_cost("mining1") > raw_skill,
		"skill point costs increased")
	failures += _expect(Game.research_credit_cost("bp_stainless") > int(raw_bp.get("cost", 0))
		and Game.research_point_cost("bp_stainless") > int(raw_bp.get("research", 1)),
		"blueprint research costs increased")
	failures += _expect(Game.buy_price("coal", 1, "sol") > int(DB.buy_prices.get("coal", 0)),
		"market buy costs increased")
	failures += _expect(Game.current_system == "sol", "starts in Sol")
	failures += _expect(Game.current_ship == "kestrel", "starts in Kestrel")
	failures += _expect(is_equal_approx(Game.hull, 100.0), "starting hull 100")
	failures += _expect(Ship.impact_damage_for_speed(100.0) == 0.0
		and Ship.impact_damage_for_speed(320.0) > Ship.impact_damage_for_speed(240.0),
		"asteroid impact damage scales with speed")
	var impact_shield := Game.shield
	var impact_hull := Game.hull
	Game.shield = 20.0
	Game.hull = 100.0
	Game.hull_max = 100.0
	Game.in_combat = false
	Game.impact_damage(10.0)
	failures += _expect(is_equal_approx(Game.shield, 10.0) and not Game.in_combat,
		"asteroid impacts drain the shield without a combat lock")
	Game.impact_damage(25.0)
	failures += _expect(is_equal_approx(Game.shield, 0.0) and is_equal_approx(Game.hull, 85.0),
		"asteroid impacts carry through to the hull")
	Game.shield = impact_shield
	Game.hull = impact_hull
	var turn_ship: Ship = Ship.new()
	turn_ship.configure("kestrel")
	var effective_turn: float = turn_ship.turn_rate * Ship.TURN_RATE_SCALE
	var max_turn_step: float = effective_turn * 0.05
	var turn_start: float = turn_ship.rotation
	turn_ship._step_turn(effective_turn, effective_turn, 0.05)
	var turn_first: float = turn_ship.rotation - turn_start
	failures += _expect(effective_turn < turn_ship.turn_rate * 0.6
		and turn_first > 0.0 and turn_first < max_turn_step * 0.45,
		"turning rate is reduced and eases in smoothly")
	for _i in range(30):
		var turn_before: float = turn_ship.rotation
		turn_ship._step_turn(effective_turn, effective_turn, 0.05)
		turn_first = turn_ship.rotation - turn_before
	failures += _expect(absf(turn_ship._turn_velocity - effective_turn) < 0.01
		and absf(turn_first - max_turn_step) < 0.01,
		"turning settles at the reduced cruise rate")
	var release_velocity: float = turn_ship._turn_velocity
	var release_before: float = turn_ship.rotation
	turn_ship._step_turn(0.0, effective_turn, 0.05)
	var release_step: float = turn_ship.rotation - release_before
	failures += _expect(turn_ship._turn_velocity > 0.0
		and turn_ship._turn_velocity < release_velocity
		and release_step > max_turn_step * 0.5 and release_step < max_turn_step * 0.95,
		"turning eases out instead of snapping to a stop")
	turn_ship.free()
	var impact_items := Game.items.duplicate(true)
	Game.items = { "hematite": 2, "coke": 1 }
	failures += _expect(Game.can_craft(DB.recipe_by_id("iron")) and Game.crafting_item_count("coal") >= 1,
		"coke substitutes for coal at 0.3 of the requirement")
	Game._consume_crafting_item("coal", 1)
	failures += _expect(Game.item_count("coke") == 0, "coke is consumed as the coal catalyst")
	Game.items = impact_items
	var coke_make_recipe := DB.recipe_by_id("coke")
	var coke_store := Game._storage_for(Game.current_system)
	var saved_coke_store := coke_store.duplicate(true)
	coke_store.clear()
	Game.items = { "coke": 20 }
	failures += _expect(not Game.can_craft(coke_make_recipe)
		and Game.crafting_item_count_for(coke_make_recipe, "coal") == 0,
		"coke cannot replace coal in a coke recipe")
	failures += _expect(Game.recipe_allows_coke(DB.recipe_by_id("iron"))
		and not Game.recipe_allows_coke(coke_make_recipe),
		"only recipes that do not output coal or coke accept coke")
	Game.items = impact_items
	coke_store.clear()
	for key in saved_coke_store:
		coke_store[key] = saved_coke_store[key]
	failures += _expect(DB.balance_mult("mining", "patch_richness", 1.0) >= 2.0,
		"asteroid patches are 50% richer than before")

	# campaign-gated progression
	Game.debug_unlock_progression = false
	Game.reset_run()
	Game.skill_points = 5
	Game.research_points = 10
	Game.credits = 5000
	failures += _expect(not Game.skills_unlocked(), "skills locked before First Light")
	failures += _expect(not Game.research_unlocked(), "research locked before Foundations")
	failures += _expect(not Game.can_learn_skill("mining1"), "skill learning blocked before First Light")
	failures += _expect(not Game.learn_skill("mining1"), "learn_skill rejects locked progression")
	failures += _expect(not Game.can_research("bp_stainless"), "blueprint research blocked before Foundations")
	failures += _expect(not Game.fund_research(), "research funding blocked before Foundations")
	Game.campaign_completed.append("ch_first_light")
	Game.campaign_index = 1
	failures += _expect(Game.skills_unlocked() and not Game.can_learn_skill("mining1"),
		"skills unlock after First Light but wait for the frontier")
	failures += _expect(not Game.learn_skill("mining1"),
		"skill allocation waits until outside the starter system")
	failures += _expect(Game.can_learn_skill("astrogation1"),
		"the first jump chart stays trainable in the starter system")
	Game.current_system = "proxima"
	failures += _expect(Game.can_learn_skill("mining1"),
		"leaving the starter system unlocks skill training")
	Game.current_system = "sol"
	failures += _expect(not Game.research_unlocked(), "research stays locked after First Light")
	Game.campaign_completed.append("ch_foundations")
	Game.campaign_index = 2
	failures += _expect(Game.research_unlocked() and Game.can_research("bp_stainless"),
		"research unlocks after Foundations")
	Game.debug_unlock_progression = true
	Game.reset_run()

	# asteroid mining + depletion
	var rock := Asteroid.new()
	rock.configure("hematite", 10.0, 20.0, 1234, 77)
	add_child(rock)
	failures += _expect(rock.mine(4) == 4, "asteroid yields requested units")
	failures += _expect(is_equal_approx(rock.richness, 6.0), "asteroid richness drops")
	failures += _expect(rock.scale.x < 1.0, "asteroid shrinks as it is depleted")
	failures += _expect(rock.mine(99) == 6, "asteroid clamps at remaining richness")
	failures += _expect(rock.richness <= 0.01, "asteroid is exhausted")
	rock.queue_free()
	var patch_rock := Asteroid.new()
	patch_rock.configure_patches([
		{ "ore": "hematite", "amount": 10.0, "pos": [-0.4, 0.0], "radius": 0.24 },
		{ "ore": "coal", "amount": 12.0, "pos": [0.4, 0.0], "radius": 0.24 },
		{ "ore": "quartz", "amount": 8.0, "pos": [0.0, 0.4], "radius": 0.24 },
	], 70.0, 99, 88)
	add_child(patch_rock)
	failures += _expect(patch_rock.patches.size() == 3 and is_equal_approx(patch_rock.richness, 30.0),
		"asteroid can hold multiple ore patches")
	failures += _expect(not patch_rock.scanned and patch_rock.patch_summary() == "UNSCANNED",
		"unscanned asteroid hides its composition")
	patch_rock.mark_scanned()
	failures += _expect(patch_rock.scanned and patch_rock.patch_summary().contains("HEMATITE"),
		"scan reveals ore patches")
	failures += _expect(patch_rock.mine_patch(1, 5, false) == 5
		and is_equal_approx(float(patch_rock.patches[1].get("remaining", 0.0)), 7.0),
		"mining view extracts from a targeted patch only")
	var mining_test: Variant = MiningViewScript.new()
	mining_test.asteroid = patch_rock
	add_child(mining_test)
	var mine_touch := InputEventScreenTouch.new()
	mine_touch.index = 31
	mine_touch.pressed = true
	mine_touch.position = mining_test._mine_center()
	mining_test._input(mine_touch)
	failures += _expect(mining_test._is_firing(), "mining view MINE button starts the beam")
	mining_test._process(0.1)
	failures += _expect(mining_test._beam_glow > 0.5 and mining_test._press_flash > 0.0,
		"mining view MINE button shows a visible beam effect")
	mine_touch.pressed = false
	mining_test._input(mine_touch)
	failures += _expect(not mining_test._is_firing(), "mining view MINE button releases the beam")
	var saved_cap := Game.cargo_capacity
	var saved_items: Dictionary = Game.items.duplicate(true)
	Game.cargo_capacity = 1
	Game.items = {"coal": 1}
	mining_test._mouse_firing = true
	mining_test._update_mining(0.1)
	failures += _expect(mining_test._beam_cutoff and is_equal_approx(mining_test._beam_glow, 0.0),
		"mining laser shuts down when cargo is full")
	Game.cargo_capacity = saved_cap
	Game.items = saved_items
	mining_test._beam_cutoff = false
	mining_test.queue_free()
	var patch_scan := patch_rock.scan_snapshot()
	Game.mark_asteroid_scanned("sol", 4242, patch_scan)
	failures += _expect(Game.asteroid_scanned("sol", 4242)
		and (Game.asteroid_scan_data("sol", 4242).get("patches", []) as Array).size() == 3,
		"scanned asteroid composition persists in the save state")
	patch_rock.queue_free()
	var stone_recipe := DB.recipe_for_output("limestone")
	failures += _expect(DB.has_item("stone") and String(stone_recipe.get("id", "")) == "limestone",
		"stone refines into limestone")
	var stone_rock := Asteroid.new()
	stone_rock.configure_patches([
		{ "ore": "hematite", "amount": 30.0, "pos": [0.0, 0.0], "radius": 0.24 },
	], 70.0, 313, 89)
	add_child(stone_rock)
	var stone_cut := stone_rock.mine_stone(4)
	failures += _expect(int(stone_cut.get("mined", 0)) == 4
		and is_equal_approx(stone_rock.stone_mined, 4.0),
		"stone cutting records barren rock")
	stone_rock.instability = 0.0
	failures += _expect(not stone_rock.add_instability(0.5),
		"instability below 75% stays quiet")
	failures += _expect(stone_rock.add_instability(0.25),
		"instability warns at 75%")
	failures += _expect(not stone_rock.add_instability(0.25)
		and stone_rock.instability >= 1.0,
		"instability accumulates to 100%")
	failures += _expect(stone_rock.remaining_total() > 0.0,
		"instability collapse does not need depleted ore")
	var stone_view: Variant = MiningViewScript.new()
	stone_view.asteroid = stone_rock
	add_child(stone_view)
	stone_view._aim = stone_view._asteroid_center() + Vector2(stone_view._asteroid_radius() * 0.85, 0.0)
	stone_view._mouse_firing = true
	stone_view._enter_guard = 0.0
	stone_view._update_mining(1.0)
	failures += _expect(Game.item_count("stone") > 0,
		"mining view cuts stone outside ore patches")
	stone_view.queue_free()
	stone_rock.queue_free()
	failures += _expect(Game.respawn_delay_for_ships(5) < Game.respawn_delay_for_ships(1),
		"resource respawn scales with ship count")
	failures += _expect(is_equal_approx(Game.respawn_delay_for_ships(1), Game.ASTEROID_RESPAWN_BASE),
		"single-ship respawn uses the base delay")
	Game.mark_asteroid_depleted("sol", 9001, 1)
	failures += _expect(Game.is_asteroid_depleted("sol", 9001), "depleted asteroid is tracked")
	var respawn_delay := Game.asteroid_respawn_delay("sol", 9001)
	failures += _expect(respawn_delay > 0.0, "depleted asteroid gets a respawn timer")
	Game.tick_asteroid_respawn(respawn_delay + 0.1)
	failures += _expect(not Game.is_asteroid_depleted("sol", 9001), "asteroid respawns after its timer")
	Game.mark_asteroid_depleted("sol", 9002, 1)
	var solo_respawn := Game.asteroid_respawn_delay("sol", 9002)
	Game.set_system_ship_count("sol", 5)
	var busy_respawn := Game.asteroid_respawn_delay("sol", 9002)
	failures += _expect(busy_respawn < solo_respawn, "live traffic accelerates asteroid respawn")

	# NPC mining must not trigger player-only volatile bursts
	var npc_rock := Asteroid.new()
	npc_rock.configure("methane_ice", 100.0, 20.0, 42, 78)
	add_child(npc_rock)
	Game.hull = Game.hull_max
	for i in range(40):
		npc_rock.mine(1, false)
	failures += _expect(is_equal_approx(Game.hull, Game.hull_max),
		"NPC mining does not damage the player hull")
	npc_rock.queue_free()

	Game.items.clear()
	Game.cargo_capacity = 10
	var added := Game.add_item("hematite", 25)
	failures += _expect(added == 10, "cargo clamps at capacity (got %d)" % added)
	Game.cargo_capacity = 60
	Game.items.clear()

	Game.add_item_force("coal", 6)
	failures += _expect(Game.craft("coke"), "craft coke starts a timed job")
	failures += _expect(Game.crafting_busy(), "crafting job is active")
	failures += _expect(Game.item_count("coke") == 0, "output waits for the timer")
	failures += _expect(Game.craft("coke") and Game.craft_queue_size() == 1,
		"second job queues while busy")
	Game.finish_crafting()
	failures += _expect(Game.crafting_busy(), "queued job starts after completion")
	failures += _expect(Game.item_count("coke") == 1, "first job delivers before the queue")
	Game.finish_crafting()
	failures += _expect(not Game.crafting_busy(), "job clears on completion")
	failures += _expect(Game.item_count("coke") == 2, "coke count is 2")
	failures += _expect(Game.item_count("coal") == 2, "coal was consumed")

	Game.add_item_force("hematite", 4)
	failures += _expect(Game.craft("iron"), "craft iron")
	Game.finish_crafting()
	failures += _expect(Game.item_count("iron") == 2, "iron count is 2")

	Game.add_item_force("iron", 2)
	Game.add_item_force("coke", 1)
	failures += _expect(Game.craft("steel"), "craft steel")
	Game.finish_crafting()
	failures += _expect(Game.item_count("steel") == 2, "steel count is 2")

	Game.add_item_force("quartz", 3)
	Game.add_item_force("coal", 1)
	Game.add_item_force("soda_ash", 1)
	Game.add_item_force("limestone", 1)
	failures += _expect(Game.craft("glass"), "craft glass")
	Game.finish_crafting()
	failures += _expect(Game.item_count("glass") == 2, "glass count is 2")

	# recipe times scale with difficulty, batches with quantity
	failures += _expect(Game.recipe_time(DB.recipe_by_id("titanium")) >
		Game.recipe_time(DB.recipe_by_id("coke")), "harder recipes take longer")
	failures += _expect(is_equal_approx(
		Game.recipe_time(DB.recipe_by_id("coke"), 3),
		Game.recipe_time(DB.recipe_by_id("coke")) * 3.0,
	), "batch time scales with run count")

	var expected_sell := Game.sell_price("steel", 1)
	var before := Game.credits
	var earned := Game.sell("steel", 1)
	failures += _expect(earned == expected_sell, "sell price matches local modifier")
	failures += _expect(Game.credits == before + earned, "credits increased on sale")
	Game.reset_run()
	Game.add_item_force("coal", 12)
	failures += _expect(Game.craft("coke") and Game.crafting_busy(), "queue test starts a job")
	failures += _expect(Game.craft("coke") and Game.craft_queue_size() == 1,
		"repeat queue click adds a queued request")
	var queued_runs := int((Game.craft_queue[0] as Dictionary).get("runs", 1))
	failures += _expect(Game.craft("coke") and Game.craft_queue_size() == 1
		and int((Game.craft_queue[0] as Dictionary).get("runs", 1)) == queued_runs + 1,
		"repeat queue click merges runs into the existing request")
	failures += _expect(Game.MAX_CRAFT_QUEUE == 5, "five requests fit below the active job")
	Game.reset_run()
	Game.add_item_force("hematite", 12)
	Game.deposit_item("hematite", 10)
	var credits_before_storage := Game.credits
	var storage_sold := Game.sell_from_storage("hematite", -1)
	failures += _expect(storage_sold == 10 and Game.storage_count("hematite") == 0,
		"station storage sells directly")
	failures += _expect(Game.credits > credits_before_storage, "storage sale pays credits")

	# NPC stations charge for machine time; player outposts craft for free
	Game.reset_run()
	Game.current_station_key = "sol:Vesta Station"
	Game.current_station_npc = true
	var coke_recipe := DB.recipe_by_id("coke")
	var refine_fee := Game.craft_fee(coke_recipe)
	failures += _expect(refine_fee > 0, "NPC station quotes a refining fee")
	Game.add_item_force("coal", 4)
	var credits_before_fee := Game.credits
	failures += _expect(Game.craft("coke"), "craft at an NPC station")
	Game.finish_crafting()
	failures += _expect(Game.credits == credits_before_fee - refine_fee,
		"NPC refining charges the quoted fee")
	Game.current_station_npc = false
	credits_before_fee = Game.credits
	Game.add_item_force("coal", 2)
	failures += _expect(Game.craft("coke"), "craft at a player station")
	Game.finish_crafting()
	failures += _expect(Game.credits == credits_before_fee,
		"player station refining has no fee")
	Game.current_station_npc = true
	Game.credits = 0
	Game.add_item_force("coal", 2)
	failures += _expect(not Game.craft("coke"), "NPC refining blocks when the fee is unaffordable")
	Game.credits = refine_fee * 2
	Game.add_item_force("coal", 10)
	failures += _expect(Game.max_craftable("coke") == 2, "refine batch respects the fee budget")

	Game.credits = 5000
	var fab_recipe := DB.recipe_by_id("hull_plate")
	var fabricate_fee := Game.craft_fee(fab_recipe)
	failures += _expect(fabricate_fee > 0, "NPC station quotes a fabrication fee")
	Game.add_item_force("steel", 4)
	Game.add_item_force("carbon_composite", 1)
	Game.add_item_force("ceramic_insulator", 1)
	var credits_before_fab := Game.credits
	failures += _expect(Game.craft("hull_plate"), "fabricate at an NPC station")
	Game.finish_crafting()
	failures += _expect(Game.credits == credits_before_fab - fabricate_fee,
		"NPC fabrication charges the quoted fee")
	Game.current_station_npc = false
	Game.add_item_force("steel", 4)
	Game.add_item_force("carbon_composite", 1)
	Game.add_item_force("ceramic_insulator", 1)
	credits_before_fab = Game.credits
	failures += _expect(Game.craft("hull_plate"), "fabricate at a player station")
	Game.finish_crafting()
	failures += _expect(Game.credits == credits_before_fab,
		"player station fabrication has no fee")

	# multistage refining: raw ore can drive a higher-tier recipe directly
	Game.reset_run()
	Game.current_station_key = "sol:Vesta Station"
	Game.current_station_npc = false
	Game.add_item_force("coal", 6)
	Game.add_item_force("hematite", 4)
	var steel_recipe := DB.recipe_by_id("steel")
	var chain_quote := Game.craft_plan(steel_recipe)
	failures += _expect(bool(chain_quote.get("chained", false)),
		"steel can be refined in multiple stages")
	failures += _expect(Game.can_craft(steel_recipe),
		"multistage refine sees raw ore as craftable")
	var chain_time := float(chain_quote.get("time", 0.0))
	failures += _expect(chain_time > Game.recipe_time(steel_recipe),
		"multistage time combines lower tiers at 90%")
	Game.credits = 500
	failures += _expect(Game.craft("steel"), "start a multistage refine")
	failures += _expect(is_equal_approx(float(Game.craft_job.get("duration", 0.0)),
		chain_time / Game.craft_speed_multiplier("sol")), "multistage job uses combined time")
	Game.finish_crafting()
	failures += _expect(Game.item_count("steel") == 2 and Game.item_count("iron") == 1,
		"multistage refine yields steel and surplus iron")
	failures += _expect(Game.item_count("coal") < 6 and Game.item_count("hematite") < 4,
		"multistage refine consumes the raw materials")
	Game.reset_run()
	Game.add_item_force("coal", 2)
	failures += _expect(not Game.can_craft(steel_recipe), "multistage refine needs every raw material")
	Game.reset_run()
	Game.add_item_force("iron", 3)
	Game.add_item_force("coke", 1)
	var direct_quote := Game.craft_plan(steel_recipe)
	failures += _expect(bool(direct_quote.get("direct", false))
		and not bool(direct_quote.get("chained", false)), "direct steel keeps the direct path")
	Game.reset_run()
	Game.current_station_key = "sol:Vesta Station"
	Game.current_station_npc = true
	Game.credits = 500
	Game.completed.append("steel_yourself")
	Game.add_item_force("coal", 6)
	Game.add_item_force("hematite", 4)
	var npc_chain := Game.craft_plan(steel_recipe)
	var chain_fee := int(npc_chain.get("fee", 0))
	failures += _expect(chain_fee > 0, "multistage NPC refine quotes a combined fee")
	var credits_before_chain := Game.credits
	failures += _expect(Game.craft("steel"), "start a multistage NPC refine")
	Game.finish_crafting()
	failures += _expect(Game.credits == credits_before_chain - chain_fee,
		"multistage NPC refine charges its combined fee")
	Game.current_station_key = ""
	Game.current_station_npc = false

	# soda ash and sodium hydroxide are refined, not market bought
	failures += _expect(not DB.buy_prices.has("soda_ash")
		and String(DB.recipe_by_id("soda_ash").get("id", "")) == "soda_ash",
		"soda ash is refined rather than market bought")
	failures += _expect(not DB.buy_prices.has("sodium_hydroxide")
		and String(DB.recipe_by_id("sodium_hydroxide").get("id", "")) == "sodium_hydroxide",
		"sodium hydroxide is refined rather than market bought")
	Game.reset_run()
	Game.current_station_npc = false
	Game.add_item_force("limestone", 3)
	Game.add_item_force("coal", 1)
	Game.add_item_force("ice", 2)
	var soda_plan := Game.craft_plan(DB.recipe_by_id("soda_ash"))
	failures += _expect(bool(soda_plan.get("ok", false)) and Game.craft("soda_ash"),
		"soda ash can be refined in Sol")
	Game.finish_crafting()
	failures += _expect(Game.item_count("soda_ash") == 2, "refining yields soda ash")
	var lye_plan := Game.craft_plan(DB.recipe_by_id("sodium_hydroxide"))
	failures += _expect(bool(lye_plan.get("ok", false)) and Game.craft("sodium_hydroxide"),
		"sodium hydroxide can be refined in Sol")
	Game.finish_crafting()
	failures += _expect(Game.item_count("sodium_hydroxide") == 2,
		"refining yields sodium hydroxide")

	# refining away from the station routes output into station storage
	Game.reset_run()
	Game.current_station_key = "sol:selftest"
	Game.add_item_force("limestone", 2)
	Game.add_item_force("coal", 1)
	failures += _expect(Game.craft("soda_ash"), "start an away refine")
	Game.current_station_key = ""
	Game.finish_crafting()
	failures += _expect(Game.item_count("soda_ash") == 0, "away refine skips the cargo hold")
	failures += _expect(Game.storage_count("soda_ash", "sol") == 2,
		"away refine lands in station storage")

	# full storage sells only the overflow
	var soda_cap := Game.storage_capacity("sol")
	Game.station_storage["sol"] = { "water": soda_cap - 1 }
	Game.add_item_force("limestone", 2)
	Game.add_item_force("coal", 1)
	var away_credits := Game.credits
	var away_sales := Game.sales_credits
	Game.current_station_key = "sol:selftest"
	failures += _expect(Game.craft("soda_ash"), "start an overflow refine")
	Game.current_station_key = ""
	Game.finish_crafting()
	failures += _expect(Game.storage_count("soda_ash", "sol") == 1,
		"overflow refine fills the remaining storage")
	failures += _expect(Game.credits > away_credits and Game.sales_credits > away_sales,
		"overflow refine auto-sells the remainder")
	Game.station_storage.erase("sol")

	# combat bounties must not advance the "credits from sales" objective
	Game.reset_run()
	var sales_before := Game.sales_credits
	Game.register_kill("sol", "", 60.0)
	failures += _expect(Game.sales_credits == sales_before,
		"kill bounty does not count toward sales")
	Game.add_item_force("steel", 1)
	var sold_credits := Game.sell("steel", 1)
	failures += _expect(Game.sales_credits == sold_credits,
		"market sales count toward the sales objective")
	Game.sales_credits = 123
	var market_goal := {}
	for o in DB.objectives:
		if String(o.get("id", "")) == "market_presence":
			market_goal = o
	var market_progress := Game.objective_progress(market_goal)
	failures += _expect(int(market_progress.get("have", -1)) == 123
		and int(market_progress.get("need", 0)) == 800,
		"objective progress reports the live sales amount")
	Game.sales_credits = sold_credits

	var expected_buy := Game.buy_price("coal", 5)
	var before_buy := Game.credits
	failures += _expect(Game.buy("coal", 5), "buy coal")
	failures += _expect(Game.credits == before_buy - expected_buy, "credits decreased on purchase")

	Game.completed.erase("first_haul")
	Game.completed.erase("coal_first")
	Game.completed.erase("hematite_first")
	Game.completed.erase("special_first")
	Game.mined_total = 30
	Game.bump()
	failures += _expect("first_haul" in Game.completed,
		"first_haul completes out of order without earlier objectives")
	Game.add_item_force("coke", 2)
	Game.bump()
	failures += _expect("coke_first" in Game.completed, "refining objective fires on crafted coke")

	# component recipe chain (hull plates must be visibly craftable)
	Game.reset_run()
	var hull_recipe := DB.recipe_for_output("hull_plate")
	failures += _expect(String(hull_recipe.get("id", "")) == "hull_plate",
		"hull plate has a fabrication recipe")
	Game.add_item_force("steel", 4)
	Game.add_item_force("carbon_composite", 1)
	Game.add_item_force("ceramic_insulator", 1)
	failures += _expect(Game.can_craft(hull_recipe), "hull plate can be crafted from its inputs")
	failures += _expect(Game.craft("hull_plate"), "craft hull plate")
	Game.finish_crafting()
	failures += _expect(Game.item_count("hull_plate") == 1, "hull plate produced")

	# tiered refining -> component chains and their skill/research locks
	Game.reset_run()
	Game.skill_points = 20
	Game.cargo_capacity = 200
	Game.add_item_force("copper", 2)
	Game.add_item_force("coal", 1)
	failures += _expect(Game.craft("copper_wire"), "craft tier 0 copper wire")
	Game.finish_crafting()
	failures += _expect(Game.item_count("copper_wire") == 2, "copper wire produced")
	var plate_recipe := DB.recipe_by_id("steel_plate")
	failures += _expect(not Game.recipe_unlocked(plate_recipe), "tier 1 plate locked before metallurgy")
	Game.add_item_force("steel", 2)
	Game.add_item_force("coal", 1)
	failures += _expect(not Game.can_craft(plate_recipe), "locked plate cannot be crafted")
	failures += _expect(Game.learn_skill("chemistry1"), "learn process chemistry")
	failures += _expect(Game.learn_skill("metallurgy1"), "learn alloy theory")
	failures += _expect(Game.recipe_unlocked(plate_recipe), "tier 1 plate unlocked by metallurgy")
	failures += _expect(Game.craft("steel_plate"), "craft rolled steel plate")
	Game.finish_crafting()
	failures += _expect(Game.item_count("steel_plate") == 1, "rolled steel plate produced")
	var sensor_recipe := DB.recipe_by_id("sensor_array")
	Game.add_item_force("circuit", 1)
	Game.add_item_force("optical_lens", 1)
	Game.add_item_force("copper_wire", 1)
	failures += _expect(Game.recipe_unlocked(sensor_recipe), "tier 1 sensor array unlocked by chemistry")
	failures += _expect(Game.craft("sensor_array"), "craft sensor array")
	Game.finish_crafting()
	failures += _expect(Game.item_count("sensor_array") == 1, "sensor array produced")
	var titanium_recipe := DB.recipe_by_id("titanium_sheet")
	failures += _expect(not Game.recipe_unlocked(titanium_recipe), "tier 2 sheet locked before metallurgy 2")
	failures += _expect(Game.learn_skill("metallurgy2"), "learn cryogenic metallurgy")
	failures += _expect(Game.recipe_unlocked(titanium_recipe), "tier 2 sheet unlocked")
	var drone_recipe := DB.recipe_by_id("mining_drone")
	failures += _expect(not Game.recipe_unlocked(drone_recipe), "tier 2 drone locked before fabrication")
	failures += _expect(Game.learn_skill("fabrication1"), "learn precision fabrication")
	failures += _expect(Game.recipe_unlocked(drone_recipe), "tier 2 drone unlocked")
	var reactor_recipe := DB.recipe_by_id("reactor_core")
	failures += _expect(not Game.recipe_unlocked(reactor_recipe), "tier 3 reactor locked before fuel chemistry")
	var superalloy_recipe := DB.recipe_by_id("superalloy_billet")
	failures += _expect(not Game.recipe_unlocked(superalloy_recipe), "tier 3 superalloy locked before metallurgy 3")
	failures += _expect(Game.learn_skill("metallurgy3"), "learn exotic alloys")
	failures += _expect(Game.recipe_unlocked(superalloy_recipe), "tier 3 superalloy unlocked")
	failures += _expect(DB.item_tier("copper_wire") == 0 and DB.item_tier("superalloy_billet") == 3,
		"items carry tier metadata")
	failures += _expect(DB.item_value("advanced_circuit") > DB.item_value("circuit"),
		"tiered components increase in value")
	var superalloy_bp := DB.blueprint_by_id("bp_superalloy")
	failures += _expect("bp_advanced_circuit" in superalloy_bp.get("requires", []),
		"superalloy research follows advanced-circuit research")
	var automation_bp := DB.blueprint_by_id("bp_automation")
	failures += _expect("bp_advanced_circuit" in automation_bp.get("requires", []),
		"automation research follows advanced-circuit research")
	var gated_recipe := { "id": "blueprint_gate_test", "requires_blueprint": "bp_superalloy" }
	failures += _expect(not Game.recipe_unlocked(gated_recipe), "blueprint-gated recipe stays locked")
	Game.researched_blueprints.append("bp_superalloy")
	failures += _expect(Game.recipe_unlocked(gated_recipe), "researched blueprint satisfies recipe gate")
	Game.researched_blueprints.erase("bp_superalloy")

	# player-driven economy / faction traffic / system events
	Game.reset_run()
	failures += _expect(DB.system_faction("sol") == "concord", "Sol is Concord territory")
	Game.add_item_force("hematite", 40)
	var ore_price_before := Game.sell_price("hematite", 1, "sol")
	Game.sell("hematite", 40)
	failures += _expect(Game.sell_price("hematite", 1, "sol") < ore_price_before,
		"player selling depresses the local price")
	failures += _expect(Game.faction_rep("concord") > 0, "trading earns faction reputation")

	Game.reset_run()
	Game.credits = 10000
	Game.cargo_capacity = 500
	var coal_buy_before := Game.buy_price("coal", 1, "sol")
	Game.buy("coal", 20)
	failures += _expect(Game.market_pressure_for("sol", "coal") > 0.0,
		"player buying lifts demand pressure")
	failures += _expect(Game.buy_price("coal", 1, "sol") >= coal_buy_before,
		"buying does not lower the local price")

	Game.reset_run()
	Game.clear_events()
	var shortest_event := 9999.0
	for event in DB.events:
		var duration: Array = event.get("duration", [0, 0])
		shortest_event = minf(shortest_event, float(duration[0]))
	failures += _expect(shortest_event >= 240.0, "timed events last long enough to act on")
	var normal_ore := Game.sell_price("hematite", 1, "sol")
	failures += _expect(Game.force_event("ore_glut", "sol", 60.0), "force a system event")
	failures += _expect(Game.sell_price("hematite", 1, "sol") < normal_ore,
		"ore glut depresses ore prices")
	failures += _expect(Game.event_summary("sol").contains("Ore Glut"), "event summary names the event")
	failures += _expect(Game.event_ticker_text("sol").to_lower().contains("ore glut") and Game.event_ticker_text("sol").contains("Ore"), "event ticker includes name and effect")
	failures += _expect(Game.event_effect_summary(Game.active_events[0]).contains("%"), "event effect summary has modifiers")
	Game._event_timer = 999.0
	Game.tick_events(61.0)
	failures += _expect(Game.active_events.is_empty(), "events expire on their timer")

	Game.reset_run()
	var npc_price_before := Game.sell_price("hematite", 1, "sol")
	Game.npc_trade("sol", "hematite", 60, "concord", true)
	failures += _expect(Game.market_pressure_for("sol", "hematite") < 0.0,
		"NPC supply adds market pressure")
	failures += _expect(Game.sell_price("hematite", 1, "sol") <= npc_price_before,
		"NPC supply does not raise the local price")
	failures += _expect(not Game.economy_feed.is_empty(), "economy feed records NPC trade")
	Game.npc_fabricate("sol", "coke", "concord")
	failures += _expect(Game.economy_feed.size() >= 2, "NPC fabrication is recorded")
	failures += _expect(Game.faction_funds("concord") > 0, "faction wealth tracks NPC activity")

	# skills unlock recipes and cargo
	Game.reset_run()
	Game.skill_points = 6
	failures += _expect(Game.learn_skill("chemistry1"), "learn chemistry1")
	failures += _expect(Game.recipe_unlocked(DB.recipe_by_id("electrolysis")), "electrolysis unlocked by skill")
	failures += _expect(not Game.learn_skill("chemistry1"), "skill cannot be learned twice")
	failures += _expect(Game.learn_skill("logistics1"), "learn logistics1")
	failures += _expect(Game.cargo_capacity == 100, "logistics1 adds 40 cargo (got %d)" % Game.cargo_capacity)
	failures += _expect(Game.learn_skill("pilot1"), "learn pilot1")

	# station storage
	Game.add_item_force("iron", 10)
	var dep := Game.deposit_item("iron", 4)
	failures += _expect(dep == 4, "deposit into station storage")
	failures += _expect(Game.storage_count("iron") == 4, "storage holds deposited iron")
	failures += _expect(Game.item_count("iron") == 6, "cargo loses deposited iron")
	var withdrew := Game.withdraw_item("iron", 5)
	failures += _expect(withdrew == 4, "withdraw from station storage")
	failures += _expect(Game.item_count("iron") == 10, "cargo regains withdrawn iron")
	failures += _expect(Game.storage_count("iron") == 0, "storage empty after withdrawal")
	Game.skill_points += 4
	failures += _expect(Game.learn_skill("logistics2"), "learn station warehousing")
	failures += _expect(Game.storage_capacity("sol") >= 600, "logistics2 grows storage capacity")
	Game.credits = 30000
	Game.current_station_key = "sol:selftest"
	var expansion_cap := Game.storage_capacity("sol")
	var expansion_cost := Game.storage_expansion_cost("sol")
	var expansion_credits := Game.credits
	failures += _expect(Game.buy_storage_expansion(), "buy station storage expansion")
	failures += _expect(Game.storage_capacity("sol") == expansion_cap + 150,
		"storage expansion adds capacity")
	failures += _expect(Game.credits == expansion_credits - expansion_cost,
		"storage expansion charges credits")
	for i in range(Game.storage_expansion_limit()):
		Game.buy_storage_expansion()
	failures += _expect(Game.storage_expansion_maxed("sol")
		and not Game.buy_storage_expansion(), "storage expansion caps out")
	var expansion_save := Game.to_dict()
	Game.reset_run()
	Game.from_dict(expansion_save)
	failures += _expect(Game.storage_expansion_count("sol") == Game.storage_expansion_limit(),
		"save/load roundtrip storage expansions")
	Game.current_station_key = ""

	# cargo manifest, jettison and player transfers
	Game.reset_run()
	Game.add_item_force("hematite", 12)
	Game.add_item_force("coal", 3)
	var cargo := Game.cargo_manifest()
	var manifest_ok := false
	for entry in cargo:
		if String(entry.get("id", "")) == "hematite" and int(entry.get("count", 0)) == 12:
			manifest_ok = true
	failures += _expect(manifest_ok, "cargo manifest exposes the player's own hold")
	failures += _expect(Game.cargo_total_units() == 15 and Game.cargo_total_value() == 90,
		"cargo manifest totals units and value")
	var jettisoned := Game.jettison_item("hematite", 5)
	failures += _expect(int(jettisoned.get("amount", 0)) == 5 and Game.item_count("hematite") == 7,
		"jettison removes cargo for a world drop")
	failures += _expect(not Game.cargo_transfer_reason(2, "coal", 1).is_empty(),
		"cargo transfer requires an active multiplayer session")
	failures += _expect(not Game.send_cargo_to_player(2, "coal", 1),
		"offline cargo transfer is rejected")
	failures += _expect(Net.local_peer_id() == 1 and not Net.transfer_cargo(2, "coal", 1),
		"offline network cargo transfer is rejected")
	var canister: Variant = CargoCanisterScript.new()
	canister.configure("hematite", 5, "Pilot")
	add_child(canister)
	failures += _expect(canister.item_id == "hematite" and canister.amount == 5,
		"cargo canister carries jettisoned cargo")
	canister.queue_free()

	# NPC ship trade and contract requests
	Game.reset_run()
	Game.credits = 500
	Game.cargo_capacity = 100
	var trade_offer := Game._build_npc_trade_offer("Test Trader", "trader", "sol")
	failures += _expect(not trade_offer.is_empty() and trade_offer.has("item"),
		"NPC trade request builds")
	var contract_offer := Game._build_npc_contract_offer("Test Broker", "trader", "sol")
	failures += _expect(not contract_offer.is_empty() and contract_offer.has("contract"),
		"NPC contract request builds")
	Game.add_item_force("hematite", 3)
	Game.npc_offer = {
		"kind": "trade", "trade": "buy", "item": "hematite", "amount": 2,
		"price": 10, "total": 20, "faction": "concord", "system": "sol",
		"from_name": "Test Trader", "text": "",
	}
	var credits_before := Game.credits
	failures += _expect(Game.accept_npc_offer() and Game.credits == credits_before + 20
		and Game.item_count("hematite") == 1, "accept an NPC buy request")
	Game.npc_offer = {
		"kind": "contract",
		"contract": {
			"id": "", "type": "extraction", "tier": 0, "title": "NPC Test", "item": "hematite",
			"amount": 5, "reward": 100, "rep": 1, "time_limit": 300, "requires": [],
			"desc": "", "dynamic": true, "npc_offer": true,
		},
		"item": "hematite", "amount": 5, "total": 100, "text": "",
	}
	failures += _expect(Game.accept_npc_offer() and Game.active_contracts.size() == 1,
		"accept an NPC contract request")
	failures += _expect(Game.npc_offer.is_empty(), "accepted NPC request clears the hail")
	Game.npc_offer = { "kind": "trade", "trade": "buy", "item": "coal", "amount": 1,
		"price": 1, "total": 1, "faction": "concord", "system": "sol", "from_name": "Test Trader" }
	Game.decline_npc_offer()
	failures += _expect(Game.npc_offer.is_empty(), "declining an NPC request clears the hail")

	# hull upgrades and progression gates
	Game.reset_run()
	Game.skill_points = 20
	Game.credits = 200000
	var cargo_before := Game.cargo_capacity
	failures += _expect(Game.buy_upgrade("cargo") and Game.cargo_capacity == cargo_before + 25,
		"core cargo upgrade applies")
	var plating_lock := Game.upgrade_lock_reason("hull_plating")
	failures += _expect(not plating_lock.is_empty() and not Game.buy_upgrade("hull_plating"),
		"tier 1 hull plating is skill locked")
	failures += _expect(Game.learn_skill("chemistry1") and Game.learn_skill("metallurgy1"),
		"learn metallurgy for hull plating")
	failures += _expect(Game.upgrade_lock_reason("hull_plating").is_empty(),
		"hull plating unlocks with metallurgy")
	var hull_before := Game.hull_max
	failures += _expect(Game.buy_upgrade("hull_plating") and Game.hull_max > hull_before,
		"hull plating increases maximum hull")
	failures += _expect(not Game.upgrade_lock_reason("shield_capacitor").is_empty(),
		"shield capacitor locked before chemistry or research")
	Game.researched_blueprints.append("bp_shield2")
	failures += _expect(Game.upgrade_lock_reason("shield_capacitor").is_empty(),
		"shield research unlocks the capacitor")
	var shield_before := Game.shield_max
	failures += _expect(Game.buy_upgrade("shield_capacitor") and Game.shield_max > shield_before,
		"shield capacitor increases maximum shield")

	# ships
	Game.reset_run()
	Game.skill_points = 10
	Game.credits = 50000
	Game.current_station_key = "sol:Vesta Station"
	failures += _expect(Game.learn_skill("pilot1") and Game.learn_skill("mining1"),
		"pilot and mining certification for shipyard")
	failures += _expect(not Game.can_buy_ship("prospector"), "prospector needs a mining hull license")
	failures += _expect(Game.buy_hull_license("license_mining_m"), "purchase mining hull license M")
	failures += _expect(Game.can_buy_ship("prospector"), "prospector available after license")
	failures += _expect(Game.buy_ship("prospector"), "buy prospector")
	failures += _expect(Game.current_ship == "prospector", "prospector is active")
	failures += _expect(Game.cargo_capacity == 110, "ship cargo stat applied (got %d)" % Game.cargo_capacity)
	failures += _expect(String(DB.ship_data(Game.current_ship).get("shape", "")) == "drill", "drill silhouette selected")
	failures += _expect(Game.ships_in_current_station().has("prospector")
		and Game.ships_in_current_station().has("kestrel"),
		"current ship and local stored hull are listed")
	failures += _expect(Game.ship_stored_at("sol:Vesta Station", "kestrel"),
		"old hull is stored at the purchase station")
	Game.current_station_key = "proxima:Proxima Commons"
	failures += _expect(not Game.ships_in_current_station().has("kestrel")
		and not Game.can_select_ship("kestrel"),
		"hulls stored elsewhere are hidden")
	Game.current_station_key = "sol:Vesta Station"
	failures += _expect(Game.can_select_ship("kestrel") and Game.select_ship("kestrel"),
		"stored hull can be selected at its station")
	failures += _expect(Game.current_ship == "kestrel"
		and Game.ship_stored_at("sol:Vesta Station", "prospector"),
		"selecting swaps the stored and active hull")
	Game.current_station_key = ""

	# hull classes, licenses, construction and size-gated mounts
	Game.reset_run()
	Game.skill_points = 30
	Game.credits = 500000
	Game.current_station_key = "sol:Vesta Station"
	failures += _expect(Game.ship_role() == "general" and Game.ship_size() == "s",
		"starter hull is S general")
	failures += _expect(Game.hull_license_owned("license_general_s")
		and not Game.hull_license_owned("license_general_m"),
		"starter general-S license is owned")
	failures += _expect(Game.module_slot_capacity("weapon") == 2
		and Game.module_slot_capacity("utility") == 3,
		"Kestrel mount capacities come from data")
	failures += _expect(not Game.module_fits_current_ship("pulse_laser_2"),
		"S hull cannot fit an M weapon")
	failures += _expect(not Game.can_buy_ship("wayfarer"), "M hull blocked without its license")
	failures += _expect(Game.learn_skill("pilot1")
		and Game.buy_hull_license("license_general_m"),
		"purchase the general-M hull license")
	failures += _expect(Game.hull_license_owned("license_general_m")
		and Game.can_buy_ship("wayfarer"),
		"licensed M hull becomes purchasable in a core system")
	failures += _expect(not Game.ship_available_here("odyssey"),
		"L hulls are not sold in core systems")
	Game.current_system = "silent_verge"
	failures += _expect(Game.ship_available_here("odyssey")
		and not Game.ship_available_here("wayfarer"),
		"frontier systems stock L/XL hulls instead of S/M")
	Game.current_system = "sol"
	failures += _expect(Game.learn_skill("mining1")
		and Game.buy_hull_license("license_mining_s"),
		"purchase a mining-S license")
	for comp in { "hull_plate": 6, "circuit": 4, "thruster": 2 }:
		Game.add_item_force(String(comp), int({ "hull_plate": 6, "circuit": 4, "thruster": 2 }[comp]))
	failures += _expect(Game.can_construct_ship("prospector_scout"),
		"S mining hull can be constructed from components")
	failures += _expect(Game.construct_ship("prospector_scout")
		and Game.current_ship == "prospector_scout",
		"constructed hull becomes active")
	failures += _expect(Game.item_count("hull_plate") == 0
		and Game.item_count("circuit") == 0 and Game.item_count("thruster") == 0,
		"construction consumes components")
	failures += _expect(Game.ships_built == 1,
		"constructed ships count toward ship-building goals")

	# class-only bonuses and size-tiered upgrades
	failures += _expect(not Game.ship_effects("kestrel").has("weapon_damage")
		and is_equal_approx(float(Game.ship_effects("wraith").get("weapon_damage", 0.0)), 0.15),
		"combat class bonus applies only to combat hulls")
	Game.reset_run()
	Game.credits = 500000
	failures += _expect(Game.buy_upgrade("cargo") and Game.cargo_capacity > 60,
		"S cargo upgrade applies to an S hull")
	failures += _expect(Game.upgrade_lock_reason("cargo_m").contains("M-size"),
		"M upgrade line is locked on an S hull")
	Game.current_ship = "vanguard"
	Game.recalculate_stats(true)
	failures += _expect(is_zero_approx(Game.upgrade_total_effect("cargo"))
		and not Game.upgrade_lock_reason("cargo_m").contains("M-size"),
		"switching to an M hull swaps to M upgrade lines")
	Game.current_ship = "kestrel"
	Game.recalculate_stats(true)
	var slow_roll := Game.attack_roll(0.9, 0.0, 40.0, 400.0)
	var fast_roll := Game.attack_roll(0.9, 720.0, 390.0, 400.0)
	failures += _expect(float(fast_roll["chance"]) < float(slow_roll["chance"]),
		"target momentum and range lower hit chance")
	failures += _expect(float(fast_roll["impact"]) <= 1.0 and float(fast_roll["impact"]) >= 0.48,
		"impact damage scales between 48% and 100%")
	failures += _expect(Game.ship_evasion_factor() == 1.0, "S hulls have the best evasion")
	failures += _expect(is_equal_approx(Game.ship_evasion_factor(), 1.0)
		and _player_power_ratio() >= 1.0, "capability scaling starts at the starter hull")
	Game.current_ship = "dreadnought"
	failures += _expect(_pirate_size_choices().has("xl")
		and _capability_cap_bonus() > 0,
		"capital hulls draw XL pirate packs and higher caps")
	Game.current_ship = "kestrel"
	Game.recalculate_stats(true)

	# batch crafting / recipe tracking
	Game.reset_run()
	Game.add_item_force("coal", 9)
	var batch := Game.craft_max("coke")
	failures += _expect(batch == 4, "craft max builds until inputs run out (got %d)" % batch)
	failures += _expect(Game.crafting_busy(), "batch build runs on a timer")
	Game.finish_crafting()
	failures += _expect(Game.item_count("coke") == 4, "craft max output count")
	failures += _expect(Game.item_count("coal") == 1, "craft max consumes inputs")
	failures += _expect(Game.max_craftable("coke") == 0, "max craftable is zero when short")
	failures += _expect(Game.tracked_recipe.is_empty(), "tracking starts empty")
	Game.set_tracked_recipe("steel")
	failures += _expect(Game.tracked_recipe == "steel", "recipe tracking set")
	failures += _expect(not Game.tracked_recipe_data().is_empty(), "tracked recipe resolves")
	var tracked_ores := Game.tracked_recipe_base_ores()
	failures += _expect(tracked_ores.has("hematite") and tracked_ores.has("coal"),
		"tracked refining resolves the required asteroid ores")
	Game.set_tracked_recipe("steel")
	failures += _expect(Game.tracked_recipe.is_empty(), "tracking toggles off")

	# station storage counts as build stock
	Game.reset_run()
	Game.add_item_force("coal", 4)
	Game.deposit_item("coal", 4)
	failures += _expect(Game.item_count("coal") == 0, "storage craft starts with empty cargo")
	failures += _expect(Game.crafting_item_count("coal") == 4, "craft stock includes station storage")
	failures += _expect(Game.max_craftable("coke") == 2, "max craftable includes station storage")
	var storage_batch := Game.craft_max("coke")
	failures += _expect(storage_batch == 2, "craft max pulls from station storage")
	Game.finish_crafting()
	failures += _expect(Game.storage_count("coal") == 0, "storage inputs are consumed")
	failures += _expect(Game.item_count("coke") == 2, "storage batch output lands in cargo")

	# station recipe ordering
	Game.reset_run()
	Game.add_item_force("coal", 2)
	var sorted_recipes := Game.recipes_sorted_for_station("refine")
	failures += _expect(
		not sorted_recipes.is_empty() and String(sorted_recipes[0].get("id", "")) == "coke",
		"ready station recipe sorts first"
	)

	# modular loadouts / factory research
	Game.reset_run()
	Game.credits = 50000
	var base_cargo := Game.cargo_capacity
	failures += _expect(Game.acquire_module("cargo_pod"), "buy a cargo module")
	failures += _expect(Game.cargo_capacity == base_cargo + 35, "module raises cargo capacity")
	failures += _expect(Game.unequip_module("cargo_pod"), "remove a fitted module")
	failures += _expect(Game.stored_module_count("cargo_pod") == 1, "removed module is stored")
	failures += _expect(Game.equip_stored_module("cargo_pod"), "refit a stored module")
	failures += _expect(Game.cargo_capacity == base_cargo + 35, "refit restores the stat bonus")
	failures += _expect(Game.acquire_module("pulse_laser"), "buy a weapon module")
	failures += _expect(Game.weapon_damage() > 5.0, "weapon module raises damage")
	failures += _expect(Game.acquire_module("shield_mk1"), "buy a shield module")
	failures += _expect(Game.shield_max > 30.0, "shield module raises shield capacity")

	# weapon classes: guns, missiles, plasma, drones scale with mount size
	var classes_ok := true
	var scaling_ok := true
	for cls in ["gun", "missile", "plasma", "drone"]:
		var prev_damage := -1.0
		var prev_range := -1.0
		for size in ["s", "m", "l", "xl"]:
			var mid := "%s_%s" % [cls, size]
			var mdata := DB.module_data(mid)
			if mdata.is_empty() or String(mdata.get("weapon_class", "")) != String(cls):
				classes_ok = false
				continue
			var fx: Dictionary = mdata.get("effects", {})
			var dmg := float(fx.get("weapon_damage", 0.0))
			var reach := float(fx.get("weapon_range", 0.0))
			if dmg <= prev_damage or reach <= prev_range:
				scaling_ok = false
			prev_damage = dmg
			prev_range = reach
	failures += _expect(classes_ok, "every weapon class has S/M/L/XL mounts")
	failures += _expect(scaling_ok, "weapon damage and range scale with mount size")
	Game.skills.append("command1")
	Game.skills.append("fabrication1")
	Game.current_ship = "wayfarer"
	Game.loadout = { "weapon": [], "shield": [], "engine": [], "utility": [] }
	Game.recalculate_stats(true)
	failures += _expect(Game.acquire_module("missile_m"), "M hull fits an M missile pod")
	failures += _expect(Game.weapon_class() == "missile", "missile pod selects the missile class")
	failures += _expect(Game.weapon_salvo() >= 2, "missile pod fires a salvo")
	failures += _expect(Game.fire_interval() > 1.0, "missiles cycle slower than guns")
	var preview := Game.module_preview("gun_m")
	var preview_benefit := false
	var preview_cost := false
	for row in preview:
		if int(row.get("tone", 0)) > 0:
			preview_benefit = true
		if int(row.get("tone", 0)) < 0:
			preview_cost = true
	failures += _expect(preview_benefit and preview_cost, "module preview shows benefits and drawbacks")
	Game.current_ship = "kestrel"
	Game.loadout = { "weapon": [], "shield": [], "engine": [], "utility": [] }
	Game.recalculate_stats(true)
	failures += _expect(Game.acquire_module("drone_s"), "S hull fits a combat drone cradle")
	failures += _expect(Game.combat_drone_count() == 2, "combat drone count comes from the bay")
	var base_mining := Game.mining_multiplier()
	failures += _expect(Game.acquire_module("mining_drone_s"), "S hull fits a mining drone cradle")
	failures += _expect(Game.mining_drone_count() == 1 and Game.mining_multiplier() > base_mining,
		"mining drones raise extraction")

	# factory floor: power, conveyors, processing, defense, storage
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.add_item_force("glass", 100)
	failures += _expect(not Game.factory_has_delivery_point("sol"), "new factory has no delivery point")
	failures += _expect(Game.place_factory_module("sol", 5, 5, "delivery_point"), "place the free delivery point")
	failures += _expect(Game.factory_has_delivery_point("sol"), "delivery point unlocks the floor")
	failures += _expect(Game.place_factory_module("sol", 0, 0, "generator"), "place a factory generator")
	failures += _expect(Game.place_factory_module("sol", 1, 0, "refinery"), "place a factory refinery")
	failures += _expect(Game.place_factory_module("sol", 1, 1, "ore_input"), "place an ore input port")
	failures += _expect(Game.place_factory_module("sol", 2, 0, "conveyor"), "place a conveyor")
	failures += _expect(Game.place_factory_module("sol", 3, 0, "market_output"), "place a market export port")
	var power := Game.factory_power_stats("sol")
	failures += _expect(float(power["produced"]) == 30.0, "factory generator produces power")
	failures += _expect(float(power["used"]) == 8.0, "factory modules draw power")
	failures += _expect(float(power["factor"]) == 1.0, "factory power factor is full")
	var store := Game._storage_for("sol")
	store["coal"] = 40
	store["hematite"] = 40
	for i in range(80):
		Game.tick_factory(1.0)
	var fsummary := Game.factory_summary("sol")
	failures += _expect(int(fsummary["ops"]) > 0, "factory processes ore into goods")
	failures += _expect(int(fsummary["buffer"].get("coke", 0)) > 0
		or int(fsummary["buffer"].get("iron", 0)) > 0
		or int(fsummary["sold"]) > 0
		or int(fsummary["shipped"]) > 0, "factory network moves output along belts")
	failures += _expect(String(fsummary["status"]) == "RUNNING", "factory reports running status")
	failures += _expect(Game.storage_count("coal", "sol") < 40, "input port pulls ore from station storage")

	failures += _expect(Game.place_factory_module("sol", 5, 0, "turret"), "place a defense turret")
	failures += _expect(Game.place_factory_module("sol", 6, 0, "shield"), "place a defense shield")
	failures += _expect(Game.base_defense("sol") > 0.0, "factory defenses add base defense")
	failures += _expect(Game.place_factory_module("sol", 7, 0, "storage"), "place a factory storage rack")
	failures += _expect(Game.factory_storage_bonus("sol") == 120, "factory storage adds capacity")
	var remove_credits := Game.credits
	failures += _expect(Game.remove_factory_module("sol", 0, 0), "dismantle a factory module")
	failures += _expect(Game.factory_module_at("sol", 0, 0).is_empty(), "dismantled cell is clear")
	failures += _expect(Game.credits > remove_credits, "dismantling refunds credits")

	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.place_factory_module("sol", 0, 0, "refinery")
	Game.place_factory_module("sol", 1, 0, "ore_input")
	Game.place_factory_module("sol", 2, 0, "market_output")
	Game._storage_for("sol")["coal"] = 20
	for i in range(30):
		Game.tick_factory(1.0)
	failures += _expect(int(Game.factory_summary("sol")["ops"]) == 0, "factory halts without power")
	failures += _expect(String(Game.factory_summary("sol")["status"]) == "POWER SHORTAGE",
		"factory reports a power shortage")
	failures += _expect(Game.factory_buffer_total("sol") == 0, "unpowered input ports do not pull ore")

	# physical belts, per-building buffers and machine recipe selection
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.place_factory_module("sol", 0, 0, "generator")
	Game.place_factory_module("sol", 0, 1, "ore_input")
	Game.place_factory_module("sol", 1, 1, "conveyor")
	Game.place_factory_module("sol", 2, 1, "refinery")
	Game.place_factory_module("sol", 3, 1, "market_output")
	Game._storage_for("sol")["coal"] = 10
	Game.tick_factory(1.0)
	failures += _expect(Game.factory_buffer_total("sol") > 0, "input port fills the physical pipeline")
	Game.tick_factory(1.0)
	failures += _expect(_factory_input_count("sol", "2,1") > 0 or _factory_belt_count("sol", "1,1") > 0,
		"belt cargo reaches the adjacent refinery buffer")
	failures += _expect(Game.set_factory_recipe("sol", 2, 1, "coke"), "set a processor recipe manually")
	failures += _expect(Game.factory_recipe_at("sol", 2, 1) == "coke", "processor recipe is stored")
	failures += _expect(not Game.set_factory_recipe("sol", 2, 1, "hull_plate"), "wrong-category recipe is rejected")
	for i in range(12):
		Game.tick_factory(1.0)
	failures += _expect(_factory_output_count("sol", "2,1") > 0 or int(Game.factory_summary("sol")["ops"]) > 0,
		"configured refinery produces output")

	# factory raids damage production, defense repels them, repairs restore modules
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.place_factory_module("sol", 0, 0, "generator")
	Game.place_factory_module("sol", 1, 0, "refinery")
	Game.place_factory_module("sol", 2, 0, "ore_input")
	Game.place_factory_module("sol", 3, 0, "market_output")
	var raid_state := Game.factory_for("sol")
	raid_state["raid_timer"] = 0.01
	raid_state["raid_wave"] = 6
	Game.tick_factory(1.0)
	failures += _expect(Game.factory_damaged_count("sol") > 0, "factory raid damages modules")
	failures += _expect(String(Game.factory_summary("sol")["status"]) == "RAID DAMAGE", "raid damage shows in status")
	failures += _expect(Game.repair_factory_damage("sol"), "repair factory damage")
	failures += _expect(Game.factory_damaged_count("sol") == 0, "repairs clear damaged modules")

	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.add_item_force("glass", 200)
	Game.place_factory_module("sol", 0, 0, "generator")
	Game.place_factory_module("sol", 1, 0, "refinery")
	Game.place_factory_module("sol", 2, 0, "ore_input")
	Game.place_factory_module("sol", 3, 0, "market_output")
	Game.place_factory_module("sol", 0, 3, "shield")
	Game.place_factory_module("sol", 1, 3, "shield")
	Game.place_factory_module("sol", 2, 3, "shield")
	raid_state = Game.factory_for("sol")
	raid_state["raid_timer"] = 0.01
	raid_state["raid_wave"] = 0
	Game.tick_factory(1.0)
	failures += _expect(Game.factory_damaged_count("sol") == 0, "powered defenses prevent raid damage")
	failures += _expect(int(Game.factory_summary("sol")["raids_repelled"]) > 0, "raid repulse is recorded")

	# factory expansion
	Game.reset_run()
	Game.credits = 200000
	Game.add_item_force("steel", 200)
	Game.add_item_force("glass", 200)
	failures += _expect(Game.factory_cols("sol") == 16 and Game.factory_rows("sol") == 9, "factory starts at default size")
	failures += _expect(Game.expand_factory("sol"), "expand the factory floor")
	failures += _expect(Game.factory_cols("sol") == 20 and Game.factory_rows("sol") == 11, "expansion grows the grid")
	failures += _expect(Game.place_factory_module("sol", 18, 10, "conveyor"), "expanded cells are placeable")
	Game.expand_factory("sol")
	Game.expand_factory("sol")
	Game.expand_factory("sol")
	failures += _expect(Game.factory_cols("sol") == 28 and Game.factory_rows("sol") == 16, "expansion caps at maximum size")
	failures += _expect(not Game.expand_factory("sol"), "factory cannot expand beyond maximum")

	# upkeep, blockades and shortage contracts
	Game.reset_run()
	Game.credits = 20000
	Game.skill_points = 3
	failures += _expect(Game.learn_skill("command1"), "learn command for upkeep test")
	failures += _expect(Game.hire_officer("o_rine"), "hire officer for upkeep")
	failures += _expect(Game.crew_upkeep() > 0, "crew upkeep is computed")
	var upkeep_before := Game.credits
	Game.tick_upkeep(61.0)
	failures += _expect(Game.credits == upkeep_before - Game.crew_upkeep(), "upkeep is deducted")
	Game.credits = 0
	Game.tick_upkeep(61.0)
	failures += _expect(Game.unpaid_wages > 0, "unpaid upkeep is tracked")
	failures += _expect(Game.upkeep_penalty() < 1.0, "unpaid upkeep cuts factory efficiency")

	Game.reset_run()
	failures += _expect(Game.force_event("blockade_runners", "sol", 60.0), "force a blockade event")
	failures += _expect(Game.blockade_level("sol") >= 1.0, "blockade level is reported")
	failures += _expect(Game.jump_risk("sol") > 0.0, "blockade creates jump risk")

	Game.reset_run()
	Game.record_market_action("sol", "food", 120, true, "player")
	Game.tick_shortages(200.0)
	var shortage_id := ""
	for c in Game.dynamic_contracts:
		if bool(c.get("dynamic", false)) and String(c.get("title", "")).begins_with("Shortage:"):
			shortage_id = String(c.get("id", ""))
			break
	failures += _expect(not shortage_id.is_empty(), "shortage contract is generated")
	failures += _expect(not DB.contract_by_id(shortage_id).is_empty(),
		"shortage contract appears on the board")
	failures += _expect(not shortage_id.is_empty()
		and Game.can_accept_contract(DB.contract_by_id(shortage_id)),
		"shortage contract can be accepted")

	# roadmap: splitters, health, repair crews, hauler manifests, outposts, stock, fittings
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.add_item_force("glass", 200)
	Game.add_item_force("hull_plate", 20)
	failures += _expect(Game.place_factory_module("sol", 0, 0, "splitter"), "place a belt splitter")
	failures += _expect(DB.factory_module_data("splitter").get("split", false), "splitter data is loaded")
	failures += _expect(Game.place_factory_module("sol", 1, 0, "repair_crew"), "place a repair crew")
	Game.place_factory_module("sol", 2, 0, "generator")
	var health_state := Game.factory_for("sol")
	health_state["health"]["0,0"] = 0.4
	failures += _expect(Game.factory_cell_health("sol", "0,0") < 1.0, "module health is tracked")
	Game.tick_factory(30.0)
	failures += _expect(Game.factory_cell_health("sol", "0,0") > 0.4, "repair crew restores module health")

	Game.reset_run()
	Game.credits = 20000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.add_item_force("hull_plate", 20)
	Game.mark_outpost("sol", true)
	var outpost_storage := Game.storage_capacity("sol")
	failures += _expect(Game.outpost_level("sol") == 1, "outpost starts at tier 1")
	failures += _expect(Game.upgrade_outpost("sol"), "upgrade the outpost")
	failures += _expect(Game.outpost_level("sol") == 2, "outpost tier increases")
	failures += _expect(Game.storage_capacity("sol") > outpost_storage, "outpost tier adds storage")
	Game.mark_outpost("sol", true)
	failures += _expect(Game.outpost_count("sol") == 1, "one player factory per system is enforced")
	Game.place_factory_module("sol", 3, 3, "auto_refinery")
	failures += _expect(Game.craft_speed_multiplier("sol") > 1.0, "grid-placed station upgrade affects crafting")
	Game.place_factory_module("sol", 4, 3, "storage_bay")
	failures += _expect(Game.storage_capacity("sol") > outpost_storage, "grid-placed storage upgrade affects capacity")

	Game.reset_run()
	Game.skill_points = 3
	Game.learn_skill("logistics1")
	Game.credits = 20000
	failures += _expect(Game.buy_hauler("mule"), "buy hauler for manifest test")
	var manifest_record: Dictionary = Game.haulers[0]
	failures += _expect(manifest_record.has("from") and manifest_record.has("to"), "hauler has an assigned route")
	Game.tick_haulers(61.0)
	failures += _expect(not String(Game.haulers[0].get("manifest", "")).is_empty(), "hauler records a cargo manifest")

	Game.reset_run()
	Game.credits = 20000
	Game.add_item_force("food", 10)
	var food_stock_before := Game.market_stock_for("sol", "food")
	Game.sell("food", 5)
	failures += _expect(Game.market_stock_for("sol", "food") > food_stock_before, "selling adds exchange stock")
	var coal_stock_before := Game.market_stock_for("sol", "coal")
	Game.buy("coal", 2)
	failures += _expect(Game.market_stock_for("sol", "coal") < coal_stock_before, "buying consumes exchange stock")
	Game.current_station_key = "sol:Hub"
	Game.sell("food", 5)
	var hub_after := Game.market_stock_for("sol", "food")
	Game.current_station_key = "sol:Outpost"
	failures += _expect(Game.market_stock_for("sol", "food") != hub_after, "exchange stock is per station")
	Game.current_station_key = ""

	Game.reset_run()
	Game.credits = 20000
	Game.learn_skill("pilot1")
	failures += _expect(Game.acquire_module("scanner_array"), "fit a deep scanner")
	failures += _expect(Game.scan_range_bonus() > 0.0, "scanner extends scan range")
	failures += _expect(not Game.autopilot_available(), "autopilot module is not fitted by default")

	Game.reset_run()
	var scale_before := float(Game.settings.get("ui_scale", 1.0))
	Game.cycle_ui_scale()
	failures += _expect(float(Game.settings.get("ui_scale", 1.0)) != scale_before, "UI scale setting changes")
	Game.toggle_high_contrast()
	failures += _expect(bool(Game.settings.get("high_contrast", false)), "high contrast setting toggles")
	var visual_before := String(Game.settings.get("visual_quality", "auto"))
	Game.settings["visual_quality"] = "high"
	failures += _expect(Game.resolved_visual_quality() == "high", "visual quality honours explicit tier")
	Game.cycle_visual_quality()
	failures += _expect(String(Game.settings.get("visual_quality", "")) == "balanced", "visual quality cycles")
	Game.settings["visual_quality"] = "auto"
	failures += _expect(Game.resolved_visual_quality() in ["low", "balanced", "high"], "visual quality resolves automatic mode")
	Game.settings["visual_quality"] = visual_before
	var flight_before := bool(Game.settings.get("flight_3d", false))
	Game.settings["flight_3d"] = false
	Game.toggle_flight_3d()
	failures += _expect(bool(Game.settings.get("flight_3d", false)), "3D view setting toggles on")
	Game.toggle_flight_3d()
	failures += _expect(not bool(Game.settings.get("flight_3d", true)), "3D view setting toggles off")
	Game.settings["flight_3d"] = flight_before
	failures += _expect(not VisualAssets.has("ships/__missing__"), "missing visual assets fall back")
	failures += _expect(ResourceLoader.exists("res://assets/art3d/ships/ship_pack.glb"),
		"AI ship model pack is available")
	failures += _expect(ResourceLoader.exists("res://assets/art3d/ships/faction_pack.glb"),
		"AI faction/pirate model pack is available")
	failures += _expect(ResourceLoader.exists("res://assets/art3d/environment/env_pack.glb"),
		"AI environment/prop model pack is available")
	for hull_id in ["kestrel", "wayfarer", "odyssey", "sovereign", "wraith", "vanguard",
			"bastion", "dreadnought", "mule", "hauler", "freighter", "leviathan",
			"prospector_scout", "prospector", "excavator", "motherlode"]:
		failures += _expect(ResourceLoader.exists("res://assets/art3d/hulls/%s.glb" % hull_id),
			"player hull model exists: " + hull_id)
	for extra_model in ["asteroids/ferrous_a.glb", "asteroids/ferrous_b.glb",
			"asteroids/ferrous_c.glb", "props/nav_buoy.glb"]:
		failures += _expect(ResourceLoader.exists("res://assets/art3d/" + extra_model),
			"stage 2 model exists: " + extra_model)
	var hull_probe = ShipModelLibrary.player_model("kestrel", "s")
	failures += _expect(hull_probe != null, "new Kestrel hull loads for the player")
	var hull_lods: Array = hull_probe.find_children("*_LOD*", "MeshInstance3D", true, false) \
		if hull_probe != null else []
	failures += _expect(hull_lods.size() == 3, "Kestrel hull exposes three LOD meshes")
	var hull_lod0: MeshInstance3D = null
	if not hull_lods.is_empty():
		hull_lod0 = hull_lods[0] as MeshInstance3D
	failures += _expect(hull_lod0 != null and hull_lod0.visibility_range_end > 0.0,
		"hull LOD visibility ranges are applied")
	if hull_probe != null:
		hull_probe.free()
	# stage 3/4 individual asset catalog
	var asset_paths: Array = []
	for family in ["ferrous", "silicate", "carbonaceous", "icy", "crystalline", "exotic"]:
		for variant in ["a", "b", "c"]:
			asset_paths.append("asteroids/%s_%s.glb" % [family, variant])
	for ship_file in ["pirate_s", "pirate_m", "pirate_l", "pirate_xl",
			"concord_patrol", "concord_escort", "freeholder_patrol", "freeholder_escort",
			"syndicate_patrol", "syndicate_escort", "civilian_miner", "civilian_trader",
			"civilian_fabricator", "logistics_hauler"]:
		asset_paths.append("ships/%s.glb" % ship_file)
	for extra in ["props/cargo_pod_s.glb", "props/cargo_pod_l.glb", "props/cargo_pod_sealed.glb",
			"props/claim_beacon.glb", "debris/debris_chunk.glb", "debris/debris_panel.glb",
			"debris/debris_plate.glb", "debris/debris_strut.glb", "debris/debris_tank.glb",
			"structures/outpost.glb", "structures/mining_platform.glb", "structures/jump_gate.glb",
			"stations/station_transit.glb", "stations/station_habitat.glb",
			"stations/station_refinery.glb", "stations/station_research.glb",
			"stations/station_bastion.glb", "stations/station_shipyard.glb"]:
		asset_paths.append(extra)
	for anomaly_file in ["anomaly_derelict_wreck", "anomaly_ion_storm", "anomaly_gravity_well",
			"anomaly_dust_nebula", "anomaly_signal_source", "anomaly_crystal_bloom",
			"anomaly_spatial_rift"]:
		asset_paths.append("anomalies/%s.glb" % anomaly_file)
	var missing_assets: Array = []
	for rel_path in asset_paths:
		if not ResourceLoader.exists("res://assets/art3d/" + String(rel_path)):
			missing_assets.append(String(rel_path))
	failures += _expect(missing_assets.is_empty(),
		"stage 3/4 model catalog is complete (%d files)" % asset_paths.size())
	for vfx_name in ["vfx_engine_plume.png", "vfx_soft_glow.png", "vfx_beam_core.png",
			"vfx_spark_burst.png", "vfx_explosion_flipbook_4x4.png", "vfx_smoke_puff.png",
			"vfx_dust_puff.png", "vfx_shield_ripple.png", "vfx_scan_ring.png",
			"vfx_lens_star.png", "vfx_jump_swirl.png", "vfx_nebula_dust_atlas.png",
			"vfx_ion_arc_atlas.png"]:
		failures += _expect(ResourceLoader.exists("res://assets/art3d/vfx/" + vfx_name),
			"VFX texture exists: " + vfx_name)
	var planet_textures_ok := true
	var planet_texture_count := 0
	for sys_id in DB.system_ids_sorted():
		var sys_data := DB.system_data(String(sys_id))
		for planet_row in sys_data.get("planets", []):
			if not (planet_row is Dictionary):
				continue
			var p_slug := Cosmetics.planet_slug(String(sys_id), String(planet_row.get("name", "")))
			for suffix in ["albedo", "normal", "rough", "disc"]:
				if not ResourceLoader.exists(
						"res://assets/art3d/planets/%s_%s.png" % [p_slug, suffix]):
					planet_textures_ok = false
			planet_texture_count += 1
	failures += _expect(planet_textures_ok and planet_texture_count >= 20,
		"textured planet maps exist for every system planet (%d)" % planet_texture_count)
	var disc_planet := Cosmetics.Planet.new()
	disc_planet.system_id = "sol"
	disc_planet.planet_name = "Sol Belt Prime"
	disc_planet._ensure_disc()
	failures += _expect(disc_planet._disc != null, "2D planets load their disc texture")
	disc_planet.free()
	var family_checks := [
		["hematite", "ferrous"], ["quartz", "silicate"], ["coal", "carbonaceous"],
		["ice", "icy"], ["resonance_crystal", "crystalline"], ["platinum", "exotic"],
	]
	var families_ok := true
	for pair in family_checks:
		var picked := PropModelLibrary.asteroid_model_name(String(pair[0]), "test")
		if not picked.begins_with(String(pair[1]) + "_"):
			families_ok = false
		var family_rock := PropModelLibrary.asteroid(String(pair[0]), 3.0, "test")
		if family_rock == null \
				or family_rock.find_children("*", "MeshInstance3D", true, false).is_empty():
			families_ok = false
		if family_rock != null:
			family_rock.free()
	failures += _expect(families_ok, "asteroid ores map across all six new families")
	var new_rock_palette := PropModelLibrary.asteroid_palette("resonance_crystal", "test")
	failures += _expect(not new_rock_palette.is_empty() and new_rock_palette.has("dark")
		and new_rock_palette.has("mid"),
		"new asteroid models provide a sampled mining palette")
	var ship_models_ok := true
	for size_key in ["s", "m", "l", "xl"]:
		var hostile_probe = ShipModelLibrary.hostile_model(size_key, "probe")
		if hostile_probe == null \
				or hostile_probe.find_children("*_LOD0", "MeshInstance3D", true, false).is_empty():
			ship_models_ok = false
		if hostile_probe != null:
			hostile_probe.free()
	for faction_key in ["concord", "freeholders", "syndicate"]:
		for role_key in ["patrol", "escort"]:
			var faction_probe = ShipModelLibrary.faction_model(faction_key, role_key, "m", "probe")
			if faction_probe == null:
				ship_models_ok = false
			if faction_probe != null:
				faction_probe.free()
	for role_key in ["miner", "trader", "fabricator"]:
		var npc_probe = ShipModelLibrary.npc_model(role_key, "probe")
		if npc_probe == null:
			ship_models_ok = false
		if npc_probe != null:
			npc_probe.free()
	var hauler_probe = ShipModelLibrary.logistics_model("probe")
	if hauler_probe == null:
		ship_models_ok = false
	if hauler_probe != null:
		hauler_probe.free()
	failures += _expect(ship_models_ok,
		"individual NPC, pirate, faction and logistics ship models load")
	var structures_ok := true
	for visual_key in ["transit", "refinery", "habitat", "research", "bastion", "shipyard", "outpost"]:
		var station_probe = PropModelLibrary.station(visual_key, "hub", "probe")
		if station_probe == null or station_probe.find_children("*", "MeshInstance3D", true, false).is_empty():
			structures_ok = false
		if station_probe != null:
			station_probe.free()
	var platform_probe = PropModelLibrary.mining_platform(5.0)
	var gate_probe = PropModelLibrary.jump_gate(11.0)
	if platform_probe == null or gate_probe == null:
		structures_ok = false
	if platform_probe != null:
		platform_probe.free()
	if gate_probe != null:
		gate_probe.free()
	for pod_kind in ["s", "l", "sealed"]:
		var pod_probe = PropModelLibrary.cargo_pod(pod_kind)
		if pod_probe == null:
			structures_ok = false
		if pod_probe != null:
			pod_probe.free()
	var beacon_probe = PropModelLibrary.claim_beacon()
	if beacon_probe == null:
		structures_ok = false
	if beacon_probe != null:
		beacon_probe.free()
	for debris_kind in ["chunk", "panel", "plate", "strut", "tank"]:
		var debris_probe = PropModelLibrary.debris(debris_kind)
		if debris_probe == null:
			structures_ok = false
		if debris_probe != null:
			debris_probe.free()
	failures += _expect(structures_ok,
		"new station, structure, cargo pod, beacon and debris models load")
	var anomalies_ok := true
	for anomaly_key in ["derelict_freighter", "unstable_wreck", "xenolith", "ghost_beacon",
			"hulk_cluster", "planetary_research", "micro_jump", "wreck_field",
			"abandoned_station", "rich_ore_cache"]:
		var anomaly_probe = PropModelLibrary.anomaly(anomaly_key, 3.0)
		if anomaly_probe == null:
			anomalies_ok = false
		if anomaly_probe != null:
			anomaly_probe.free()
	failures += _expect(anomalies_ok, "all anomaly IDs map to the new anomaly models")
	var buoy_probe = PropModelLibrary.buoy("probe")
	failures += _expect(buoy_probe != null and "ferrous" in PropModelLibrary.ORE_FAMILY.values(),
		"new navigation buoy loads")
	if buoy_probe != null:
		buoy_probe.free()
	ShipModelLibrary.release()
	PropModelLibrary.release()
	failures += _expect(FileAccess.file_exists("res://addons/fmod/fmod.gdextension"),
		"FMOD GDExtension is present")
	failures += _expect(Engine.has_singleton("FmodServer"),
		"FMOD runtime singleton is registered")
	for bank_name in ["Master.strings.bank", "Master.bank", "SFX.bank", "Music.bank",
			"UI.bank", "Ambient.bank"]:
		failures += _expect(FileAccess.file_exists(
			"res://assets/audio/fmod/banks/Desktop/" + bank_name),
			"FMOD bank exists: " + bank_name)
	failures += _expect(Audio.FMOD_EVENTS.size() >= 20,
		"semantic audio map covers the full event list")
	failures += _expect(ResourceLoader.exists("res://assets/branding/fmod_logo.svg"),
		"FMOD startup logo is available")
	var probe := GradientTexture2D.new()
	probe.width = 4
	probe.height = 4
	VisualAssets.put_for_test("ships/__probe__", {
		"albedo": probe, "normal": probe, "specular": probe,
	})
	failures += _expect(VisualAssets.has("ships/__probe__"), "visual asset resolver finds a set")
	var canvas := VisualAssets.canvas_texture("ships/__probe__")
	failures += _expect(canvas is CanvasTexture and canvas.normal_texture != null,
		"visual asset set builds a normal-mapped texture")
	var probe_view := ShipView.new()
	probe_view.apply_state({ "ship_id": "__probe__" })
	failures += _expect(probe_view.uses_sprite(), "ship view switches to sprite art when assets exist")
	VisualAssets.forget("ships/__probe__")
	var fallback_view := ShipView.new()
	fallback_view.apply_state({ "ship_id": "__probe__" })
	failures += _expect(not fallback_view.uses_sprite(), "ship view falls back without assets")
	failures += _expect(fallback_view.sprite == null, "missing assets create no sprite node")
	fallback_view.free()
	probe_view.free()
	failures += _expect(HullArt.PLAYER_FAMILIES.size() == 6 and HullArt.PIRATE_FAMILIES.size() == 6,
		"hull art covers six player and six pirate families")
	var hulls_ok := true
	for ship_key in DB.ships.keys():
		var art := String(DB.ship_data(String(ship_key)).get("visual", ""))
		if art not in HullArt.PLAYER_FAMILIES:
			hulls_ok = false
	failures += _expect(hulls_ok, "every hull maps to a reference silhouette")
	failures += _expect(AsteroidView.family_for("chalcopyrite") == "copper"
		and AsteroidView.family_for("methane_ice") == "ice"
		and AsteroidView.family_for("rare_earth") == "exotic",
		"asteroid families follow the reference ore groups")
	var station_visuals := ["transit", "bastion", "refinery", "research", "habitat", "shipyard"]
	var station_ok := true
	var seen_visuals := {}
	for system_key in DB.systems.keys():
		for station in DB.system_data(String(system_key)).get("stations", []):
			var station_art := String((station as Dictionary).get("visual", ""))
			if station_art not in station_visuals:
				station_ok = false
			seen_visuals[station_art] = true
	failures += _expect(station_ok and seen_visuals.size() == station_visuals.size(),
		"station archetypes cover the reference set")
	Game.ui_layout["tab"] = 3
	failures += _expect(int(Game.ui_layout.get("tab", -1)) == 3, "UI layout tab is tracked")

	Game.reset_run()
	Game.credits = 50000
	Game.research_points = 20
	failures += _expect(Game.can_research("bp_stainless"), "blueprint is available with points")
	failures += _expect(Game.research_blueprint("bp_stainless"), "research stainless process")
	failures += _expect(Game.blueprint_researched("bp_stainless"), "blueprint is recorded")
	failures += _expect(Game.recipe_unlocked(DB.recipe_by_id("stainless_steel")),
		"blueprint unlocks the skill-gated recipe")
	Game.research_points = 20
	failures += _expect(Game.can_research("bp_battery"), "prerequisite blueprint unlocks the next tier")
	Game.credits = 5000
	var points_before := Game.research_points
	failures += _expect(Game.fund_research(), "fund a research point")
	failures += _expect(Game.research_points == points_before + 1, "funding adds a research point")

	# fleet, officers, logistics haulers
	Game.reset_run()
	Game.credits = 50000
	Game.current_station_key = "sol:Vesta Station"
	var local_officers := Game.available_officers()
	failures += _expect(local_officers.size() > 0
		and local_officers.size() <= Game.OFFICER_ROTATION_SIZE,
		"station officer roster rotates")
	failures += _expect(Game.available_officers() == local_officers,
		"officer roster is stable inside one rotation")
	var roster_officer := String(local_officers[0])
	failures += _expect(Game.hire_officer(roster_officer), "hire an officer from the station roster")
	failures += _expect(Game.has_officer(roster_officer)
		and not Game.available_officers().has(roster_officer),
		"hired officer leaves the available roster")
	failures += _expect(Game.fire_officer(roster_officer) and not Game.has_officer(roster_officer),
		"dismiss a hired officer")
	Game.current_station_key = ""
	Game.reset_run()
	Game.credits = 50000
	Game.skill_points = 6
	failures += _expect(Game.learn_skill("command1"), "learn flight command")
	var mining_before := Game.mining_multiplier()
	failures += _expect(Game.hire_officer("o_rine"), "hire a mining officer")
	failures += _expect(Game.mining_multiplier() > mining_before, "officer bonus applies to mining")
	failures += _expect(Game.commission_escort(), "commission an escort")
	failures += _expect(Game.escorts.size() == 1, "escort joins the wing")
	failures += _expect(Game.learn_skill("logistics1"), "learn cargo logistics for haulers")
	failures += _expect(Game.buy_hauler("mule"), "buy a logistics hauler")
	var hauler_credits := Game.credits
	Game.tick_haulers(61.0)
	failures += _expect(Game.credits > hauler_credits, "hauler run pays out")
	failures += _expect(int(Game.haulers[0].get("earned", 0)) > 0, "hauler tracks lifetime earnings")

	# exploration / salvage
	Game.reset_run()
	var salvage := Game.scan_anomaly("sol", "selftest_wreck", "derelict_freighter")
	failures += _expect(not salvage.is_empty(), "scan an anomaly")
	failures += _expect(Game.anomaly_scanned("sol", "selftest_wreck"), "anomaly is marked resolved")
	failures += _expect(Game.anomalies_scanned_count() == 1, "anomaly counter increments")
	failures += _expect(Game.scan_anomaly("sol", "selftest_wreck", "derelict_freighter").is_empty(),
		"anomaly cannot be salvaged twice")
	failures += _expect(int(salvage.get("credits", 0)) > 0 or not salvage.get("loot", []).is_empty(),
		"anomaly yields salvage")
	var minimap := Minimap.new()
	add_child(minimap)
	failures += _expect(minimap.anomaly_visible_at(50.0), "close anomalies appear on the minimap")
	failures += _expect(not minimap.anomaly_visible_at(minimap.anomaly_reveal_range() + 100.0),
		"distant anomalies stay off the minimap")
	failures += _expect(minimap.anomaly_reveal_range() >= Ship.SCAN_RANGE,
		"minimap reveals anomalies at scanner range")
	minimap.queue_free()
	var anomaly_seed_base := Game.galaxy_seed
	Game.galaxy_seed = 111
	var anomaly_seed_a := anomaly_spawn_seed("sol")
	Game.galaxy_seed = 222
	var anomaly_seed_b := anomaly_spawn_seed("sol")
	Game.galaxy_seed = anomaly_seed_base
	failures += _expect(anomaly_seed_a != anomaly_seed_b, "anomaly spawns vary by galaxy seed")

	# combat / piracy / bounty contracts
	Game.reset_run()
	failures += _expect(DB.salvage_size_for_hp(60.0) == "small"
		and DB.salvage_size_for_hp(140.0) == "medium"
		and DB.salvage_size_for_hp(220.0) == "medium"
		and DB.salvage_size_for_hp(300.0) == "large", "bounty salvage scales with ship size")
	failures += _expect(int(DB.salvage_tier("large").get("rolls", 0)) >
		int(DB.salvage_tier("small").get("rolls", 0)), "larger wrecks roll more salvage")
	Game.cargo_capacity = 400
	# Medium wrecks can legitimately roll the 0-2 hull-plate range twice and drop
	# nothing. Retry a few kills so the test checks the drop path, not one
	# unlucky RNG outcome.
	var bounty_salvage := 0
	for _attempt in range(5):
		Game.register_kill("sol", "", 220.0)
		bounty_salvage = 0
		for id in Game.items:
			bounty_salvage += Game.item_count(String(id))
		if bounty_salvage > 0:
			break
	failures += _expect(bounty_salvage > 0, "bounty kill drops resources")

	# full cargo holds must not delete hostile salvage
	Game.reset_run()
	Game.cargo_capacity = 60
	Game.add_item_force("coal", 60)
	var overflow_result := {}
	for _attempt in range(12):
		overflow_result = Game.register_kill("sol", "", 220.0)
		if overflow_result is Dictionary \
				and not (overflow_result.get("overflow", {}) as Dictionary).is_empty():
			break
	var overflow_map: Dictionary = overflow_result.get("overflow", {}) \
		if overflow_result is Dictionary else {}
	failures += _expect(not overflow_map.is_empty(),
		"full cargo holds report hostile salvage overflow instead of deleting it")
	var drops_before := cargo_drops.size()
	var spawned_pods := spawn_salvage_overflow(overflow_map, Vector2(100.0, -80.0))
	failures += _expect(spawned_pods > 0 and cargo_drops.size() == drops_before + spawned_pods,
		"overflow hostile salvage drops as recoverable pods")
	if cargo_drops.size() > drops_before:
		var overflow_pod = cargo_drops[cargo_drops.size() - 1]
		var pod_item := String(overflow_pod.item_id)
		var pod_amount := int(overflow_pod.amount)
		_collect_cargo_drop(overflow_pod)
		failures += _expect(is_instance_valid(overflow_pod) and int(overflow_pod.amount) == pod_amount
			and Game.item_count(pod_item) == 0,
			"full hold leaves overflow salvage pod in space")
		Game.remove_item("coal", 20)
		_collect_cargo_drop(overflow_pod)
		failures += _expect(Game.item_count(pod_item) >= pod_amount,
			"freed cargo space lets the overflow salvage pod be collected")
	else:
		failures += _expect(false, "salvage overflow pod exists")
	for i in range(cargo_drops.size() - 1, drops_before - 1, -1):
		var pod_node = cargo_drops[i]
		cargo_drops.remove_at(i)
		if is_instance_valid(pod_node):
			pod_node.queue_free()
	# destroyed hostiles hand overflow pods to the world through the kill path
	Game.reset_run()
	Game.cargo_capacity = 60
	Game.add_item_force("coal", 60)
	var combat_drops_before := cargo_drops.size()
	var combat_pod_spawned := false
	for attempt in range(10):
		var overflow_hostile: Variant = CombatShipScript.new()
		overflow_hostile.configure(self, "hostile", "", "sol", 0)
		overflow_hostile.hp_max = 220.0
		overflow_hostile.hp = 1.0
		overflow_hostile.position = Vector2(300.0 + float(attempt) * 12.0, -200.0)
		if world_root != null and is_instance_valid(world_root):
			world_root.add_child(overflow_hostile)
		else:
			add_child(overflow_hostile)
		overflow_hostile.take_damage(50.0)
		if cargo_drops.size() > combat_drops_before:
			combat_pod_spawned = true
			break
	failures += _expect(combat_pod_spawned,
		"destroyed hostiles drop overflow salvage pods in the world")
	for i in range(cargo_drops.size() - 1, combat_drops_before - 1, -1):
		var pod_node = cargo_drops[i]
		cargo_drops.remove_at(i)
		if is_instance_valid(pod_node):
			pod_node.queue_free()

	# pirates pick nearby NPC traffic, not only the player
	var pirate_test: Variant = CombatShipScript.new()
	pirate_test.configure(self, "hostile", "", "sol", 0)
	add_child(pirate_test)
	var npc_target: Variant = NpcShipScript.new()
	npc_target.configure(self, "concord", "trader", "sol")
	add_child(npc_target)
	if is_instance_valid(ship):
		pirate_test.global_position = ship.global_position + Vector2(10, 0)
		npc_target.global_position = ship.global_position + Vector2(90, 0)
	var picked_target = pirate_test._hostile_target()
	failures += _expect(picked_target == npc_target, "pirates target nearby NPC ships")
	var npc_hp := float(npc_target.hp)
	npc_target.take_damage(5.0)
	failures += _expect(is_equal_approx(float(npc_target.hp), npc_hp - 5.0),
		"NPC ships take pirate damage")
	pirate_test.queue_free()
	npc_target.queue_free()

	Game.reset_run()
	failures += _expect(is_equal_approx(Game.shield, Game.shield_max), "shield starts full")
	Game.damage_player(10.0)
	failures += _expect(Game.shield < Game.shield_max, "damage drains the shield first")
	failures += _expect(is_equal_approx(Game.hull, Game.hull_max), "shield absorbs before hull")
	Game.damage_player(9999.0)
	failures += _expect(Game.hull < Game.hull_max, "overwhelming damage reaches the hull")

	# combat lock: weapon fire holds the state for ten seconds and blocks docking
	Game.reset_run()
	failures += _expect(Game.can_dock() and not Game.in_combat, "docking is available out of combat")
	Game.enter_combat("test fire")
	failures += _expect(Game.in_combat and not Game.can_dock()
		and is_equal_approx(Game.combat_timer, Game.COMBAT_HOLD_SECONDS),
		"weapon fire locks docking for ten seconds")
	Game._tick_combat(9.0)
	failures += _expect(Game.in_combat and not Game.can_dock(),
		"combat persists nine seconds after the last shot")
	Game._tick_combat(1.5)
	failures += _expect(not Game.in_combat and Game.can_dock(),
		"combat clears ten seconds after the last shot")
	Game.enter_combat("first shot")
	Game._tick_combat(6.0)
	Game.enter_combat("next shot")
	failures += _expect(is_equal_approx(Game.combat_timer, Game.COMBAT_HOLD_SECONDS),
		"weapon fire refreshes the combat timer")
	Game.clear_combat()
	failures += _expect(Game.can_dock(), "combat clears when the ship docks")
	Game.reset_run()
	Game.damage_player(5.0)
	failures += _expect(Game.in_combat, "incoming fire enters combat")

	Game.reset_run()
	failures += _expect(Game.accept_contract("c_bounty_pirates"), "accept a bounty contract")
	for i in range(3):
		Game.register_kill("sol", "")
	failures += _expect(Game.kills == 3, "kill counter tracks raiders")
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_bounty_pirates")), "bounty is ready")
	failures += _expect(Game.turn_in_contract("c_bounty_pirates"), "turn in the bounty")

	# Dynamic NPC bounty: progress must be tied to the accepted contract, not
	# unrelated lifetime kill totals or stale save metadata.
	Game.reset_run()
	var npc_bounty := {
		"id": "dyn_kills_test", "type": "bounty", "tier": 0,
		"title": "NPC Pirate Sweep", "item": "kills", "amount": 2,
		"reward": 500, "rep": 2, "time_limit": 600,
		"requires": [], "dynamic": true, "npc_offer": true,
	}
	Game.dynamic_contracts.append(npc_bounty)
	DB.contracts.append(npc_bounty)
	DB._contract_index["dyn_kills_test"] = npc_bounty
	failures += _expect(Game.accept_contract("dyn_kills_test"), "accept a dynamic NPC bounty")
	Game.register_kill("sol", "")
	Game.register_kill("sol", "")
	failures += _expect(int(Game.contract_progress(npc_bounty).get("have", 0)) == 2,
		"dynamic NPC bounty tracks pirate kills")
	failures += _expect(Game.can_turn_in_contract(npc_bounty),
		"dynamic NPC bounty completes after two kills")
	failures += _expect(Game.turn_in_contract("dyn_kills_test"),
		"turn in the dynamic NPC bounty")

	# price history / trade planner
	Game.reset_run()
	Game.record_price_snapshot()
	failures += _expect(Game.price_history_for("sol", "food").size() >= 1, "price history records snapshots")
	Game.record_price_snapshot()
	failures += _expect(Game.price_history_for("sol", "food").size() >= 2, "price history accumulates")
	failures += _expect(Game.price_trend("sol", "food") in ["UP", "DOWN", "FLAT"], "price trend resolves")
	Game.discovered_systems.append("proxima")
	Game.record_price_snapshot()
	var routes := Game.best_trade_routes(4)
	failures += _expect(not routes.is_empty(), "trade planner finds a live route")
	failures += _expect(not routes.is_empty() and int(routes[0]["margin"]) > 0, "trade route has positive margin")

	# smuggling / black market
	Game.reset_run()
	Game.credits = 20000
	failures += _expect(Game.buy_contraband("narcotics", 2), "buy contraband on the black market")
	failures += _expect(Game.item_count("narcotics") == 2, "contraband enters the hold")
	failures += _expect(Game.heat_for("sol") > 0.0, "contraband raises system heat")
	failures += _expect(Game.enforcement_chance("sol") > 0.0, "customs risk is computed")
	var bm_sell := Game.black_market_sell_price("narcotics")
	var bm_before := Game.credits
	failures += _expect(Game.sell_contraband("narcotics", 2) == bm_sell * 2, "black market sale prices contraband")
	failures += _expect(Game.credits >= bm_before + bm_sell * 2, "black market sale pays credits")
	failures += _expect(Game.enforcement_scan("sol") == false, "customs ignores a clean hold")

	# narrative campaign
	Game.reset_run()
	failures += _expect(String(Game.campaign_current().get("id", "")) == "ch_first_light", "campaign starts at first light")
	Game.mined_total = 25
	Game.bump()
	failures += _expect(Game.campaign_index == 1, "campaign advances when the goal is met")
	failures += _expect("ch_first_light" in Game.campaign_completed, "campaign step is recorded")

	# First Light: the introduction campaign teaches the first loop
	Game.reset_run()
	var intro_mission := String(Game.story_overview()[0].get("mission_id", ""))
	failures += _expect(Game.accept_contract(intro_mission), "First Light operation accepts")
	Game.add_item_force("hematite", 12)
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id(intro_mission)),
		"First Light mining objective tracks the intro loop")
	failures += _expect(Game.turn_in_contract(intro_mission), "First Light chapter turns in")
	failures += _expect(Game.story_has_flag("intro_launched"), "First Light sets its character/control flag")

	# storylines: First Light introduction, then the three long arcs
	Game.reset_run()
	failures += _expect(DB.storylines.size() == 4, "four storylines load")
	failures += _expect(not DB.enemy_data("cinder_corvette").is_empty(), "story enemy archetypes load")
	var npc_tint := String(DB.balance.get("npc_ship_color", ""))
	if not npc_tint.is_empty():
		var tinted_combat: Variant = CombatShipScript.new()
		tinted_combat.configure(self, "hostile", "", "sol", 0)
		failures += _expect(tinted_combat.color == Color(npc_tint),
			"test server mod tints combat NPC ships")
		tinted_combat.free()
		var tinted_civilian: Variant = NpcShipScript.new()
		tinted_civilian.configure(self, "concord", "trader", "sol")
		failures += _expect(tinted_civilian.color == Color(npc_tint),
			"test server mod tints civilian NPC ships")
		tinted_civilian.free()
	var story_rows := Game.story_overview()
	failures += _expect(story_rows.size() == 4 and String(story_rows[0].get("id", "")) == "intro_campaign",
		"story overview exposes the introduction campaign first")
	failures += _expect(not bool(story_rows[0].get("locked", true))
		and bool(story_rows[1].get("locked", false))
		and bool(story_rows[2].get("locked", false))
		and bool(story_rows[3].get("locked", false)),
		"the three long arcs are locked behind First Light")
	var story_hud: Variant = HUD.new()
	add_child(story_hud)
	story_hud._set_log_mode("story")
	failures += _expect(story_hud._campaign_tab == null and story_hud._story_tab != null,
		"mission log folds campaign into objectives")
	failures += _expect(story_hud._objectives_tab.visible and story_hud._contracts_tab.visible
		and story_hud._story_tab.visible,
		"mission log shows all navigation tabs")
	story_hud._set_log_mode("objectives")
	var campaign_shown := false
	var required_shown := false
	var prose_hint_shown := false
	for label in story_hud._objectives_box.get_children():
		if not label is Label:
			continue
		if String(label.text).contains("CAMPAIGN"):
			campaign_shown = true
		if String(label.text).contains("Coal") and String(label.text).contains("10"):
			required_shown = true
		if String(label.text).contains("Coal is the first fuel"):
			prose_hint_shown = true
	failures += _expect(campaign_shown, "objectives view shows the campaign level")
	failures += _expect(required_shown, "selected objective shows required raw resources")
	failures += _expect(not prose_hint_shown, "selected objective omits long prose hint")
	story_hud._set_log_mode("story")
	failures += _expect(story_hud._log_progress_label != null
		and not story_hud._log_progress_label.text.is_empty(),
		"mission log pins progress above the footer")
	var active_tab_sb := story_hud._story_tab.get_theme_stylebox("normal") as StyleBoxFlat
	var idle_tab_sb := story_hud._objectives_tab.get_theme_stylebox("normal") as StyleBoxFlat
	failures += _expect(active_tab_sb != null and idle_tab_sb != null
		and active_tab_sb.bg_color.a > idle_tab_sb.bg_color.a,
		"mission log tabs highlight the open tab")
	var locked_header_visible := false
	var locked_name_visible := false
	for node in story_hud._objectives_box.get_children():
		if not node is Label:
			continue
		var text := String((node as Label).text)
		if "LOCKED" in text:
			locked_header_visible = true
		for row in story_rows:
			if bool(row.get("locked", false)) \
					and String(row.get("name", "")).to_upper() in text:
				locked_name_visible = true
	failures += _expect(not locked_header_visible, "mission log hides locked storylines")
	failures += _expect(not locked_name_visible, "mission log omits locked storyline names")
	var objective_text := String(story_hud._objectives_tab.text)
	var text_parts := objective_text.split(" ")
	var displayed_count := int(text_parts[text_parts.size() - 1]) if not text_parts.is_empty() else 0
	failures += _expect(displayed_count >= 0 and displayed_count <= 4,
		"mission log counts only displayed objectives")
	failures += _expect(story_hud._personal_button != null and story_hud._personal_menu != null
		and story_hud._personal_menu.get_item_count() == 4,
		"mission log exposes the personal avatar menu")
	story_hud.set_mining_mode(true)
	failures += _expect(story_hud._log_layer.visible, "mission log stays visible in mining view")
	story_hud.set_mining_mode(false)
	story_hud.queue_free()
	Game.story_state.progress["intro_campaign"] = 4
	failures += _expect(Game.story_choose("intro_campaign", "concord"), "First Light closing choice applies")
	failures += _expect(Game.story_has_flag("intro_campaign_complete"), "First Light sets the completion flag")
	Game._story.ensure_chapter_missions()
	failures += _expect(not bool(Game.story_overview()[1].get("locked", true))
		and not bool(Game.story_overview()[2].get("locked", true))
		and not bool(Game.story_overview()[3].get("locked", true)),
		"First Light unlocks all three long arcs")
	var qs_mission := String(Game.story_overview()[1].get("mission_id", ""))
	failures += _expect(not DB.contract_by_id(qs_mission).is_empty(), "quiet signal posts its first operation")
	failures += _expect(Game.accept_contract(qs_mission), "story operation accepts outside contract slots")
	Game.scan_anomaly("sol", "story_test_site", "ghost_beacon")
	var story_contract := DB.contract_by_id(qs_mission)
	failures += _expect(bool(Game.contract_progress(story_contract).get("done", false)),
		"story operation tracks its objective")
	failures += _expect(Game.turn_in_contract(qs_mission), "story operation turns in")
	failures += _expect(int(Game.story_overview()[1].get("index", 0)) == 1,
		"story chapter advances on turn-in")
	failures += _expect(Game.story_has_flag("quiet_signal_started"), "story chapter sets flags")
	failures += _expect(Game.story_codex_entries().size() >= 1, "story chapter unlocks codex")
	var silent_gate := Game.jump_gate("silent_verge")
	failures += _expect(String(silent_gate.get("kind", "")) == "story", "silent reach is story-gated")
	Game.story_set_flag("quiet_signal_reach")
	failures += _expect(Game.jump_gate("silent_verge").is_empty(), "story flag unlocks silent reach")
	var scanned_before := Game.signal_scanned_count()
	var pending_before := Game.pending_signal_count("sol")
	var signal_result := Game.scan_signal_node("qs_sol_relay")
	failures += _expect(not signal_result.is_empty() and Game.signal_scanned_count() == scanned_before + 1,
		"signal node scan records lattice progress")
	failures += _expect(Game.pending_signal_count("sol") == pending_before - 1,
		"scanned signal nodes leave the star map")
	failures += _expect(Game.signal_sites_for("sol").size() >= 1, "signal sites bind to their system")
	var signal_test: Variant = SignalNodeScript.new()
	signal_test.configure({ "id": "qs_test", "system": "sol", "x": 1.0, "y": 1.0, "name": "Test Echo" })
	add_child(signal_test)
	failures += _expect(signal_test.is_in_group("signal_nodes"), "signal node marker instantiates")
	signal_test.queue_free()

	Game.reset_run()
	Game.story_set_flag("cinder_war_open")
	Game.story_state.war["proxima"]["intensity"] = 0.5
	Game.story_state.war["proxima"]["target_intensity"] = 0.5
	failures += _expect(Game.war_active("proxima"), "cinder war activates a front")
	failures += _expect(Game.system_risk("proxima") > float(DB.system_data("proxima").get("risk", 0.0)),
		"war fronts raise system risk")
	var war_kills_before := Game.war_kills()
	Game.register_kill("proxima")
	failures += _expect(Game.war_kills() == war_kills_before + 1, "war kills track on the frontline")
	failures += _expect(Game.war_price_modifier("proxima", "steel") > 0.0, "war raises component prices")
	var war_enemy := DB.enemy_data("cinder_corvette")
	failures += _expect(not war_enemy.is_empty() and float(war_enemy.get("shield", 0.0)) > 0.0,
		"war enemy archetype carries a shield")

	Game.reset_run()
	var need_before := float(Game.station_state("proxima").get("needs", {}).get("medicine", 0.0))
	Game.add_item_force("medicine", 4)
	var delivered := Game.deliver_station_supply("proxima", "medicine", 2)
	var need_after := float(Game.station_state("proxima").get("needs", {}).get("medicine", 0.0))
	failures += _expect(delivered and need_after < need_before, "station supply delivery lowers a need")
	failures += _expect(Game.station_supply_count() == 2, "station supply counter tracks ledger progress")
	failures += _expect(Game.station_need_modifier("proxima", "medicine") > 0.0, "station needs raise local prices")
	Game.story_state.stations["proxima"]["charter"] = "independent"
	failures += _expect(Game.station_charter_modifier("proxima", "food") < 0.0,
		"station charters change trade rules")

	Game.story_state.progress["quiet_signal"] = 5
	Game.story_set_flag("intro_campaign_complete")
	failures += _expect(Game.story_choose("quiet_signal", "broadcast"), "story decision applies")
	failures += _expect(Game.story_has_flag("quiet_signal_broadcast"), "story decision sets ending flag")
	failures += _expect(bool(Game.story_overview()[1].get("completed", false)), "story decision completes the arc")

	Game.reset_run()
	Game.story_set_flag("quiet_signal_started")
	Game.story_state.progress["quiet_signal"] = 2
	Game.story_state.seen_dialogue.append("dialogue_persist_test")
	var saved_story := Game.to_dict()
	Game.story_state = {}
	Game.from_dict(saved_story)
	failures += _expect(Game.story_has_flag("quiet_signal_started")
		and int(Game.story_overview()[1].get("index", 0)) == 2,
		"story state survives save/load")
	failures += _expect("dialogue_persist_test" in Game.story_state.seen_dialogue,
		"dialogue history survives save/load")

	Game.current_station_key = "sol:Vesta Station"
	Game.reset_run()
	failures += _expect(Game.current_station_key.is_empty(), "reset clears stale station context")
	Game.story_state.progress["quiet_signal"] = 3
	Game.reset_run()
	var reset_story: Dictionary = Game.story_overview()[0]
	failures += _expect(int(reset_story.get("index", -1)) == 0
		and String(reset_story.get("mission_id", "")) == "story_intro_campaign_1",
		"reset restores the first introduction operation")

	Game.reset_run()
	Game.story_state.progress["cinder_war"] = 4
	Game.story_set_flag("intro_campaign_complete")
	Game.story_set_flag("quiet_signal_started")
	Game.story_set_flag("cinder_war_open")
	Game.story_set_flag("cinder_war_escalated")
	Game.story_set_flag("cinder_false_flag")
	Game.story_set_flag("cinder_aftermath_ready")
	Game._story.ensure_chapter_missions()
	var cinder_row: Dictionary = {}
	for row in Game.story_overview():
		if String(row.get("id", "")) == "cinder_war":
			cinder_row = row
			break
	failures += _expect(bool(cinder_row.get("can_accept", false)),
		"epilogue story mission remains acceptable after its flag is set")
	var cinder_mission := String(cinder_row.get("mission_id", ""))
	failures += _expect(Game.accept_contract(cinder_mission)
		and Game.turn_in_contract(cinder_mission)
		and Game.story_has_flag("cinder_epilogue"),
		"epilogue story mission can be accepted and completed")

	# character dialogue, intro sequence, docked prompts and mission callbacks
	Game.reset_run()
	failures += _expect(DB.characters.size() >= 8, "character roster loads")
	failures += _expect(not DB.dialogue_section("intro").is_empty(), "intro dialogue is authored")
	var dialogue_hud: Variant = HUD.new()
	add_child(dialogue_hud)
	Game.queue_dialogue([{
		"id": "dialogue_ui_test", "speaker": "ilo", "speaker_name": "Archivist Ilo",
		"speaker_role": "Survey Desk", "text": "Comms panel test.", "dialogue_source": "intro",
		"speaker_portrait": "res://assets/portraits/ilo.svg",
		"scene": "res://assets/scenes/vesta_station.svg",
	}], "intro")
	failures += _expect(dialogue_hud._dialogue_panel.visible and dialogue_hud._dialogue_dim.visible,
		"comms panel renders character dialogue with a modal backdrop")
	failures += _expect(dialogue_hud._dialogue_portrait.visible and dialogue_hud._dialogue_scene.visible,
		"comms panel renders portrait and scene art")
	Game.clear_dialogue()
	failures += _expect(not dialogue_hud._dialogue_panel.visible and not dialogue_hud._dialogue_dim.visible,
		"closing the last transmission releases the modal backdrop")
	dialogue_hud.queue_free()
	Game.reset_run()
	failures += _expect(Game.start_intro_dialogue() and Game.dialogue_busy()
		and not String(Game.dialogue_active.get("speaker_name", "")).is_empty(),
		"intro sequence queues character transmissions")
	var intro_line := String(Game.dialogue_active.get("id", ""))
	failures += _expect(intro_line in Game.story_state.seen_dialogue, "intro dialogue is marked seen")
	Game.clear_dialogue()
	failures += _expect(not Game.dialogue_busy(), "dialogue can be skipped")
	Game.reset_run()
	var intro_brief := String(Game.story_overview()[0].get("mission_id", ""))
	var intro_accept := Game.accept_contract(intro_brief)
	failures += _expect(intro_accept and Game.dialogue_busy()
		and Game.dialogue_source == "mission",
		"story mission queues a character briefing")
	Game.clear_dialogue()
	Game.story_state.last_docked_prompt = -1000.0
	Game.on_docked("sol")
	failures += _expect(Game.dialogue_busy()
		and String(Game.dialogue_active.get("dialogue_source", "")) == "docked",
		"docked prompt reaches the comms panel")
	var first_dock_line := String(Game.dialogue_active.get("id", ""))
	Game.clear_dialogue()
	Game.story_state.last_docked_prompt = -1000.0
	Game.on_docked("sol")
	failures += _expect(Game.dialogue_busy()
		and String(Game.dialogue_active.get("id", "")) != first_dock_line,
		"docked prompts advance without skipping lines")
	Game.clear_dialogue()
	Game.story_state.last_docked_prompt = Game.playtime
	Game.on_docked("sol")
	failures += _expect(not Game.dialogue_busy(), "docked prompts respect their cooldown")
	Game.queue_objective_dialogue("first_haul")
	failures += _expect(Game.dialogue_busy()
		and String(Game.dialogue_active.get("speaker_name", "")) == "Rine Okada",
		"objective completion queues character text")
	Game.clear_dialogue()
	Game.queue_campaign_dialogue("ch_first_light")
	failures += _expect(Game.dialogue_busy() and Game.dialogue_source == "campaign",
		"campaign completion queues character text")
	Game.clear_dialogue()
	Game.on_contract_completed({ "type": "delivery" })
	failures += _expect(Game.dialogue_busy(), "contract completion queues character text")
	Game.clear_dialogue()
	Game.story_state.progress["quiet_signal"] = 5
	Game.story_set_flag("intro_campaign_complete")
	Game.story_choose("quiet_signal", "broadcast")
	failures += _expect(Game.dialogue_busy()
		and String(Game.dialogue_active.get("dialogue_source", "")) == "ending",
		"story ending queues character text")
	Game.clear_dialogue()

	# localisation and controller bindings
	failures += _expect(Loc.t("tab.refine", "Refine") == "Refine", "localisation resolves English")
	Loc.set_language("es")
	failures += _expect(Loc.t("tab.refine", "Refine") == "Refinar", "localisation switches language")
	failures += _expect(Loc.localize("FACTORY FLOOR") == "PLANTA INDUSTRIAL", "text localisation covers factory UI")
	Loc.set_language("en")
	failures += _expect(InputMap.action_get_events("fire").size() >= 2, "fire action has keyboard and gamepad bindings")
	failures += _expect(InputMap.has_action("tab_left") and InputMap.has_action("tab_right"), "gamepad tab actions exist")
	failures += _expect(InputMap.has_action("factory_rotate"), "gamepad factory rotate action exists")
	failures += _expect(InputMap.has_action("pause")
		and InputMap.action_get_events("pause").size() >= 2,
		"pause action has keyboard and gamepad bindings")
	failures += _expect(String(ProjectSettings.get_setting("display/window/stretch/aspect", "")) == "keep_height",
		"mobile-safe stretch uses keep_height for wide phone screens")
	failures += _expect(int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == 4,
		"handheld orientation is sensor landscape")
	var touch_test = TouchControlsScript.new()
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 20
	add_child(touch_layer)
	touch_layer.add_child(touch_test)
	failures += _expect(not touch_test.enabled and touch_test._buttons.size() == 7,
		"touch overlay builds its action cluster and stays off on desktop")
	var fire_btn: TouchScreenButton = touch_test._touch_buttons.get("btn:fire", null)
	failures += _expect(fire_btn != null and fire_btn.action == "fire" and fire_btn.shape != null,
		"touch FIRE is a real TouchScreenButton action")
	var jump_btn: TouchScreenButton = touch_test._touch_buttons.get("btn:jump", null)
	failures += _expect(jump_btn != null and jump_btn.action == "jump",
		"touch JUMP is a real TouchScreenButton action")
	failures += _expect(touch_test._touch_buttons.size() == 7,
		"touch action cluster has fire, mine, scan, dock, jump, auto and pause")
	touch_test.visible = true
	touch_test._visible_now = true
	touch_test._layout(touch_test._viewport_size())
	var xform := get_viewport().get_final_transform()
	var fire_pos := Vector2(touch_test._buttons[0]["pos"])
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 11
	touch_down.pressed = true
	touch_down.position = xform * fire_pos
	get_viewport().push_input(touch_down)
	failures += _expect(Input.is_action_pressed("fire"),
		"a real viewport touch reaches the FIRE button")
	failures += _expect(touch_test._pressed_visual.has("btn:fire"),
		"touch button shows a pressed state")
	failures += _expect(touch_test._stick_index == -1,
		"an action touch does not capture the movement stick")
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 11
	touch_up.pressed = false
	touch_up.position = xform * fire_pos
	get_viewport().push_input(touch_up)
	failures += _expect(not Input.is_action_pressed("fire"),
		"a real viewport touch release clears FIRE")
	failures += _expect(not touch_test._pressed_visual.has("btn:fire"),
		"touch button clears its pressed state")
	# Analog stick: up-right = thrust + turn right.
	var stick_pos: Vector2 = touch_test._stick_center + Vector2(0.75, -0.75) * touch_test._stick_radius
	var stick_down := InputEventScreenTouch.new()
	stick_down.index = 12
	stick_down.pressed = true
	stick_down.position = xform * stick_pos
	get_viewport().push_input(stick_down)
	failures += _expect(Input.is_action_pressed("thrust") and Input.is_action_pressed("turn_right"),
		"a real viewport touch drives the analog stick")
	failures += _expect(not Input.is_action_pressed("turn_left"),
		"the analog stick does not press the opposite turn")
	# Drag to down-right = brake + turn right.
	var stick_drag := InputEventScreenDrag.new()
	stick_drag.index = 12
	stick_drag.position = xform * (touch_test._stick_center + Vector2(0.75, 0.75) * touch_test._stick_radius)
	get_viewport().push_input(stick_drag)
	failures += _expect(Input.is_action_pressed("brake") and not Input.is_action_pressed("thrust")
		and Input.is_action_pressed("turn_right"),
		"the analog stick drag updates thrust/brake and turn")
	var stick_up := InputEventScreenTouch.new()
	stick_up.index = 12
	stick_up.pressed = false
	stick_up.position = xform * (touch_test._stick_center + Vector2(0.75, 0.75) * touch_test._stick_radius)
	get_viewport().push_input(stick_up)
	failures += _expect(not Input.is_action_pressed("thrust") and not Input.is_action_pressed("brake")
		and not Input.is_action_pressed("turn_right") and touch_test._stick_index == -1,
		"releasing the analog stick clears movement actions")
	# Focus loss must clear a held stick and a held action button.
	var hold_fire := InputEventScreenTouch.new()
	hold_fire.index = 13
	hold_fire.pressed = true
	hold_fire.position = xform * fire_pos
	get_viewport().push_input(hold_fire)
	var hold_stick := InputEventScreenTouch.new()
	hold_stick.index = 14
	hold_stick.pressed = true
	hold_stick.position = xform * (touch_test._stick_center + Vector2(-0.75, -0.75) * touch_test._stick_radius)
	get_viewport().push_input(hold_stick)
	failures += _expect(Input.is_action_pressed("fire") and Input.is_action_pressed("thrust")
		and Input.is_action_pressed("turn_left"),
		"analog stick and action button work together")
	touch_test._release_all()
	failures += _expect(not Input.is_action_pressed("fire") and not Input.is_action_pressed("thrust")
		and not Input.is_action_pressed("turn_left") and touch_test._stick_index == -1
		and not fire_btn.is_pressed(),
		"release_all clears a held stick and button after focus loss")
	touch_test._visible_now = false
	touch_test.visible = false
	touch_layer.queue_free()
	Game.force_mobile = true
	Game.apply_ui_scale()
	var requested_scale := float(Game.settings.get("ui_scale", 1.0))
	var mobile_scale := clampf(requested_scale, 0.85, 1.15)
	var expected_design := Vector2i(roundi(1280.0 / mobile_scale), roundi(720.0 / mobile_scale))
	failures += _expect(get_window().content_scale_size == expected_design,
		"mobile UI uses a 1280x720 design surface")
	var mobile_hud: Variant = HUD.new()
	add_child(mobile_hud)
	failures += _expect(mobile_hud._log_expanded == false
		and mobile_hud._log_toggle.visible and not mobile_hud._objectives_scroll.visible,
		"mobile mission log starts collapsed")
	failures += _expect(not mobile_hud._platform_label.visible,
		"mobile status card hides property prose")
	var mobile_vp: Vector2 = get_viewport().get_visible_rect().size
	failures += _expect(mobile_hud._minimap.position.x > mobile_vp.x * 0.5,
		"mobile minimap sits in the top-right corner")
	mobile_hud._toggle_log()
	failures += _expect(mobile_hud._log_expanded and mobile_hud._objectives_scroll.visible
		and mobile_hud._objectives_panel.mouse_filter == Control.MOUSE_FILTER_STOP,
		"mobile mission log expands and blocks touches behind it")
	mobile_hud._toggle_log()
	failures += _expect(not mobile_hud._log_expanded and not mobile_hud._objectives_scroll.visible,
		"mobile mission log collapses again")
	mobile_hud.queue_free()
	Game.force_mobile = false
	Game.apply_ui_scale()
	var touch_mode_before := Game.touch_controls_mode()
	Game.cycle_touch_controls()
	var touch_mode_on := Game.touch_controls_mode()
	Game.cycle_touch_controls()
	var touch_mode_off := Game.touch_controls_mode()
	Game.cycle_touch_controls()
	failures += _expect(touch_mode_before == "auto" and touch_mode_on == "on"
		and touch_mode_off == "off" and Game.touch_controls_mode() == "auto",
		"touch controls setting cycles auto/on/off")
	failures += _expect(InputMap.has_action("save_game") and InputMap.has_action("load_game")
		and InputMap.has_action("help") and InputMap.has_action("jump"),
		"documented hotkeys are bound")
	failures += _expect(Game.rebind_action("autopilot", KEY_Z), "rebind an action")
	failures += _expect(int(Game.key_bindings.get("autopilot", 0)) == KEY_Z, "rebound key is stored")

	# large static asteroids / remote mining platforms
	Game.reset_run()
	failures += _expect(DB.system_data("sol").get("large_asteroids", []).size() >= 2, "Sol has large static asteroids")
	Game.register_platform_site("sol", {
		"id": "selftest_site", "name": "Selftest Site", "ore": "hematite",
		"secondary": "coal", "reserve": 96, "yield": 4, "cycle": 1.0,
		"secondary_chance": 0.0,
	})
	failures += _expect(not Game.platform_deployed("sol", "selftest_site"), "platform starts offline")
	failures += _expect(Game.deploy_platform("sol", "selftest_site"), "deploy mining platform")
	failures += _expect(Game.platform_deployed("sol", "selftest_site"), "platform is online")
	Game.tick_platforms(1.0)
	failures += _expect(Game.platform_delivered("sol", "selftest_site") == 4, "platform ships one cycle of ore")
	failures += _expect(Game.platform_reserve("sol", "selftest_site") == 92, "platform reserve falls with output")
	failures += _expect(Game.storage_count("hematite", "sol") == 4, "platform delivers to station storage")
	for i in range(30):
		Game.tick_platforms(1.0)
	failures += _expect(Game.platform_reserve("sol", "selftest_site") == 0, "platform exhausts its reserve")
	failures += _expect(Game.platform_delivered("sol", "selftest_site") == 96, "platform delivery total accumulates")
	failures += _expect(Game.platform_summary("sol")["online"] == 1, "platform summary counts online rigs")

	# escort formations and standing orders
	Game.reset_run()
	failures += _expect(Game.escort_formation == "wedge" and Game.escort_order == "screen",
		"escort wing starts in wedge screening order")
	var wedge_slot := Game.escort_slot_offset(1)
	failures += _expect(Game.cycle_escort_formation() == "line", "escort formation cycles")
	var line_slot := Game.escort_slot_offset(1)
	failures += _expect(wedge_slot != line_slot and is_zero_approx(line_slot.y),
		"escort formations change slot offsets")
	failures += _expect(Game.cycle_escort_order() == "attack", "escort order cycles")
	failures += _expect(Game.escort_slot_offset(2) != Game.escort_slot_offset(0),
		"escort slots fan out by wing index")

	# planetary colonies
	Game.reset_run()
	Game.current_system = "proxima"
	Game.credits = 30000
	for id in ["steel", "hull_plate", "circuits"]:
		Game.add_item_force(id, 80)
	var colony_planets: Array = DB.system_data("proxima").get("planets", [])
	var colony_planet := String(colony_planets[0].get("name", "")) if not colony_planets.is_empty() else ""
	failures += _expect(not colony_planet.is_empty(), "Proxima has a colony site")
	var colony_ore := Game.colony_ore("proxima", colony_planet)
	failures += _expect(not colony_ore.is_empty() and Game.colony_level("proxima", colony_planet) == 0,
		"colony starts unbuilt with a deterministic ore")
	failures += _expect(Game.build_colony("proxima", colony_planet), "found a planetary colony")
	failures += _expect(Game.colony_level("proxima", colony_planet) == 1, "colony reaches level one")
	var colony_before := Game.storage_count(colony_ore, "proxima")
	Game.tick_colonies(Game.COLONY_CYCLE + 1.0)
	failures += _expect(Game.storage_count(colony_ore, "proxima") > colony_before,
		"colony ships ore into station storage")
	failures += _expect(Game.upgrade_colony("proxima", colony_planet), "upgrade a planetary colony")
	failures += _expect(Game.colony_level("proxima", colony_planet) == 2, "colony reaches level two")
	failures += _expect(Game.colony_summary("proxima")["count"] == 1, "colony summary counts sites")

	# multi-jump route plotting
	Game.reset_run()
	failures += _expect(not Game.add_jump_route(Game.current_system),
		"jump route ignores the current system")
	failures += _expect(Game.add_jump_route("proxima") and Game.add_jump_route("vega"),
		"jump route accepts discovered waypoints")
	failures += _expect(Game.jump_route_next() == "proxima", "jump route starts at the first waypoint")
	failures += _expect(Game.advance_jump_route("proxima"), "jump route advances after a fold")
	failures += _expect(Game.jump_route_next() == "vega", "jump route moves to the next waypoint")
	failures += _expect(Game.advance_jump_route("vega") and not Game.jump_route_active(),
		"jump route completes at the final waypoint")

	# host-authoritative social ledger (local fallback)
	Game.reset_run()
	Game.credits = 10000
	failures += _expect(Ledger.mode_label() == "LOCAL", "ledger falls back to local mode")
	failures += _expect(Ledger.create_corporation("Selftest Corp", "TST"),
		"create a local corporation")
	failures += _expect(String(Ledger.corporation_for(1).get("tag", "")) == "TST",
		"corporation membership is tracked")
	failures += _expect(Ledger.bank_deposit(500) and Ledger.corp_bank() == 500
		and Game.credits == 9500,
		"corporation bank accepts deposits")
	failures += _expect(Ledger.bank_withdraw(200) and Ledger.corp_bank() == 300
		and Game.credits == 9700,
		"corporation bank pays withdrawals")
	var ledger_contract_credits := Game.credits
	failures += _expect(Ledger.post_supply_contract("hematite", 5, 300),
		"post a supply contract")
	failures += _expect(Ledger.open_contracts().size() == 1
		and Game.credits == ledger_contract_credits - 300,
		"contract reward is escrowed")
	var contract_id := String(Ledger.open_contracts()[0].get("id", ""))
	failures += _expect(Ledger.cancel_contract(contract_id) and Game.credits == ledger_contract_credits,
		"cancelling a contract refunds escrow")
	var ledger_order_credits := Game.credits
	Game.add_item_force("hematite", 6)
	failures += _expect(Ledger.place_order("buy", "hematite", 2, 100, "sol"),
		"place a shared buy order")
	failures += _expect(Game.credits == ledger_order_credits - 200, "buy order escrows credits")
	var buy_id := String(Ledger.open_orders("sol")[0].get("id", ""))
	failures += _expect(Ledger.cancel_order(buy_id) and Game.credits == ledger_order_credits,
		"buy order cancellation refunds escrow")
	var sell_before := Game.item_count("hematite")
	failures += _expect(Ledger.place_order("sell", "hematite", 2, 100, "sol"),
		"place a shared sell order")
	failures += _expect(Game.item_count("hematite") == sell_before - 2,
		"sell order escrows cargo")
	var sell_id := String(Ledger.open_orders("sol")[0].get("id", ""))
	failures += _expect(Ledger.cancel_order(sell_id) and Game.item_count("hematite") == sell_before,
		"sell order cancellation returns cargo")
	var corp_id := String(Ledger.corporation_for(1).get("id", ""))
	Ledger.bank_deposit(2000)
	failures += _expect(Ledger.fortify_system("proxima"), "fortify a system")
	failures += _expect(Ledger.territory_influence("proxima", corp_id) == 10,
		"fortification adds corporation influence")
	Ledger.fortify_system("proxima")
	Ledger.fortify_system("proxima")
	failures += _expect(Ledger.territory_control("proxima") == corp_id,
		"highest influence controls the system")
	failures += _expect(Game.jump_cost_to("proxima")
		< int(DB.system_data("proxima").get("jump_cost", 0)),
		"control grants a jump discount")
	var ledger_data := Ledger.serialize()
	Ledger.deserialize({})
	failures += _expect(Ledger.corporations.is_empty(), "ledger state resets")
	Ledger.deserialize(ledger_data)
	failures += _expect(String(Ledger.corporation_for(1).get("tag", "")) == "TST",
		"ledger state serializes")
	failures += _expect(not Ledger.propose_trade(2, "hematite", 1, 10),
		"secure trade needs another pilot")
	Ledger.deserialize({})

	# contract danger rating uses player readiness and contract gates
	Game.reset_run()
	Game.credits = 10000
	Game.skill_points = 5
	var starter_danger := Game.contract_danger(DB.contract_by_id("c_hermatite"))
	failures += _expect(int(starter_danger.get("rating", 0)) >= 1
		and int(starter_danger.get("rating", 0)) <= 5
		and not String(starter_danger.get("label", "")).is_empty(),
		"contracts expose a danger rating")
	var rim_danger := Game.contract_danger(DB.contract_by_id("c_luxury_rim"))
	failures += _expect(int(rim_danger.get("rating", 0)) >= int(starter_danger.get("rating", 0)),
		"remote high-tier contracts rate more dangerous")
	var bounty_contract := DB.contract_by_id("c_bounty_raiders")
	var locked_danger := Game.contract_danger(bounty_contract)
	failures += _expect("command1" in locked_danger.get("missing", []),
		"danger rating reports missing contract requirements")
	var locked_readiness := float(locked_danger.get("readiness", 0.0))
	var locked_rating := int(locked_danger.get("rating", 0))
	failures += _expect(Game.learn_skill("command1"), "learn contract skill for danger test")
	failures += _expect(Game.acquire_module("pulse_laser"), "fit weapon module for danger test")
	var improved_danger := Game.contract_danger(bounty_contract)
	failures += _expect(float(improved_danger.get("readiness", 0.0)) > locked_readiness
		and int(improved_danger.get("rating", 0)) < locked_rating,
		"skills and equipment lower contract danger")

	# pirate clearance POIs and starter/core spawn pressure
	var spawn_cfg: Dictionary = DB.balance.get("spawns", {})
	var starter_interval: Array = spawn_cfg.get("starter_interval", [])
	var core_interval: Array = spawn_cfg.get("core_interval", [])
	failures += _expect(not starter_interval.is_empty() and not core_interval.is_empty()
		and float(starter_interval[0]) > float(core_interval[0])
		and int(spawn_cfg.get("starter_cap", 99)) < int(spawn_cfg.get("core_cap", 0)),
		"starter pirate pressure is lower than core systems")
	var clearance_events: Array = []
	var clearance_cb := func(cid: String, _system: String, _amount: int): clearance_events.append(cid)
	Game.pirate_clearance_requested.connect(clearance_cb)
	Game.reset_run()
	failures += _expect(Game.accept_contract("c_bounty_pirates"), "accept a pirate clearance mission")
	failures += _expect("c_bounty_pirates" in clearance_events, "clearance mission requests a pirate POI")
	Game.pirate_clearance_requested.disconnect(clearance_cb)
	var clear_site := Game.ensure_clearance_site("c_bounty_pirates", "sol")
	var clear_site_again := Game.ensure_clearance_site("c_bounty_pirates", "sol")
	var clear_pos := Vector2(float(clear_site.get("x", 0.0)), float(clear_site.get("y", 0.0)))
	failures += _expect(clear_pos.length() >= 2400.0 and clear_pos.length() <= 3800.0
		and is_equal_approx(clear_pos.x, float(clear_site_again.get("x", 0.0)))
		and is_equal_approx(clear_pos.y, float(clear_site_again.get("y", 0.0))),
		"clearance POI is generated deterministically in-system")
	Game.mark_clearance_spawned("c_bounty_pirates")
	failures += _expect(bool(Game.clearance_site("c_bounty_pirates").get("spawned", false)),
		"clearance POI records that its pirate pack spawned")
	Game.clear_clearance_site("c_bounty_pirates")
	failures += _expect(Game.clearance_site("c_bounty_pirates").is_empty(),
		"clearance POI clears with its contract")
	var poi_test: Variant = PiratePoiScript.new()
	poi_test.configure("clearance_test", "Clearance Test", 360.0)
	add_child(poi_test)
	failures += _expect(poi_test.is_in_group("pirate_pois") and poi_test.contract_id == "clearance_test",
		"clearance POI marker instantiates")
	poi_test.queue_free()
	Game.reset_run()

	# contracts: manual turn-in, deadlines and quick-turn bonuses
	Game.reset_run()
	failures += _expect(Game.accept_contract("c_hermatite"), "accept extraction contract")
	Game.add_item_force("hematite", 40)
	failures += _expect(not ("c_hermatite" in Game.completed_contracts), "contract waits for manual turn-in")
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_hermatite")), "extraction contract is ready")
	Game.completed.append("market_presence")
	Game.completed.append("first_contract")
	var contract_credits := Game.credits
	var quick_bonus := Game.contract_quick_bonus("c_hermatite")
	failures += _expect(quick_bonus > 0, "quick-turn bonus was rolled")
	failures += _expect(Game.turn_in_contract("c_hermatite"), "turn in extraction contract")
	failures += _expect("c_hermatite" in Game.completed_contracts, "extraction contract completes on turn-in")
	failures += _expect(Game.item_count("hematite") == 0, "extraction contract consumes cargo")
	var contract_reward := int(DB.contract_by_id("c_hermatite").get("reward", 0))
	failures += _expect(Game.credits == contract_credits + contract_reward + quick_bonus,
		"turn-in pays reward plus quick bonus")
	failures += _expect(Game.reputation == 3, "contract pays reputation")
	failures += _expect(Game.faction_rep("concord") > 0, "contract build faction standing")

	Game.reset_run()
	failures += _expect(Game.accept_contract("c_hermatite"), "accept extraction contract for storage turn-in")
	Game.add_item_force("hematite", 40)
	Game.deposit_item("hematite", 40)
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_hermatite")),
		"extraction contract accepts station storage")
	failures += _expect(Game.turn_in_contract("c_hermatite"),
		"turn in extraction contract from station storage")
	failures += _expect(Game.storage_count("hematite", "sol") == 0,
		"extraction contract consumes station storage")

	Game.reset_run()
	failures += _expect(Game.accept_contract("c_ice"), "accept extraction contract for cargo turn-in")
	Game.add_item_force("ice", 30)
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_ice")),
		"extraction contract accepts ship cargo")
	failures += _expect(Game.turn_in_contract("c_ice"), "turn in extraction contract from ship cargo")
	failures += _expect(Game.item_count("ice") == 0, "extraction contract consumes ship cargo")
	Game.reset_run()

	Game.reset_run()
	failures += _expect(Game.accept_contract("c_food_sol"), "accept delivery contract")
	Game.add_item_force("food", 12)
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_food_sol")), "delivery contract ready in system")
	failures += _expect(Game.turn_in_contract("c_food_sol"), "turn in delivery contract")
	failures += _expect("c_food_sol" in Game.completed_contracts, "delivery contract completes on turn-in")
	failures += _expect(Game.item_count("food") == 0, "delivery consumes goods")

	# processing contracts only count output produced after acceptance and consume it
	Game.reset_run()
	Game.crafted_by_item["steel"] = 20
	Game.add_item_force("steel", 20)
	failures += _expect(Game.accept_contract("c_steel"), "accept processing contract")
	failures += _expect(not Game.can_turn_in_contract(DB.contract_by_id("c_steel")),
		"processing contract ignores prior lifetime output")
	Game.crafted_by_item["steel"] = 28
	Game.add_item_force("steel", 8)
	failures += _expect(Game.can_turn_in_contract(DB.contract_by_id("c_steel")),
		"processing contract counts new production")
	failures += _expect(Game.turn_in_contract("c_steel"), "turn in processing contract")
	failures += _expect(Game.item_count("steel") == 20, "processing contract consumes delivered output")

	# shortage contracts cannot be supplied from the same local market
	Game.reset_run()
	Game.credits = 100000
	Game.active_contracts.clear()
	Game.tick_shortages(1000.0)
	var shortage: Dictionary = {}
	for c in Game.dynamic_contracts:
		if bool(c.get("shortage", false)):
			shortage = c
			break
	failures += _expect(not shortage.is_empty(), "shortage contract is generated for the test")
	if not shortage.is_empty():
		var shortage_contract_id := String(shortage.get("id", ""))
		var shortage_item := String(shortage.get("item", ""))
		var shortage_amount := int(shortage.get("amount", 1))
		failures += _expect(Game.accept_contract(shortage_contract_id), "accept shortage contract")
		Game.market_stock_add("sol", shortage_item, shortage_amount + 10)
		Game.buy(shortage_item, shortage_amount)
		Game.add_item_force(shortage_item, shortage_amount)
		failures += _expect(not Game.can_turn_in_contract(DB.contract_by_id(shortage_contract_id)),
			"shortage contract blocks locally sourced goods")
	failures += _expect(DB.item_value("resonance_crystal") <= 300, "rare ore value is bounded")

	Game.reset_run()
	failures += _expect(Game.accept_contract("c_ice"), "accept timed contract")
	Game.contract_meta["c_ice"]["deadline"] = Game.playtime - 1.0
	Game.contract_tick()
	failures += _expect("c_ice" not in Game.active_contracts, "expired contract leaves the board")
	failures += _expect("c_ice" in Game.failed_contracts, "expired contract is marked failed")
	failures += _expect(Game.faction_rep("concord") < 0, "expired contract hurts faction standing")
	failures += _expect(not Game.can_accept_contract(DB.contract_by_id("c_ice")), "failed contract cannot be reaccepted")

	# systems / travel
	Game.reset_run()
	Game.skill_points = 6
	failures += _expect(Game.learn_skill("astrogation1"), "learn jump navigation I")
	failures += _expect(Game.can_jump("proxima"), "Proxima unlocked")
	failures += _expect(not Game.can_jump("vega"), "Vega still locked")
	failures += _expect(String(Game.jump_gate("vega").get("kind", "")) == "skill", "jump gate reports the missing skill")
	failures += _expect(Game.jump_reason("vega").contains("TECH REQUIRED"), "jump gate reason names the tech requirement")
	Game.completed.append("charted")  # isolate the jump cost from the objective reward
	var jump_credits := Game.credits
	failures += _expect(Game.jump_to("proxima"), "jump to Proxima")
	failures += _expect(Game.current_system == "proxima", "current system changes")
	failures += _expect("proxima" in Game.discovered_systems, "system discovered")
	failures += _expect(Game.credits == jump_credits - 35, "jump costs credits")
	Game.completed.erase("charted")
	for objective in DB.objectives:
		var oid := String(objective.get("id", ""))
		if oid != "charted" and oid not in Game.completed:
			Game.completed.append(oid)
	Game.bump()
	failures += _expect("charted" in Game.completed, "second-system objective fires")
	failures += _expect(Game.sell_price("food", 1, "sol") > Game.sell_price("food", 1, "proxima"), "food arbitrage exists")

	# volatile ore / hull
	failures += _expect(not DB.item_volatile("methane_ice").is_empty(), "methane ice is volatile")
	var volatile_rock := Asteroid.new()
	volatile_rock.configure("methane_ice", 100.0, 40.0, 12, 99)
	add_child(volatile_rock)
	var close_burst := volatile_rock.burst_damage_at(volatile_rock.radius)
	var mid_burst := volatile_rock.burst_damage_at(volatile_rock.radius + 120.0)
	var far_burst := volatile_rock.burst_damage_at(volatile_rock.radius + 360.0)
	failures += _expect(close_burst > mid_burst and mid_burst > far_burst,
		"volatile damage falls off with distance")
	failures += _expect(is_equal_approx(close_burst, 18.0), "point-blank volatile damage is full")
	failures += _expect(far_burst >= 4.5 and far_burst < 18.0, "distant volatile damage is reduced")
	volatile_rock.queue_free()
	Game.reset_run()
	Game.damage_hull(20.0)
	failures += _expect(is_equal_approx(Game.hull, 80.0), "hull damage applies")
	Game.damage_hull(999.0)
	failures += _expect(Game.hull > 0.0, "hull breach does not end the run")
	failures += _expect(Game.items.is_empty(), "hull breach loses cargo")

	Game.reset_run()
	var base_burn := Game.fuel_multiplier()
	Game.skills = ["pilot1", "pilot2"]
	Game.recalculate_stats(true)
	failures += _expect(Game.fuel_multiplier() < base_burn, "pilot training improves fuel efficiency")
	Game.fuel = Game.fuel_max - 5.0
	Game.add_fuel(2.0)
	failures += _expect(is_equal_approx(Game.fuel, Game.fuel_max - 3.0), "refuel adds fuel")
	Game.add_fuel(999.0)
	failures += _expect(is_equal_approx(Game.fuel, Game.fuel_max), "refuel clamps at capacity")
	Game.fuel = 0.0
	failures += _expect(Game.emergency_ion_active()
		and is_equal_approx(Game.emergency_ion_speed_fraction(), 0.10),
		"empty fuel activates the 10% emergency ion drive")
	failures += _expect(star_fuel_regen_rate(800.0) > star_fuel_regen_rate(2000.0)
		and star_fuel_regen_rate(3000.0) == 0.0,
		"star fuel regeneration scales with proximity")

	# save / load roundtrip with the expanded schema
	Game.reset_run()
	Game.credits = 4321
	Game.current_system = "vega"
	Game.discovered_systems.append("vega")
	Game.skill_points = 7
	Game.reputation = 11
	Game.learn_skill("mining1")
	Game.mark_asteroid_depleted("sol", 123)
	Game.mark_asteroid_scanned("sol", 124, {
		"patches": [
			{ "ore": "hematite", "amount": 18.0, "pos": [0.0, 0.0], "radius": 0.46 },
			{ "ore": "cobalt", "amount": 9.0, "pos": [0.4, 0.0], "radius": 0.3 },
		],
		"dominant": "hematite", "volatile": false,
	})
	Game.mark_outpost("sol", true)
	Game.add_item_force("copper", 6)
	Game.deposit_item("copper", 3)
	Game.set_tracked_recipe("steel")
	Game.accept_contract("c_ice")
	Game.register_platform_site("sol", {
		"id": "saved_site", "name": "Saved Site", "ore": "quartz",
		"secondary": "", "reserve": 40, "yield": 2, "cycle": 3.0,
	})
	Game.deploy_platform("sol", "saved_site")
	Game.tick_platforms(3.0)
	Game.faction_reputation["concord"] = 17
	Game.npc_trade("sol", "hematite", 20, "concord", true)
	Game.force_event("ore_glut", "sol", 60.0)
	Game.record_market_action("sol", "food", 120, true, "player")
	Game.tick_shortages(200.0)
	Game.faction_reputation["concord"] = 17
	Game.upkeep_timer = 12.0
	Game.unpaid_wages = 2
	Game.acquire_module("cargo_pod")
	Game.factory_state["vega"] = {
		"cells": { "0,0": "generator", "1,0": "refinery", "2,0": "conveyor" },
		"buffers": {
			"0,0": { "in": {}, "out": {} },
			"1,0": { "in": {}, "out": { "iron": 3 } },
		},
		"belts": { "2,0": { "items": { "coke": 1 }, "dir": 0 } },
		"progress": {}, "jobs": {}, "recipes": {}, "ops": 2,
		"sold": 0, "shipped": 0, "port_clock": 0.0, "pull_cursor": 0,
		"cols": 20, "rows": 11, "damaged": { "0,0": true }, "health": { "0,0": 0.4, "1,0": 1.0, "2,0": 1.0 }, "raid_timer": 180.0,
		"raid_wave": 2, "raids_repelled": 1, "last_raid": "test", "status": "RAID DAMAGE",
	}
	Game.researched_blueprints.append("bp_stainless")
	Game.hire_officer("o_rine")
	Game.escorts.append({ "name": "Test", "damage": 5.0 })
	Game.escort_formation = "echelon"
	Game.escort_order = "attack"
	Game.craft_queue = [
		{ "recipe_id": "steel", "runs": 1, "name": "Steel" },
		{ "recipe_id": "glass", "runs": 2, "name": "Glass" },
	]
	Game.colonies["vega|Test World"] = {
		"level": 2, "progress": 0.0, "delivered": 5, "ore": "iron",
	}
	Game.jump_route = ["proxima", "vega"]
	Game.jump_route_index = 1
	Game.haulers.append({ "id": "h1", "hauler": "mule", "system_id": "vega", "timer": 1.0, "earned": 12 })
	Game.anomalies_scanned.append("sol:saved_anomaly")
	Game.campaign_index = 4
	Game.campaign_completed.append("ch_first_light")
	Game.record_price_snapshot()
	Game.contraband_heat["vega"] = 12.0
	Game.kills = 4
	Game.sales_credits = 123
	Game.shield = 20.0
	Game.owned_ships = ["kestrel", "prospector"]
	Game.current_ship = "prospector"
	Game.hull_licenses = ["license_general_s", "license_mining_s"]
	Game.ship_storage = { "sol:Vesta Station": ["kestrel"] }
	var saved_toasts: Array = []
	var save_listener := func(text: String, _color: Color): saved_toasts.append(text)
	Game.toast.connect(save_listener)
	var saved_ok := Game.save_game()
	Game.toast.disconnect(save_listener)
	failures += _expect(saved_ok, "save game")
	failures += _expect("Game saved" in saved_toasts, "save announces success")
	var saved_credits := Game.credits
	Game.reset_run()
	failures += _expect(Game.credits == int(DB.balance.get("economy", {}).get("starting_credits", 250)),
		"reset restores starting state")
	failures += _expect(Game.load_game(), "load game")
	failures += _expect(Game.credits == saved_credits, "save/load roundtrip credits")
	failures += _expect(Game.current_system == "vega", "save/load roundtrip system")
	failures += _expect(Game.has_skill("mining1"), "save/load roundtrip skills")
	failures += _expect(Game.storage_count("copper", "vega") == 3, "save/load roundtrip storage")
	failures += _expect(Game.current_ship == "prospector"
		and Game.ship_stored_at("sol:Vesta Station", "kestrel"),
		"save/load roundtrip ship storage")
	failures += _expect(Game.hull_license_owned("license_mining_s"),
		"save/load roundtrip hull licenses")
	failures += _expect(Game.is_asteroid_depleted("sol", 123), "save/load roundtrip depletion")
	failures += _expect(Game.asteroid_scanned("sol", 124)
		and (Game.asteroid_scan_data("sol", 124).get("patches", []) as Array).size() == 2,
		"save/load roundtrip scanned asteroid composition")
	failures += _expect(Game.asteroid_respawn_delay("sol", 123) > 0.0, "save/load roundtrip respawn timer")
	failures += _expect(Game.tracked_recipe == "steel", "save/load roundtrip tracked recipe")
	failures += _expect(Game.contract_time_left("c_ice") > 0.0, "save/load roundtrip contract timer")
	failures += _expect(Game.platform_deployed("sol", "saved_site"), "save/load roundtrip platform state")
	failures += _expect(Game.platform_delivered("sol", "saved_site") == 2, "save/load roundtrip platform production")
	failures += _expect(Game.faction_rep("concord") == 17, "save/load roundtrip faction reputation")
	failures += _expect(not Game.active_events.is_empty(), "save/load roundtrip system events")
	failures += _expect(not Game.economy_feed.is_empty(), "save/load roundtrip economy feed")
	failures += _expect(Game.module_equipped_count("cargo_pod") == 1, "save/load roundtrip loadout")
	failures += _expect(Game.factory_module_at("vega", 0, 0) == "generator", "save/load roundtrip factory grid")
	failures += _expect(int(Game.factory_buffer_items("vega").get("iron", 0)) == 3, "save/load roundtrip factory buffer")
	failures += _expect(int(Game.factory_summary("vega")["ops"]) == 2, "save/load roundtrip factory operations")
	failures += _expect(Game.factory_cols("vega") == 20, "save/load roundtrip factory expansion")
	failures += _expect(Game.factory_damaged_count("vega") == 1, "save/load roundtrip factory damage")
	failures += _expect("bp_stainless" in Game.researched_blueprints, "save/load roundtrip research")
	failures += _expect(Game.has_officer("o_rine"), "save/load roundtrip officers")
	failures += _expect(Game.escorts.size() == 1, "save/load roundtrip escorts")
	failures += _expect(Game.escort_formation == "echelon" and Game.escort_order == "attack",
		"save/load roundtrip escort formation and order")
	failures += _expect(Game.craft_queue.size() == 2
		and String(Game.craft_queue[0].get("recipe_id", "")) == "steel",
		"save/load roundtrip manufacturing queue")
	failures += _expect(Game.colony_level("vega", "Test World") == 2
		and Game.colony_ore("vega", "Test World") == "iron",
		"save/load roundtrip planetary colonies")
	failures += _expect(Game.jump_route.size() == 2 and Game.jump_route_index == 1
		and Game.jump_route_next() == "vega",
		"save/load roundtrip jump route")
	failures += _expect(Game.haulers.size() == 1, "save/load roundtrip haulers")
	failures += _expect(Game.anomaly_scanned("sol", "saved_anomaly"), "save/load roundtrip anomalies")
	failures += _expect(Game.campaign_index == 4, "save/load roundtrip campaign")
	failures += _expect(Game.heat_for("vega") > 0.0, "save/load roundtrip contraband heat")
	failures += _expect(Game.kills == 4, "save/load roundtrip kills")
	failures += _expect(Game.sales_credits == 123, "save/load roundtrip sales")
	failures += _expect(Game.shield < Game.shield_max, "save/load roundtrip shield")
	failures += _expect(Game.unpaid_wages == 2, "save/load roundtrip unpaid wages")
	failures += _expect(not Game.dynamic_contracts.is_empty(), "save/load roundtrip shortage contracts")
	failures += _expect(int(Game.to_dict().get("version", 0)) >= 3, "save schema is versioned")
	Game.reset_run()
	Game.from_dict({ "version": 1, "credits": 777, "items": { "coal": 2 } })
	failures += _expect(Game.credits == 777 and Game.item_count("coal") == 2
		and Game.storage_expansions.is_empty() and Game.nav_destination.is_empty(),
		"legacy saves migrate to current defaults")
	var old_settings_save := Game.to_dict()
	old_settings_save["settings"] = { "ui_scale": 1.0 }
	Game.from_dict(old_settings_save)
	failures += _expect(String(Game.settings.get("visual_quality", "")) == "auto",
		"older saves backfill visual quality")
	failures += _expect(bool(Game.settings.get("flight_3d", false)),
		"older saves backfill the 3D flight view setting")
	var future_save := Game.to_dict()
	future_save["version"] = 99
	future_save["future_marker"] = { "nested": 7 }
	Game.from_dict(future_save)
	var future_marker = Game._save_extras.get("future_marker", {})
	failures += _expect(future_marker is Dictionary
		and int(future_marker.get("nested", 0)) == 7
		and Game.to_dict().has("future_marker"),
		"newer save fields survive an older build")
	Game.reset_run()
	Game.credits = 7777
	failures += _expect(Game.clone_backup(), "clone backup is written")
	failures += _expect(Game.has_clone_backup(), "clone backup exists")
	Game.credits = 1
	failures += _expect(Game.load_clone_backup(), "clone backup loads")
	failures += _expect(Game.credits == 7777, "clone backup restores credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.backup_path))

	Game.starmap_pins = [{"pos": [0.15, -0.2], "label": "NAV 1"}]
	Game.starmap_filters["claims"] = false
	var map_save := Game.to_dict()
	Game.reset_run()
	Game.from_dict(map_save)
	failures += _expect(Game.starmap_pins.size() == 1, "save/load roundtrip star-map pins")
	failures += _expect(not bool(Game.starmap_filters.get("claims", true)), "save/load roundtrip map legend filters")
	failures += _expect(Game.market_snapshot().get("systems", []).size() >= 5, "market API snapshot covers systems")
	failures += _expect(Game.available_trade_items().size() > 5, "trade planner exposes multiple items")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))

	# station UI keeps the selected tab through a state-driven rebuild
	var fake_station := Station.new()
	fake_station.station_name = "Selftest Station"
	add_child(fake_station)
	var test_ui := StationUI.new()
	add_child(test_ui)
	test_ui.open(fake_station)
	var fuel_saved := Game.fuel
	var credits_saved := Game.credits
	Game.fuel = Game.fuel_max * 0.2
	Game.credits = 5000
	test_ui._request_depart()
	failures += _expect(test_ui._low_fuel_dialog != null
		and test_ui._low_fuel_dialog.visible,
		"low fuel prompts before departing")
	if test_ui._low_fuel_dialog != null:
		test_ui._low_fuel_dialog.hide()
	Game.fuel = fuel_saved
	Game.credits = credits_saved
	test_ui._select_page(5)
	test_ui._rebuild()
	failures += _expect(test_ui._tab_index == 5, "station page survives rebuild")
	Game.skill_points = maxi(2, Game.skill_points)
	test_ui._rebuild()
	var skill_points_before := Game.skill_points
	var skills_index := test_ui._page_titles.find(Loc.t("tab.skills", "Skills"))
	var skills_btn: Button = test_ui._page_buttons[skills_index]
	var skills_sb := skills_btn.get_theme_stylebox("normal") as StyleBoxFlat
	failures += _expect(skills_sb != null and skills_sb.border_width_left >= 2,
		"unspent skill points border the skills tab")
	test_ui._skill_nav_pulse = 0.0
	test_ui._animate_skill_nav(0.0)
	var pulse_low := test_ui._skill_nav_style.border_color.a
	test_ui._animate_skill_nav(0.26)
	var pulse_high := test_ui._skill_nav_style.border_color.a
	failures += _expect(test_ui._skill_nav_style != null and pulse_high > pulse_low + 0.2,
		"skills tab border throbs while points are unspent")
	Game.skill_points = 0
	test_ui._rebuild()
	skills_btn = test_ui._page_buttons[skills_index]
	var plain_sb := skills_btn.get_theme_stylebox("normal") as StyleBoxFlat
	failures += _expect(plain_sb == null or plain_sb.border_width_left == 0,
		"skills tab border clears when points are spent")
	Game.skill_points = skill_points_before
	test_ui._rebuild()
	var shipyard_nav_index := test_ui._page_titles.find(Loc.t("tab.shipyard", "Shipyard"))
	test_ui._on_category_selected("SHIPYARD")
	failures += _expect(test_ui._tab_index == shipyard_nav_index and test_ui._sub_nav_panel.visible,
		"category title opens its sub tabs")
	test_ui._select_page_by_title(Loc.t("tab.skills", "Skills"))
	failures += _expect(test_ui._nav_category == "PERSONAL" and test_ui._sub_nav_panel.visible,
		"personal pages open from the avatar menu")
	failures += _expect(test_ui._page_controls.size() >= 12, "station exposes category pages")
	failures += _expect(test_ui._page_categories.has("STORAGE")
		and test_ui._category_buttons.has("STORAGE"),
		"storage has its own command heading")
	var refuel_saved_fuel := Game.fuel
	var refuel_saved_max := Game.fuel_max
	var refuel_saved_credits := Game.credits
	Game.fuel_max = 120.0
	Game.fuel = 40.0
	Game.credits = 1000
	test_ui._fuel_credits = 0
	test_ui._on_fuel_credits_changed("200")
	var fuel_price := maxi(1, int(DB.fuel_price))
	var refuel_units := mini(int(floor(200.0 / float(fuel_price))), 80)
	var refuel_cost := int(ceil(float(refuel_units) * float(fuel_price)))
	var refuel_pct := int(round((40.0 + float(refuel_units)) / 120.0 * 100.0))
	failures += _expect(test_ui._fuel_preview != null
		and test_ui._fuel_preview.text.contains("%d%%" % refuel_pct)
		and test_ui._fuel_preview.text.contains("cost %d cr" % refuel_cost),
		"shipyard refuel previews the fill percentage and cost")
	test_ui._refuel_credits()
	failures += _expect(is_equal_approx(Game.fuel, 40.0 + float(refuel_units))
		and Game.credits == 1000 - refuel_cost,
		"shipyard refuel spends credits for the typed amount")
	Game.fuel = 40.0
	Game.credits = 1000
	test_ui._on_fuel_credits_changed("1000")
	test_ui._refuel_credits()
	var refuel_full_cost := int(ceil(80.0 * float(fuel_price)))
	failures += _expect(is_equal_approx(Game.fuel, 120.0) and Game.credits == 1000 - refuel_full_cost,
		"shipyard refuel tops the tank up with the typed credits")
	Game.fuel = 40.0
	test_ui._refuel()
	failures += _expect(is_equal_approx(Game.fuel, 120.0),
		"shipyard full refuel fills the tank")
	Game.fuel = refuel_saved_fuel
	Game.fuel_max = refuel_saved_max
	Game.credits = refuel_saved_credits
	test_ui._fuel_credits = 0
	var repair_saved_hull := Game.hull
	var repair_saved_hull_max := Game.hull_max
	var repair_saved_credits := Game.credits
	Game.hull_max = 100.0
	Game.hull = 40.0
	Game.credits = 5000
	test_ui._select_page_by_title(Loc.t("tab.shipyard", "Shipyard"))
	test_ui._rebuild()
	var repair_cost_expected := Game.repair_cost()
	var repair_button_found := false
	for node in test_ui.find_children("*", "Button", true, false):
		if node is Button and String((node as Button).text).contains("REPAIR") \
				and String((node as Button).text).contains(str(repair_cost_expected)):
			repair_button_found = true
			break
	failures += _expect(repair_button_found and repair_cost_expected > 0,
		"shipyard lists hull repair with its cost under refuel")
	test_ui._repair()
	failures += _expect(is_equal_approx(Game.hull, 100.0)
		and Game.credits == 5000 - repair_cost_expected,
		"shipyard repair restores the hull and charges credits")
	Game.hull = repair_saved_hull
	Game.hull_max = repair_saved_hull_max
	Game.credits = repair_saved_credits
	test_ui._rebuild()
	test_ui._starmap_local = false
	test_ui._starmap_local_system = ""
	test_ui._starmap_selected = Game.current_system
	test_ui._select_page_by_title(Loc.t("tab.starmap", "Star Map"))
	test_ui._rebuild()
	var starmap_index := test_ui._page_titles.find(Loc.t("tab.starmap", "Star Map"))
	var starmap_scroll: Control = test_ui._page_controls[starmap_index]
	failures += _expect(starmap_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"star map page stays unscrollable")
	failures += _expect(test_ui._starmap_header != null and test_ui._starmap_header.visible
		and not starmap_scroll.is_ancestor_of(test_ui._starmap_header),
		"star map title and view tabs stay pinned")
	var galaxy: Variant = test_ui._galaxy_map
	failures += _expect(galaxy != null
		and (galaxy.size_flags_vertical & Control.SIZE_EXPAND_FILL) != 0,
		"galaxy map fills the remaining pane")
	galaxy._zoom_by(1.5)
	galaxy._pan_by(Vector2(40, 18))
	var galaxy_zoom := float(galaxy._zoom)
	var galaxy_pan := Vector2(galaxy._pan)
	test_ui._pick_starmap(Game.current_system)
	test_ui._rebuild()
	galaxy = test_ui._galaxy_map
	failures += _expect(is_equal_approx(float(galaxy._zoom), galaxy_zoom)
		and Vector2(galaxy._pan).is_equal_approx(galaxy_pan),
		"selecting a system keeps the galaxy map view")
	galaxy._pan_by(Vector2(100000, 100000))
	failures += _expect(Vector2(galaxy._pan).length() <= galaxy._pan_limit().length() + 0.5,
		"galaxy map pan stays inside the pane")
	galaxy.size = Vector2(600, 400)
	galaxy._zoom = 1.0
	galaxy._pan = Vector2.ZERO
	var map_press := InputEventMouseButton.new()
	map_press.button_index = MOUSE_BUTTON_LEFT
	map_press.pressed = true
	map_press.position = Vector2(200, 180)
	galaxy._gui_input(map_press)
	var map_move := InputEventMouseMotion.new()
	map_move.position = Vector2(240, 196)
	map_move.relative = Vector2(40, 16)
	galaxy._gui_input(map_move)
	var map_release := InputEventMouseButton.new()
	map_release.button_index = MOUSE_BUTTON_LEFT
	map_release.pressed = false
	map_release.position = map_move.position
	galaxy._gui_input(map_release)
	failures += _expect(galaxy._pan_limit().x > 0.0 and galaxy._pan_limit().y > 0.0
		and Vector2(galaxy._pan).length() > 0.0,
		"left click drag pans the galaxy map")
	var uncharted_hidden := true
	for entry in galaxy.systems:
		if not bool(entry.get("discovered", false)) and not bool(entry.get("current", false)) \
				and galaxy._entry_visible(entry):
			uncharted_hidden = false
	uncharted_hidden = uncharted_hidden and galaxy._entry_visible({"discovered": true})
	failures += _expect(uncharted_hidden, "galaxy map hides uncharted systems")
	var open_system := Game.current_system
	test_ui._open_starmap_system(open_system)
	test_ui._rebuild()
	failures += _expect(test_ui._starmap_local and test_ui._local_system() == open_system
		and test_ui.find_children("*", "SystemMap", true, false).size() == 1,
		"double click opens that system's local view")
	test_ui._starmap_local = false
	test_ui._starmap_selected = open_system
	test_ui._rebuild()
	var rail_has_destination := false
	for node in test_ui._sidebar.find_children("*", "Button", true, false):
		if String((node as Button).text).contains("DESTINATION"):
			rail_has_destination = true
	failures += _expect(test_ui._is_starmap_page() and rail_has_destination,
		"star map selection and destination controls sit in the right rail")
	failures += _expect(test_ui._page_controls[0].has_method("_drag_by"),
		"station pages accept background drag scrolling")
	failures += _expect(test_ui._contract_tab_buttons.size() == 5,
		"contract board splits into five type tabs")
	failures += _expect(test_ui._page_titles.has(Loc.t("tab.story", "Story")),
		"story page is exposed")
	failures += _expect(test_ui._page_titles.has(Loc.t("tab.cargo", "Cargo")),
		"cargo manifest page is exposed")
	failures += _expect(not test_ui._page_titles.has(Loc.t("tab.storage", "Storage")),
		"station storage folds into the cargo page")
	failures += _expect(test_ui._page_titles.has(Loc.t("tab.upgrades", "Upgrades")),
		"hull upgrades page is exposed")
	failures += _expect(is_equal_approx(test_ui.starmap_height(),
		StationUI.STAR_MAP_HEIGHT * StationUI.DESKTOP_MAP_SCALE),
		"desktop star map is 25% taller")
	Game.force_mobile = true
	failures += _expect(is_equal_approx(test_ui.starmap_height(), StationUI.STAR_MAP_HEIGHT),
		"mobile star map keeps its compact height")
	Game.force_mobile = false
	test_ui._starmap_local = true
	test_ui._rebuild()
	failures += _expect(test_ui.find_children("*", "SystemMap", true, false).size() == 1,
		"star map exposes a local system view")
	var local_desc := false
	for node in test_ui.find_children("*", "Label", true, false):
		if String((node as Label).text).begins_with("PLANETS  //"):
			local_desc = true
	failures += _expect(local_desc, "local map lists planets in the system description")
	var lists_asteroids := false
	for node in test_ui.find_children("*", "Label", true, false):
		if String((node as Label).text).begins_with("ASTEROIDS  //"):
			lists_asteroids = true
	failures += _expect(not lists_asteroids, "system contents leave asteroid names to the selection")
	var unscanned_detail := test_ui._asteroid_detail({
		"kind": "asteroid", "scanned": false, "ore": "hematite",
		"patches": [{"ore": "hematite", "amount": 12}],
	})
	failures += _expect(unscanned_detail.contains("UNSCANNED") and not unscanned_detail.contains("Hematite"),
		"unscanned asteroids hide their ore composition")
	var scanned_detail := test_ui._asteroid_detail({
		"kind": "asteroid", "scanned": true, "ore": "hematite",
		"patches": [{"ore": "hematite", "amount": 12}],
	})
	failures += _expect(scanned_detail.contains("Hematite"),
		"scanned asteroids show their ore composition")
	var local_map_nodes := test_ui.find_children("*", "SystemMap", true, false)
	if not local_map_nodes.is_empty():
		var dest_entry: Dictionary = {}
		for entry in local_map_nodes[0].entries():
			if String(entry.get("kind", "")) in ["station", "asteroid", "large_asteroid"]:
				dest_entry = entry
				break
		if not dest_entry.is_empty():
			test_ui._toggle_local_destination(dest_entry)
			var set_ok := String(Game.nav_destination.get("id", "")) == String(dest_entry.get("key", ""))
			test_ui._toggle_local_destination(dest_entry)
			var clear_ok := Game.nav_destination.is_empty()
			failures += _expect(set_ok and clear_ok, "destination toggle sets and clears")
	test_ui._starmap_local = false
	test_ui._rebuild()
	var outfitting_index := test_ui._page_titles.find(Loc.t("tab.outfitting", "Outfitting"))
	var shipyard_index := test_ui._page_titles.find(Loc.t("tab.shipyard", "Shipyard"))
	failures += _expect(outfitting_index > shipyard_index
		and String(test_ui._page_categories[outfitting_index]) == "SHIPYARD",
		"outfitting is grouped as a shipyard sub-tab")
	var previous_tab := test_ui._tab_index
	test_ui._module_preview = "gun_m"
	test_ui._tab_index = outfitting_index
	test_ui._rebuild()
	var preview_found := false
	for label in test_ui.find_children("*", "Label", true, false):
		if String(label.text).contains("MODULE PREVIEW"):
			preview_found = true
	failures += _expect(preview_found, "outfitting renders the module preview")
	test_ui._module_preview = ""
	test_ui._tab_index = previous_tab
	test_ui._rebuild()
	test_ui._set_contract_type("bounty")
	failures += _expect(test_ui._contract_type == "bounty"
		and String(Game.ui_layout.get("contract_type", "")) == "bounty",
		"contract sub-tab selection persists")
	test_ui._set_contract_type("extraction")
	failures += _expect(test_ui._order_option != null and test_ui._order_amount_spin != null,
		"market page builds limit-order controls")
	test_ui._set_recipe_search("refine", "steel")
	var search_visible := 0
	for entry in test_ui._recipe_rows.get("refine", []):
		var control: Control = entry.get("control")
		if control != null and is_instance_valid(control) and control.visible:
			search_visible += 1
	var search_total: int = test_ui._recipe_rows.get("refine", []).size()
	failures += _expect(search_visible > 0 and search_visible < search_total,
		"industry recipe search filters rows")
	test_ui._set_recipe_search("refine", "no_such_recipe")
	var empty_visible := 0
	for entry in test_ui._recipe_rows.get("refine", []):
		var control: Control = entry.get("control")
		if control != null and is_instance_valid(control) and control.visible:
			empty_visible += 1
	var empty_label: Label = test_ui._recipe_empty.get("refine")
	failures += _expect(empty_visible == 0 and empty_label != null and empty_label.visible,
		"industry recipe search shows a no-match state")
	var search_focus := LineEdit.new()
	test_ui._root.add_child(search_focus)
	search_focus.grab_focus()
	var tab_before := test_ui._tab_index
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_E
	key_event.pressed = true
	test_ui._input(key_event)
	failures += _expect(test_ui._tab_index == tab_before, "search focus blocks station tab shortcuts")
	search_focus.queue_free()
	test_ui._set_recipe_search("refine", "")

	# refine rows use a checkbox to track and refine-specific action labels
	var refine_row: Control = null
	for entry in test_ui._recipe_rows.get("refine", []):
		var candidate: Control = entry.get("control")
		if candidate != null and is_instance_valid(candidate):
			refine_row = candidate
			break
	var track_is_checkbox := false
	var refine_actions: Array[String] = []
	if refine_row != null:
		for node in refine_row.find_children("*", "CheckBox", true, false):
			if String((node as CheckBox).text) == "TRACK":
				track_is_checkbox = true
		for node in refine_row.find_children("*", "Button", true, false):
			var action := node as Button
			if not (action is CheckBox):
				refine_actions.append(String(action.text))
	failures += _expect(track_is_checkbox, "refine track control is a checkbox")
	failures += _expect("REFINE" in refine_actions and "REFINE ALL" in refine_actions,
		"refine rows use refine action labels")
	var refine_shows_fee := false
	if refine_row != null:
		for node in refine_row.find_children("*", "Label", true, false):
			if "FEE" in String((node as Label).text):
				refine_shows_fee = true
	failures += _expect(refine_shows_fee, "NPC refine rows show the credit fee")

	var fabricate_row: Control = null
	for entry in test_ui._recipe_rows.get("fabricate", []):
		var candidate: Control = entry.get("control")
		if candidate != null and is_instance_valid(candidate):
			fabricate_row = candidate
			break
	var fabricate_actions: Array[String] = []
	if fabricate_row != null:
		for node in fabricate_row.find_children("*", "Button", true, false):
			var action := node as Button
			if not (action is CheckBox):
				fabricate_actions.append(String(action.text))
	failures += _expect("BUILD" in fabricate_actions and "BUILD ALL" in fabricate_actions,
		"fabricate rows keep build action labels")
	var fabricate_shows_fee := false
	if fabricate_row != null:
		for node in fabricate_row.find_children("*", "Label", true, false):
			if "FEE" in String((node as Label).text):
				fabricate_shows_fee = true
	failures += _expect(fabricate_shows_fee, "NPC fabricate rows show the credit fee")

	var roster_backup: Dictionary = Net.players.duplicate(true)
	Net.players = { 1: { "name": "Host", "avatar": "vey", "host": true } }
	failures += _expect(Net._name_in_use("host") and not Net._name_in_use("other"),
		"server rejects duplicate callsigns")
	failures += _expect(String(Net.players_snapshot()[0].get("avatar", "")) == "vey",
		"player roster carries the selected avatar")
	Net.players = roster_backup

	var original_rect: Rect2 = test_ui._win_rect
	test_ui._win_rect = Rect2(1500.0, 850.0, 1188.0, 792.0)
	test_ui._on_window_changed()
	var ui_viewport := test_ui._viewport_size()
	failures += _expect(test_ui._win_rect.position.x + test_ui._win_rect.size.x <= ui_viewport.x
		and test_ui._win_rect.position.y + test_ui._win_rect.size.y <= ui_viewport.y,
		"station UI reflows inside the viewport after a window change")
	failures += _expect(test_ui._win_rect.position.x + test_ui._win_rect.size.x <= ui_viewport.x
		and test_ui._win_rect.position.x >= StationUI.MISSION_LOG_RESERVE - 0.5,
		"station window keeps clear of the mission log")
	var common_page_width := 0.0
	var pages_match := true
	for i in range(test_ui._page_controls.size()):
		var scroll: Control = test_ui._page_controls[i]
		if scroll == null or not is_instance_valid(scroll):
			continue
		if String(test_ui._page_titles[i]) == Loc.t("tab.starmap", "Star Map"):
			continue
		if common_page_width <= 0.0:
			common_page_width = scroll.custom_minimum_size.x
		elif not is_equal_approx(common_page_width, scroll.custom_minimum_size.x):
			pages_match = false
	failures += _expect(pages_match and common_page_width > 0.0,
		"every station page uses one fixed content width")
	test_ui._rebuild()
	failures += _expect(test_ui._window.get_combined_minimum_size().x
		<= test_ui._win_rect.size.x + 0.5,
		"station content cannot widen past the fixed page column")
	var pages_fit := true
	for i in range(test_ui._page_controls.size()):
		if String(test_ui._page_titles[i]) == Loc.t("tab.factory", "Factory Floor"):
			continue
		var scroll: Control = test_ui._page_controls[i]
		if scroll == null or not is_instance_valid(scroll) or scroll.get_child_count() == 0:
			continue
		var page_content: Control = scroll.get_child(0)
		if page_content.get_combined_minimum_size().x > test_ui._content_width + 1.0:
			pages_fit = false
			print("  page overflow: %s width %.0f / %.0f" % [
				String(test_ui._page_titles[i]),
				page_content.get_combined_minimum_size().x, test_ui._content_width,
			])
	failures += _expect(pages_fit, "every station page fits the content column")
	test_ui._win_rect = original_rect
	Game.debug_unlock_progression = false
	Game.reset_run()
	test_ui._rebuild()
	failures += _expect(test_ui._page_controls.size() >= 12,
		"station rebuilds with locked skill/research panels")
	Game.debug_unlock_progression = true
	Game.reset_run()
	failures += _expect(test_ui._select_page_by_title(Loc.t("tab.factory", "Factory Floor")),
		"factory floor is visible at a communal hub")
	failures += _expect(test_ui._is_factory_readonly(), "communal factory floor is view only")
	failures += _expect(test_ui._factory_iso_view != null or test_ui._factory_grid != null,
		"factory floor view instantiates")
	var preview_cells: Dictionary = Game.hub_factory_preview("sol").get("cells", {})
	var sample_cell := Game.factory_parse_key(String(preview_cells.keys()[0]))
	var iso_name := ""
	if test_ui._factory_iso_view != null:
		iso_name = String(test_ui._factory_iso_view.module_name(sample_cell))
	failures += _expect(not iso_name.is_empty(),
		"3D factory floor modules expose names for tooltips")
	test_ui._factory_iso = false
	test_ui._rebuild()
	var grid_name := ""
	if test_ui._factory_grid != null:
		grid_name = String(test_ui._factory_grid.module_name(sample_cell))
	failures += _expect(grid_name == iso_name,
		"2D factory floor modules expose the same names")
	if test_ui._factory_grid != null and test_ui._factory_grid._module_tip != null:
		var tip = test_ui._factory_grid._module_tip
		tip.show_name(iso_name, Vector2(10, 10))
		failures += _expect(tip.visible and String(tip._label.text) == iso_name,
			"factory touch tooltip shows the module name")
		tip.hide_tip()
	test_ui._factory_iso = true
	test_ui._rebuild()
	test_ui._select_page_by_title(Loc.t("tab.refine", "Refine"))
	var after_factory_vp := test_ui._viewport_size()
	var after_factory_width := test_ui._available_window_width(after_factory_vp)
	failures += _expect(test_ui._window.size.x <= after_factory_width + 0.5
		and test_ui._window.position.x + test_ui._window.size.x <= after_factory_vp.x + 0.5
		and test_ui._window.position.x >= StationUI.MISSION_LOG_RESERVE - 0.5,
		"leaving factory immediately restores the station window width")
	var outpost_station := Station.new()
	outpost_station.station_name = "Selftest Outpost"
	outpost_station.tier = "outpost"
	add_child(outpost_station)
	var outpost_ui := StationUI.new()
	add_child(outpost_ui)
	outpost_ui.open(outpost_station)
	failures += _expect(outpost_ui._select_page_by_title(Loc.t("tab.factory", "Factory Floor")),
		"factory floor is visible at a player outpost")
	failures += _expect(not outpost_ui._is_factory_readonly(), "outpost factory floor is editable")
	outpost_ui._open = false
	outpost_ui.queue_free()
	outpost_station.queue_free()
	test_ui._open = false
	# in-game menu owns save/load and options
	_game_started = true
	_open_pause_menu()
	failures += _expect(_pause_layer != null and _pause_root != null, "main menu opens")
	failures += _expect(get_tree().paused and Game.ui_menu_open,
		"main menu globally pauses the game")
	Game.sensor_disruption_timer = 10.0
	Game._process(1.0)
	failures += _expect(is_equal_approx(Game.sensor_disruption_timer, 10.0),
		"main menu freezes background timers")
	Game.sensor_disruption_timer = 0.0
	var pause_buttons: Array = []
	for node in _pause_root.find_children("*", "Button", true, false):
		pause_buttons.append(String((node as Button).text))
	failures += _expect("SAVE GAME" in pause_buttons and "LOAD SAVED GAME" in pause_buttons,
		"main menu exposes save and load")
	failures += _expect("QUIT TO TITLE SCREEN" in pause_buttons, "main menu can return to the title screen")
	failures += _expect("REPORT A BUG" in pause_buttons, "main menu exposes the bug reporter")
	_open_bug_report()
	failures += _expect(_report_layer != null and _report_text != null and _report_type != null
		and _report_type.get_item_count() == 2,
		"bug report dialog offers bug and feature request types")
	failures += _expect(_report_logs_check != null and _report_logs_check.button_pressed,
		"bug report dialog attaches the debug log by default")
	var dialog_shot := _report_pending_shot
	_close_bug_report()
	failures += _expect(_report_layer == null and not Game.ui_capture_text,
		"closing the bug reporter restores gameplay")
	if not dialog_shot.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dialog_shot))
	_close_pause_menu(true)
	failures += _expect(not get_tree().paused and not Game.ui_menu_open,
		"closing the menu releases ship controls")
	_game_started = false
	test_ui.queue_free()
	fake_station.queue_free()

	# galaxy generation, deep-space ownership, claims, factory API and networking
	Game.clear_events()
	failures += _expect(Game.event_ticker_text("sol").contains("SYSTEM NEWS"),
		"news ticker keeps a quiet feed when no events are active")
	Game.new_galaxy(24680)
	var seed_a: Array = Game.generated_systems.keys()
	var seed_a_name := String(DB.system_data(String(seed_a[0])).get("name", ""))
	var seed_a_json := JSON.stringify(Game.generated_systems)
	Game.new_galaxy(24680)
	var seed_b: Array = Game.generated_systems.keys()
	failures += _expect(seed_a == seed_b, "seed-based galaxy generation is deterministic")
	failures += _expect(JSON.stringify(Game.generated_systems) == seed_a_json,
		"same seed reproduces every system field")
	failures += _expect(String(DB.system_data(String(seed_b[0])).get("name", "")) == seed_a_name,
		"same seed produces the same system names")
	Game.new_galaxy(24681)
	failures += _expect(Game.generated_systems.keys() != seed_a, "a new seed changes the frontier")
	failures += _expect(Game.generated_systems.size() >= 8, "deep-space frontier generates systems")
	var tier_counts: Dictionary = {}
	for system_key in DB.systems.keys():
		var system_tier := int(DB.system_data(String(system_key)).get("tier", 0))
		tier_counts[system_tier] = int(tier_counts.get(system_tier, 0)) + 1
	failures += _expect(int(tier_counts.get(0, 0)) >= 3 and int(tier_counts.get(1, 0)) >= 3,
		"galaxy generation keeps multiple tier-0 and tier-1 systems")
	failures += _expect(int(tier_counts.get(2, 0)) >= 2 and int(tier_counts.get(3, 0)) >= 2,
		"galaxy generation keeps early core tiers populated")
	var frontier_t0 := true
	for generated_key in Game.generated_systems.keys():
		var generated_data: Dictionary = Game.generated_systems[generated_key]
		var belts: Array = generated_data.get("belts", [])
		if belts.is_empty():
			continue
		var weights: Dictionary = (belts[0] as Dictionary).get("weights", {})
		for ore in Game.T0_BASE_ORES:
			if not weights.has(ore):
				frontier_t0 = false
	failures += _expect(frontier_t0, "frontier starter belts include tier-0 ores")
	var core_t0 := true
	for core_key in DB.systems.keys():
		var core_data: Dictionary = DB.system_data(String(core_key))
		var core_belts: Array = core_data.get("belts", [])
		if core_belts.is_empty():
			continue
		var core_weights: Dictionary = (core_belts[0] as Dictionary).get("weights", {})
		for ore in Game.T0_BASE_ORES:
			if not core_weights.has(ore):
				core_t0 = false
	failures += _expect(core_t0, "every core system has all tier-0 ores")
	var legacy_system := { "belts": [{ "weights": { "coal": 10 } }] }
	Game._ensure_t0_resources(legacy_system)
	var legacy_weights: Dictionary = (legacy_system["belts"][0] as Dictionary).get("weights", {})
	var legacy_ok := true
	for ore in Game.T0_BASE_ORES:
		if not legacy_weights.has(ore):
			legacy_ok = false
	failures += _expect(legacy_ok, "saved systems backfill tier-0 ores")
	var patch_rng := RandomNumberGenerator.new()
	var four_found := false
	for patch_seed in range(200):
		patch_rng.seed = patch_seed
		var specs := _make_patch_specs({
			"coal": 10, "hematite": 10, "bauxite": 10, "ice": 10, "quartz": 10,
		}, patch_rng)
		if specs.size() == 4:
			four_found = true
			break
	failures += _expect(four_found, "asteroids can carry four ore types")
	var frontier_id := String(Game.generated_systems.keys()[0])
	failures += _expect(not Game.station_state(frontier_id).is_empty(),
		"new galaxies initialize story station state")
	var frontier := DB.system_data(frontier_id)
	failures += _expect(bool(frontier.get("claimable", false)), "generated systems allow ownership")
	failures += _expect(float(frontier.get("risk", 0.0)) > 0.1, "generated systems are higher risk")
	failures += _expect(float(Game.system_scale()) > 2.0, "system world scale is increased")
	failures += _expect(DB.system_data("sol").get("planets", []).size() >= 2, "core systems have multiple planets")
	failures += _expect(DB.system_data("sol").get("stations", []).size() >= 2,
		"core systems have static mining/commerce stations")
	Game.reset_run()
	Game.current_system = "sol"
	_build_world()
	failures += _expect(stations.size() >= 3, "core systems spawn multiple static stations")
	_clear_world()
	var preview_layout := Game.hub_factory_preview("sol")
	failures += _expect(not preview_layout.get("cells", {}).is_empty()
		and String(preview_layout.get("name", "")).contains("NPC"), "hub factory preview has an example layout")
	var generated_id := String(Game.generated_systems.keys()[0])
	failures += _expect(DB.system_data(generated_id).get("stations", []).is_empty(),
		"unexplored systems do not get static commerce stations")
	failures += _expect(not Game.can_own_system("sol"), "Sol has no player ownership")
	failures += _expect(Game.outpost_deploy_reason("sol").contains("communal"), "Sol blocks player factories")
	failures += _expect(Game.outpost_limit() == 1, "one player factory per system")

	Game.reset_run()
	Game.credits = 100000
	Game.current_system = frontier_id
	Game.discovered_systems.append(frontier_id)
	var frontier_site: Dictionary = frontier.get("large_asteroids", [])[0]
	var frontier_site_id := String(frontier_site.get("id", ""))
	Game.register_platform_site(frontier_id, frontier_site)
	failures += _expect(not Game.platform_claim_reason(frontier_id, frontier_site_id).is_empty(),
		"frontier platforms require an asteroid claim")
	failures += _expect(Game.claim_asteroid(frontier_id, frontier_site_id), "buy an asteroid claim")
	failures += _expect(Game.is_asteroid_claimed(frontier_id, frontier_site_id), "claim is recorded")
	failures += _expect(Game.deploy_platform(frontier_id, frontier_site_id), "claimed asteroid accepts a platform")
	Game.add_item_force("outpost_kit", 1)
	failures += _expect(Game.outpost_deploy_reason(frontier_id).is_empty(), "frontier system can host a factory")
	failures += _expect(Game.mark_outpost(frontier_id), "establish a frontier factory")
	failures += _expect(not Game.mark_outpost(frontier_id), "second frontier factory is blocked")

	Game.new_galaxy(24680)
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 200)
	Game.add_item_force("circuit", 200)
	Game.place_factory_module("sol", 5, 5, "delivery_point")
	Game.place_factory_module("sol", 0, 0, "generator")
	Game.place_factory_module("sol", 1, 0, "refinery")
	Game.place_factory_module("sol", 1, 1, "ore_input")
	Game._storage_for("sol")["coal"] = 30
	Game._storage_for("sol")["hematite"] = 30
	for i in range(40):
		Game.tick_factory(1.0)
	var api_prod := Game.factory_production_stats("sol")
	failures += _expect(not api_prod.get("recipes", []).is_empty(), "factory API reports recipe production")
	failures += _expect(not api_prod.get("items", []).is_empty(), "factory API reports item output")
	var api_snap := Game.factory_snapshot()
	failures += _expect(int(api_snap.get("galaxy_seed", 0)) == 24680, "factory API carries the galaxy seed")
	failures += _expect(not api_snap.get("systems", []).is_empty(), "factory API lists production systems")

	Game.new_galaxy(13579)
	var saved_frontier := String(Game.generated_systems.keys()[0])
	Game.reset_run()
	Game.current_system = saved_frontier
	Game.discovered_systems.append(saved_frontier)
	Game.credits = 4321
	var galaxy_save := Game.to_dict()
	Game.reset_run()
	Game.from_dict(galaxy_save)
	failures += _expect(Game.current_system == saved_frontier, "save/load roundtrip deep-space system")
	failures += _expect(Game.galaxy_seed == 13579, "save/load roundtrip galaxy seed")
	failures += _expect(Game.generated_systems.has(saved_frontier), "save/load roundtrip generated frontier")

	var invite := Net.make_invite_code("192.168.1.44", 8790, "abc123")
	var parsed := Net.parse_invite_code(invite)
	failures += _expect(String(parsed.get("ip", "")) == "192.168.1.44", "invite code carries the host address")
	failures += _expect(int(parsed.get("port", 0)) == 8790, "invite code carries the port")
	failures += _expect(String(parsed.get("token", "")) == "abc123", "invite code carries the session token")
	failures += _expect(Net.MAX_PLAYERS == 8, "network scales to eight players")
	failures += _expect(Net.sanitize_name("  a_very_long_pilot_callsign  ").length() <= 20, "network sanitises names")
	failures += _expect(Net.content_matches(DB.content_hash), "network accepts matching content")
	failures += _expect(not Net.content_matches("deadbeef"), "network rejects mismatched content")
	Net.mode = Net.MODE_ONLINE
	Net.is_server = true
	Net.players = {
		1: {"name": "Orebound Dedicated", "system": "sol", "credits": 0, "score": 0, "host": true, "ready": true},
		2: {"name": "Client", "system": "sol", "credits": 250, "score": 0, "host": false, "ready": true},
	}
	failures += _expect(Net.online_count() == 1, "dedicated server is not counted as a player")
	failures += _expect(Net.players_snapshot().size() == 1
		and int(Net.players_snapshot()[0].get("peer_id", 0)) == 2,
		"dedicated server is hidden from the player roster")
	failures += _expect(Net._admin_default_spawn_peer() == 2,
		"admin spawn defaults to the first active client")
	Net.players.clear()
	failures += _expect(Net.run_command("spawn pod credits 10").contains("no active player"),
		"spawn requires an active pilot target")
	Net.is_server = false
	Net.players = {1: {"name": "Host", "system": "sol", "credits": 250, "score": 0, "host": true, "ready": true}}
	Net.started_at = Time.get_ticks_msec()
	var admin_status := Net.run_command("status")
	failures += _expect(admin_status.contains("mode=online") and admin_status.contains("online=1"),
		"headless admin console reports status")
	Net.mode = "off"
	var peer_backup = Net.multiplayer.multiplayer_peer
	Net.multiplayer.multiplayer_peer = null
	Net.run_command("say maintenance window")
	Net.multiplayer.multiplayer_peer = peer_backup
	var admin_chat := Net.chat_lines(1)
	failures += _expect(admin_chat.size() > 0 and String(admin_chat[0]).contains("[Server-Admin]"),
		"server broadcasts are prefixed with [Server-Admin]")
	Net.mode = Net.MODE_ONLINE
	failures += _expect(not Net.pvp_allowed("sol") and not Net.pvp_allowed("proxima"),
		"PVP is disabled in tier 0-1 systems")
	failures += _expect(Net.pvp_allowed("vega") and Net.pvp_allowed("tau_ceti"),
		"PVP is enabled in tier 2+ systems")
	failures += _expect(Net.run_command("pvp").contains("tier 2+"),
		"headless admin console reports the PVP rule")
	failures += _expect(Net.run_command("help").contains("kick") and Net.run_command("help").contains("status"),
		"headless admin console exposes commands")
	failures += _expect(Net.run_command("players").contains("Host"), "headless admin console lists players")
	failures += _expect(Net.run_command("content").contains("hash:"), "headless admin console reports content hash")
	var net_snap := Net.server_snapshot()
	failures += _expect(int(net_snap.get("max_players", 0)) == 8, "server API reports eight-player capacity")
	failures += _expect(MarketAPI._web_index().contains("factory.html"), "local API serves the auto-refresh web pages")
	Net.mode = "off"
	Net.players.clear()

	var map_view: Variant = StarMapScript.new()
	map_view.systems = [{"id": "sol", "name": "Sol Belt", "pos": [0.0, 0.0], "tier": 0,
		"risk": 0.0, "discovered": true, "current": true, "claimable": false, "color": "#4fd1ff"}]
	map_view.custom_minimum_size = Vector2(400, 300)
	add_child(map_view)
	failures += _expect(is_instance_valid(map_view), "star map canvas instantiates")
	map_view._zoom_by(1.4)
	failures += _expect(map_view._zoom > 1.0, "galaxy map zooms with the wheel or pinch")
	map_view.queue_free()

	Game.current_system = "sol"
	_build_world()
	var special_keepouts := _special_keepout_sites()
	var special_gap_min := INF
	for test_rock in asteroids:
		for site in special_keepouts:
			var gap: float = test_rock.position.distance_to(Vector2(site.pos)) \
				- float(test_rock.radius) - float(site.radius)
			special_gap_min = minf(special_gap_min, gap)
	failures += _expect(special_gap_min >= ASTEROID_SPECIAL_CLEARANCE * 0.5,
		"asteroids and special spawns keep clear of each other")
	var asteroid_gap_min := INF
	for i in range(asteroids.size()):
		for j in range(i + 1, asteroids.size()):
			var surface_gap: float = asteroids[i].position.distance_to(asteroids[j].position) \
				- asteroids[i].radius - asteroids[j].radius
			asteroid_gap_min = minf(asteroid_gap_min, surface_gap)
	failures += _expect(asteroid_gap_min >= 150.0, "asteroids keep wider spacing within belts")
	var debris_overlaps := 0
	for piece in debris_nodes:
		if not is_instance_valid(piece):
			continue
		for asteroid in asteroids:
			if is_instance_valid(asteroid) and piece.position.distance_to(asteroid.position) \
					< float(asteroid.radius) * 0.9 + float(piece.radius):
				debris_overlaps += 1
		for station_node in stations:
			if is_instance_valid(station_node) and piece.position.distance_to(station_node.position) \
					< station_node.collision_radius() + float(piece.radius):
				debris_overlaps += 1
		for anomaly_node in anomalies:
			if is_instance_valid(anomaly_node) and piece.position.distance_to(anomaly_node.position) \
					< maxf(24.0, float(anomaly_node.radius) * 0.95) + float(piece.radius):
				debris_overlaps += 1
	failures += _expect(debris_overlaps == 0, "cosmetic debris spawns clear of solid objects")
	var station_hull_ok := _hub != null and _hub.collision_radius() > 100.0 \
		and _hub._collision_body != null and _hub._collision_shape != null \
		and _hub._collision_shape.shape is CircleShape2D
	failures += _expect(station_hull_ok, "stations carry a collision hull matching their model")
	var station_radius_ok := true
	for visual_key in ["transit", "commerce", "refinery", "mining", "research", "habitat", "bastion", "shipyard", "outpost"]:
		if PropModelLibrary.station_collision_radius(visual_key, "hub") >= 240.0:
			station_radius_ok = false
	failures += _expect(station_radius_ok, "station collision hulls stay inside their docking rings")
	var clip_probe_a: Variant = CombatShipScript.new()
	clip_probe_a.configure(self, "hostile", "", "sol", 0)
	clip_probe_a.size_id = "m"
	var clip_probe_b: Variant = CombatShipScript.new()
	clip_probe_b.configure(self, "hostile", "", "sol", 0)
	clip_probe_b.size_id = "m"
	var clip_origin: Vector2 = _hub.global_position if _hub != null else Vector2.ZERO
	var open_point := keep_clear_of_obstacles(clip_origin + Vector2(900.0, -900.0), 80.0)
	clip_probe_a.position = clip_origin
	clip_probe_b.position = open_point
	combat_ships.append(clip_probe_a)
	combat_ships.append(clip_probe_b)
	world_root.add_child(clip_probe_a)
	world_root.add_child(clip_probe_b)
	_resolve_ship_overlaps()
	var clip_station_gap: float = clip_probe_a.global_position.distance_to(_hub.global_position)
	failures += _expect(clip_station_gap >= _hub.collision_radius() + ship_clearance_radius(clip_probe_a) - 0.5,
		"ships are pushed clear of station hulls")
	clip_probe_a.position = open_point
	clip_probe_b.position = open_point + Vector2(4.0, 0.0)
	_resolve_ship_overlaps()
	failures += _expect(clip_probe_a.global_position.distance_to(clip_probe_b.global_position) \
		>= ship_clearance_radius(clip_probe_a) + ship_clearance_radius(clip_probe_b) - 0.5,
		"ships separate instead of overlapping each other")
	combat_ships.erase(clip_probe_a)
	combat_ships.erase(clip_probe_b)
	clip_probe_a.queue_free()
	clip_probe_b.queue_free()
	var wreck_ids := ["derelict_freighter", "unstable_wreck", "hulk_cluster"]
	var has_wreck := false
	for site in anomalies:
		if is_instance_valid(site) and String(site.anomaly_id) in wreck_ids:
			has_wreck = true
	failures += _expect(anomalies.size() >= 3 and has_wreck,
		"derelict and wreck sites spawn in a findable band")
	var research_sites := 0
	var research_near_planet := false
	for site_node in anomalies:
		if not is_instance_valid(site_node) or String(site_node.anomaly_id) != "planetary_research":
			continue
		research_sites += 1
		for planet in DB.system_data("sol").get("planets", []):
			var planet_pos := _vec(planet.get("pos", [0, 0])) * world_scale
			if site_node.position.distance_to(planet_pos) < 1600.0:
				research_near_planet = true
	failures += _expect(research_sites >= 1 and research_near_planet,
		"planets spawn research caches across the system")

	var pirates_at_start := 0
	for combat_node in combat_ships:
		if is_instance_valid(combat_node) and String(combat_node.role) == "hostile" \
				and combat_node.global_position.distance_to(_hub.global_position) < 2200.0:
			pirates_at_start += 1
	failures += _expect(pirates_at_start == 0, "no pirates spawn at game start")

	failures += _expect(_jump_portals.size() == 1
		and Game.jump_portal_direction("sol").length() > 0.99,
		"system spawns a physical jump portal")
	var bastion_found := false
	var routed_patrols := 0
	for station_node in stations:
		if is_instance_valid(station_node) and String(station_node.station_name) == "Bastion":
			bastion_found = true
	for combat_node in combat_ships:
		if is_instance_valid(combat_node) and String(combat_node.role) == "patrol" \
				and not combat_node.patrol_route.is_empty():
			routed_patrols += 1
	failures += _expect(bastion_found and routed_patrols >= 2,
		"jump portals are guarded by a bastion and patrols")
	var jump_destinations := _jump_destinations()
	var has_proxima := false
	var has_current := false
	for row in jump_destinations:
		if String(row.get("id", "")) == "proxima":
			has_proxima = true
		if String(row.get("id", "")) == Game.current_system:
			has_current = true
	failures += _expect(has_proxima and not has_current,
		"jump portal lists destinations without the current system")
	_open_jump_dialog()
	failures += _expect(_jump_open and _jump_layer != null and _jump_root != null
		and Game.ui_menu_open,
		"jump portal dialog opens with a destination list")
	_close_jump_dialog()
	failures += _expect(not _jump_open and _jump_layer == null and not Game.ui_menu_open,
		"jump portal dialog closes and releases the menu lock")

	var micro_result := Game.scan_anomaly("sol", "micro_test_site", "micro_jump")
	failures += _expect(bool(micro_result.get("micro_jump", false)),
		"micro-jump anomalies flag a deep-space encounter")
	Game.anomalies_scanned.erase("sol:micro_test_site")
	var saved_ship_pos := Vector2(900.0, 0.0)
	var prior_ship = ship
	var test_ship: Ship = Ship.new()
	test_ship.configure(Game.current_ship)
	add_child(test_ship)
	test_ship.global_position = saved_ship_pos
	ship = test_ship
	var hostiles_before := _hostile_count()
	_begin_micro_jump(saved_ship_pos)
	failures += _expect(not _micro_jump.is_empty() and _hostile_count() >= hostiles_before + 2,
		"micro-jump spawns a deep-space pirate fight")
	for pirate_node in _micro_jump.get("pirates", []):
		if is_instance_valid(pirate_node):
			combat_ships.erase(pirate_node)
			pirate_node.queue_free()
	_micro_jump = {}
	ship = prior_ship
	test_ship.set_physics_process(false)
	test_ship.queue_free()

	var npc_saved_campaign := Game.campaign_index
	var npc_saved_completed: Array = Game.campaign_completed.duplicate()
	var npc_saved_projects: Dictionary = Game.npc_outpost_projects.duplicate(true)
	var npc_saved_credits := Game.credits
	var npc_saved_research := Game.research_points
	var npc_saved_rep: Dictionary = Game.faction_reputation.duplicate(true)
	Game.campaign_index = 1
	Game.npc_outpost_projects = {}
	failures += _expect(Game.npc_project_available("sol"), "npc outpost project opens after the intro")
	var npc_project := Game.npc_project_start("sol", "vesta_deep", "Vesta Deep", "hematite", "coal")
	var npc_goal := int(npc_project.get("goal", 0))
	failures += _expect(not npc_project.is_empty() and npc_goal >= 5 and npc_goal <= 10,
		"npc outpost needs five to ten deliveries")
	var npc_item := String(npc_project.get("item", ""))
	var npc_amount := int(npc_project.get("amount", 1))
	var npc_held := Game.item_count(npc_item)
	var npc_credits := Game.credits
	Game.add_item_force(npc_item, npc_amount)
	var npc_delivery := Game.npc_project_deliver("sol", "vesta_deep")
	failures += _expect(bool(npc_delivery.get("ok", false)) and Game.credits > npc_credits
		and Game.item_count(npc_item) == npc_held,
		"npc outpost delivery pays credits and consumes the cargo")
	for _i in range(npc_goal - 1):
		var request := Game.npc_project_for("sol")
		Game.add_item_force(String(request.get("item", "")), int(request.get("amount", 1)))
		npc_delivery = Game.npc_project_deliver("sol", "vesta_deep")
	failures += _expect(Game.npc_outpost_built("sol") and Game.npc_outpost_price_modifier("sol", "hematite") < 0.0,
		"completed npc outpost softens local ore prices")
	failures += _expect(Game.npc_outpost_stock_bonus("sol", "hematite") > 0,
		"completed npc outpost boosts nearby station stock")
	failures += _expect(Game.npc_outpost_summary("sol").contains("ONLINE"),
		"npc outpost reports its online supply")
	_spawn_npc_outpost_stations()
	var npc_station_found := false
	for station_node in stations:
		if is_instance_valid(station_node) and String(station_node.station_name) == "NPC Mining Outpost":
			npc_station_found = true
	failures += _expect(npc_station_found, "completed npc outpost becomes a dockable station")
	for station_node in stations.duplicate():
		if is_instance_valid(station_node) and String(station_node.station_name) == "NPC Mining Outpost":
			stations.erase(station_node)
			station_node.queue_free()
	var npc_save := Game.to_dict()
	Game.npc_outpost_projects = {}
	Game.from_dict(npc_save)
	failures += _expect(Game.npc_outpost_built("sol"), "save/load roundtrip npc outpost")
	Game.campaign_index = npc_saved_campaign
	Game.campaign_completed = npc_saved_completed
	Game.npc_outpost_projects = npc_saved_projects
	Game.credits = npc_saved_credits
	Game.research_points = npc_saved_research
	Game.faction_reputation = npc_saved_rep
	var local_map: Variant = SystemMapScript.new()
	local_map.main = self
	local_map.system_id = "sol"
	local_map.custom_minimum_size = Vector2(600, 420)
	add_child(local_map)
	if not Game.discovered_systems.has("proxima"):
		Game.discovered_systems.append("proxima")
	var scanned_rock: Variant = asteroids[0] if not asteroids.is_empty() else null
	if scanned_rock != null:
		scanned_rock.scanned = true
	var local_entries: Array = local_map.entries()
	var has_planet := false
	var has_station := false
	var has_asteroid := false
	var has_jump := false
	var has_unscanned := false
	var has_scanned := false
	var only_map_kinds := true
	var all_have_pos := true
	var allowed_kinds := ["star", "planet", "station", "large_asteroid", "asteroid", "asteroid_summary", "jump", "anomaly"]
	for entry in local_entries:
		var kind := String(entry.get("kind", ""))
		if kind != "asteroid_summary" and not entry.has("pos"):
			all_have_pos = false
		if kind not in allowed_kinds:
			only_map_kinds = false
		match kind:
			"planet":
				has_planet = true
			"station":
				has_station = true
			"asteroid":
				has_asteroid = true
				if bool(entry.get("scanned", false)):
					has_scanned = true
				else:
					has_unscanned = true
			"jump":
				has_jump = true
	failures += _expect(has_planet and has_station and has_jump,
		"local system map covers planets, stations and jump points")
	failures += _expect(has_asteroid and has_scanned and has_unscanned,
		"local system map covers scanned and unscanned asteroids")
	failures += _expect(only_map_kinds, "local system map never lists ships")
	failures += _expect(all_have_pos, "every drawable system-map entry has a position")
	local_map._pan = Vector2.ZERO
	local_map._pan_by(Vector2(30, 16))
	failures += _expect(local_map._pan != Vector2.ZERO, "local system map drags before zooming")
	local_map._pan = Vector2.ZERO
	local_map._zoom_by(1.4)
	failures += _expect(local_map._zoom > 1.0, "local system map zooms with the wheel or pinch")
	var pan_before: Vector2 = local_map._pan
	local_map._pan_by(Vector2(120, 40))
	failures += _expect(local_map._pan != pan_before, "local system map pans while zoomed")
	var dest_entry := {}
	for entry in local_entries:
		var k := String(entry.get("kind", ""))
		if k == "station" or k == "asteroid" or k == "large_asteroid":
			dest_entry = entry
			break
	if not dest_entry.is_empty():
		var raw_pos = dest_entry.get("pos", Vector2.ZERO)
		var dest_pos := Vector2.ZERO
		if raw_pos is Vector2:
			dest_pos = raw_pos
		elif raw_pos is Array and raw_pos.size() >= 2:
			dest_pos = Vector2(float(raw_pos[0]), float(raw_pos[1]))
		Game.set_nav_destination("sol", String(dest_entry.get("kind", "")),
			String(dest_entry.get("key", "")), String(dest_entry.get("name", "")),
			dest_pos)
		failures += _expect(not Game.nav_destination.is_empty()
			and Game.nav_destination_name() == String(dest_entry.get("name", "")),
			"selected asteroid or station becomes the destination")
		var nav_save := Game.to_dict()
		Game.reset_run()
		Game.from_dict(nav_save)
		failures += _expect(String(Game.nav_destination.get("id", "")) == String(dest_entry.get("key", "")),
			"save/load roundtrip nav destination")
	local_map.queue_free()

	# map shortcut and cargo panel
	var map_action_bound := InputMap.has_action("map")
	var map_key_found := false
	if map_action_bound:
		for ev in InputMap.action_get_events("map"):
			if ev is InputEventKey and ev.physical_keycode == KEY_M:
				map_key_found = true
	failures += _expect(map_action_bound and map_key_found, "M is bound to the local map action")
	var prev_game_started := _game_started
	_game_started = true
	var map_items_saved := Game.items.duplicate(true)
	Game.items = { "hematite": 4, "steel": 2 }
	var map_key := InputEventKey.new()
	map_key.physical_keycode = KEY_M
	map_key.keycode = KEY_M
	map_key.pressed = true
	_unhandled_input(map_key)
	var map_overlay_opened := _local_map_layer != null and _local_map_view != null
	failures += _expect(map_overlay_opened, "M opens the paused local map view")
	var map_title_shown := false
	var map_cargo_shown := false
	if _local_map_view != null and is_instance_valid(_local_map_view):
		_local_map_view._refresh_cargo()
		for node in _local_map_view.find_children("*", "Label", true, false):
			if node is Label:
				var map_text := String((node as Label).text)
				if map_text.contains("SHIP CARGO"):
					map_title_shown = true
				if map_text.contains("Hematite"):
					map_cargo_shown = true
	failures += _expect(map_title_shown and map_cargo_shown,
		"local map view displays current cargo")
	if _local_map_view != null and is_instance_valid(_local_map_view):
		_local_map_view._input(map_key)
	failures += _expect(_local_map_layer == null and _local_map_view == null and not get_tree().paused,
		"M closes the local map view")
	Game.items = map_items_saved
	_game_started = prev_game_started
	_clear_world()

	# economy sanity: every transformation must add value
	var negative_recipes := 0
	for recipe in DB.recipes:
		var in_value := 0
		var out_value := 0
		for id in recipe.get("inputs", {}):
			in_value += DB.item_value(String(id)) * int(recipe["inputs"][id])
		for id in recipe.get("outputs", {}):
			out_value += DB.item_value(String(id)) * int(recipe["outputs"][id])
		if out_value <= in_value:
			negative_recipes += 1
	failures += _expect(negative_recipes == 0, "every recipe adds material value")

	Game.reset_run()
	Game.credits = 1000
	Game.add_item_force("hematite", 60)
	var buy_credits := Game.credits
	failures += _expect(not Game.buy("coal", 1), "buy rejects when cargo is full")
	failures += _expect(Game.item_count("coal") == 0 and Game.credits == buy_credits,
		"failed buy grants no free cargo")

	# limit-order exchange, broker fees and hull insurance
	Game.reset_run()
	Game.current_station_key = ""
	failures += _expect(Game.order_slots() >= 6, "exchange offers order slots")
	failures += _expect(Game.order_fee(100, 2) >= 4, "exchange charges a broker fee")
	Game.credits = 5000
	Game.cargo_capacity = 200
	var order_credits := Game.credits
	var coal_ask := Game.buy_price("coal", 1, "sol")
	failures += _expect(Game.place_trade_order("coal", "buy", coal_ask, 10), "place a limit buy order")
	var buy_fee := Game.order_fee(coal_ask, 10)
	failures += _expect(Game.credits == order_credits - coal_ask * 10 - buy_fee, "limit buy holds escrow and fee")
	failures += _expect(Game.order_book("coal").bids.size() == 1, "order book shows the bid")
	var buy_order_id := int(Game.trade_orders[0]["id"])
	failures += _expect(Game.cancel_trade_order(buy_order_id), "cancel a limit buy")
	failures += _expect(Game.credits == order_credits - buy_fee, "cancel refunds buy escrow")

	Game.add_item_force("coal", 10)
	var sell_credits := Game.credits
	var coal_bid := Game.sell_price("coal", 1, "sol")
	failures += _expect(Game.place_trade_order("coal", "sell", coal_bid, 5), "place a limit sell order")
	failures += _expect(Game.item_count("coal") == 5, "limit sell escrows cargo")
	var sell_order_id := int(Game.trade_orders[0]["id"])
	failures += _expect(Game.cancel_trade_order(sell_order_id), "cancel a limit sell")
	failures += _expect(Game.item_count("coal") == 10, "cancel returns sell escrow")

	Game.reset_run()
	Game.current_station_key = ""
	Game.credits = 5000
	Game.cargo_capacity = 200
	var fill_ask := Game.buy_price("coal", 1, "sol")
	Game.place_trade_order("coal", "buy", fill_ask, 2)
	Game._order_timer = 0.0
	Game.tick_trade_orders(Game.ORDER_TICK)
	Game.tick_trade_orders(Game.ORDER_TICK)
	failures += _expect(Game.item_count("coal") >= 2, "marketable limit buy fills")
	failures += _expect(Game.trade_orders.is_empty(), "filled buy order clears")

	Game.reset_run()
	Game.current_station_key = ""
	Game.credits = 5000
	Game.cargo_capacity = 200
	Game.market_stock["sol"] = {"coal": 0}
	var empty_ask := Game.buy_price("coal", 1, "sol")
	Game.place_trade_order("coal", "buy", empty_ask, 2)
	Game._order_timer = 0.0
	Game.tick_trade_orders(Game.ORDER_TICK)
	failures += _expect(Game.item_count("coal") == 0, "limit buy respects exchange stock")

	Game.reset_run()
	Game.current_station_key = ""
	Game.credits = 1000
	Game.cargo_capacity = 200
	Game.add_item_force("coal", 2)
	var sell_fill_bid := Game.sell_price("coal", 1, "sol")
	Game.place_trade_order("coal", "sell", sell_fill_bid, 2)
	var sell_wallet := Game.credits
	Game._order_timer = 0.0
	Game.tick_trade_orders(Game.ORDER_TICK)
	Game.tick_trade_orders(Game.ORDER_TICK)
	failures += _expect(Game.item_count("coal") == 0 and Game.credits > sell_wallet, "marketable limit sell fills")
	failures += _expect(Game.trade_orders.is_empty(), "filled sell order clears")

	Game.reset_run()
	Game.owned_ships = ["kestrel", "prospector"]
	Game.current_ship = "prospector"
	Game.recalculate_stats(true)
	Game.credits = 5000
	var insured_credits := Game.credits
	var premium := Game.insurance_premium("prospector")
	var payout := Game.insurance_payout("prospector")
	failures += _expect(Game.buy_insurance("prospector"), "buy hull insurance")
	failures += _expect(Game.credits == insured_credits - premium, "insurance premium is deducted")
	failures += _expect(Game.has_insurance("prospector"), "insurance policy is active")
	Game.damage_hull(9999.0)
	failures += _expect(Game.current_ship == "kestrel", "destroyed insured hull is replaced")
	failures += _expect(not Game.has_insurance("prospector"), "insurance policy is consumed")
	failures += _expect(Game.credits == insured_credits - premium + payout, "insurance pays the policy")
	failures += _expect(Game.insurance_payout("prospector") < int(DB.ship_data("prospector").get("cost", 0)),
		"insurance payout is below replacement cost")

	Game.reset_run()
	Game.credits = 5000
	Game.current_station_key = ""
	Game.place_trade_order("coal", "buy", 10, 5)
	Game.owned_ships = ["kestrel", "prospector"]
	Game.current_ship = "prospector"
	Game.buy_insurance()
	var saved_orders := Game.trade_orders.size()
	var saved_policy := Game.has_insurance("prospector")
	var exchange_save := Game.to_dict()
	Game.reset_run()
	Game.from_dict(exchange_save)
	failures += _expect(Game.trade_orders.size() == saved_orders, "save/load roundtrip trade orders")
	failures += _expect(Game.has_insurance("prospector") == saved_policy, "save/load roundtrip insurance")

	failures += _expect(Net.sanitize_chat("  hello\nworld\t ") == "hello world", "chat sanitises input")
	failures += _expect(Net.sanitize_chat("x".repeat(400)).length() <= Net.CHAT_MAX_LEN, "chat caps message length")
	failures += _expect(Net._is_local_address("127.0.0.1") and Net._is_local_address("::1"),
		"loopback addresses count as local")
	failures += _expect(not Net._is_local_address("203.0.113.9") and not Net._is_local_address(""),
		"remote and empty addresses are not local")
	Net.players = {
		1: {"name": "Host", "system": "sol", "credits": 250, "score": 0, "host": true, "ready": true},
		2: {"name": "Rival", "system": "sol", "credits": 250, "score": 9, "host": false, "ready": true},
		3: {"name": "Scout", "system": "sol", "credits": 250, "score": 3, "host": false, "ready": true},
	}
	Net.scores = {"1": 0, "2": 9, "3": 3}
	var board := Net.leaderboard(3)
	failures += _expect(String(board[0]["name"]) == "Rival" and int(board[0]["score"]) == 9,
		"leaderboard sorts scores")
	Net.players.clear()
	Net.scores.clear()

	# data-mod loader merge semantics and server file logging
	var mod_loader: Variant = ModLoaderScript.new()
	var base_mod := {
		"items": { "a": { "value": 1 } },
		"recipes": [{ "id": "x", "value": 1 }],
	}
	var incoming_mod := {
		"items": { "a": { "value": 2 }, "b": { "value": 3 } },
		"recipes": [{ "id": "x", "value": 9 }, { "id": "y", "value": 4 }],
	}
	var merged_mod: Dictionary = mod_loader._merge_value(base_mod, incoming_mod)
	failures += _expect(int(merged_mod["items"]["a"]["value"]) == 2
		and int(merged_mod["items"]["b"]["value"]) == 3, "mod items merge by key")
	failures += _expect(int(merged_mod["recipes"][0]["value"]) == 9
		and String(merged_mod["recipes"][1]["id"]) == "y", "mod arrays merge by id and append")
	failures += _expect(DB.mods is Array and DB.mod_by_id("orebound_example").is_empty(),
		"disabled example mod is not loaded")
	var base_hash := DB.base_content_hash
	var runtime_pkg := {
		"id": "selftest_runtime",
		"name": "Selftest Runtime",
		"balance": {
			"allow_t0_construction": true,
			"support_repair_enabled": true,
			"support_repair_radius": 900.0,
			"support_repair_amount": 8.0,
			"support_repair_interval": 2.0,
			"support_repair_credits": 2.0,
		},
	}
	failures += _expect(DB.activate_runtime_balance_mod(runtime_pkg), "runtime mod activates")
	failures += _expect(DB.has_runtime_mod() and DB.content_hash != base_hash,
		"runtime mod changes the content hash")
	failures += _expect(Game.can_own_system("sol"), "T0 construction mod unlocks communal systems")
	failures += _expect(DB.deactivate_runtime_balance_mod("selftest_runtime"), "runtime mod deactivates")
	failures += _expect(not DB.has_runtime_mod() and DB.content_hash == base_hash,
		"runtime mod deactivation restores the base hash")
	failures += _expect(not Game.can_own_system("sol"), "T0 construction reverts on deactivation")
	var pod_credits_before := Game.credits
	var admin_pod: Variant = CargoCanisterScript.new()
	admin_pod.configure("", 0, "ADMIN", 75)
	add_child(admin_pod)
	cargo_drops.append(admin_pod)
	_collect_cargo_drop(admin_pod)
	failures += _expect(Game.credits == pod_credits_before + 75,
		"admin cargo pod pays credits on pickup")
	var grant_before := Game.credits
	var grant_result := admin_grant("credits", 250)
	failures += _expect(Game.credits == grant_before + 250 and grant_result.contains("credits"),
		"admin grant adds credits")
	var support_npc: Variant = NpcShipScript.new()
	support_npc.configure(self, "concord", "trader", "sol")
	add_child(support_npc)
	support_npc.global_position = Vector2(120, 0)
	support_npc.hp = support_npc.hp_max - 12.0
	var healed := _repair_support_target(support_npc, Vector2.ZERO, 900.0, 5.0)
	failures += _expect(is_equal_approx(healed, 5.0)
		and is_equal_approx(support_npc.hp, support_npc.hp_max - 7.0),
		"support repair heals a nearby friendly NPC")
	support_npc.queue_free()
	ServerLog.start("user://logs/selftest_server.log")
	ServerLog.info("selftest logging")
	var log_written := FileAccess.file_exists("user://logs/selftest_server.log")
	ServerLog.close()
	failures += _expect(log_written, "dedicated server log file is written")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://logs/selftest_server.log"))

	# campaign industry goal uses the grid factory
	Game.reset_run()
	Game.credits = 100000
	Game.add_item_force("steel", 50)
	Game.add_item_force("circuit", 10)
	Game.place_factory_module("sol", 0, 0, "delivery_point")
	Game.place_factory_module("sol", 1, 0, "generator")
	Game.place_factory_module("sol", 2, 0, "refinery")
	Game.place_factory_module("sol", 3, 0, "ore_input")
	Game.campaign_index = 5
	failures += _expect(Game.factory_module_total_all() == 4, "factory module total counts grid modules")
	failures += _expect(Game.campaign_goal_met(), "industry campaign goal accepts factory modules")

	# platforms feed the delivery point when a factory is present
	Game.reset_run()
	Game.place_factory_module("sol", 0, 0, "delivery_point")
	Game.register_platform_site("sol", {
		"id": "delivery_test", "name": "Delivery Test", "ore": "hematite",
		"secondary": "", "reserve": 20, "yield": 4, "cycle": 1.0,
	})
	Game.deploy_platform("sol", "delivery_test")
	Game.tick_platforms(1.0)
	var delivery_buf := Game.factory_building_buffer("sol", "0,0")
	var delivery_total := 0
	for count in delivery_buf.get("out", {}).values():
		delivery_total += int(count)
	failures += _expect(delivery_total > 0, "platform output enters the factory delivery point")
	failures += _expect(not InputMap.has_action("board"), "first-person boarding input removed")

	# ============================================================ Phase 1: NPC corporations
	Game.reset_run()
	Game.credits = 10000
	Game.playtime = 0.0
	failures += _expect(not bool(Game.corp_founded), "corporation starts unfounded")
	failures += _expect(Game.found_corporation("Orebound Logistics"), "found a player corporation")
	failures += _expect(bool(Game.corp_founded) and Game.corp_name == "Orebound Logistics"
		and Game.corp_tag == "ORE" and int(Game.corp_level) == 1 and int(Game.credits) == 9500,
		"corporation founding deducts 500 cr and derives a tag")
	failures += _expect(not Game.found_corporation("Second Corp"), "corporation can only be founded once")
	failures += _expect(Game.corporation_fighter_cap() == 3, "level 1 corporation fields a three-ship wing")
	failures += _expect(Game.corporation_upgrade_cost() == 1600 and Game.upgrade_corporation()
		and int(Game.corp_level) == 2 and Game.corporation_capacity() == 9
		and Game.corporation_fighter_cap() == 4,
		"corporation level 2 expands crew and fighter caps")
	Game.credits = 10000
	failures += _expect(Game.corporation_upgrade_cost() == 3600 and Game.upgrade_corporation()
		and int(Game.corp_level) == 3 and Game.corporation_capacity() == 12
		and Game.corporation_fighter_cap() == 5 and Game.corporation_upgrade_cost() == 0
		and not Game.can_upgrade_corporation(),
		"corporation level 3 caps the upgrade path")
	var app_key := "sol:corp_test"
	var apps_a: Array = Game.corporation_applicants(app_key)
	var apps_b: Array = Game.corporation_applicants(app_key)
	var stable_apps := apps_a.size() == 3
	if stable_apps:
		for i in range(3):
			if String((apps_a[i] as Dictionary).get("id", "")) \
					!= String((apps_b[i] as Dictionary).get("id", "")):
				stable_apps = false
	failures += _expect(stable_apps, "station applicants stay stable within a rotation")
	var fighter_app: Dictionary = {}
	var miner_app: Dictionary = {}
	for raw_app in apps_a:
		if not (raw_app is Dictionary):
			continue
		var app_row: Dictionary = raw_app
		if String(app_row.get("role", "")) == "fighter" and fighter_app.is_empty():
			fighter_app = app_row
		elif String(app_row.get("role", "")) == "miner" and miner_app.is_empty():
			miner_app = app_row
	failures += _expect(not fighter_app.is_empty() and not miner_app.is_empty()
		and int(fighter_app.get("salary_ask", 0)) > int(fighter_app.get("salary_floor", 0))
		and int(miner_app.get("salary_floor", 0)) > 0,
		"applicants include fighter and miner pilots with salary floors")
	var negotiation_open := int(Game.corporation_negotiation_offer(fighter_app))
	failures += _expect(negotiation_open <= int(fighter_app.get("salary_ask", 0))
		and negotiation_open >= int(fighter_app.get("salary_floor", 0))
		and negotiation_open % 5 == 0,
		"salary negotiation opens between the floor and the ask")
	var fighter_floor := int(fighter_app.get("salary_floor", 1))
	failures += _expect(not Game.corporation_hire_applicant(app_key,
		String(fighter_app.get("id", "")), fighter_floor - 1),
		"lowball offer is rejected below the salary floor")
	failures += _expect(Game.corporation_hire_applicant(app_key,
		String(fighter_app.get("id", "")), fighter_floor),
		"fighter is hired at the salary floor")
	failures += _expect(Game.corporation_hire_applicant(app_key,
		String(miner_app.get("id", "")), -1),
		"miner is hired at the asked salary")
	failures += _expect(Game.escorts.size() == 1 and Game.corp_miners.size() == 1
		and Game.corporation_crew_count() == 2,
		"hired fighter and miner join the corporation roster")
	var fighter_rec: Dictionary = Game.escorts[0]
	var miner_rec: Dictionary = Game.corp_miners[0]
	var fighter_id := String(fighter_rec.get("id", ""))
	var miner_id := String(miner_rec.get("id", ""))
	failures += _expect(Game.corporation_payroll()
		== int(fighter_rec.get("salary", 0)) + int(miner_rec.get("salary", 0))
		and Game.corporation_payroll() > 0 and Game.crew_upkeep() >= Game.corporation_payroll(),
		"payroll sums pilot salaries and feeds crew upkeep")
	var fighter_damage_before := Game.corporation_pilot_damage(fighter_id)
	var fighter_level_before := int(fighter_rec.get("level", 1))
	Game.corporation_award_xp(fighter_id, 2000.0)
	failures += _expect(int(fighter_rec.get("level", 1)) > fighter_level_before
		and float(fighter_rec.get("xp", 0.0)) >= 0.0
		and Game.corporation_pilot_damage(fighter_id) > fighter_damage_before,
		"pilot XP promotes and raises damage")
	var spare_hull := ""
	for sid in DB.ship_ids():
		var candidate_hull := String(sid)
		if candidate_hull == String(Game.current_ship) or candidate_hull in Game.owned_ships:
			continue
		if String(DB.ship_data(candidate_hull).get("size", "s")) == "s":
			continue
		spare_hull = candidate_hull
		break
	failures += _expect(not spare_hull.is_empty(), "a larger spare hull exists for pilot assignment")
	if not spare_hull.is_empty():
		Game.owned_ships.append(spare_hull)
		var dmg_before_assign := Game.corporation_pilot_damage(fighter_id)
		failures += _expect(Game.corporation_assign_ship(fighter_id, spare_hull)
			and String(fighter_rec.get("assigned_ship", "")) == spare_hull
			and spare_hull not in Game.owned_ships,
			"assigning a hangar hull removes it from the spare pool")
		failures += _expect(Game.corporation_pilot_damage(fighter_id) > dmg_before_assign,
			"an assigned larger hull scales pilot damage")
	failures += _expect(Game.corporation_cycle_miner_assignment(fighter_id) == miner_id,
		"fighter escort assignment cycles onto the miner")
	failures += _expect(Game.corporation_cycle_miner_assignment(fighter_id) == "",
		"fighter escort assignment cycles back to the wing")
	Game.current_system = "sol"
	Game.corp_forced_ambush_chance = 0.0
	var miner_ore := String(miner_rec.get("cargo_ore", "hematite"))
	var stored_before_cycle := Game.storage_count(miner_ore, "sol")
	miner_rec["cycle_timer"] = 0.1
	Game._corporation.tick(0.2)
	failures += _expect(int(miner_rec.get("delivered_total", 0)) > 0
		and Game.storage_count(miner_ore, "sol") > stored_before_cycle,
		"corp miner completes a cycle and delivers ore to storage")
	failures += _expect(float(miner_rec.get("cycle_timer", 0.0)) > 60.0,
		"corp miner resets to the long mining cycle after delivery")
	miner_rec["morale"] = 20.0
	miner_rec["demand_salary"] = 0
	Game.unpaid_wages = 0
	Game.corp_pay_timer = 0.0
	Game._corporation.tick(0.01)
	failures += _expect(int(miner_rec.get("demand_salary", 0)) > int(miner_rec.get("salary", 0)),
		"low morale triggers a pay demand")
	var demanded_salary := int(miner_rec.get("demand_salary", 0))
	failures += _expect(Game.corporation_accept_crew_demand(miner_id)
		and int(miner_rec.get("salary", 0)) == demanded_salary
		and int(miner_rec.get("demand_salary", 0)) == 0,
		"accepting a pay demand raises salary and settles morale")
	var corp_save: Dictionary = Game.to_dict()
	var saved_miner_salary := int(miner_rec.get("salary", 0))
	var saved_fighter_level := int(fighter_rec.get("level", 1))
	var saved_applicant_count := (Game.corp_applicants.get(app_key, []) as Array).size()
	Game.reset_run()
	Game.from_dict(corp_save)
	var loaded_fighter: Dictionary = Game.corporation_find_pilot(fighter_id)
	var loaded_miner: Dictionary = Game.corporation_find_pilot(miner_id)
	failures += _expect(bool(Game.corp_founded) and Game.corp_name == "Orebound Logistics"
		and int(Game.corp_level) == 3,
		"corporation identity and level survive save/load")
	failures += _expect(not loaded_fighter.is_empty() and not loaded_miner.is_empty()
		and int(loaded_fighter.get("level", 1)) == saved_fighter_level
		and String(loaded_fighter.get("assigned_ship", "")) == spare_hull
		and int(loaded_miner.get("salary", 0)) == saved_miner_salary
		and int(loaded_miner.get("delivered_total", 0)) > 0,
		"corporation roster and pilot progress survive save/load")
	failures += _expect((Game.corp_applicants.get(app_key, []) as Array).size()
		== saved_applicant_count, "remaining station applicants survive save/load")
	fighter_rec = loaded_fighter
	miner_rec = loaded_miner
	failures += _expect(Game.corporation_dismiss_pilot(fighter_id)
		and Game.corporation_find_pilot(fighter_id).is_empty()
		and spare_hull in Game.owned_ships,
		"dismissing a pilot returns the assigned hull to the hangar")
	var apps_third: Array = Game.corporation_applicants("sol:corp_test2")
	var third_app: Dictionary = apps_third[0] if not apps_third.is_empty() else {}
	var escorts_before_third := Game.escorts.size()
	if not third_app.is_empty():
		Game.corporation_hire_applicant("sol:corp_test2", String(third_app.get("id", "")), -1)
	if Game.escorts.size() > escorts_before_third:
		var third_rec: Dictionary = Game.escorts[Game.escorts.size() - 1]
		var third_id := String(third_rec.get("id", ""))
		var third_hull := ""
		for sid in DB.ship_ids():
			var candidate := String(sid)
			if candidate != String(Game.current_ship) and candidate not in Game.owned_ships:
				third_hull = candidate
				break
		if not third_hull.is_empty():
			Game.owned_ships.append(third_hull)
			Game.corporation_assign_ship(third_id, third_hull)
		third_rec["demand_salary"] = int(third_rec.get("salary", 40)) + 10
		third_rec["demand_timer"] = 0.05
		Game.unpaid_wages = 0
		Game.corp_pay_timer = 0.0
		Game._corporation.tick(0.01)
		failures += _expect(Game.corporation_find_pilot(third_id).is_empty()
			and (third_hull.is_empty() or third_hull in Game.owned_ships),
			"an unmet pay demand makes a pilot leave and returns the hull")
	else:
		failures += _expect(false, "an unmet pay demand makes a pilot leave and returns the hull")
	var apps_loss: Array = Game.corporation_applicants("sol:corp_test3")
	var loss_app: Dictionary = {}
	for raw_app in apps_loss:
		if raw_app is Dictionary and String((raw_app as Dictionary).get("role", "")) == "miner":
			loss_app = raw_app
			break
	if not loss_app.is_empty():
		Game.corporation_hire_applicant("sol:corp_test3", String(loss_app.get("id", "")), -1)
	var loss_rec: Dictionary = Game.corp_miners[Game.corp_miners.size() - 1] \
		if not Game.corp_miners.is_empty() else {}
	var loss_id := String(loss_rec.get("id", ""))
	var loss_hull := ""
	for sid in DB.ship_ids():
		var candidate := String(sid)
		if candidate != String(Game.current_ship) and candidate not in Game.owned_ships:
			loss_hull = candidate
			break
	if not loss_id.is_empty() and not loss_hull.is_empty():
		Game.owned_ships.append(loss_hull)
		Game.corporation_assign_ship(loss_id, loss_hull)
		failures += _expect(Game.corporation_report_pilot_lost(loss_id, "destroyed in battle")
			and Game.corporation_find_pilot(loss_id).is_empty()
			and loss_hull not in Game.owned_ships,
			"losing a pilot destroys the assigned hull permanently")
	else:
		failures += _expect(false, "losing a pilot destroys the assigned hull permanently")
	var ambush_morale_before := float(miner_rec.get("morale", 70.0))
	var ambush_delivered_before := int(miner_rec.get("delivered_total", 0))
	failures += _expect(Game.corporation_force_miner_ambush(miner_id)
		and bool(miner_rec.get("ambush", false))
		and String(miner_rec.get("status", "")) == "ambushed"
		and int(miner_rec.get("ambush_count", 0)) >= 1,
		"corp miner ambush starts a timed defense")
	failures += _expect(Game.corporation_resolve_miner_ambush(miner_id, true)
		and not bool(miner_rec.get("ambush", true))
		and int(miner_rec.get("delivered_total", 0)) > ambush_delivered_before
		and float(miner_rec.get("morale", 0.0)) >= ambush_morale_before,
		"a defended ambush lets the miner deliver and raises morale")
	var apps_doom: Array = Game.corporation_applicants("sol:corp_test4")
	var doom_app: Dictionary = {}
	for raw_app in apps_doom:
		if raw_app is Dictionary and String((raw_app as Dictionary).get("role", "")) == "miner":
			doom_app = raw_app
			break
	var doomed_id := ""
	var doomed_hull := ""
	if not doom_app.is_empty():
		var miners_before_doom := Game.corp_miners.size()
		Game.corporation_hire_applicant("sol:corp_test4", String(doom_app.get("id", "")), -1)
		if Game.corp_miners.size() > miners_before_doom:
			var doomed_rec: Dictionary = Game.corp_miners[Game.corp_miners.size() - 1]
			doomed_id = String(doomed_rec.get("id", ""))
			for sid in DB.ship_ids():
				var candidate := String(sid)
				if candidate != String(Game.current_ship) and candidate not in Game.owned_ships:
					doomed_hull = candidate
					break
			if not doomed_hull.is_empty():
				Game.owned_ships.append(doomed_hull)
				Game.corporation_assign_ship(doomed_id, doomed_hull)
	if not doomed_id.is_empty() and not doomed_hull.is_empty():
		Game.corporation_force_miner_ambush(doomed_id)
		failures += _expect(Game.corporation_resolve_miner_ambush(doomed_id, false)
			and Game.corporation_find_pilot(doomed_id).is_empty()
			and doomed_hull not in Game.owned_ships,
			"a lost miner ambush also loses the assigned hull permanently")
	else:
		failures += _expect(false, "a lost miner ambush also loses the assigned hull permanently")

	# ============================================================ Phase 2: factions, tax, exploration
	Game.reset_run()
	failures += _expect(DB.factions.size() >= 5 and DB.faction_name("rustjaw") == "Rustjaw Gangs"
		and DB.faction_name("hollow") == "Hollow Syndicate"
		and bool(DB.faction_data("rustjaw").get("hostile", false))
		and bool(DB.faction_data("hollow").get("hostile", false)),
		"pirate factions load with hostile standing data")
	failures += _expect(is_equal_approx(DB.faction_sales_tax("concord"), 0.04)
		and is_equal_approx(DB.faction_sales_tax("rustjaw"), 0.10)
		and is_equal_approx(DB.faction_sales_tax("hollow"), 0.08),
		"factions define territory sales tax rates")
	failures += _expect(not DB.anomaly_by_id("wreck_field").is_empty()
		and not DB.anomaly_by_id("abandoned_station").is_empty()
		and not DB.anomaly_by_id("rich_ore_cache").is_empty(),
		"exploration anomaly types load")
	failures += _expect(not DB.enemy_data("rustjaw_raider").is_empty()
		and not DB.enemy_data("hollow_stalker").is_empty(),
		"pirate enemy archetypes load")
	Game.current_system = "sol"
	var gross_price := Game.sell_price_gross("hematite", 5, "sol")
	var net_price := Game.sell_price("hematite", 5, "sol")
	var tax_amount := Game.sell_tax_amount("hematite", 5, "sol")
	failures += _expect(is_equal_approx(Game.sell_tax_rate("sol"), 0.04),
		"Concord territory charges its sales tax rate")
	failures += _expect(gross_price > net_price and tax_amount == gross_price - net_price
		and net_price == maxi(1, int(floor(float(gross_price) * 0.96))),
		"sales tax is deducted from gross and reported separately")
	Game.add_item_force("hematite", 5)
	var credits_before_sale := Game.credits
	var sale_toasts: Array = []
	var sale_listener := func(text: String, _color: Color): sale_toasts.append(text)
	Game.toast.connect(sale_listener)
	var expected_sale := Game.sell_price("hematite", 5)
	var actual_sale := Game.sell("hematite", 5)
	Game.toast.disconnect(sale_listener)
	var tax_line_seen := false
	for raw_line in sale_toasts:
		if String(raw_line).contains("territory tax"):
			tax_line_seen = true
	failures += _expect(actual_sale == expected_sale
		and Game.credits == credits_before_sale + expected_sale and tax_line_seen,
		"selling pays net after tax and shows the territory tax line")
	var deep_sys := ""
	for sid in DB.system_ids_sorted():
		var sys_id := String(sid)
		if int(DB.system_data(sys_id).get("tier", 0)) >= 4:
			deep_sys = sys_id
			break
	if deep_sys.is_empty():
		Game.generate_galaxy(13579)
		for sid in DB.system_ids_sorted():
			var sys_id := String(sid)
			if int(DB.system_data(sys_id).get("tier", 0)) >= 4:
				deep_sys = sys_id
				break
	failures += _expect(not deep_sys.is_empty(), "a high-tier frontier system exists for exploration")
	var deep_sites: Array = Game.exploration_sites_for(deep_sys)
	var deep_sites_again: Array = Game.exploration_sites_for(deep_sys)
	var sites_kinds_ok := deep_sites.size() >= 2
	if sites_kinds_ok:
		for i in range(deep_sites.size()):
			var site_row: Dictionary = deep_sites[i]
			var repeat_row: Dictionary = deep_sites_again[i]
			if String(site_row.get("id", "")) != String(repeat_row.get("id", "")) \
					or int(site_row.get("depth", 0)) != i + 1 \
					or String(site_row.get("anomaly_id", "")) not in [
						"wreck_field", "rich_ore_cache", "abandoned_station"]:
				sites_kinds_ok = false
	failures += _expect(sites_kinds_ok, "frontier exploration sites are fixed, ordered and deterministic")
	var depth_scale_ok := false
	if deep_sites.size() >= 2:
		var site_one: Dictionary = deep_sites[0]
		var site_two: Dictionary = deep_sites[1]
		depth_scale_ok = is_equal_approx(
			Game._exploration.anomaly_depth_multiplier(deep_sys, String(site_one.get("id", ""))), 1.0) \
			and is_equal_approx(
				Game._exploration.anomaly_depth_multiplier(deep_sys, String(site_two.get("id", ""))), 1.4)
	failures += _expect(depth_scale_ok, "deeper exploration sites raise reward scaling")
	if deep_sites.size() >= 2:
		var scan_site: Dictionary = deep_sites[deep_sites.size() - 1]
		var scan_site_id := String(scan_site.get("id", ""))
		var scan_anomaly := String(scan_site.get("anomaly_id", ""))
		Game.anomalies_scanned.erase("%s:%s" % [deep_sys, scan_site_id])
		var scan_result := Game.scan_anomaly(deep_sys, scan_site_id, scan_anomaly)
		failures += _expect(not scan_result.is_empty()
			and int(scan_result.get("depth", 0)) >= 2
			and float(scan_result.get("depth_multiplier", 1.0)) > 1.0,
			"exploration scans apply site depth scaling")
		failures += _expect(Game.anomaly_scanned(deep_sys, scan_site_id)
			and Game.scan_anomaly(deep_sys, scan_site_id, scan_anomaly).is_empty(),
			"an exploration site resolves only once")

	# pirate outposts + local map exploration markers
	Game.reset_run()
	var outpost_system := ""
	var outpost_rows: Array = []
	for sid in DB.system_ids_sorted():
		var outpost_sys_id := String(sid)
		var rows := _pirate_outpost_sites(outpost_sys_id)
		if not rows.is_empty():
			outpost_system = outpost_sys_id
			outpost_rows = rows
			break
	var catalogue_ok := not outpost_system.is_empty() and outpost_rows.size() == 1
	if catalogue_ok:
		var outpost_row_data: Dictionary = outpost_rows[0]
		if String(outpost_row_data.get("faction", "")) not in ["rustjaw", "hollow"]:
			catalogue_ok = false
		if not String(outpost_row_data.get("name", "")).contains("Rustjaw") \
				and not String(outpost_row_data.get("name", "")).contains("Hollow"):
			catalogue_ok = false
	failures += _expect(catalogue_ok, "a deterministic pirate outpost catalogue spans frontier systems")
	if not outpost_system.is_empty():
		Game.current_system = outpost_system
		_build_world()
		var pirate_stations: Array = []
		for station_node in stations:
			if is_instance_valid(station_node) and String(station_node.role) == "pirate_outpost":
				pirate_stations.append(station_node)
		var outpost_row: Dictionary = outpost_rows[0]
		failures += _expect(pirate_stations.size() == outpost_rows.size()
			and String(pirate_stations[0].get("tier")) == "pirate"
			and String(pirate_stations[0].get_meta("pirate_faction", ""))
				== String(outpost_row.get("faction", ""))
			and String(pirate_stations[0].station_name) == String(outpost_row.get("name", "")),
			"pirate outpost stations spawn in their assigned frontier system")
		failures += _expect(Game.sell_tax_rate(outpost_system) > 0.0
			and Game.sell_price_gross("hematite", 1, outpost_system)
				> Game.sell_price("hematite", 1, outpost_system),
			"frontier systems charge a territory sales tax")
		var anomaly_map: Variant = SystemMapScript.new()
		anomaly_map.main = self
		anomaly_map.system_id = Game.current_system
		anomaly_map.live_world = true
		anomaly_map.custom_minimum_size = Vector2(400, 300)
		add_child(anomaly_map)
		var map_lists_site := false
		for entry in anomaly_map.entries():
			if String(entry.get("kind", "")) == "anomaly":
				map_lists_site = true
				break
		failures += _expect(map_lists_site, "local system map lists exploration sites")
		anomaly_map.queue_free()
	else:
		failures += _expect(false, "pirate outpost stations spawn in their assigned frontier system")
		failures += _expect(false, "local system map lists exploration sites")

	# hostile contact identification
	Game.reset_run()
	Game.current_system = "sol"
	_build_world()
	if not is_instance_valid(ship):
		_spawn_ship()
	if hud == null or not is_instance_valid(hud):
		hud = HUD.new()
		hud.main = self
		add_child(hud)
	Game.in_combat = false
	Game.combat_timer = 0.0
	hud.set_warning("")
	var probe_arch := "rustjaw_raider" if not DB.enemy_data("rustjaw_raider").is_empty() else ""
	var far_probe: Variant = CombatShipScript.new()
	far_probe.configure(self, "hostile", "rustjaw", "sol", 1, probe_arch)
	far_probe.position = ship.global_position + Vector2(4000.0, 0.0)
	combat_ships.append(far_probe)
	world_root.add_child(far_probe)
	_hostile_contacts.clear()
	_update_hostile_contacts(0.1)
	failures += _expect(not bool(far_probe.get_meta("identified", true)),
		"distant hostile contact starts unidentified")
	_update_hostile_contacts(14.2)
	failures += _expect(bool(far_probe.get_meta("identified", false)),
		"a hostile contact is identified after tracking time")
	far_probe.remove_from_group("hostiles")
	combat_ships.erase(far_probe)
	far_probe.queue_free()
	_hostile_contacts.clear()
	if hud != null:
		hud.set_warning("")
	ship.global_position = Vector2(3200.0, 0.0)
	var near_probe: Variant = CombatShipScript.new()
	near_probe.configure(self, "hostile", "rustjaw", "sol", 1, probe_arch)
	near_probe.position = Vector2(3800.0, 0.0)
	near_probe.set_meta("identified", false)
	combat_ships.append(near_probe)
	world_root.add_child(near_probe)
	_update_combat_warning()
	failures += _expect(hud != null and hud._warning.text.contains("UNKNOWN CONTACT"),
		"combat warning withholds unidentified hostile identity")
	failures += _expect(identify_nearest_hostile_contact(1200.0)
		and bool(near_probe.get_meta("identified", false)),
		"scan identifies the nearest hostile contact")
	_update_combat_warning()
	failures += _expect(hud != null and hud._warning.text.contains("RUSTJAW RAIDER"),
		"combat warning names the identified hostile and faction")
	near_probe.remove_from_group("hostiles")
	combat_ships.erase(near_probe)
	near_probe.queue_free()
	_hostile_contacts.clear()
	if hud != null:
		hud.set_warning("")

	# ============================================================ Phase 3: warp overhaul
	Game.reset_run()
	Game.skill_points = 4
	Game.learn_skill("astrogation1")
	Game.completed.append("charted")
	Game.credits = 1000
	Game.fuel = 100.0
	Game.current_system = "sol"
	_build_world()
	if not is_instance_valid(ship):
		_spawn_ship()
	_cancel_warp()
	get_tree().paused = false
	Game.ui_menu_open = false
	Game.autopilot_enabled = false
	var warp_credits_before := Game.credits
	var warp_fuel_before := Game.fuel
	failures += _expect(_start_warp_jump("proxima")
		and _warp_phase == "spool" and not ship.is_physics_processing()
		and ship.velocity == Vector2.ZERO and hud != null
		and hud._warning.text.contains("WARP SPOOLING"),
		"warp jump starts in a spool phase with the drive charging")
	failures += _expect(not _start_warp_jump("vega") and _warp_phase == "spool",
		"a warp in progress cannot be restarted")
	_tick_warp(1.0)
	failures += _expect(_warp_phase == "spool" and _warp_timer > 0.9
		and _warp_layer != null and _warp_overlay != null and _warp_overlay.visible
		and _warp_overlay.progress > 0.45 and _warp_overlay.streaks > 0.2,
		"warp spool drives the overlay and radial streak effects")
	_tick_warp(1.05)
	failures += _expect(_warp_phase == "tunnel" and _warp_timer > 1.1,
		"spool finishes into the warp tunnel phase")
	var tunnel_start_pos: Vector2 = ship.global_position
	_tick_warp(0.6)
	failures += _expect(_warp_phase == "tunnel"
		and ship.global_position.distance_to(tunnel_start_pos) > 3000.0
		and _warp_overlay != null and _warp_overlay.visible
		and _warp_overlay.phase == "tunnel",
		"warp tunnel moves the ship at high speed under the streak overlay")
	_tick_warp(0.7)
	failures += _expect(Game.current_system == "proxima" and _warp_phase == "arrival"
		and _warp_timer > 29.0 and _warp_overlay != null and _warp_overlay.visible
		and _warp_fade > 0.95,
		"warp tunnel resolves into an arrival fade in the destination system")
	failures += _expect(int(warp_credits_before - Game.credits) == Game.jump_cost_to("proxima")
		and is_equal_approx(warp_fuel_before - Game.fuel, Game.JUMP_FUEL),
		"warp charges the normal jump cost and fuel once")
	var synthetic_dest := Vector2(2000.0, 1000.0)
	var synthetic_exit := warp_exit_position(synthetic_dest)
	failures += _expect(absf(synthetic_exit.distance_to(synthetic_dest) - WARP_EXIT_DISTANCE) < 0.5,
		"warp exit resolves 3000 simulation units short of the destination")
	var expected_arrival_exit := warp_exit_position(_warp_destination_point)
	failures += _expect(ship.global_position.distance_to(expected_arrival_exit) < 1.0
		and ship.is_physics_processing(),
		"arrival places the ship at the computed exit and returns control")
	_update_prompt()
	failures += _expect(hud != null and hud._prompt.text.contains("WARP ARRIVAL")
		and hud._prompt.text.contains("TOP SPEED"),
		"arrival HUD shows live remaining distance at top speed")
	ship.global_position = _warp_destination_point + Vector2(40.0, 0.0)
	_warp_fade = 0.0
	_tick_warp(0.1)
	failures += _expect(_warp_phase.is_empty() and _warp_overlay != null
		and not _warp_overlay.visible,
		"arrival clears once the ship reaches the destination")
	_update_prompt()
	failures += _expect(hud != null and not hud._prompt.text.contains("WARP ARRIVAL"),
		"arrival HUD clears after reaching the hub")
	get_tree().paused = true
	failures += _expect(not _start_warp_jump("sol"), "warp cannot start while the tree is paused")
	get_tree().paused = false

	# ============================================================ Phase 4: drone rings, cargo window, maps
	Game.reset_run()
	Game.current_system = "sol"
	Game.skills.append("fabrication1")
	Game.skills.append("command1")
	Game.credits = 20000
	failures += _expect(Game.acquire_module("mining_drone_s") and Game.mining_drone_count() == 1,
		"mining drone cradle equips one visible mining drone")
	var drill_rock := Asteroid.new()
	drill_rock.configure_patches([
		{ "ore": "hematite", "amount": 10.0, "pos": [0.0, 0.0], "radius": 0.30 },
	], 70.0, 515, 77)
	add_child(drill_rock)
	var drill_view: Variant = MiningViewScript.new()
	drill_view.main = self
	drill_view.asteroid = drill_rock
	add_child(drill_view)
	drill_view._active_mining = true
	drill_view._extract_acc = 0.35
	failures += _expect(is_equal_approx(drill_view.drone_ring_progress(0), 0.35),
		"mining drone ring progress tracks extraction")
	drill_view._extract_acc = 0.85
	failures += _expect(drill_view.drone_ring_progress(0) > 0.8,
		"mining drone ring progress rises with the extraction cycle")
	drill_view._sync_mining_drone_progress()
	if Visuals.flight3d and flight3d != null:
		var ring_entries: Array = flight3d._mining_drones
		var lit_segments := 0
		if not ring_entries.is_empty():
			var ring_segments: Array = ring_entries[0].get("segments", [])
			for segment in ring_segments:
				if segment is MeshInstance3D and (segment as MeshInstance3D).visible:
					lit_segments += 1
		failures += _expect(ring_entries.size() == 1 and lit_segments == 12,
			"3D mining drone ring fills with extraction progress")
	else:
		failures += _expect(true, "3D mining drone ring awaits the desktop renderer")
	drill_view.queue_free()
	drill_rock.queue_free()
	Game.reset_run()
	Game.current_system = "sol"
	Game.items = {}
	Game.station_storage = {}
	Game.ui_layout.erase("cargo_window")
	Game.ui_layout.erase("cargo_window_grid")
	Game.ui_layout.erase("win_custom_width")
	Game.add_item_force("hematite", 9)
	var split_deposit := Game.deposit_item("hematite", 4)
	failures += _expect(split_deposit == 4 and Game.item_count("hematite") == 5
		and Game.storage_count("hematite") == 4,
		"cargo fixture splits the hold and station storage")
	var cargo_script: Variant = load("res://scripts/ui/cargo_window.gd")
	var cargo_win: Variant = cargo_script.new()
	add_child(cargo_win)
	cargo_win.set_window_open(true)
	failures += _expect(cargo_win.visible and cargo_win._ship_label.text.begins_with("SHIP")
		and cargo_win._station_label.text.begins_with("STATION"),
		"cargo window opens with hold and storage totals")
	var ship_grid = cargo_win._ship_host.get_child(0)
	var station_grid = cargo_win._station_host.get_child(0)
	failures += _expect(ship_grid is GridContainer and station_grid is GridContainer
		and (ship_grid as GridContainer).get_child_count() == 1
		and (station_grid as GridContainer).get_child_count() == 1,
		"cargo window grid view lists each cargo stack")
	var ship_slot = (ship_grid as GridContainer).get_child(0)
	failures += _expect(String(ship_slot.tooltip_text).contains("Hematite")
		and String(ship_slot.tooltip_text).contains("Volume")
		and String(ship_slot.tooltip_text).contains("5 units"),
		"cargo stacks expose item details in tooltips")
	var grid_before_toggle: bool = cargo_win._grid_view
	cargo_win._toggle_view()
	failures += _expect(cargo_win._grid_view != grid_before_toggle
		and bool(Game.ui_layout.get("cargo_window_grid", true)) == cargo_win._grid_view
		and cargo_win._ship_host.get_child(0) is VBoxContainer,
		"cargo window toggles between grid and list views")
	cargo_win.transfer_item("hematite", "ship", "station")
	failures += _expect(Game.item_count("hematite") == 0 and Game.storage_count("hematite") == 9,
		"cargo window drag transfer moves the hold into storage")
	cargo_win.transfer_item("hematite", "station", "ship")
	failures += _expect(Game.item_count("hematite") == 9 and Game.storage_count("hematite") == 0,
		"cargo window drag transfer moves storage back into the hold")
	cargo_win._rect = Rect2(120.0, 90.0, 640.0, 500.0)
	cargo_win._save_rect()
	var saved_cargo_rect: Array = Game.ui_layout.get("cargo_window", [])
	failures += _expect(saved_cargo_rect.size() == 4
		and is_equal_approx(float(saved_cargo_rect[0]), 120.0)
		and is_equal_approx(float(saved_cargo_rect[2]), 640.0),
		"cargo window rect persists in the UI layout")
	cargo_win.queue_free()
	var cargo_win2: Variant = cargo_script.new()
	add_child(cargo_win2)
	failures += _expect(is_equal_approx(cargo_win2._rect.position.x, 120.0)
		and is_equal_approx(cargo_win2._rect.size.x, 640.0),
		"cargo window restores its saved rect")
	cargo_win2.queue_free()
	fake_station.station_name = "Selftest Station"
	var cargo_ui: Variant = StationUI.new()
	cargo_ui.main = self
	add_child(cargo_ui)
	Game.force_mobile = false
	cargo_ui.open(fake_station)
	cargo_ui.set_cargo_window_open(true)
	failures += _expect(cargo_ui._cargo_window_open and cargo_ui._cargo_window != null
		and cargo_ui._cargo_window.visible,
		"desktop station opens the floating cargo and storage window")
	cargo_ui.close()
	failures += _expect(not cargo_ui._cargo_window_open
		and cargo_ui._cargo_window != null and not cargo_ui._cargo_window.visible,
		"closing the station closes the floating cargo window")
	Game.force_mobile = true
	cargo_ui.open(fake_station)
	cargo_ui.set_cargo_window_open(true)
	failures += _expect(not cargo_ui._cargo_window_open
		and not cargo_ui._cargo_window.visible,
		"mobile layout keeps cargo inline without a floating window")
	cargo_ui.close()
	Game.force_mobile = false
	cargo_ui.queue_free()

	# station UI smoke: corporation and agency tabs, pirate outpost header
	Game.reset_run()
	Game.credits = 5000
	Game.found_corporation("Harbor Combine")
	var phase_ui: Variant = StationUI.new()
	phase_ui.main = self
	add_child(phase_ui)
	phase_ui.open(fake_station)
	failures += _expect(phase_ui._page_titles.has("Corporation")
		and phase_ui._page_titles.has("Agency"),
		"station UI exposes corporation and agency tabs")
	var ui_corp_key := String(Game.current_station_key)
	var ui_apps: Array = Game.corporation_applicants(ui_corp_key)
	var ui_hired := 0
	for raw_ui_app in ui_apps:
		if ui_hired >= 2:
			break
		if raw_ui_app is Dictionary:
			if Game.corporation_hire_applicant(ui_corp_key,
					String((raw_ui_app as Dictionary).get("id", "")), -1):
				ui_hired += 1
	phase_ui._select_page_by_title("Corporation")
	phase_ui._rebuild()
	var corp_header_seen := false
	var corp_fighters_seen := false
	var corp_miners_seen := false
	for node in phase_ui.find_children("*", "Label", true, false):
		if node is Label:
			var label_text := String((node as Label).text)
			if label_text.contains("HARBOR COMBINE"):
				corp_header_seen = true
			if label_text.contains("FIGHTER PILOTS"):
				corp_fighters_seen = true
			if label_text.contains("MINING PILOTS"):
				corp_miners_seen = true
	failures += _expect(corp_header_seen and ui_hired == 2,
		"corporation tab shows the founded corporation header")
	failures += _expect(corp_fighters_seen and corp_miners_seen,
		"corporation tab renders fighter and mining pilot cards")
	phase_ui._select_page_by_title("Agency")
	phase_ui._rebuild()
	var agency_text := false
	for node in phase_ui.find_children("*", "Label", true, false):
		if node is Label and String((node as Label).text).contains("RUSTJAW GANGS"):
			agency_text = true
	failures += _expect(agency_text, "agency tab lists pirate faction territory and tax")
	phase_ui.close()
	phase_ui.queue_free()
	var pirate_station := Station.new()
	pirate_station.station_name = "Rustjaw Test Anchorage"
	pirate_station.tier = "pirate"
	pirate_station.role = "pirate_outpost"
	pirate_station.set_meta("pirate_faction", "rustjaw")
	add_child(pirate_station)
	var pirate_ui: Variant = StationUI.new()
	pirate_ui.main = self
	add_child(pirate_ui)
	pirate_ui.open(pirate_station)
	var pirate_header_seen := false
	for node in pirate_ui.find_children("*", "Label", true, false):
		if node is Label and String((node as Label).tooltip_text).contains("PIRATE OUTPOST"):
			pirate_header_seen = true
	failures += _expect(pirate_header_seen, "pirate outpost station shows its faction outpost header")
	pirate_ui.close()
	pirate_ui.queue_free()
	pirate_station.queue_free()

	# combat lock clears as soon as the last hostile is destroyed
	Game.reset_run()
	Game.current_system = "sol"
	_build_world()
	if not is_instance_valid(ship):
		_spawn_ship()
	Game.clear_combat()
	var probe_a: Variant = CombatShipScript.new()
	probe_a.configure(self, "hostile", "rustjaw", "sol", 1, "rustjaw_raider")
	probe_a.position = ship.global_position + Vector2(800.0, 0.0)
	combat_ships.append(probe_a)
	world_root.add_child(probe_a)
	var probe_b: Variant = CombatShipScript.new()
	probe_b.configure(self, "hostile", "rustjaw", "sol", 1, "rustjaw_raider")
	probe_b.position = ship.global_position + Vector2(-800.0, 0.0)
	combat_ships.append(probe_b)
	world_root.add_child(probe_b)
	Game.enter_combat("weapon fire")
	failures += _expect(Game.in_combat, "combat lock starts during a hostile fight")
	probe_a.take_damage(99999.0)
	failures += _expect(Game.in_combat and not Game.can_dock() and _has_live_hostiles(),
		"combat lock stays while another hostile survives")
	probe_b.take_damage(99999.0)
	failures += _expect(not Game.in_combat and Game.can_dock() and not _has_live_hostiles()
		and nearest_hostile(1200.0) == null,
		"destroying the last hostile clears the combat and mining lock")

	# active production recipe: pinned card, add-run button, materials gating
	Game.reset_run()
	Game.credits = 5000
	Game.add_item_force("coal", 6)
	failures += _expect(Game.craft("coke") and Game.crafting_busy()
		and Game.craft_job_runs() == 1 and Game.craft_queue.is_empty(),
		"active production job starts with one run")
	var prod_duration := float(Game.craft_job.get("duration", 0.0))
	var prod_coal := Game.item_count("coal")
	var prod_ui: Variant = StationUI.new()
	prod_ui.main = self
	add_child(prod_ui)
	prod_ui.open(fake_station)
	prod_ui._select_page_by_title(Loc.t("tab.refine", "Refine"))
	prod_ui._rebuild()
	var refine_index: int = int(prod_ui._page_titles.find(Loc.t("tab.refine", "Refine")))
	failures += _expect(prod_ui._tab_index == refine_index
		and prod_ui._pinned_job_panel != null and prod_ui._pinned_job_panel.visible,
		"refine view pins the active recipe above the recipe list")
	var refine_scroll: Control = prod_ui._page_controls[prod_ui._tab_index]
	var add_btn: Button = prod_ui._pinned_job_panel.find_child("AddActiveRunButton", true, false) as Button \
		if prod_ui._pinned_job_panel != null else null
	failures += _expect(not refine_scroll.is_ancestor_of(prod_ui._pinned_job_panel) and add_btn != null,
		"pinned active recipe stays outside the scroll and offers add run")
	if add_btn != null:
		add_btn.pressed.emit()
	failures += _expect(Game.craft_job_runs() == 2
		and is_equal_approx(float(Game.craft_job.get("duration", 0.0)), prod_duration * 2.0)
		and int((Game.craft_job.get("outputs", {}) as Dictionary).get("coke", 0)) == 2
		and Game.item_count("coal") == prod_coal - 2 and Game.craft_queue.is_empty(),
		"add run extends the active job with materials and time")
	prod_ui._rebuild()
	var add_btn2: Button = prod_ui._pinned_job_panel.find_child("AddActiveRunButton", true, false) as Button \
		if prod_ui._pinned_job_panel != null else null
	failures += _expect(prod_ui._pinned_job_panel != null and prod_ui._pinned_job_panel.visible
		and add_btn2 != null,
		"pinned add run remains available while materials allow")
	if add_btn2 != null:
		add_btn2.pressed.emit()
	prod_ui._rebuild()
	failures += _expect(Game.craft_job_runs() == 3 and Game.item_count("coal") == 0
		and prod_ui._pinned_job_panel != null and prod_ui._pinned_job_panel.visible
		and prod_ui._pinned_job_panel.find_child("AddActiveRunButton", true, false) == null,
		"add run hides once materials run out while the active recipe stays pinned")
	prod_ui._select_page_by_title(Loc.t("tab.fabricate", "Fabricate"))
	prod_ui._rebuild()
	failures += _expect(prod_ui._pinned_job_panel != null and prod_ui._pinned_job_panel.visible,
		"fabricate view also keeps the active recipe pinned")
	prod_ui._starmap_local = true
	prod_ui._select_page_by_title(Loc.t("tab.refine", "Refine"))
	var prod_bar_visible := false
	if prod_ui._pinned_job_panel != null and is_instance_valid(prod_ui._pinned_job_panel):
		for bar_node in prod_ui._pinned_job_panel.find_children("*", "ProgressBar", true, false):
			if bar_node is ProgressBar and (bar_node as ProgressBar).visible:
				prod_bar_visible = true
	failures += _expect(prod_ui._pinned_job_panel != null and prod_ui._pinned_job_panel.visible
		and prod_bar_visible,
		"active recipe progress bar stays visible after visiting the local map tab")
	prod_ui._starmap_local = false
	prod_ui.close()
	prod_ui.queue_free()

	# map destination highlight in flight mode
	Game.reset_run()
	Game.current_system = "sol"
	_build_world()
	if not is_instance_valid(ship):
		_spawn_ship()
	var nav_test_pos := Vector2(900.0, -420.0)
	Game.set_nav_destination("sol", "station", "station:test", "Test Station", nav_test_pos)
	failures += _expect(Game.nav_destination_local(),
		"local map destination is recognised for the flight highlight")
	_update_nav_marker()
	failures += _expect(_nav_marker != null and is_instance_valid(_nav_marker)
		and _nav_marker.visible and _nav_marker.position.distance_to(nav_test_pos) < 0.5,
		"selected map destination shows a flight-world highlight marker")
	var expected_screen: Vector2 = world_root.get_global_transform_with_canvas() * nav_test_pos
	failures += _expect(nav_destination_screen_position().distance_to(expected_screen) < 1.0,
		"destination highlight projects to the target in flight screen space")
	if hud == null or not is_instance_valid(hud):
		hud = HUD.new()
		hud.main = self
		add_child(hud)
	hud._update_nav_destination()
	failures += _expect(hud._nav_highlight != null and is_instance_valid(hud._nav_highlight)
		and hud._nav_text != null and hud._nav_text.visible
		and hud._nav_text.text.contains("TEST STATION"),
		"flight HUD highlights and labels the selected destination")
	Game.set_nav_destination("proxima", "system", "proxima", "Proxima Centauri")
	_update_nav_marker()
	failures += _expect(not Game.nav_destination_local() and not _nav_marker.visible,
		"other-system destination hides the local flight highlight marker")
	Game.clear_nav_destination()

	print("=== %d FAILURE(S) ===" % failures)
	print("RESULT: " + ("PASS" if failures == 0 else "FAIL"))
	print("CHECKS: %d  FAILURES: %d" % [_selftest_checks, failures])
	Game.use_default_save_paths()
	DebugLog.mark_clean_exit("selftest")
	get_tree().quit(0 if failures == 0 else 1)


func _factory_output_count(system_id: String, key: String) -> int:
	var buf := Game.factory_building_buffer(system_id, key)
	var total := 0
	for id in buf.get("out", {}):
		total += int(buf["out"][id])
	return total


func _factory_input_count(system_id: String, key: String) -> int:
	var buf := Game.factory_building_buffer(system_id, key)
	var total := 0
	for id in buf.get("in", {}):
		total += int(buf["in"][id])
	return total


func _factory_belt_count(system_id: String, key: String) -> int:
	var belt := Game.factory_belt_state(system_id, key)
	var total := 0
	for id in belt.get("items", {}):
		total += int(belt["items"][id])
	return total


func _expect(cond: bool, label: String) -> int:
	_selftest_checks += 1
	if cond:
		print("  ok    " + label)
		return 0
	printerr("  FAIL  " + label)
	return 1
