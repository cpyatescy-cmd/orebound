extends Node
## Game - the live state of a run: credits, cargo, fuel, hull, skills, ships,
## station storage, contracts and interstellar travel. Everything that must
## survive a save/load lives here.

signal changed                                  ## anything the UI displays changed
signal toast(text: String, color: Color)        ## transient message for the HUD
signal objective_completed(id: String)
signal system_changed(system_id: String)
signal ship_changed(ship_id: String)
signal ship_lost
signal factory_raid_alert(system_id: String, count: int)
signal shipment_dispatched(system_id: String, item_id: String, amount: int, destination: String)
signal pirate_ambush(system_id: String, count: int)
signal pirate_clearance_requested(contract_id: String, system_id: String, amount: int)
signal asteroid_respawned(system_id: String, asteroid_id: int)
signal corp_miner_ambushed(miner_id: String, system_id: String, count: int)
signal corp_roster_changed
signal dialogue_changed(line: Dictionary)
signal dialogue_finished(source: String)

const DEFAULT_SAVE_PATH := "user://orebound_save.json"
const DEFAULT_BACKUP_PATH := "user://orebound_clone_backup.json"
const STARTER_SYSTEM := "sol"
const VERSION := "0.4alpha9"
const VERSION_TAG := "v0.4alpha9"
const T0_BASE_ORES := ["coal", "hematite", "chalcopyrite", "bauxite", "quartz", "limestone", "ice", "rutile", "ilmenite", "chromite", "pentlandite", "cobalt", "lithium", "methane_ice", "rare_earth", "platinum", "iridium"]
var save_path: String = DEFAULT_SAVE_PATH
var backup_path: String = DEFAULT_BACKUP_PATH
var _save_extras: Dictionary = {}
const MAX_UPGRADE := 6
const OFFICER_ROTATION_INTERVAL := 300.0
const OFFICER_ROTATION_SIZE := 3
const BASE_STORAGE := 300
const MAX_CRAFT_QUEUE := 5
const STORAGE_EXPANSION_SIZE := 150
const STORAGE_EXPANSION_BASE_COST := 400
const STORAGE_EXPANSION_COST_STEP := 250
const STORAGE_EXPANSION_MAX := 8
const JUMP_FUEL := 12.0
const SaveService := preload("res://scripts/services/save_service.gd")
const FleetServiceScript := preload("res://scripts/services/fleet_service.gd")
const CombatServiceScript := preload("res://scripts/services/combat_service.gd")
const ExplorationServiceScript := preload("res://scripts/services/exploration_service.gd")
const ContractServiceScript := preload("res://scripts/services/contract_service.gd")
const OutfittingServiceScript := preload("res://scripts/services/outfitting_service.gd")
const EconomyServiceScript := preload("res://scripts/services/economy_service.gd")
const OutpostServiceScript := preload("res://scripts/services/outpost_service.gd")
const GalaxyServiceScript := preload("res://scripts/services/galaxy_service.gd")
const StoryServiceScript := preload("res://scripts/services/story_service.gd")
const CorporationServiceScript := preload("res://scripts/services/corporation_service.gd")

const DEFAULT_GALAXY_SEED := 41703
const SYSTEM_SCALE := 3.5
const OUTPOST_LIMIT_PER_SYSTEM := 1
const CLAIM_BASE_COST := 1200
const ASTEROID_RESPAWN_BASE := 120.0
const ASTEROID_RESPAWN_MIN := 30.0
const ASTEROID_RESPAWN_MAX := 240.0
const COMBAT_HOLD_SECONDS := 10.0
const WEAPON_CLASSES := ["gun", "missile", "plasma", "drone"]
const WEAPON_CLASS_CYCLE := {
	"gun": 0.48,
	"missile": 1.30,
	"plasma": 1.70,
	"drone": 0.80,
}
const WEAPON_CLASS_LABELS := {
	"gun": "Gun",
	"missile": "Missile",
	"plasma": "Plasma",
	"drone": "Drone",
}

var credits: int = 300
var items: Dictionary = {}                      # item_id -> count
var fuel: float = 100.0
var fuel_max: float = 120.0
var fuel_regen_rate := 0.0
var hull: float = 100.0
var hull_max: float = 100.0
var cargo_capacity: int = 60
var pending_cargo_transfers: Array = []

var mined_total: int = 0
var credits_earned: int = 0
var sales_credits: int = 0
var outposts: int = 0
var ships_built: int = 0
var jumps: int = 0
var jump_route: Array = []
var jump_route_index := 0
var autopilot_route_target := Vector2.ZERO
var autopilot_route_target_valid := false

var upgrades: Dictionary = {}
var completed: Array = []
var active_objective := ""
const AVATAR_IDS := [
	"pilot_01", "pilot_02", "pilot_03", "pilot_04", "pilot_05", "pilot_06",
	"pilot_07", "pilot_08", "pilot_09", "pilot_10", "pilot_11", "pilot_12",
]
const LEGACY_AVATAR_IDS := ["vey", "rine", "toma", "mara", "sable", "ilo", "vex", "cinder"]
const PILOT_FIRST_NAMES := [
	"Ada", "Miko", "Tomas", "Amara", "Dev", "Sana", "Rook", "Elena", "Kofi",
	"Nadia", "Juno", "Rafael", "Aiko", "Malik", "Freya", "Hector", "Leila", "Silas",
]
const PILOT_LAST_NAMES := [
	"Vargas", "Okafor", "Sato", "Reyes", "Khan", "Novak", "Mercer", "Lin",
	"Castillo", "Adeyemi", "Haddad", "Kowalski", "Bauer", "Ferreira", "Singh", "Park",
]
var player_avatar := "pilot_01"
var player_name := "Pilot"
var researched_laser_mk2: bool = false
var playtime: float = 0.0

# progression
var current_system: String = "sol"
var discovered_systems: Array = ["sol"]
var current_ship: String = "kestrel"
var owned_ships: Array = ["kestrel"]
var hull_licenses: Array = ["license_general_s"]
var ship_storage: Dictionary = {}                 # station key -> stored hull ids
var skills: Array = []
var skill_points: int = 1
var reputation: int = 0

# persistent world / stations
var station_storage: Dictionary = {}            # system_id -> { item_id -> count }
var storage_expansions: Dictionary = {}         # system_id -> purchased +150 blocks
var depleted_asteroids: Dictionary = {}         # system_id -> [stable asteroid ids]
var asteroid_respawn: Dictionary = {}           # system_id -> { asteroid_id: base seconds left }
var asteroid_scans: Dictionary = {}             # system_id -> { asteroid_id: scan snapshot }
var system_ship_counts: Dictionary = {}         # transient traffic pressure per system
var outposts_by_system: Dictionary = {}         # system_id -> true
var outpost_levels: Dictionary = {}             # system_id -> 1..3
var asteroid_claims: Dictionary = {}            # system_id -> { site_id: true }
var galaxy_seed: int = DEFAULT_GALAXY_SEED
var generated_systems: Dictionary = {}          # generated system_id -> data
var starmap_pins: Array = []                    # [{ pos: [x,y], label }] custom nav pins
var nav_destination: Dictionary = {}            # player-selected system/station/asteroid target
var starmap_filters: Dictionary = {
	"core": true, "deep": true, "claims": true, "property": true, "pins": true,
}
var _galaxy = GalaxyServiceScript.new()

# contracts
var active_contracts: Array = []
var completed_contracts: Array = []
var failed_contracts: Array = []
var contract_meta: Dictionary = {}               # contract_id -> deadline / quick bonus
var clearance_sites: Dictionary = {}              # contract_id -> generated pirate POI
var mined_by_item: Dictionary = {}
var crafted_by_item: Dictionary = {}

# recipe tracking shown on the flight HUD
var tracked_recipe: String = ""

# active build job: recipe_id, name, category, runs, elapsed, duration
var craft_job: Dictionary = {}
var craft_queue: Array = []

# static asteroid mining platforms, system_id -> site_id -> platform state
var platform_state: Dictionary = {}
var colonies: Dictionary = {}                  # "system|planet" -> { level, progress, delivered, ore }
var _platform_notice_at: Dictionary = {}
var _platform_clock: float = 0.0

# player-driven economy / factions / system events
var market_pressure: Dictionary = {}          # system_id -> item_id -> -0.6..0.95
var market_stock: Dictionary = {}             # system_id -> item_id -> units on the exchange
var faction_reputation: Dictionary = {}       # faction_id -> -100..100
var faction_wealth: Dictionary = {}           # faction_id -> credits
var active_events: Array = []                 # { id, system_id, name, desc, remaining, price_mods }
var economy_feed: Array = []                  # recent NPC / player market actions
var _event_timer: float = 30.0

# combat / piracy
var shield: float = 30.0
var shield_max: float = 30.0
var kills: int = 0
var bounty_credits: int = 0
var _shield_delay: float = 0.0
var in_combat: bool = false
var combat_timer: float = 0.0
var sensor_disruption_timer: float = 0.0
var ship_slow_timer: float = 0.0

# modular loadout / factory upgrades / research
var loadout: Dictionary = { "weapon": [], "shield": [], "engine": [], "utility": [] }
var stored_modules: Dictionary = {}            # module_id -> count
var factory_state: Dictionary = {}             # system_id -> grid / buffer / stats
var _factory_report: float = 0.0
var _fleet = FleetServiceScript.new()
var _combat = CombatServiceScript.new()
var _exploration = ExplorationServiceScript.new()
var _contracts = ContractServiceScript.new()
var _outfitting = OutfittingServiceScript.new()
var _economy = EconomyServiceScript.new()
var _outposts = OutpostServiceScript.new()
var _story = StoryServiceScript.new()
var _corporation = CorporationServiceScript.new()
var story_state: Dictionary = {}
var autostart_after_reload := false
var dialogue_queue: Array = []
var dialogue_active: Dictionary = {}
var dialogue_source := ""
var upkeep_timer: float = 60.0
var unpaid_wages: int = 0
var _shortage_timer: float = 120.0
var dynamic_contracts: Array = []
var _dynamic_contract_seq: int = 0
var npc_offer: Dictionary = {}
var npc_offer_remaining: float = 0.0
var _npc_offer_cooldown: float = 0.0
var researched_blueprints: Array = []
var research_points: int = 1

# fleet, officers, logistics
var officers: Array = []
var station_officers: Dictionary = {}           # station key -> available officer ids
var officer_rotation: Dictionary = {}           # station key -> rotation slot
var escorts: Array = []                        # { name, damage, ship_id }
var escort_formation := "wedge"
var escort_order := "screen"
var haulers: Array = []                        # { id, hauler, system_id, timer, earned }
var _hauler_seq: int = 0

# local NPC corporation / crew
var corp_founded := false
var corp_name := ""
var corp_tag := ""
var corp_level := 1
var corp_seq := 0
var corp_applicants: Dictionary = {}           # station key -> applicant records
var corp_applicant_rotation: Dictionary = {}   # station key -> rotation slot
var corp_miners: Array = []                    # miner pilot records
var corp_log: Array = []
var corp_pay_timer := 60.0
var corp_forced_ambush_chance := -1.0          # test/debug override; -1 = normal rolling

# exploration / campaign
var anomalies_scanned: Array = []              # "system:site_id"
var campaign_index: int = 0
var campaign_completed: Array = []
var npc_outpost_projects: Dictionary = {}      # system_id -> construction project

# trade planning / smuggling
var price_history: Dictionary = {}             # system_id -> item_id -> [prices]
var _history_timer: float = 20.0
var contraband_heat: Dictionary = {}           # system_id -> 0..100
var enforcement_fines: int = 0

# persistent limit-order exchange and hull insurance
var trade_orders: Array = []                    # player buy/sell orders with escrow
var _order_seq: int = 0
var _order_timer: float = 8.0
var ship_insurance: Dictionary = {}             # ship_id -> payout credits

var autopilot_enabled := false
var ui_capture_text := false
var ui_menu_open := false
var debug_player_station := false
var debug_invulnerable := false
var debug_unlock_progression := false
var force_mobile := false
var current_station_key := ""
var current_station_npc := false
var settings: Dictionary = {
	"ui_scale": 1.0,
	"high_contrast": false,
	"captions": true,
	"music": true,
	"touch_controls": "auto",
	"visual_quality": "auto",
	"flight_3d": true,
}
var key_bindings: Dictionary = {}
var ui_layout: Dictionary = { "win_rect": [18.0, 52.0, 1188.0, 792.0], "tab": 0, "contract_type": "extraction" }
var factory_view: Dictionary = { "orbit": -0.75, "pitch": -0.9, "zoom": 0.0 }

const DEFAULT_CONTRACT_TIME := 900.0
const MIN_CONTRACT_TIME := 600.0
const MAX_PRICE_HISTORY := 24
const MODULE_SLOTS := { "weapon": 2, "shield": 1, "engine": 1, "utility": 3 }
const SIZE_ORDER := ["s", "m", "l", "xl"]
const SIZE_DRAW_SCALE := { "s": 0.85, "m": 1.0, "l": 1.25, "xl": 1.5 }
const HULL_UPGRADE_SIZE_SCALE := { "s": 1.0, "m": 1.8, "l": 3.2, "xl": 5.2 }
const ESCORT_COST := 3200
const ESCORT_FORMATIONS := ["wedge", "line", "echelon", "box"]
const ESCORT_ORDERS := ["screen", "attack", "hold"]
const COLONY_MAX_LEVEL := 3
const COLONY_CYCLE := 45.0
const MAX_HAULERS := 4
const FACTORY_COLS := 16
const FACTORY_ROWS := 9
const FACTORY_MAX_COLS := 28
const FACTORY_MAX_ROWS := 16
const FACTORY_BUFFER_CAP := 120
const FACTORY_BUILDING_CAP := 48
const FACTORY_BELT_CAP := 4
const FACTORY_RAID_MIN := 130.0
const FACTORY_RAID_MAX := 230.0
const ORDER_FEE_RATE := 0.02
const ORDER_FEE_MIN := 2
const ORDER_SLOTS_BASE := 6
const ORDER_TICK := 8.0
const ORDER_FILL_RATE := 0.12
const INSURANCE_PREMIUM_RATE := 0.08
const INSURANCE_PAYOUT_RATE := 0.55


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_normalize_upgrades()
	recalculate_stats(true)
	ensure_galaxy()
	_story.ensure_state()
	_story.refresh_war()
	_story.ensure_chapter_missions()
	if price_history.is_empty():
		seed_price_history()
	record_price_snapshot()
	set_physics_process(false)


func _process(delta: float) -> void:
	# The in-game menu is a global pause. The station window still lets this
	# autoload tick (builds and platforms continue while docked), but the menu
	# freezes every background system.
	if ui_menu_open:
		return
	# Autoload runs even while the station window pauses the world, so build
	# timers and remote mining platforms keep working while you are docked.
	_tick_crafting(delta)
	_tick_platforms(delta)
	_tick_colonies(delta)
	_tick_economy(delta)
	_outposts.tick(delta)
	_tick_events(delta)
	_tick_combat(delta)
	_tick_haulers(delta)
	_corporation.tick(delta)
	_tick_contraband(delta)
	_tick_factory(delta)
	_tick_upkeep(delta)
	_tick_shortages(delta)
	_tick_cargo_transfers()
	_tick_npc_offer(delta)
	_tick_trade_orders(delta)
	_tick_asteroid_respawn(delta)
	sensor_disruption_timer = maxf(0.0, sensor_disruption_timer - delta)
	ship_slow_timer = maxf(0.0, ship_slow_timer - delta)
	_story.tick(delta)


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	_bind("thrust", [KEY_W, KEY_UP])
	_bind("brake", [KEY_S, KEY_DOWN])
	_bind("turn_left", [KEY_A, KEY_LEFT])
	_bind("turn_right", [KEY_D, KEY_RIGHT])
	_bind("mine", [KEY_E])
	_bind("dock", [KEY_F])
	_bind("deploy", [KEY_B])
	_bind("scan", [KEY_R])
	_bind("fire", [KEY_SPACE])
	_bind("jump", [KEY_J])
	_bind("help", [KEY_H])
	_bind("save_game", [KEY_F5])
	_bind("load_game", [KEY_F9])
	_bind("factory_rotate", [KEY_R])
	_bind("tab_left", [KEY_Q])
	_bind("tab_right", [KEY_E])
	_bind("autopilot", [KEY_P])
	_bind("chat", [KEY_T])
	_bind("map", [KEY_M])
	_bind("pause", [KEY_ESCAPE])

	# Gamepad bindings. Turn uses the left stick so the ship flies twin-stick
	# with the right trigger for thrust and the face buttons for actions.
	_bind_button("thrust", JOY_BUTTON_A)
	_bind_button("brake", JOY_BUTTON_B)
	_bind_button("mine", JOY_BUTTON_X)
	_bind_button("dock", JOY_BUTTON_Y)
	_bind_button("deploy", JOY_BUTTON_BACK)
	_bind_button("scan", JOY_BUTTON_LEFT_SHOULDER)
	_bind_button("fire", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_button("jump", JOY_BUTTON_DPAD_UP)
	_bind_button("factory_rotate", JOY_BUTTON_X)
	_bind_button("pause", JOY_BUTTON_START)
	_bind_button("tab_left", JOY_BUTTON_LEFT_SHOULDER)
	_bind_button("tab_right", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_axis("turn_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_axis("turn_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_axis("thrust", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind_button("turn_left", JOY_BUTTON_DPAD_LEFT)
	_bind_button("turn_right", JOY_BUTTON_DPAD_RIGHT)


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _bind_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _bind_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- derived stats

func _fit_loadout_to_current_ship() -> void:
	## Drop modules that do not fit the new hull's mount sizes back into storage.
	for slot in loadout.keys():
		var pending: Array = (loadout[slot] as Array).duplicate()
		loadout[slot] = []
		for mid in pending:
			var id := String(mid)
			if module_fits_current_ship(id):
				loadout[slot].append(id)
			else:
				stored_modules[id] = int(stored_modules.get(id, 0)) + 1


func recalculate_stats(full_heal: bool = false) -> void:
	var data := DB.ship_data(current_ship)
	var hfx := ship_effects()
	var fx := module_effects()
	var sfx := skill_effects()
	cargo_capacity = int(round(float(data.get("cargo", 60)) * (1.0 + float(hfx.get("cargo", 0.0)))))
	cargo_capacity += int(round(upgrade_total_effect("cargo")))
	cargo_capacity += int(sfx.get("cargo", 0))
	cargo_capacity += int(fx.get("cargo", 0))
	hull_max = float(data.get("hull", 100.0)) * (1.0 + float(hfx.get("hull", 0.0)))
	hull_max += upgrade_total_effect("hull")
	fuel_max = (120.0 + float(data.get("fuel_bonus", 0.0))) * (1.0 + float(hfx.get("fuel", 0.0)))
	fuel_max += upgrade_total_effect("fuel_max")
	fuel_max += float(sfx.get("fuel_max", 0.0))
	fuel_max += float(fx.get("fuel", 0))
	shield_max = 30.0 * (1.0 + float(hfx.get("shield", 0.0)))
	shield_max += upgrade_total_effect("shield")
	shield_max += float(sfx.get("shield", 0.0))
	shield_max += float(fx.get("shield", 0))
	if full_heal:
		hull = hull_max
		shield = shield_max
	else:
		hull = clampf(hull, 1.0, hull_max)
		shield = clampf(shield, 0.0, shield_max)
	fuel = minf(fuel, fuel_max)


func module_effects() -> Dictionary:
	var total: Dictionary = {}
	for slot in loadout:
		for mid in loadout[slot]:
			var effects: Dictionary = DB.module_data(String(mid)).get("effects", {})
			for key in effects:
				total[key] = float(total.get(key, 0.0)) + float(effects[key])
	for oid in officers:
		var effects: Dictionary = DB.officer_by_id(String(oid)).get("effects", {})
		for key in effects:
			total[key] = float(total.get(key, 0.0)) + float(effects[key])
	return total


func skill_effects() -> Dictionary:
	var total: Dictionary = {}
	for sid in skills:
		var effects: Dictionary = DB.skill_by_id(String(sid)).get("effects", {})
		for key in effects:
			total[key] = float(total.get(key, 0.0)) + float(effects[key])
	return total


func current_ship_data() -> Dictionary:
	return DB.ship_data(current_ship)


func ship_size(id: String = "") -> String:
	var sid := id if not id.is_empty() else current_ship
	var size := String(DB.ship_data(sid).get("size", "s")).to_lower()
	return size if size in SIZE_ORDER else "s"


func ship_role(id: String = "") -> String:
	var sid := id if not id.is_empty() else current_ship
	var role := String(DB.ship_data(sid).get("role", "general")).to_lower()
	return role if role in ["general", "combat", "hauling", "mining"] else "general"


func ship_size_index(id: String = "") -> int:
	return maxi(0, SIZE_ORDER.find(ship_size(id)))


func ship_size_scale(id: String = "") -> float:
	return float(SIZE_DRAW_SCALE.get(ship_size(id), 1.0))


func ship_power(id: String = "") -> float:
	var sid := id if not id.is_empty() else current_ship
	return float(DB.ship_data(sid).get("power", 1.0 + float(ship_size_index(sid)) * 2.0))


func ship_license_id(id: String = "") -> String:
	var sid := id if not id.is_empty() else current_ship
	return String(DB.ship_data(sid).get("license", ""))


func hull_license_owned(license_id: String) -> bool:
	return license_id.is_empty() or license_id in hull_licenses


func hull_license_cost(license_id: String) -> int:
	var data := DB.hull_license_data(license_id)
	return int(round(float(data.get("cost", 0)) * DB.balance_mult("progression", "license_cost", 1.0)))


func module_cost(module_id: String) -> int:
	return int(DB.module_data(module_id).get("cost", 0))


func skill_point_cost(skill_id: String) -> int:
	var data := DB.skill_by_id(skill_id)
	return maxi(1, int(ceil(float(data.get("cost", 1)) * DB.balance_mult("progression", "skill_cost", 1.0))))


func research_credit_cost(blueprint_id: String) -> int:
	var data := DB.blueprint_by_id(blueprint_id)
	return int(round(float(data.get("cost", 0)) * DB.balance_mult("progression", "research_cost", 1.0)))


func research_point_cost(blueprint_id: String) -> int:
	var data := DB.blueprint_by_id(blueprint_id)
	return maxi(1, int(ceil(float(data.get("research", 1)) * DB.balance_mult("progression", "research_points", 1.0))))


func fund_research_cost() -> int:
	return int(round(1500.0 * DB.balance_mult("progression", "research_cost", 1.0)))


func hull_license_lock_reason(license_id: String) -> String:
	if license_id.is_empty() or hull_license_owned(license_id):
		return ""
	var data := DB.hull_license_data(license_id)
	if data.is_empty():
		return "Unknown hull license"
	var missing := PackedStringArray()
	for req in data.get("requires", []):
		var rid := String(req)
		if not requirement_met(rid):
			missing.append(_requirement_display_name(rid))
	if not missing.is_empty():
		return "Requires %s" % " and ".join(missing)
	var cost := hull_license_cost(license_id)
	if credits < cost:
		return "Need %d credits" % (cost - credits)
	return ""


func can_buy_hull_license(license_id: String) -> bool:
	if license_id.is_empty() or hull_license_owned(license_id):
		return false
	var data := DB.hull_license_data(license_id)
	if data.is_empty():
		return false
	return hull_license_lock_reason(license_id).is_empty()


func buy_hull_license(license_id: String) -> bool:
	var reason := hull_license_lock_reason(license_id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	if license_id in hull_licenses:
		return false
	var data := DB.hull_license_data(license_id)
	if data.is_empty():
		return false
	credits -= hull_license_cost(license_id)
	hull_licenses.append(license_id)
	toast.emit("Hull license purchased: %s" % String(data.get("name", license_id)), Color("#6ee7a8"))
	_notify()
	return true


func ship_available_here(id: String = "") -> bool:
	var sid := id if not id.is_empty() else current_ship
	var data := DB.ship_data(sid)
	if data.is_empty():
		return false
	var core := bool(DB.system_data(current_system).get("core", false))
	var availability := String(data.get("availability", "core" if ship_size_index(sid) <= 1 else "frontier"))
	if availability == "core":
		return core
	if availability == "frontier":
		return not core
	return true


func ship_cost(id: String) -> int:
	return int(DB.ship_data(id).get("cost", 0))


func ship_build_credits(id: String = "") -> int:
	var sid := id if not id.is_empty() else current_ship
	var data := DB.ship_data(sid)
	var raw := float(data.get("build_credits", data.get("cost", 0)))
	return int(round(raw * DB.balance_mult("progression", "ship_cost", 1.0)))


func ship_build_components(id: String = "") -> Dictionary:
	var sid := id if not id.is_empty() else current_ship
	var comps: Dictionary = DB.ship_data(sid).get("build_components", {})
	return comps


func can_construct_ship(id: String) -> bool:
	var data := DB.ship_data(id)
	if data.is_empty() or id in owned_ships:
		return false
	if not hull_license_owned(ship_license_id(id)) or not ship_available_here(id):
		return false
	if credits < ship_build_credits(id):
		return false
	if not has_crafting_items(ship_build_components(id)):
		return false
	for bp in DB.blueprints:
		if String(bp.get("unlocks_ship", "")) == id and String(bp.get("id", "")) not in researched_blueprints:
			return false
	for req in data.get("requires", []):
		if not requirement_met(String(req)):
			return false
	return true


func construct_ship(id: String) -> bool:
	if not can_construct_ship(id):
		toast.emit("Hull construction unavailable", Color("#ff6b6b"))
		return false
	var components := ship_build_components(id)
	credits -= ship_build_credits(id)
	for iid in components:
		_consume_crafting_item(String(iid), int(components[iid]))
	owned_ships.append(id)
	ships_built += 1
	var previous := current_ship
	current_ship = id
	var station_key := _active_station_key()
	_remove_ship_from_storage(station_key, id)
	if not previous.is_empty() and previous != id:
		_add_ship_to_storage(station_key, previous)
	_fit_loadout_to_current_ship()
	recalculate_stats(true)
	ship_changed.emit(id)
	toast.emit("%s constructed at dock" % String(DB.ship_data(id).get("name", id)), Color("#6ee7a8"))
	_notify()
	return true


func ship_class_label(id: String = "") -> String:
	return "%s %s" % [ship_role(id).capitalize(), ship_size(id).to_upper()]


func ship_effects(id: String = "") -> Dictionary:
	var sid := id if not id.is_empty() else current_ship
	return DB.ship_data(sid).get("effects", {})


func module_size_rank(size_id: String) -> int:
	return maxi(0, SIZE_ORDER.find(String(size_id).to_lower()))


func ship_mounts(id: String = "") -> Dictionary:
	var sid := id if not id.is_empty() else current_ship
	var mounts: Dictionary = DB.ship_data(sid).get("mounts", {})
	if not mounts.is_empty():
		return mounts
	var out: Dictionary = {}
	for slot in MODULE_SLOTS:
		var arr: Array = []
		for _i in range(int(MODULE_SLOTS[slot])):
			arr.append("s")
		out[slot] = arr
	return out


func module_slot_capacity(slot: String) -> int:
	return (ship_mounts().get(slot, []) as Array).size()


func module_slot_used(slot: String) -> int:
	return (loadout.get(slot, []) as Array).size()


func module_fits_current_ship(module_id: String) -> bool:
	var data := DB.module_data(module_id)
	if data.is_empty():
		return false
	var slot := String(data.get("slot", "utility"))
	var required := module_size_rank(String(data.get("size", "s")))
	var mounts: Array = ship_mounts().get(slot, [])
	var total_mounts := mounts.size()
	var usable_mounts := 0
	for m in mounts:
		if module_size_rank(String(m)) >= required:
			usable_mounts += 1
	if usable_mounts <= 0:
		return false
	var fitted := 0
	var fitted_usable := 0
	for mid in loadout.get(slot, []):
		var fitted_rank := module_size_rank(String(DB.module_data(String(mid)).get("size", "s")))
		if fitted_rank >= required:
			fitted_usable += 1
		fitted += 1
	return fitted < total_mounts and fitted_usable < usable_mounts


func mining_multiplier() -> float:
	var m := 1.0 + upgrade_total_effect("mining")
	m += float(ship_effects().get("mining", 0.0))
	m += float(module_effects().get("mining", 0.0))
	m += float(skill_effects().get("mining", 0.0))
	return m


func engine_multiplier() -> float:
	var m := 1.0 + upgrade_total_effect("speed")
	m += float(ship_effects().get("speed", 0.0))
	m += float(module_effects().get("speed", 0.0))
	m += float(skill_effects().get("speed", 0.0))
	return m


func fuel_multiplier() -> float:
	# Returns a consumption multiplier: lower is better. Drive upgrades and
	# pilot training reduce burn rather than increasing it.
	var efficiency := upgrade_total_effect("fuel_efficiency")
	efficiency += float(ship_effects().get("fuel_efficiency", 0.0))
	efficiency += float(skill_effects().get("fuel_efficiency", 0.0))
	efficiency += float(module_effects().get("fuel_efficiency", 0.0))
	return 1.0 / maxf(0.5, 1.0 + efficiency)


func weapon_damage() -> float:
	var base := 5.0 * (1.0 + float(ship_effects().get("weapon_damage", 0.0)))
	return base + upgrade_total_effect("weapon_damage") \
		+ float(module_effects().get("weapon_damage", 0.0)) + float(module_effects().get("weapon", 0.0))


func weapon_range() -> float:
	var base := 330.0 * (1.0 + float(ship_effects().get("weapon_range", 0.0)))
	base += upgrade_total_effect("weapon_range") + float(module_effects().get("weapon_range", 0.0))
	if sensor_disruption_active():
		base *= 0.62
	return maxf(90.0, base)


func weapon_class_for(module_id: String) -> String:
	var cls := String(DB.module_data(module_id).get("weapon_class", "gun")).to_lower()
	return cls if cls in WEAPON_CLASSES else "gun"


func weapon_class() -> String:
	## The class of the heaviest fitted weapon mount drives the firing pattern
	## and the HUD readout. Unarmed hulls fall back to the starter pulse gun.
	var best := "gun"
	var best_score := -1.0
	for mid in loadout.get("weapon", []):
		var data := DB.module_data(String(mid))
		var fx: Dictionary = data.get("effects", {})
		var score := float(fx.get("weapon_damage", 0.0)) + float(fx.get("weapon", 0.0))
		score *= 1.0 + 0.12 * float(module_size_rank(String(data.get("size", "s"))))
		if score > best_score:
			best_score = score
			best = weapon_class_for(String(mid))
	return best


func weapon_class_label() -> String:
	return String(WEAPON_CLASS_LABELS.get(weapon_class(), "Gun"))


func weapon_salvo() -> int:
	var salvo := 0
	for mid in loadout.get("weapon", []):
		salvo += int(round(float(DB.module_data(String(mid)).get("effects", {}).get("salvo", 0.0))))
	return clampi(maxi(1, salvo), 1, 6)


func weapon_splash() -> float:
	var splash := 0.0
	for mid in loadout.get("weapon", []):
		splash += float(DB.module_data(String(mid)).get("effects", {}).get("splash", 0.0))
	return clampf(splash, 0.0, 120.0)


func weapon_projectile_speed() -> float:
	var speed := 760.0
	for mid in loadout.get("weapon", []):
		speed = maxf(speed, float(DB.module_data(String(mid)).get("effects", {}).get("projectile_speed", 0.0)))
	return speed


func combat_drone_count() -> int:
	var count := 0
	for slot in loadout:
		for mid in loadout[slot]:
			var fx: Dictionary = DB.module_data(String(mid)).get("effects", {})
			if int(round(float(fx.get("drone_kind", 0.0)))) == 1:
				count += int(round(float(fx.get("drone_count", 0.0))))
	return count


func mining_drone_count() -> int:
	var count := 0
	for slot in loadout:
		for mid in loadout[slot]:
			var fx: Dictionary = DB.module_data(String(mid)).get("effects", {})
			if int(round(float(fx.get("drone_kind", 0.0)))) == 2:
				count += int(round(float(fx.get("drone_count", 0.0))))
	return count


func drone_count() -> int:
	return combat_drone_count() + mining_drone_count()


func _fire_interval_for_class(cls: String, extra: Dictionary = {}) -> float:
	var base := float(WEAPON_CLASS_CYCLE.get(cls, WEAPON_CLASS_CYCLE["gun"]))
	var cut := clampf(float(module_effects().get("fire_rate", 0.0)) + float(extra.get("fire_rate", 0.0)), 0.0, 0.65)
	var slow := maxf(0.0, float(module_effects().get("weapon_slow", 0.0)) + float(extra.get("weapon_slow", 0.0)))
	return maxf(0.12, base * (1.0 - cut) * (1.0 + slow))


func fire_interval() -> float:
	return _fire_interval_for_class(weapon_class())


func module_preview(module_id: String) -> Array:
	## Human-readable before/after rows for the outfitting comparison panel.
	## Each row carries a tone: 1 for a benefit, -1 for a drawback, 0 neutral.
	var data := DB.module_data(module_id)
	if data.is_empty():
		return []
	var fx: Dictionary = data.get("effects", {})
	var slot := String(data.get("slot", "utility"))
	var cls := String(data.get("weapon_class", ""))
	var rows: Array = []
	rows.append({
		"label": "Mount",
		"before": "%s %s" % [slot.to_upper(), String(data.get("size", "s")).to_upper()],
		"after": String(data.get("name", module_id)),
		"delta": "",
		"tone": 0,
	})
	if not cls.is_empty() and slot == "weapon":
		rows.append({
			"label": "Weapon class",
			"before": weapon_class_label(),
			"after": String(WEAPON_CLASS_LABELS.get(cls, cls.capitalize())),
			"delta": "",
			"tone": 0,
		})
	var damage := float(fx.get("weapon_damage", 0.0)) + float(fx.get("weapon", 0.0))
	if not is_zero_approx(damage):
		rows.append(_preview_row("Damage", weapon_damage(), weapon_damage() + damage, 1))
	if fx.has("weapon_range"):
		rows.append(_preview_row("Range", weapon_range(),
			weapon_range() + float(fx.get("weapon_range", 0.0)), 0))
	if not cls.is_empty() or fx.has("fire_rate") or fx.has("weapon_slow"):
		var preview_class := cls if not cls.is_empty() else weapon_class()
		rows.append(_preview_row("Fire interval", fire_interval(),
			_fire_interval_for_class(preview_class, fx), 2, "s", false))
	if fx.has("salvo"):
		rows.append(_preview_row("Salvo", weapon_salvo(),
			weapon_salvo() + float(fx.get("salvo", 0.0)), 0))
	if fx.has("splash"):
		rows.append(_preview_row("Splash radius", weapon_splash(),
			weapon_splash() + float(fx.get("splash", 0.0)), 0))
	if fx.has("drone_count"):
		var drills := 0
		if int(round(float(fx.get("drone_kind", 1.0)))) == 2:
			drills = mining_drone_count()
		else:
			drills = combat_drone_count()
		rows.append(_preview_row("Drones", drills,
			drills + float(fx.get("drone_count", 0.0)), 0))
	if fx.has("shield"):
		rows.append(_preview_row("Shield", shield_max, shield_max + float(fx.get("shield", 0.0)), 0))
	if fx.has("cargo"):
		rows.append(_preview_row("Cargo", cargo_capacity, cargo_capacity + float(fx.get("cargo", 0.0)), 0))
	if fx.has("mining"):
		rows.append(_preview_row("Mining", mining_multiplier() * 100.0,
			(mining_multiplier() + float(fx.get("mining", 0.0))) * 100.0, 0, "%"))
	if fx.has("speed"):
		rows.append(_preview_row("Speed", engine_multiplier() * 100.0,
			(engine_multiplier() + float(fx.get("speed", 0.0))) * 100.0, 0, "%"))
	if fx.has("fuel"):
		rows.append(_preview_row("Fuel", fuel_max, fuel_max + float(fx.get("fuel", 0.0)), 0))
	if fx.has("salvage"):
		rows.append(_preview_row("Salvage", salvage_multiplier() * 100.0,
			(salvage_multiplier() + float(fx.get("salvage", 0.0))) * 100.0, 0, "%"))
	if fx.has("scan_range"):
		rows.append(_preview_row("Scan range", scan_range_bonus(),
			scan_range_bonus() + float(fx.get("scan_range", 0.0)), 0))
	if fx.has("accuracy"):
		rows.append(_preview_row("Accuracy", targeting_accuracy() * 100.0,
			(targeting_accuracy() + float(fx.get("accuracy", 0.0))) * 100.0, 1, "%"))
	if fx.has("trade"):
		rows.append(_preview_row("Trade", trade_multiplier() * 100.0,
			(trade_multiplier() + float(fx.get("trade", 0.0))) * 100.0, 0, "%"))
	if fx.has("autopilot"):
		rows.append({
			"label": "Autopilot",
			"before": "OFF" if not autopilot_available() else "ON",
			"after": "ON",
			"delta": "",
			"tone": 1,
		})
	return rows


func _preview_row(label: String, before: float, after: float, decimals: int,
		suffix: String = "", higher_better: bool = true) -> Dictionary:
	var delta := after - before
	var tone := 0
	if absf(delta) > pow(10.0, -float(decimals)) * 0.5:
		tone = 1 if (delta > 0.0) == higher_better else -1
	var value_fmt := "%." + str(decimals) + "f"
	var delta_fmt := "%+." + str(decimals) + "f"
	return {
		"label": label,
		"before": (value_fmt % before) + suffix,
		"after": (value_fmt % after) + suffix,
		"delta": (delta_fmt % delta) + suffix,
		"tone": tone,
	}


func targeting_accuracy() -> float:
	var acc := 0.78 + float(ship_effects().get("accuracy", 0.0))
	acc += float(module_effects().get("accuracy", 0.0))
	acc += float(skill_effects().get("accuracy", 0.0))
	acc += upgrade_total_effect("accuracy")
	return clampf(acc, 0.35, 0.97)


func ship_evasion_factor() -> float:
	match ship_size():
		"s": return 1.0
		"m": return 0.82
		"l": return 0.62
		"xl": return 0.46
	return 0.8


func attack_roll(attacker_accuracy: float, target_speed: float, distance: float, weapon_range: float) -> Dictionary:
	## Momentum and range affect both hit chance and impact. Fast, small targets
	## are harder to hit; long-range shots lose energy even when they connect.
	var speed_factor := clampf(target_speed / 760.0, 0.0, 1.0)
	var range_factor := clampf(distance / maxf(1.0, weapon_range), 0.0, 1.0)
	var chance := clampf(attacker_accuracy - speed_factor * 0.48 - range_factor * 0.20, 0.18, 0.98)
	var hit := randf() < chance
	var impact := 1.0
	if hit:
		impact = clampf(1.0 - speed_factor * 0.28 - range_factor * 0.16, 0.48, 1.0)
	return {
		"hit": hit,
		"chance": chance,
		"impact": impact,
	}


func trade_multiplier(system_id: String = "") -> float:
	var sid := system_id
	if sid.is_empty():
		sid = current_system
	return 1.0 + upgrade_total_effect("trade") + float(module_effects().get("trade", 0.0)) \
		+ float(skill_effects().get("trade", 0.0)) + factory_upgrade_effect(sid, "trade")


func salvage_multiplier() -> float:
	return 1.0 + upgrade_total_effect("salvage") + float(module_effects().get("salvage", 0.0))


func scan_range_bonus() -> float:
	var base := upgrade_total_effect("scan_range") + float(module_effects().get("scan_range", 0.0))
	if sensor_disruption_active():
		base *= 0.45
	return maxf(0.0, base)


func autopilot_available() -> bool:
	return float(module_effects().get("autopilot", 0.0)) > 0.0


func toggle_autopilot() -> bool:
	if not autopilot_available():
		toast.emit("Autopilot module not fitted", Color("#ff6b6b"))
		return false
	autopilot_enabled = not autopilot_enabled
	toast.emit("Autopilot %s" % ("engaged" if autopilot_enabled else "disengaged"), Color("#4fd1ff"))
	return true


# ---------------------------------------------------------------- cargo

func cargo_used() -> int:
	var total := 0
	for id in items:
		total += DB.item_volume(id) * int(items[id])
	return total


func free_capacity() -> int:
	return max(0, cargo_capacity - cargo_used())


func cargo_manifest() -> Array:
	## Player-facing cargo inspection: stable item ids plus display/total fields.
	var out: Array = []
	for id in items.keys():
		var count := int(items[id])
		if count <= 0:
			continue
		var iid := String(id)
		var volume := maxi(1, DB.item_volume(iid))
		var value := DB.item_value(iid)
		out.append({
			"id": iid,
			"name": DB.item_name(iid),
			"count": count,
			"volume": volume,
			"used": volume * count,
			"unit_value": value,
			"value": value * count,
			"category": DB.item_category(iid),
			"tier": DB.item_tier(iid),
		})
	out.sort_custom(func(a, b): return String(a["name"]).to_lower() < String(b["name"]).to_lower())
	return out


func cargo_total_units() -> int:
	var total := 0
	for id in items.keys():
		total += maxi(0, int(items[id]))
	return total


func cargo_total_value() -> int:
	var total := 0
	for entry in cargo_manifest():
		total += int(entry["value"])
	return total


func jettison_item(id: String, amount: int) -> Dictionary:
	## Remove cargo for a world-space drop. The caller owns the pickup entity.
	amount = mini(amount, item_count(id))
	if amount <= 0:
		return {}
	if not remove_item(id, amount):
		return {}
	return { "item": id, "amount": amount, "name": DB.item_name(id) }


func cargo_transfer_reason(target_peer_id: int, item_id: String, amount: int) -> String:
	if not Net.active():
		return "Multiplayer is offline"
	if target_peer_id == Net.local_peer_id():
		return "Choose another pilot"
	if not Net.players.has(target_peer_id):
		return "Target pilot is offline"
	if String(Net.players[target_peer_id].get("system", "")) != current_system:
		return "Target pilot is in another system"
	if item_count(item_id) < amount:
		return "Not enough cargo"
	if amount <= 0:
		return "Choose an amount"
	return ""


func send_cargo_to_player(target_peer_id: int, item_id: String, amount: int) -> bool:
	var reason := cargo_transfer_reason(target_peer_id, item_id, amount)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var target_name := String(Net.players[target_peer_id].get("name", "Pilot"))
	if not remove_item(item_id, amount):
		return false
	pending_cargo_transfers.append({
		"target": target_peer_id,
		"item": item_id,
		"amount": amount,
		"target_name": target_name,
		"sent": Time.get_ticks_msec(),
	})
	if not Net.transfer_cargo(target_peer_id, item_id, amount):
		pending_cargo_transfers.pop_back()
		add_item_force(item_id, amount)
		toast.emit("Cargo transfer could not be started", Color("#ff6b6b"))
		return false
	toast.emit("Transferring %d %s to %s..." % [amount, DB.item_name(item_id), target_name], Color("#4fd1ff"))
	_notify()
	return true


func resolve_cargo_transfer(item_id: String, amount: int, accepted: int, target_name: String) -> void:
	var index := _pending_transfer_index(item_id, amount)
	if index < 0:
		return
	var pending: Dictionary = pending_cargo_transfers[index]
	pending_cargo_transfers.remove_at(index)
	accepted = clampi(accepted, 0, amount)
	if accepted < amount:
		add_item_force(item_id, amount - accepted)
	if accepted <= 0:
		toast.emit("Cargo transfer to %s failed; cargo returned" % target_name, Color("#ff6b6b"))
	elif accepted < amount:
		toast.emit("Transferred %d; %d %s returned (target hold full)" % [
			accepted, amount - accepted, DB.item_name(item_id),
		], Color("#ffcf6b"))
	else:
		toast.emit("Transferred %d %s to %s" % [accepted, DB.item_name(item_id), target_name], Color("#6ee7a8"))
	_notify()


func cancel_cargo_transfer(item_id: String, amount: int, reason: String) -> void:
	var index := _pending_transfer_index(item_id, amount)
	if index < 0:
		return
	var pending: Dictionary = pending_cargo_transfers[index]
	pending_cargo_transfers.remove_at(index)
	add_item_force(item_id, int(pending.get("amount", amount)))
	toast.emit(reason if not reason.is_empty() else "Cargo transfer failed; cargo returned", Color("#ff6b6b"))
	_notify()


func _pending_transfer_index(item_id: String, amount: int) -> int:
	for i in range(pending_cargo_transfers.size()):
		var p: Dictionary = pending_cargo_transfers[i]
		if String(p.get("item", "")) == item_id and int(p.get("amount", 0)) == amount:
			return i
	return -1


func _tick_cargo_transfers() -> void:
	if pending_cargo_transfers.is_empty():
		return
	var now := Time.get_ticks_msec()
	for i in range(pending_cargo_transfers.size() - 1, -1, -1):
		var p: Dictionary = pending_cargo_transfers[i]
		if now - int(p.get("sent", now)) < 10000:
			continue
		pending_cargo_transfers.remove_at(i)
		add_item_force(String(p.get("item", "")), int(p.get("amount", 0)))
		toast.emit("Cargo transfer timed out; cargo returned", Color("#ff6b6b"))
		_notify()


func item_count(id: String) -> int:
	return int(items.get(id, 0))


func owned_item_count(id: String) -> int:
	## Cargo held in the ship plus this system's station storage.
	return item_count(id) + storage_count(id)


func add_item(id: String, amount: int) -> int:
	## Adds up to `amount`, limited by free cargo space. Returns units actually added.
	if amount <= 0:
		return 0
	var volume := DB.item_volume(id)
	var allowed := amount
	if volume > 0:
		allowed = min(amount, int(floor(float(free_capacity()) / float(volume))))
	if allowed <= 0:
		return 0
	items[id] = item_count(id) + allowed
	_notify()
	return allowed


func add_item_force(id: String, amount: int) -> void:
	## Adds regardless of capacity (used for crafting outputs and volatile bursts).
	items[id] = item_count(id) + amount
	_notify()


func remove_item(id: String, amount: int) -> bool:
	if item_count(id) < amount:
		return false
	items[id] = item_count(id) - amount
	if items[id] <= 0:
		items.erase(id)
	_notify()
	return true


func has_items(cost: Dictionary) -> bool:
	for id in cost:
		if item_count(id) < int(cost[id]):
			return false
	return true


func crafting_item_count(id: String) -> int:
	## Materials available to a docked build: cargo plus the current system's store.
	var total := item_count(id) + storage_count(id)
	if id == "coal":
		# Coke burns hotter: one coke replaces 0.3 of a coal requirement.
		total += int(floor(float(item_count("coke") + storage_count("coke")) * 10.0 / 3.0))
	return total


func _recipe_allows_coke(recipe: Dictionary) -> bool:
	var outputs: Dictionary = recipe.get("outputs", {})
	return not outputs.has("coke") and not outputs.has("coal")


func recipe_allows_coke(recipe: Dictionary) -> bool:
	## Public wrapper for UI: a recipe may not use coke to make coal or coke.
	return _recipe_allows_coke(recipe)


func _crafting_item_count_for(recipe: Dictionary, id: String) -> int:
	if id == "coal" and not _recipe_allows_coke(recipe):
		return item_count(id) + storage_count(id)
	return crafting_item_count(id)


func crafting_item_count_for(recipe: Dictionary, id: String) -> int:
	## Public wrapper: counts coke equivalents only when the recipe permits it.
	return _crafting_item_count_for(recipe, id)


func has_crafting_items_for(recipe: Dictionary, cost: Dictionary) -> bool:
	for id in cost:
		if _crafting_item_count_for(recipe, String(id)) < int(cost[id]):
			return false
	return true


func has_crafting_items(cost: Dictionary) -> bool:
	for id in cost:
		if crafting_item_count(String(id)) < int(cost[id]):
			return false
	return true


func record_mined(id: String, amount: int) -> void:
	if amount <= 0:
		return
	mined_total += amount
	mined_by_item[id] = int(mined_by_item.get(id, 0)) + amount
	_notify()


# ---------------------------------------------------------------- crafting

func has_skill(id: String) -> bool:
	return id in skills


func skills_unlocked() -> bool:
	return debug_unlock_progression or campaign_index >= 1 or "ch_first_light" in campaign_completed


func skills_unlock_reason() -> String:
	if skills_unlocked():
		return ""
	return "Complete campaign step First Light (mine 25 units of ore)."


func skill_training_unlocked(id: String = "") -> bool:
	if debug_unlock_progression or current_system != STARTER_SYSTEM \
		or discovered_systems.size() > 1:
		return true
	# The first jump chart has to be learnable in Sol or the player could never
	# reach the frontier and the skill tree would deadlock.
	return id == "astrogation1"


func skill_training_reason(id: String = "") -> String:
	if skill_training_unlocked(id):
		return ""
	return "Learn Jump Navigation I to chart the first route; other skills unlock after leaving Sol."



func research_unlocked() -> bool:
	return debug_unlock_progression or campaign_index >= 2 or "ch_foundations" in campaign_completed


func research_unlock_reason() -> String:
	if research_unlocked():
		return ""
	return "Complete campaign step Foundations (deploy your first outpost)."


func recipe_unlocked(recipe: Dictionary) -> bool:
	var req_bp := String(recipe.get("requires_blueprint", ""))
	if not req_bp.is_empty() and not blueprint_researched(req_bp):
		return false
	var req := String(recipe.get("requires_skill", ""))
	if req.is_empty() or has_skill(req):
		return true
	var rid := String(recipe.get("id", ""))
	for bid in researched_blueprints:
		if String(DB.blueprint_by_id(String(bid)).get("unlocks_recipe", "")) == rid:
			return true
	return false


func requirement_met(req: String) -> bool:
	## Skills, researched blueprints and unlocked modules all satisfy a gate.
	if req.is_empty():
		return true
	if has_skill(req):
		return true
	if req in researched_blueprints:
		return true
	for bid in researched_blueprints:
		var bp := DB.blueprint_by_id(String(bid))
		if String(bp.get("unlocks_module", "")) == req or String(bp.get("unlocks_ship", "")) == req:
			return true
	return false


const CHAIN_DISCOUNT := 0.9
const CHAIN_MAX_DEPTH := 8


func can_craft(recipe: Dictionary) -> bool:
	return bool(craft_plan(recipe).get("ok", false))


func craft_fee(recipe: Dictionary, runs: int = 1) -> int:
	## NPC stations charge for machine time; player outposts craft for free.
	if not current_station_npc:
		return 0
	var category := String(recipe.get("category", ""))
	var key := ""
	if category == "refine":
		key = "refine_fee"
	elif category == "fabricate":
		key = "fabricate_fee"
	else:
		return 0
	var value := 0
	for id in recipe.get("outputs", {}):
		value += DB.item_value(String(id)) * int(recipe["outputs"][id])
	var rate := float(DB.balance.get("economy", {}).get(key, 0.08))
	return maxi(1, int(round(float(value) * rate))) * maxi(1, runs)


func _craft_block_reason(recipe: Dictionary) -> String:
	var plan := craft_plan(recipe)
	if bool(plan.get("ok", false)):
		return ""
	return String(plan.get("reason", "Missing ingredients"))


func craft_plan(recipe: Dictionary, runs: int = 1) -> Dictionary:
	## Quote a direct craft, or recursively combine lower-tier refining steps.
	var plan := {
		"ok": false, "reason": "", "direct": true, "chained": false,
		"runs": maxi(1, runs), "inputs": {}, "outputs": {}, "leftovers": {},
		"time": 0.0, "fee": 0,
	}
	if recipe.is_empty():
		plan["reason"] = "Unknown recipe"
		return plan
	if not recipe_unlocked(recipe):
		plan["reason"] = _recipe_lock_reason(recipe)
		return plan
	var count := maxi(1, runs)
	var direct_inputs: Dictionary = recipe.get("inputs", {})
	if has_crafting_items_for(recipe, _scaled_costs(direct_inputs, count)):
		plan["direct"] = true
		plan["inputs"] = _scaled_costs(direct_inputs, count)
		plan["outputs"] = _scaled_costs(recipe.get("outputs", {}), count)
		plan["time"] = recipe_time(recipe, count)
		plan["fee"] = craft_fee(recipe, count)
		return _finalize_craft_plan(plan)
	if String(recipe.get("category", "")) != "refine":
		plan["reason"] = "Missing ingredients"
		return plan
	return _chain_plan(recipe, count)


func _recipe_lock_reason(recipe: Dictionary) -> String:
	var req_bp := String(recipe.get("requires_blueprint", ""))
	if not req_bp.is_empty() and not blueprint_researched(req_bp):
		var bp := DB.blueprint_by_id(req_bp)
		return "Research required: %s" % String(bp.get("name", req_bp))
	var skill := DB.skill_by_id(String(recipe.get("requires_skill", "")))
	return "Skill required: %s" % String(skill.get("name", "unknown"))


func _scaled_costs(costs, runs: int) -> Dictionary:
	var out := {}
	for id in costs:
		out[String(id)] = int(costs[id]) * maxi(1, runs)
	return out


func _finalize_craft_plan(plan: Dictionary) -> Dictionary:
	if int(plan.get("fee", 0)) > 0 and credits < int(plan["fee"]):
		plan["reason"] = "Crafting fee: %d cr required" % int(plan["fee"])
		return plan
	if _plan_net_volume(plan) > free_capacity():
		plan["reason"] = "Not enough cargo space"
		return plan
	plan["ok"] = true
	return plan


func _plan_net_volume(plan: Dictionary) -> int:
	var in_v := 0
	var out_v := 0
	for id in plan.get("inputs", {}):
		in_v += DB.item_volume(String(id)) * int(plan["inputs"][id])
	for id in plan.get("outputs", {}):
		out_v += DB.item_volume(String(id)) * int(plan["outputs"][id])
	for id in plan.get("leftovers", {}):
		out_v += DB.item_volume(String(id)) * int(plan["leftovers"][id])
	return out_v - in_v


func _chain_plan(recipe: Dictionary, runs: int) -> Dictionary:
	var state := {
		"ok": true, "reason": "", "inputs": {}, "leftovers": {},
		"stock_used": {}, "time": 0.0, "fee": 0,
	}
	_expand_recipe(recipe, runs, state, 0)
	var plan := {
		"ok": bool(state["ok"]), "reason": String(state["reason"]),
		"direct": false, "chained": true, "runs": runs,
		"inputs": state["inputs"], "outputs": _scaled_costs(recipe.get("outputs", {}), runs),
		"leftovers": state["leftovers"],
		"time": float(state["time"]) * CHAIN_DISCOUNT,
		"fee": int(round(float(state["fee"]) * CHAIN_DISCOUNT)),
	}
	if not bool(plan["ok"]):
		return plan
	return _finalize_craft_plan(plan)


func _expand_recipe(recipe: Dictionary, runs: int, state: Dictionary, depth: int) -> void:
	if not bool(state["ok"]):
		return
	if depth > CHAIN_MAX_DEPTH:
		state["ok"] = false
		state["reason"] = "Missing ingredients"
		return
	if depth > 0 and not recipe_unlocked(recipe):
		state["ok"] = false
		state["reason"] = _recipe_lock_reason(recipe)
		return
	state["time"] = float(state["time"]) + recipe_time(recipe, runs)
	state["fee"] = int(state["fee"]) + craft_fee(recipe, runs)
	for id in recipe.get("inputs", {}):
		if not bool(state["ok"]):
			return
		_expand_ingredient(recipe, String(id), int(recipe["inputs"][id]) * runs, state, depth)


func _expand_ingredient(recipe: Dictionary, id: String, need: int, state: Dictionary, depth: int) -> void:
	if need <= 0 or not bool(state["ok"]):
		return
	var stock_used := int(state["stock_used"].get(id, 0))
	var available := maxi(0, _crafting_item_count_for(recipe, id) - stock_used)
	var from_stock := mini(available, need)
	if from_stock > 0:
		state["stock_used"][id] = stock_used + from_stock
		state["inputs"][id] = int(state["inputs"].get(id, 0)) + from_stock
		need -= from_stock
	if need <= 0:
		return
	var producer := DB.recipe_for_output(id)
	if producer.is_empty() or String(producer.get("category", "")) != "refine":
		state["ok"] = false
		state["reason"] = "Missing ingredients"
		return
	var out_amount := int(producer.get("outputs", {}).get(id, 0))
	if out_amount <= 0:
		state["ok"] = false
		state["reason"] = "Missing ingredients"
		return
	var sub_runs := int(ceil(float(need) / float(out_amount)))
	_expand_recipe(producer, sub_runs, state, depth + 1)
	if not bool(state["ok"]):
		return
	var surplus := out_amount * sub_runs - need
	if surplus > 0:
		state["leftovers"][id] = int(state["leftovers"].get(id, 0)) + surplus


func _consume_crafting_item(id: String, amount: int) -> void:
	if amount <= 0:
		return
	if id == "coal":
		var raw_coal := item_count("coal") + storage_count("coal")
		var coal_used := mini(raw_coal, amount)
		_consume_raw_crafting_item("coal", coal_used)
		var remaining := amount - coal_used
		if remaining > 0:
			_consume_raw_crafting_item("coke", int(ceil(float(remaining) * 0.3)))
		return
	_consume_raw_crafting_item(id, amount)


func _consume_raw_crafting_item(id: String, amount: int) -> void:
	## Consume cargo first, then pull the remainder from the current station store.
	var from_cargo := mini(item_count(id), amount)
	if from_cargo > 0:
		var cargo_left := item_count(id) - from_cargo
		if cargo_left <= 0:
			items.erase(id)
		else:
			items[id] = cargo_left
	var from_store := amount - from_cargo
	if from_store <= 0:
		return
	var store := _storage_for(current_system)
	var store_left := int(store.get(id, 0)) - from_store
	if store_left <= 0:
		store.erase(id)
	else:
		store[id] = store_left


func _grant_item(id: String, amount: int) -> void:
	if amount <= 0:
		return
	items[id] = item_count(id) + amount
	crafted_by_item[id] = int(crafted_by_item.get(id, 0)) + amount


func _apply_laser_unlock(recipe_id: String) -> void:
	if recipe_id == "mining_laser_mk2" and not researched_laser_mk2:
		researched_laser_mk2 = true
		upgrades["mining"] = maxi(int(upgrades["mining"]), 1)


# ---------------------------------------------------------------- timed builds

func recipe_time(recipe: Dictionary, runs: int = 1) -> float:
	## Seconds for one (or `runs`) build. Content supplies `time`; recipes without
	## one fall back to a difficulty estimate from input/output values.
	if recipe.is_empty():
		return 0.0
	var base := float(recipe.get("time", 0.0))
	if base <= 0.0:
		var complexity := 0.0
		for id in recipe.get("inputs", {}):
			complexity += float(recipe["inputs"][id]) * (1.0 + float(DB.item_value(String(id))) / 25.0)
		for id in recipe.get("outputs", {}):
			complexity += float(recipe["outputs"][id]) * (1.0 + float(DB.item_value(String(id))) / 40.0)
		base = 4.0 + complexity * 2.0
		if String(recipe.get("category", "")) == "fabricate":
			base *= 1.25
	return maxf(1.0, base) * float(maxi(1, runs))


func crafting_busy() -> bool:
	return not craft_job.is_empty()


func craft_progress() -> float:
	if craft_job.is_empty():
		return 0.0
	var duration := maxf(0.001, float(craft_job.get("duration", 1.0)))
	return clampf(float(craft_job.get("elapsed", 0.0)) / duration, 0.0, 1.0)


func craft_time_left() -> float:
	if craft_job.is_empty():
		return 0.0
	return maxf(0.0, float(craft_job.get("duration", 0.0)) - float(craft_job.get("elapsed", 0.0)))


func craft_job_name() -> String:
	return String(craft_job.get("name", ""))


func craft_job_runs() -> int:
	return maxi(0, int(craft_job.get("runs", 0)))


func craft_job_category() -> String:
	return String(craft_job.get("category", ""))


func craft_queue_size() -> int:
	return craft_queue.size()


func craft_queue_full() -> bool:
	return craft_queue.size() >= MAX_CRAFT_QUEUE


func craft_queue_count(recipe_id: String = "") -> int:
	if recipe_id.is_empty():
		return craft_queue.size()
	var count := 0
	for job in craft_queue:
		if String(job.get("recipe_id", "")) == recipe_id:
			count += 1
	return count


func start_craft(recipe_id: String, runs: int = 1) -> bool:
	var recipe := DB.recipe_by_id(recipe_id)
	var single := craft_plan(recipe)
	if not bool(single.get("ok", false)):
		toast.emit(String(single.get("reason", "Nothing to build")), Color("#ff6b6b"))
		return false
	var queued := crafting_busy()
	var existing_index := -1
	if queued:
		for i in range(craft_queue.size()):
			if String((craft_queue[i] as Dictionary).get("recipe_id", "")) == recipe_id:
				existing_index = i
				break
		if existing_index < 0 and craft_queue_full():
			toast.emit("Craft queue is full", Color("#ffcf6b"))
			return false
	runs = clampi(runs, 1, maxi(1, max_craftable(recipe_id)))
	var plan := craft_plan(recipe, runs)
	if not bool(plan.get("ok", false)):
		runs = 1
		plan = single
	if int(plan.get("fee", 0)) > 0:
		credits -= int(plan["fee"])
	for id in plan.get("inputs", {}):
		_consume_crafting_item(String(id), int(plan["inputs"][id]))
	var duration := float(plan.get("time", 0.0)) / maxf(0.2, craft_speed_multiplier(current_system))
	if existing_index >= 0:
		var existing: Dictionary = craft_queue[existing_index]
		existing["runs"] = int(existing.get("runs", 1)) + runs
		existing["duration"] = float(existing.get("duration", 0.0)) + duration
		existing["fee"] = int(existing.get("fee", 0)) + int(plan.get("fee", 0))
		existing["chained"] = bool(existing.get("chained", false)) or bool(plan.get("chained", false))
		existing["outputs"] = _merge_counts(existing.get("outputs", {}), plan.get("outputs", {}))
		existing["leftovers"] = _merge_counts(existing.get("leftovers", {}), plan.get("leftovers", {}))
		craft_queue[existing_index] = existing
		toast.emit("Added %d to queued %s  //  now x%d" % [
			runs, String(recipe.get("name", recipe_id)), int(existing.get("runs", runs)),
		], Color("#4fd1ff"))
		_notify()
		return true
	var job := {
		"recipe_id": recipe_id,
		"name": String(recipe.get("name", recipe_id)),
		"category": String(recipe.get("category", "")),
		"origin_system": current_system,
		"origin_station": current_station_key,
		"runs": runs,
		"elapsed": 0.0,
		"duration": duration,
		"fee": int(plan.get("fee", 0)),
		"chained": bool(plan.get("chained", false)),
		"outputs": plan.get("outputs", {}).duplicate(true),
		"leftovers": plan.get("leftovers", {}).duplicate(true),
	}
	var fee_note := "  //  fee %d cr" % int(plan.get("fee", 0)) if int(plan.get("fee", 0)) > 0 else ""
	var chain_note := "  //  multistage" if bool(plan.get("chained", false)) else ""
	if queued:
		craft_queue.append(job)
		toast.emit("Queued %s x%d  (position %d%s%s)" % [
			String(recipe.get("name", recipe_id)), runs, craft_queue.size(), fee_note, chain_note,
		], Color("#4fd1ff"))
	else:
		craft_job = job
		toast.emit("Started %s x%d  (ETA %s%s%s)" % [
			String(recipe.get("name", recipe_id)), runs, format_time(duration), fee_note, chain_note,
		], Color("#4fd1ff"))
	_notify()
	return true


func can_add_run_to_active_craft(recipe_id: String = "") -> bool:
	if not crafting_busy():
		return false
	var active_id := String(craft_job.get("recipe_id", ""))
	if not recipe_id.is_empty() and recipe_id != active_id:
		return false
	var recipe := DB.recipe_by_id(active_id)
	return not recipe.is_empty() and can_craft(recipe)


func add_run_to_active_craft(recipe_id: String = "", runs: int = 1) -> bool:
	## Extend the currently running job with extra runs, consuming the
	## materials and fees for those runs immediately. Unlike start_craft(),
	## which appends to craft_queue while busy, this directly grows craft_job.
	if not crafting_busy():
		return false
	var active_id := String(craft_job.get("recipe_id", ""))
	if active_id.is_empty() or (not recipe_id.is_empty() and recipe_id != active_id):
		return false
	var recipe := DB.recipe_by_id(active_id)
	if recipe.is_empty():
		return false
	var single := craft_plan(recipe)
	if not bool(single.get("ok", false)):
		toast.emit(String(single.get("reason", "Nothing to build")), Color("#ff6b6b"))
		return false
	runs = clampi(runs, 1, maxi(1, max_craftable(active_id)))
	var plan := craft_plan(recipe, runs)
	if not bool(plan.get("ok", false)):
		runs = 1
		plan = single
	if int(plan.get("fee", 0)) > 0:
		credits -= int(plan["fee"])
	for id in plan.get("inputs", {}):
		_consume_crafting_item(String(id), int(plan["inputs"][id]))
	var origin_system := String(craft_job.get("origin_system", current_system))
	var duration := float(plan.get("time", 0.0)) / maxf(0.2, craft_speed_multiplier(origin_system))
	craft_job["runs"] = int(craft_job.get("runs", 1)) + runs
	craft_job["duration"] = float(craft_job.get("duration", 0.0)) + duration
	craft_job["fee"] = int(craft_job.get("fee", 0)) + int(plan.get("fee", 0))
	craft_job["chained"] = bool(craft_job.get("chained", false)) or bool(plan.get("chained", false))
	craft_job["outputs"] = _merge_counts(craft_job.get("outputs", {}), plan.get("outputs", {}))
	craft_job["leftovers"] = _merge_counts(craft_job.get("leftovers", {}), plan.get("leftovers", {}))
	toast.emit("Added %d run%s to active %s  //  now x%d" % [
		runs, "" if runs == 1 else "s", String(recipe.get("name", active_id)), int(craft_job.get("runs", runs)),
	], Color("#4fd1ff"))
	_notify()
	return true


func _merge_counts(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate()
	for id in b:
		out[String(id)] = int(out.get(String(id), 0)) + int(b[id])
	return out


func _tick_crafting(delta: float) -> void:
	if craft_job.is_empty():
		return
	craft_job["elapsed"] = float(craft_job.get("elapsed", 0.0)) + delta
	if float(craft_job["elapsed"]) >= float(craft_job.get("duration", 1.0)):
		_finish_crafting()


func _finish_crafting() -> void:
	if craft_job.is_empty():
		return
	var recipe_id := String(craft_job.get("recipe_id", ""))
	var runs := maxi(1, int(craft_job.get("runs", 1)))
	var name := String(craft_job.get("name", recipe_id))
	var outputs: Dictionary = craft_job.get("outputs", {})
	var leftovers: Dictionary = craft_job.get("leftovers", {})
	var chained := bool(craft_job.get("chained", false))
	var origin_system := String(craft_job.get("origin_system", current_system))
	var origin_station := String(craft_job.get("origin_station", ""))
	craft_job = {}
	var recipe := DB.recipe_by_id(recipe_id)
	if recipe.is_empty():
		return
	var produced: Dictionary = {}
	if outputs.is_empty():
		for id in recipe.get("outputs", {}):
			produced[String(id)] = int(recipe["outputs"][id]) * runs
	else:
		for id in outputs:
			produced[String(id)] = int(outputs[id])
	for id in leftovers:
		var key := String(id)
		produced[key] = int(produced.get(key, 0)) + int(leftovers[id])
	var first_laser := recipe_id == "mining_laser_mk2" and not researched_laser_mk2
	var away_refining := String(recipe.get("category", "")) == "refine" \
		and not origin_station.is_empty() and current_station_key.is_empty() \
		and not produced.is_empty()
	if away_refining:
		var delivery := _deliver_refined_outputs(produced, origin_system)
		var parts: Array[String] = []
		if not (delivery["stored"] as Dictionary).is_empty():
			parts.append("%s stored at %s" % [
				_item_summary(delivery["stored"]), _system_name(origin_system)])
		if not (delivery["sold"] as Dictionary).is_empty():
			parts.append("%s auto-sold for %d cr" % [
				_item_summary(delivery["sold"]), int(delivery["credits"])])
		var sold_any := not (delivery["sold"] as Dictionary).is_empty()
		toast.emit("Refine complete  //  %s" % "  //  ".join(parts),
			Color("#ffcf6b") if sold_any else Color("#6ee7a8"))
		_advance_craft_queue()
		_notify()
		return
	for id in produced:
		_grant_item(String(id), int(produced[id]))
	_apply_laser_unlock(recipe_id)
	if first_laser:
		toast.emit("Mining Laser Mk II installed", Color("#ff8a5c"))
	elif chained:
		toast.emit("Multistage refined %s x%d" % [name, runs], Color("#6ee7a8"))
	elif runs > 1:
		toast.emit("Built %s x%d" % [name, runs], Color("#6ee7a8"))
	else:
		toast.emit("Built %s" % name, Color("#6ee7a8"))
	_advance_craft_queue()
	_notify()


func _advance_craft_queue() -> void:
	if craft_queue.is_empty():
		return
	craft_job = craft_queue.pop_front()
	craft_job["elapsed"] = 0.0


func _deliver_refined_outputs(produced: Dictionary, system_id: String) -> Dictionary:
	## Away from a station, refined goods land in that system's storage. Any
	## overflow beyond free volume is sold at the local market so the job never
	## silently disappears.
	var stored: Dictionary = {}
	var sold: Dictionary = {}
	var sold_credits := 0
	for id in produced:
		var item_id := String(id)
		var amount := int(produced[id])
		if amount <= 0:
			continue
		crafted_by_item[item_id] = int(crafted_by_item.get(item_id, 0)) + amount
		var volume := maxi(1, DB.item_volume(item_id))
		var room := int(floor(float(storage_free(system_id)) / float(volume)))
		var put := mini(amount, room)
		if put > 0:
			var store := _storage_for(system_id)
			store[item_id] = int(store.get(item_id, 0)) + put
			stored[item_id] = put
		var rest := amount - put
		if rest > 0:
			var price := sell_price(item_id, rest, system_id)
			credits += price
			credits_earned += price
			sales_credits += price
			sold[item_id] = rest
			sold_credits += price
	return { "stored": stored, "sold": sold, "credits": sold_credits }


func _item_summary(counts: Dictionary) -> String:
	var parts: Array[String] = []
	for id in counts:
		parts.append("%s x%d" % [DB.item_name(String(id)), int(counts[id])])
	return ", ".join(parts)


func _system_name(system_id: String) -> String:
	var data := DB.system_data(system_id)
	return String(data.get("name", system_id))


func finish_crafting() -> void:
	## Test / debug helper: complete the active job immediately.
	_finish_crafting()


func craft(recipe_id: String) -> bool:
	return start_craft(recipe_id, 1)


func craft_max(recipe_id: String) -> int:
	## Start one timed batch that repeats until inputs, skill or cargo run out.
	var recipe := DB.recipe_by_id(recipe_id)
	if recipe.is_empty():
		return 0
	var count := max_craftable(recipe_id)
	if count <= 0:
		var reason := _craft_block_reason(recipe)
		toast.emit(reason if not reason.is_empty() else "Nothing to build", Color("#ff6b6b"))
		return 0
	if not start_craft(recipe_id, count):
		return 0
	return craft_job_runs()


func max_craftable(recipe_id: String) -> int:
	var recipe := DB.recipe_by_id(recipe_id)
	if recipe.is_empty() or not recipe_unlocked(recipe):
		return 0
	if not has_crafting_items_for(recipe, recipe.get("inputs", {})):
		if String(recipe.get("category", "")) != "refine" \
				or not bool(craft_plan(recipe, 1).get("ok", false)):
			return 0
		var low := 1
		var high := 999
		var best := 0
		while low <= high:
			var mid := int((low + high) / 2.0)
			if bool(craft_plan(recipe, mid).get("ok", false)):
				best = mid
				low = mid + 1
			else:
				high = mid - 1
		return best
	var most := 999
	for id in recipe.get("inputs", {}):
		most = mini(most, int(_crafting_item_count_for(recipe, String(id)) / maxi(1, int(recipe["inputs"][id]))))
	var fee := craft_fee(recipe)
	if fee > 0:
		most = mini(most, credits / fee)
	return maxi(0, most)


func recipes_sorted_for_station(category: String) -> Array:
	## Buildable recipes first, then material-complete recipes, then locked ones.
	var list := DB.recipes_in(category)
	list.sort_custom(func(a, b):
		var ra := _station_recipe_rank(a)
		var rb := _station_recipe_rank(b)
		if ra != rb:
			return ra < rb
		var ta := int(a.get("tier", 0))
		var tb := int(b.get("tier", 0))
		if ta != tb:
			return ta < tb
		return String(a.get("name", "")).to_lower() < String(b.get("name", "")).to_lower()
	)
	return list


func _station_recipe_rank(recipe: Dictionary) -> int:
	if can_craft(recipe):
		return 0
	if not recipe_unlocked(recipe):
		return 3
	if has_crafting_items_for(recipe, recipe.get("inputs", {})):
		return 1
	return 2


# ---------------------------------------------------------------- recipe tracking

func set_tracked_recipe(id: String) -> void:
	if tracked_recipe == id:
		tracked_recipe = ""
		toast.emit("Tracking cleared", Color("#7f90a8"))
	else:
		var recipe := DB.recipe_by_id(id)
		if recipe.is_empty():
			return
		tracked_recipe = id
		toast.emit("Tracking %s" % String(recipe.get("name", id)), Color("#4fd1ff"))
	_notify()


func tracked_recipe_data() -> Dictionary:
	return DB.recipe_by_id(tracked_recipe)


func tracked_recipe_base_ores() -> Array:
	var out: Dictionary = {}
	_collect_base_ores(tracked_recipe_data(), out, 0)
	return out.keys()


func _collect_base_ores(recipe: Dictionary, out: Dictionary, depth: int) -> void:
	if depth > 6 or recipe.is_empty():
		return
	for iid in recipe.get("inputs", {}):
		var id := String(iid)
		if DB.item_category(id) == "ore":
			out[id] = true
			continue
		var source := DB.recipe_for_output(id)
		if not source.is_empty():
			_collect_base_ores(source, out, depth + 1)


# ---------------------------------------------------------------- dynamic economy

func market_pressure_for(system_id: String, item_id: String) -> float:
	return _economy.market_pressure_for(system_id, item_id)


func market_stock_for(system_id: String, item_id: String) -> int:
	return _economy.market_stock_for(system_id, item_id)


func local_price_modifier(system_id: String, item_id: String) -> float:
	return _economy.local_price_modifier(system_id, item_id)


func faction_buy_modifier(system_id: String) -> float:
	return _economy.faction_buy_modifier(system_id)


func faction_sell_modifier(system_id: String) -> float:
	return _economy.faction_sell_modifier(system_id)


func faction_rep(id: String) -> int:
	return _economy.faction_rep(id)


func add_faction_rep(id: String, amount: int) -> void:
	_economy.add_faction_rep(id, amount)


func faction_funds(id: String) -> int:
	return _economy.faction_funds(id)


func record_market_action(system_id: String, item_id: String, amount: int,
		bought: bool, source: String = "player") -> void:
	_economy.record_market_action(system_id, item_id, amount, bought, source)


func log_economy(text: String) -> void:
	_economy.log_economy(text)


func npc_trade(system_id: String, item_id: String, amount: int, faction_id: String,
		npc_sells: bool) -> void:
	_economy.npc_trade(system_id, item_id, amount, faction_id, npc_sells)


func npc_fabricate(system_id: String, recipe_id: String, faction_id: String) -> void:
	_economy.npc_fabricate(system_id, recipe_id, faction_id)


func _tick_economy(delta: float) -> void:
	_economy.tick_economy(delta)


func event_price_modifier(system_id: String, item_id: String) -> float:
	return _economy.event_price_modifier(system_id, item_id)


func active_events_for(system_id: String) -> Array:
	return _economy.active_events_for(system_id)


func event_summary(system_id: String = "") -> String:
	return _economy.event_summary(system_id)


func event_effect_summary(e: Dictionary) -> String:
	return _economy.event_effect_summary(e)


func event_ticker_text(system_id: String = "") -> String:
	return _economy.event_ticker_text(system_id)


func force_event(event_id: String, system_id: String = "", duration: float = 90.0) -> bool:
	return _economy.force_event(event_id, system_id, duration)


func clear_events() -> void:
	_economy.clear_events()


func tick_events(delta: float) -> void:
	_economy.tick_events(delta)


func _tick_events(delta: float) -> void:
	_economy.tick_events(delta)


# ---------------------------------------------------------------- market

func buy_price(id: String, amount: int = 1, system_id: String = "") -> int:
	return _economy.buy_price(id, amount, system_id)


func sell_price(id: String, amount: int = 1, system_id: String = "") -> int:
	return _economy.sell_price(id, amount, system_id)


func sell_price_gross(id: String, amount: int = 1, system_id: String = "") -> int:
	return _economy.sell_price_gross(id, amount, system_id)


func sell_tax_rate(system_id: String = "") -> float:
	return _economy.sales_tax_rate(system_id)


func sell_tax_amount(id: String, amount: int = 1, system_id: String = "") -> int:
	return _economy.sell_tax_amount(id, amount, system_id)


func exploration_sites_for(system_id: String) -> Array:
	return _exploration.exploration_sites_for(system_id)


func exploration_site(system_id: String, site_id: String) -> Dictionary:
	return _exploration.exploration_site(system_id, site_id)


func sell(id: String, amount: int) -> int:
	return _economy.sell(id, amount)


func sell_from_storage(id: String, amount: int) -> int:
	## Sells directly out of this station's storage. Units are moved into the
	## hold only for the sale call and restored if the market refuses them.
	var store := _storage_for(current_system)
	var available := int(store.get(id, 0))
	if amount <= 0:
		amount = available
	amount = mini(amount, available)
	if amount <= 0:
		return 0
	store[id] = available - amount
	if int(store[id]) <= 0:
		store.erase(id)
	items[id] = item_count(id) + amount
	var proceeds := _economy.sell(id, amount)
	if proceeds <= 0:
		# The market refused the sale (for example contraband); put it back.
		store[id] = int(store.get(id, 0)) + amount
		items[id] = item_count(id) - amount
		if int(items[id]) <= 0:
			items.erase(id)
		_notify()
		return 0
	_notify()
	return amount


func buy(id: String, amount: int) -> bool:
	return _economy.buy(id, amount)


func market_stock_add(system_id: String, item_id: String, amount: int) -> void:
	_economy.adjust_market_stock(system_id, item_id, amount)


func market_stock_add_at(station_key: String, item_id: String, amount: int) -> void:
	_market_stock_add_key(station_key, item_id, amount)
	var system_key := station_key.get_slice(":", 0)
	if system_key != station_key:
		_market_stock_add_key(system_key, item_id, amount)


func _market_stock_add_key(station_key: String, item_id: String, amount: int) -> void:
	if not market_stock.has(station_key):
		market_stock[station_key] = {}
	var m: Dictionary = market_stock[station_key]
	m[item_id] = clampi(int(m.get(item_id, 80)) + amount, 0, 140)
	market_stock[station_key] = m


# ---------------------------------------------------------------- limit orders

func _market_key_for(system_id: String) -> String:
	if system_id == current_system and not current_station_key.is_empty():
		return current_station_key
	return system_id


func order_slots() -> int:
	return ORDER_SLOTS_BASE + int(skill_effects().get("order_slots", 0))


func order_fee(price: int, amount: int) -> int:
	return maxi(ORDER_FEE_MIN, int(ceil(float(maxi(1, price * amount)) * ORDER_FEE_RATE)))


func active_order_count() -> int:
	return trade_orders.size()


func trade_orders_for_current() -> Array:
	return trade_orders.filter(func(o):
		return String(o.get("system", "")) == current_system
	)


func order_book(item_id: String, system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	var key := _market_key_for(system_id)
	var bids: Array = []
	var asks: Array = []
	for o in trade_orders:
		if String(o.get("item", "")) != item_id:
			continue
		if String(o.get("system", "")) != system_id:
			continue
		if String(o.get("station", "")) != key:
			continue
		var remaining := int(o.get("amount", 0)) - int(o.get("filled", 0))
		if remaining <= 0:
			continue
		var entry := {
			"id": int(o.get("id", 0)),
			"price": int(o.get("price", 0)),
			"remaining": remaining,
			"amount": int(o.get("amount", 0)),
			"filled": int(o.get("filled", 0)),
		}
		if String(o.get("side", "")) == "buy":
			bids.append(entry)
		else:
			asks.append(entry)
	bids.sort_custom(func(a, b): return int(a["price"]) > int(b["price"]))
	asks.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	var stock: Dictionary = market_stock.get(key, {})
	return {
		"bids": bids,
		"asks": asks,
		"npc_bid": sell_price(item_id, 1, system_id),
		"npc_ask": buy_price(item_id, 1, system_id),
		"stock": int(stock.get(item_id, 80)),
		"station": key,
	}


func place_trade_order(item_id: String, side: String, price: int, amount: int) -> bool:
	if side != "buy" and side != "sell":
		toast.emit("Unknown order side", Color("#ff6b6b"))
		return false
	if not DB.has_item(item_id) or DB.is_contraband(item_id):
		toast.emit("That item cannot be listed on the exchange", Color("#ff6b6b"))
		return false
	if side == "buy" and not DB.buy_prices.has(item_id):
		toast.emit("The exchange does not quote that item", Color("#ff6b6b"))
		return false
	if price <= 0 or amount <= 0:
		toast.emit("Price and amount must be positive", Color("#ff6b6b"))
		return false
	if trade_orders.size() >= order_slots():
		toast.emit("Order book full (%d slots)" % order_slots(), Color("#ff6b6b"))
		return false
	var notional := price * amount
	var fee := order_fee(price, amount)
	if side == "buy":
		if credits < notional + fee:
			toast.emit("Need %d cr for escrow and fee" % (notional + fee), Color("#ff6b6b"))
			return false
		credits -= notional + fee
	else:
		if item_count(item_id) < amount:
			toast.emit("Not enough %s to list" % DB.item_name(item_id), Color("#ff6b6b"))
			return false
		if credits < fee:
			toast.emit("Need %d cr for the broker fee" % fee, Color("#ff6b6b"))
			return false
		credits -= fee
		remove_item(item_id, amount)
	_order_seq += 1
	trade_orders.append({
		"id": _order_seq,
		"system": current_system,
		"station": _market_key_for(current_system),
		"item": item_id,
		"side": side,
		"price": price,
		"amount": amount,
		"filled": 0,
		"fee": fee,
		"created": playtime,
	})
	log_economy("LIMIT %s %d %s @ %d cr  (fee %d)" % [
		side.to_upper(), amount, DB.item_name(item_id).to_upper(), price, fee,
	])
	toast.emit("Limit %s listed  //  %d x %s @ %d cr" % [
		side.to_upper(), amount, DB.item_name(item_id), price,
	], Color("#4fd1ff"))
	_notify()
	return true


func cancel_trade_order(order_id: int) -> bool:
	for i in range(trade_orders.size()):
		var o: Dictionary = trade_orders[i]
		if int(o.get("id", 0)) != order_id:
			continue
		if String(o.get("system", "")) != current_system:
			toast.emit("Travel to that system to cancel the order", Color("#ff6b6b"))
			return false
		var remaining := int(o.get("amount", 0)) - int(o.get("filled", 0))
		var item := String(o.get("item", ""))
		if String(o.get("side", "")) == "buy":
			credits += int(o.get("price", 0)) * remaining
		else:
			var volume := maxi(1, DB.item_volume(item))
			if free_capacity() < volume * remaining:
				toast.emit("Not enough cargo space to reclaim the escrow", Color("#ff6b6b"))
				return false
			add_item_force(item, remaining)
		trade_orders.remove_at(i)
		toast.emit("Order cancelled  //  %s returned" % DB.item_name(item), Color("#ffcf6b"))
		_notify()
		return true
	return false


func _tick_trade_orders(delta: float) -> void:
	_order_timer -= delta
	if _order_timer > 0.0:
		return
	_order_timer = ORDER_TICK
	if trade_orders.is_empty():
		return
	var changed := false
	for i in range(trade_orders.size() - 1, -1, -1):
		var order: Dictionary = trade_orders[i]
		if _fill_trade_order(order):
			changed = true
		if int(order.get("filled", 0)) >= int(order.get("amount", 0)):
			trade_orders.remove_at(i)
			changed = true
	if changed:
		_notify()


func _fill_trade_order(order: Dictionary) -> bool:
	var remaining := int(order.get("amount", 0)) - int(order.get("filled", 0))
	if remaining <= 0:
		return false
	var system_id := String(order.get("system", ""))
	if system_id != current_system:
		return false
	var item := String(order.get("item", ""))
	var side := String(order.get("side", ""))
	var price := int(order.get("price", 0))
	var station_key := String(order.get("station", system_id))
	var chunk := maxi(1, int(ceil(float(int(order.get("amount", 1))) * ORDER_FILL_RATE)))
	if side == "buy":
		var ask := buy_price(item, 1, system_id)
		var marketable := price >= ask
		var near := price >= int(round(float(ask) * 0.98))
		if not marketable and not (near and randf() < 0.35):
			return false
		var volume := maxi(1, DB.item_volume(item))
		var room := free_capacity() / volume
		var stock_map: Dictionary = market_stock.get(station_key, {})
		var stock := int(stock_map.get(item, 80))
		if room <= 0 or stock <= 0:
			return false
		var qty := mini(remaining, mini(room, mini(chunk, stock)))
		if qty <= 0:
			return false
		var fill_price := mini(price, ask)
		if price > fill_price:
			credits += (price - fill_price) * qty
		add_item_force(item, qty)
		order["filled"] = int(order.get("filled", 0)) + qty
		market_stock_add_at(station_key, item, -qty)
		record_market_action(system_id, item, qty, true, "order")
		log_economy("LIMIT BUY FILLED %d %s @ %d cr" % [qty, DB.item_name(item).to_upper(), fill_price])
		toast.emit("Limit buy filled  //  %d %s @ %d cr" % [qty, DB.item_name(item), fill_price], Color("#6ee7a8"))
		return true
	if side == "sell":
		var bid := sell_price(item, 1, system_id)
		var marketable := price <= bid
		var near := price <= int(round(float(bid) * 1.02))
		if not marketable and not (near and randf() < 0.35):
			return false
		var qty2 := mini(remaining, chunk)
		var fill_price2 := maxi(price, bid) if price <= bid else price
		order["filled"] = int(order.get("filled", 0)) + qty2
		credits += fill_price2 * qty2
		credits_earned += fill_price2 * qty2
		sales_credits += fill_price2 * qty2
		market_stock_add_at(station_key, item, qty2)
		record_market_action(system_id, item, qty2, false, "order")
		log_economy("LIMIT SELL FILLED %d %s @ %d cr" % [qty2, DB.item_name(item).to_upper(), fill_price2])
		toast.emit("Limit sell filled  //  %d %s @ %d cr  (+%d)" % [
			qty2, DB.item_name(item), fill_price2, fill_price2 * qty2,
		], Color("#ffcf6b"))
		return true
	return false


func tick_trade_orders(delta: float) -> void:
	_tick_trade_orders(delta)


func trade_orders_snapshot() -> Dictionary:
	var out: Array = []
	for o in trade_orders:
		out.append(o.duplicate(true))
	return {
		"system": current_system,
		"station": _market_key_for(current_system),
		"slots_used": active_order_count(),
		"slots_max": order_slots(),
		"orders": out,
	}


func refuel(amount: float) -> bool:
	return _economy.refuel(amount)


func consume_fuel(amount: float) -> void:
	fuel = maxf(0.0, fuel - amount)


func add_fuel(amount: float) -> void:
	if amount <= 0.0:
		return
	fuel = minf(fuel_max, fuel + amount)


func emergency_ion_active() -> bool:
	return fuel <= 0.0


func emergency_ion_speed_fraction() -> float:
	return 0.10


func repair_cost() -> int:
	return int(ceil((hull_max - hull) * 3.0 * repair_cost_multiplier(current_system)))


func repair_hull() -> bool:
	var cost := repair_cost()
	if cost <= 0:
		return false
	if credits < cost:
		toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	credits -= cost
	hull = hull_max
	toast.emit("Hull repaired  (-%d cr)" % cost, Color("#6ee7a8"))
	_notify()
	return true


func damage_hull(amount: float) -> void:
	if debug_invulnerable or amount <= 0.0:
		return
	hull = maxf(0.0, hull - amount)
	if hull <= 0.0:
		var lost_ship := current_ship
		var destroyed := lost_ship != "kestrel" and int(DB.ship_data(lost_ship).get("cost", 0)) > 0
		var payout := _claim_insurance(lost_ship)
		if destroyed:
			owned_ships.erase(lost_ship)
			var station_key := _active_station_key()
			var replacement := ""
			var stored: Array = ship_storage.get(station_key, []) if ship_storage.get(station_key, []) is Array else []
			for sid in stored:
				var candidate := String(sid)
				if candidate in owned_ships and candidate != lost_ship:
					replacement = candidate
					break
			if replacement.is_empty():
				if "kestrel" not in owned_ships:
					owned_ships.append("kestrel")
				replacement = "kestrel"
			_remove_ship_from_all_storage(replacement)
			current_ship = replacement
			_fit_loadout_to_current_ship()
			recalculate_stats(true)
			ship_changed.emit(current_ship)
		hull = maxf(25.0, hull_max * 0.35)
		items.clear()
		fuel = maxf(fuel, 15.0)
		var msg := "HULL BREACH! Emergency return to dock. Cargo lost."
		if destroyed:
			msg = "SHIP DESTROYED! Kestrel issued. Cargo lost."
		if payout > 0:
			msg += "  Insurance payout +%d cr." % payout
		toast.emit(msg, Color("#ff6b6b"))
		ship_lost.emit()
	changed.emit()


# ---------------------------------------------------------------- upgrades / skills / ships

func _default_upgrades() -> Dictionary:
	var out: Dictionary = {}
	for row in DB.hull_upgrades:
		out[String(row.get("id", ""))] = 0
	if out.is_empty():
		out = { "mining": 0, "cargo": 0, "engine": 0 }
	return out


func _normalize_upgrades() -> void:
	var defaults := _default_upgrades()
	for id in defaults.keys():
		if not upgrades.has(id) or not (upgrades[id] is int or upgrades[id] is float):
			upgrades[id] = 0
	for id in upgrades.keys():
		if not defaults.has(id):
			upgrades.erase(id)


func upgrade_level(key: String) -> int:
	return clampi(int(upgrades.get(key, 0)), 0, max_upgrade_level(key))


func upgrade_size_scale() -> float:
	return float(HULL_UPGRADE_SIZE_SCALE.get(ship_size(), 1.0))


func upgrade_size(key: String) -> String:
	var size := String(DB.hull_upgrade_data(key).get("size", "s")).to_lower()
	return size if size in SIZE_ORDER else "s"


func upgrade_applies_to_current_ship(key: String) -> bool:
	## Upgrades are size-specific: S modules fit S hulls, XL refits fit XL hulls.
	return upgrade_size(key) == ship_size()


func upgrades_for_current_ship() -> Array:
	var out: Array = []
	for row in DB.hull_upgrades_sorted():
		if upgrade_applies_to_current_ship(String(row.get("id", ""))):
			out.append(row)
	return out


func upgrade_total_effect(field: String) -> float:
	var total := 0.0
	for row in DB.hull_upgrades:
		var id := String(row.get("id", ""))
		if not upgrade_applies_to_current_ship(id):
			continue
		var level := upgrade_level(id)
		if level <= 0:
			continue
		var effects: Dictionary = row.get("effects", {})
		total += float(effects.get(field, 0.0)) * float(level)
	return total


func upgrade_cost(key: String) -> int:
	var data := DB.hull_upgrade_data(key)
	var level := upgrade_level(key)
	var base := float(data.get("base_cost", 220.0))
	var growth := float(data.get("cost_growth", 1.55))
	var cost := base * pow(level + 1, growth) * upgrade_size_scale()
	return int(round(cost * DB.balance_mult("progression", "upgrade_cost")))


func upgrade_lock_reason(key: String) -> String:
	var data := DB.hull_upgrade_data(key)
	if data.is_empty():
		return "Unknown upgrade"
	if not upgrade_applies_to_current_ship(key):
		return "Requires a %s-size hull" % upgrade_size(key).to_upper()
	var missing := PackedStringArray()
	for req in data.get("requires", []):
		var rid := String(req)
		if not requirement_met(rid):
			missing.append(_requirement_display_name(rid))
	if not missing.is_empty():
		return "Requires %s" % " and ".join(missing)
	var alternatives: Array = data.get("requires_any", [])
	if not alternatives.is_empty():
		var met := false
		var names := PackedStringArray()
		for req in alternatives:
			var rid := String(req)
			names.append(_requirement_display_name(rid))
			if requirement_met(rid):
				met = true
		if not met:
			return "Requires one of: %s" % " / ".join(names)
	return ""


func _requirement_display_name(id: String) -> String:
	var skill := DB.skill_by_id(id)
	if not skill.is_empty():
		return String(skill.get("name", id))
	var blueprint := DB.blueprint_by_id(id)
	if not blueprint.is_empty():
		return String(blueprint.get("name", id))
	return id


func buy_upgrade(key: String) -> bool:
	var data := DB.hull_upgrade_data(key)
	if data.is_empty():
		return false
	var level := upgrade_level(key)
	if level >= max_upgrade_level(key):
		return false
	var reason := upgrade_lock_reason(key)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var cost := upgrade_cost(key)
	if credits < cost:
		toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	credits -= cost
	upgrades[key] = level + 1
	recalculate_stats(false)
	toast.emit("%s upgraded to Mk %d" % [String(data.get("name", key)), level + 2], Color("#4fd1ff"))
	_notify()
	return true


func max_upgrade_level(key: String = "") -> int:
	if key.is_empty():
		return MAX_UPGRADE
	return maxi(1, int(DB.hull_upgrade_data(key).get("max_level", MAX_UPGRADE)))


func can_learn_skill(id: String) -> bool:
	if not skills_unlocked():
		return false
	if not skill_training_unlocked(id):
		return false
	var s := DB.skill_by_id(id)
	if s.is_empty() or has_skill(id):
		return false
	if skill_points < skill_point_cost(id):
		return false
	for req in s.get("requires", []):
		if not has_skill(String(req)):
			return false
	return true


func learn_skill(id: String) -> bool:
	if not skills_unlocked():
		toast.emit(skills_unlock_reason(), Color("#ff6b6b"))
		return false
	if not skill_training_unlocked(id):
		toast.emit(skill_training_reason(id), Color("#ff6b6b"))
		return false
	if not can_learn_skill(id):
		toast.emit("Skill unavailable", Color("#ff6b6b"))
		return false
	var s := DB.skill_by_id(id)
	skill_points -= skill_point_cost(id)
	skills.append(id)
	recalculate_stats(false)
	toast.emit("Skill learned: %s" % String(s.get("name", id)), Color("#c79cff"))
	_notify()
	return true


func can_buy_ship(id: String) -> bool:
	var data := DB.ship_data(id)
	if data.is_empty() or id in owned_ships:
		return false
	if not hull_license_owned(ship_license_id(id)) or not ship_available_here(id):
		return false
	if credits < ship_cost(id):
		return false
	for bp in DB.blueprints:
		if String(bp.get("unlocks_ship", "")) == id and String(bp.get("id", "")) not in researched_blueprints:
			return false
	for req in data.get("requires", []):
		if not requirement_met(String(req)):
			return false
	return true


func buy_ship(id: String) -> bool:
	if not can_buy_ship(id):
		toast.emit("Ship purchase unavailable", Color("#ff6b6b"))
		return false
	credits -= ship_cost(id)
	owned_ships.append(id)
	var previous := current_ship
	current_ship = id
	var station_key := _active_station_key()
	_remove_ship_from_storage(station_key, id)
	if not previous.is_empty() and previous != id:
		_add_ship_to_storage(station_key, previous)
	_fit_loadout_to_current_ship()
	recalculate_stats(true)
	ship_changed.emit(id)
	toast.emit("%s delivered to dock" % String(DB.ship_data(id).get("name", id)), Color("#6ee7a8"))
	_notify()
	return true


func can_select_ship(id: String) -> bool:
	if id not in owned_ships:
		return false
	if id != current_ship and not ships_in_current_station().has(id):
		return false
	for req in DB.ship_data(id).get("requires", []):
		if not requirement_met(String(req)):
			return false
	return true


func select_ship(id: String) -> bool:
	if not can_select_ship(id) or id == current_ship:
		return false
	var previous := current_ship
	var station_key := _active_station_key()
	current_ship = id
	_remove_ship_from_storage(station_key, id)
	if not previous.is_empty() and previous != id:
		_add_ship_to_storage(station_key, previous)
	_fit_loadout_to_current_ship()
	recalculate_stats(true)
	ship_changed.emit(id)
	toast.emit("Now flying %s" % String(DB.ship_data(id).get("name", id)), Color("#4fd1ff"))
	_notify()
	return true


func ships_in_current_station() -> Array:
	return ships_at_station(_active_station_key())


func ships_at_station(station_key: String) -> Array:
	var out: Array = []
	if not current_ship.is_empty() and current_ship in owned_ships:
		out.append(current_ship)
	var stored: Array = ship_storage.get(station_key, []) if ship_storage.get(station_key, []) is Array else []
	for sid in stored:
		var id := String(sid)
		if id in owned_ships and id != current_ship and id not in out:
			out.append(id)
	return out


func ship_stored_at(station_key: String, id: String) -> bool:
	var stored: Array = ship_storage.get(station_key, []) if ship_storage.get(station_key, []) is Array else []
	return id in stored


func _active_station_key() -> String:
	if not current_station_key.is_empty():
		return current_station_key
	return _default_station_key(current_system)


func _default_station_key(system_id: String) -> String:
	var data := DB.system_data(system_id)
	var stations: Array = data.get("stations", []) if data.get("stations", []) is Array else []
	if not stations.is_empty():
		return "%s:%s" % [system_id, String(_as_dict(stations[0]).get("name", "Station"))]
	return system_id


func _as_dict(value) -> Dictionary:
	return value if value is Dictionary else {}


func _add_ship_to_storage(station_key: String, id: String) -> void:
	if station_key.is_empty() or id.is_empty() or id == current_ship or id not in owned_ships:
		return
	var stored: Array = ship_storage.get(station_key, []) if ship_storage.get(station_key, []) is Array else []
	if id not in stored:
		stored.append(id)
	ship_storage[station_key] = stored


func _remove_ship_from_storage(station_key: String, id: String) -> void:
	if not ship_storage.has(station_key):
		return
	var stored: Array = ship_storage[station_key]
	stored.erase(id)
	if stored.is_empty():
		ship_storage.erase(station_key)
	else:
		ship_storage[station_key] = stored


func _remove_ship_from_all_storage(id: String) -> void:
	for key in ship_storage.keys():
		_remove_ship_from_storage(String(key), id)


func _normalize_ship_storage() -> void:
	var normalized: Dictionary = {}
	for key in ship_storage.keys():
		var station_key := String(key)
		if DB.system_data(station_key.split(":")[0]).is_empty():
			continue
		var stored: Array = ship_storage[key] if ship_storage[key] is Array else []
		var clean: Array = []
		for sid in stored:
			var id := String(sid)
			if id in owned_ships and id != current_ship and id not in clean:
				clean.append(id)
		if not clean.is_empty():
			normalized[station_key] = clean
	ship_storage = normalized
	for id in owned_ships:
		var ship_id := String(id)
		if ship_id == current_ship:
			continue
		var found := false
		for key in ship_storage.keys():
			if ship_stored_at(String(key), ship_id):
				found = true
				break
		if not found:
			_add_ship_to_storage(_default_station_key(current_system), ship_id)


# ---------------------------------------------------------------- hull insurance

func insurance_premium(ship_id: String = "") -> int:
	var sid := ship_id if not ship_id.is_empty() else current_ship
	var value := int(DB.ship_data(sid).get("cost", 0))
	if value <= 0:
		return 0
	return maxi(25, int(round(float(value) * INSURANCE_PREMIUM_RATE)))


func insurance_payout(ship_id: String = "") -> int:
	var sid := ship_id if not ship_id.is_empty() else current_ship
	var value := int(DB.ship_data(sid).get("cost", 0))
	if value <= 0:
		return 0
	return int(round(float(value) * INSURANCE_PAYOUT_RATE))


func has_insurance(ship_id: String = "") -> bool:
	var sid := ship_id if not ship_id.is_empty() else current_ship
	return int(ship_insurance.get(sid, 0)) > 0


func buy_insurance(ship_id: String = "") -> bool:
	var sid := ship_id if not ship_id.is_empty() else current_ship
	if sid == "kestrel" or int(DB.ship_data(sid).get("cost", 0)) <= 0:
		toast.emit("The starter Kestrel is self-insured", Color("#ff6b6b"))
		return false
	if has_insurance(sid):
		toast.emit("A policy is already active for this hull", Color("#ff6b6b"))
		return false
	var premium := insurance_premium(sid)
	if credits < premium:
		toast.emit("Need %d cr for the insurance premium" % premium, Color("#ff6b6b"))
		return false
	credits -= premium
	ship_insurance[sid] = insurance_payout(sid)
	toast.emit("Hull insured  //  -%d cr  //  payout %d cr" % [premium, insurance_payout(sid)], Color("#6ee7a8"))
	_notify()
	return true


func _claim_insurance(ship_id: String) -> int:
	var payout := int(ship_insurance.get(ship_id, 0))
	if payout <= 0:
		return 0
	ship_insurance.erase(ship_id)
	credits += payout
	return payout


# ---------------------------------------------------------------- station storage

func _storage_for(system_id: String) -> Dictionary:
	if not station_storage.has(system_id):
		station_storage[system_id] = {}
	return station_storage[system_id]


func _storage_read(system_id: String) -> Dictionary:
	var store = station_storage.get(system_id, null)
	if store is Dictionary:
		return store
	return {}


# ---------------------------------------------------------------- station upgrades

func craft_speed_multiplier(system_id: String = "") -> float:
	return 1.0 + factory_upgrade_effect(system_id, "craft_speed")


func repair_cost_multiplier(system_id: String = "") -> float:
	return 0.5 if factory_upgrade_effect(system_id, "repair") > 0.0 else 1.0


# ---------------------------------------------------------------- factory floor

func factory_default_state() -> Dictionary:
	return {
		"cells": {},
		"buffers": {},
		"belts": {},
		"recipes": {},
		"progress": {},
		"jobs": {},
		"health": {},
		"ops": 0,
		"ops_60": 0,
		"ops_per_min": 0,
		"ops_60_timer": 0.0,
		"sold": 0,
		"shipped": 0,
		"port_clock": 0.0,
		"pull_cursor": 0,
		"split_cursor": 0,
		"cols": FACTORY_COLS,
		"rows": FACTORY_ROWS,
		"status": "EMPTY",
		"raid_timer": 180.0,
		"raid_wave": 0,
		"damaged": {},
		"raids_repelled": 0,
		"last_raid": "",
	}


func factory_for(system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	if not factory_state.has(system_id):
		factory_state[system_id] = factory_default_state()
	var st: Dictionary = factory_state[system_id]
	if not (st is Dictionary):
		st = factory_default_state()
		factory_state[system_id] = st
	for key in ["cells", "buffers", "belts", "recipes", "progress", "jobs", "damaged", "health"]:
		if not st.has(key) or not (st[key] is Dictionary):
			st[key] = {}
	for key in ["ops", "sold", "shipped", "raid_wave", "raids_repelled", "ops_60", "ops_per_min", "split_cursor"]:
		if not st.has(key):
			st[key] = 0
	for key in ["port_clock", "raid_timer", "ops_60_timer"]:
		if not st.has(key):
			st[key] = 0.0 if key != "raid_timer" else 180.0
	if not st.has("cols"):
		st["cols"] = FACTORY_COLS
	if not st.has("rows"):
		st["rows"] = FACTORY_ROWS
	if not st.has("status"):
		st["status"] = "EMPTY"
	if not st.has("last_raid"):
		st["last_raid"] = ""
	_factory_sync_cell_state(st)
	return st


func _factory_sync_cell_state(st: Dictionary) -> void:
	var cells: Dictionary = st["cells"]
	var buffers: Dictionary = st["buffers"]
	var belts: Dictionary = st["belts"]
	var legacy_buffer: Dictionary = {}
	if buffers.is_empty() and st.get("buffer", null) is Dictionary:
		legacy_buffer = st["buffer"]
	for key in cells.keys():
		var type := String(cells[key])
		if type == "conveyor":
			if not belts.has(key) or not (belts[key] is Dictionary):
				belts[key] = { "items": {}, "dir": 0 }
			var belt: Dictionary = belts[key]
			if not belt.has("items") or not (belt["items"] is Dictionary):
				belt["items"] = {}
			if not belt.has("dir"):
				belt["dir"] = 0
		else:
			if not buffers.has(key) or not (buffers[key] is Dictionary):
				buffers[key] = { "in": {}, "out": {} }
			var buf: Dictionary = buffers[key]
			if not buf.has("in") or not (buf["in"] is Dictionary):
				buf["in"] = {}
			if not buf.has("out") or not (buf["out"] is Dictionary):
				buf["out"] = {}
	for key in buffers.keys():
		if not cells.has(key) or String(cells[key]) == "conveyor":
			buffers.erase(key)
	for key in belts.keys():
		if not cells.has(key) or String(cells[key]) != "conveyor":
			belts.erase(key)
	for key in cells.keys():
		if not st["health"].has(key):
			st["health"][key] = 1.0
	for key in st["health"].keys():
		if not cells.has(key):
			st["health"].erase(key)
	# Backfill a pre-physical floor save: put the old shared buffer into the
	# first processor's input buffer so existing factories are not wiped.
	if not legacy_buffer.is_empty():
		for key in cells.keys():
			if String(DB.factory_module_data(String(cells[key])).get("category", "")) == "processor":
				var target: Dictionary = buffers.get(key, { "in": {}, "out": {} })
				var existing: Dictionary = target.get("in", {})
				for iid in legacy_buffer.keys():
					existing[iid] = int(existing.get(iid, 0)) + int(legacy_buffer[iid])
				target["in"] = existing
				buffers[key] = target
				st.erase("buffer")
				break


func factory_key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]


func factory_parse_key(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(int(parts[0]), int(parts[1]))


func factory_cells(system_id: String = "") -> Dictionary:
	var sid := system_id
	if sid.is_empty():
		sid = current_system
	var st = factory_state.get(sid, null)
	if not (st is Dictionary):
		return {}
	return st.get("cells", {})


func factory_has_delivery_point(system_id: String = "") -> bool:
	for type in factory_cells(system_id).values():
		if String(type) == "delivery_point":
			return true
	return false


func factory_starter_locked(system_id: String = "") -> bool:
	return not factory_has_delivery_point(system_id)


func factory_cols(system_id: String = "") -> int:
	return clampi(int(factory_for(system_id).get("cols", FACTORY_COLS)), FACTORY_COLS, FACTORY_MAX_COLS)


func factory_rows(system_id: String = "") -> int:
	return clampi(int(factory_for(system_id).get("rows", FACTORY_ROWS)), FACTORY_ROWS, FACTORY_MAX_ROWS)


func factory_module_at(system_id: String, x: int, y: int) -> String:
	return String(factory_cells(system_id).get(factory_key(x, y), ""))


func factory_belts(system_id: String = "") -> Dictionary:
	return factory_for(system_id)["belts"]


func factory_building_buffer(system_id: String, key: String) -> Dictionary:
	var st := factory_for(system_id)
	_factory_sync_cell_state(st)
	return st["buffers"].get(key, { "in": {}, "out": {} })


func factory_belt_state(system_id: String, key: String) -> Dictionary:
	var st := factory_for(system_id)
	_factory_sync_cell_state(st)
	return st["belts"].get(key, { "items": {}, "dir": 0 })


func factory_cell_health(system_id: String, key: String) -> float:
	return float(factory_for(system_id)["health"].get(key, 1.0))


func factory_can_place(system_id: String, x: int, y: int, module_id: String) -> String:
	if module_id.is_empty():
		return "No module selected"
	if DB.factory_module_data(module_id).is_empty():
		return "Unknown module"
	if x < 0 or y < 0 or x >= factory_cols(system_id) or y >= factory_rows(system_id):
		return "Outside the floor"
	if not factory_module_at(system_id, x, y).is_empty():
		return "Cell occupied"
	var data := DB.factory_module_data(module_id)
	if credits < int(data.get("cost", 0)):
		return "Not enough credits"
	if not has_crafting_items(data.get("materials", {})):
		return "Missing materials"
	return ""


func place_factory_module(system_id: String, x: int, y: int, module_id: String) -> bool:
	if system_id.is_empty():
		system_id = current_system
	var reason := factory_can_place(system_id, x, y, module_id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var data := DB.factory_module_data(module_id)
	credits -= int(data.get("cost", 0))
	for id in data.get("materials", {}):
		_consume_crafting_item(String(id), int(data["materials"][id]))
	var st := factory_for(system_id)
	var key := factory_key(x, y)
	st["cells"][key] = module_id
	st["progress"].erase(key)
	st["jobs"].erase(key)
	st["recipes"].erase(key)
	st["damaged"].erase(key)
	st["health"][key] = 1.0
	if String(data.get("category", "")) == "belt":
		st["belts"][key] = { "items": {}, "dir": 0 }
	else:
		st["buffers"][key] = { "in": {}, "out": {} }
	toast.emit("Built %s on the factory floor" % String(data.get("name", module_id)), Color("#4fd1ff"))
	_notify()
	return true


func remove_factory_module(system_id: String, x: int, y: int) -> bool:
	if system_id.is_empty():
		system_id = current_system
	var key := factory_key(x, y)
	var st := factory_for(system_id)
	var module_id := String(st["cells"].get(key, ""))
	if module_id.is_empty():
		return false
	var data := DB.factory_module_data(module_id)
	var refund := int(floor(float(data.get("cost", 0)) * 0.5))
	credits += refund
	st["cells"].erase(key)
	st["progress"].erase(key)
	st["jobs"].erase(key)
	st["recipes"].erase(key)
	st["damaged"].erase(key)
	st["health"].erase(key)
	st["buffers"].erase(key)
	st["belts"].erase(key)
	toast.emit("Dismantled %s  (+%d cr)" % [String(data.get("name", module_id)), refund], Color("#7f90a8"))
	_notify()
	return true


func rotate_factory_belt(system_id: String, x: int, y: int) -> bool:
	var st := factory_for(system_id)
	var key := factory_key(x, y)
	if String(st["cells"].get(key, "")) != "conveyor":
		return false
	var belt: Dictionary = st["belts"].get(key, { "items": {}, "dir": 0 })
	belt["dir"] = (int(belt.get("dir", 0)) + 1) % 4
	st["belts"][key] = belt
	toast.emit("Conveyor direction rotated", Color("#7f90a8"))
	_notify()
	return true


func factory_power_stats(system_id: String = "") -> Dictionary:
	var st := factory_for(system_id)
	var produced := 0.0
	var used := 0.0
	for key in st["cells"].keys():
		var health := float(st["health"].get(key, 1.0))
		if health <= 0.02:
			continue
		var data := DB.factory_module_data(String(st["cells"][key]))
		if String(data.get("category", "")) == "power":
			produced += float(data.get("power", 0.0)) * health
		else:
			used += float(data.get("power", 0.0)) * health
	var factor := 1.0
	if used > 0.0:
		factor = clampf(produced / used, 0.0, 1.0) * upkeep_penalty()
	return { "produced": produced, "used": used, "factor": factor }


func factory_defense(system_id: String = "") -> float:
	var st := factory_for(system_id)
	var factor := float(factory_power_stats(system_id).get("factor", 0.0))
	var total := 0.0
	for key in st["cells"].keys():
		var health := float(st["health"].get(key, 1.0))
		if health <= 0.02:
			continue
		var data := DB.factory_module_data(String(st["cells"][key]))
		if String(data.get("category", "")) == "defense":
			total += float(data.get("defense", 0.0)) * health
	return total * factor + float(outpost_level(system_id)) * 1.5 + factory_upgrade_effect(system_id, "defense") * 40.0


func base_defense(system_id: String = "") -> float:
	return factory_defense(system_id)


func factory_storage_bonus(system_id: String = "") -> int:
	var st := factory_for(system_id)
	var total := 0
	for key in st["cells"].keys():
		var health := float(st["health"].get(key, 1.0))
		var data := DB.factory_module_data(String(st["cells"][key]))
		total += int(float(data.get("storage", 0)) * clampf(health, 0.0, 1.0))
	return total


func factory_upgrade_effect(system_id: String, effect: String) -> float:
	var st := factory_for(system_id)
	var total := 0.0
	for key in st["cells"].keys():
		var health := float(st["health"].get(key, 1.0))
		var data := DB.factory_module_data(String(st["cells"][key]))
		var effects: Dictionary = data.get("effects", {})
		total += float(effects.get(effect, 0.0)) * clampf(health, 0.0, 1.0)
	return total


func factory_damaged_count(system_id: String = "") -> int:
	var total := 0
	for health in factory_for(system_id)["health"].values():
		if float(health) < 0.999:
			total += 1
	return total


func factory_repair_cost(system_id: String = "") -> int:
	var cost := 0.0
	for health in factory_for(system_id)["health"].values():
		cost += maxf(0.0, 1.0 - float(health)) * 280.0
	return int(ceil(cost))


func repair_factory_damage(system_id: String = "") -> bool:
	if system_id.is_empty():
		system_id = current_system
	var count := factory_damaged_count(system_id)
	if count <= 0:
		return false
	var cost := factory_repair_cost(system_id)
	if credits < cost:
		toast.emit("Not enough credits for factory repairs", Color("#ff6b6b"))
		return false
	credits -= cost
	var st := factory_for(system_id)
	st["damaged"].clear()
	for key in st["health"].keys():
		st["health"][key] = 1.0
	toast.emit("Repaired %d factory modules  (-%d cr)" % [count, cost], Color("#6ee7a8"))
	_notify()
	return true


func factory_buffer_items(system_id: String = "") -> Dictionary:
	var st := factory_for(system_id)
	var total: Dictionary = {}
	for key in st["buffers"].keys():
		var buf: Dictionary = st["buffers"][key]
		for side in ["in", "out"]:
			var items: Dictionary = buf.get(side, {})
			for id in items.keys():
				total[id] = int(total.get(id, 0)) + int(items[id])
	for key in st["belts"].keys():
		var items: Dictionary = st["belts"][key].get("items", {})
		for id in items.keys():
			total[id] = int(total.get(id, 0)) + int(items[id])
	return total


func factory_buffer_total(system_id: String = "") -> int:
	var total := 0
	for count in factory_buffer_items(system_id).values():
		total += int(count)
	return total


func factory_summary(system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	var st := factory_for(system_id)
	var power := factory_power_stats(system_id)
	var modules := 0
	var processors := 0
	var ports := 0
	var inputs := 0
	var outputs := 0
	var belts := 0
	for type in st["cells"].values():
		var data := DB.factory_module_data(String(type))
		var category := String(data.get("category", ""))
		if category == "belt":
			belts += 1
			continue
		modules += 1
		if category == "processor":
			processors += 1
		elif category == "port":
			ports += 1
			if String(data.get("mode", "")) in ["input", "delivery"]:
				inputs += 1
			else:
				outputs += 1
	var status := "EMPTY"
	if not st["cells"].is_empty():
		status = "IDLE"
		if factory_damaged_count(system_id) > 0:
			status = "RAID DAMAGE"
		elif processors > 0 and float(power["used"]) > float(power["produced"]):
			status = "POWER SHORTAGE"
		elif processors > 0 and (inputs == 0 or outputs == 0):
			status = "PORTS MISSING"
		elif int(st.get("ops", 0)) > 0:
			status = "RUNNING"
	var health_total := 0.0
	var health_count := 0
	for hv in st["health"].values():
		health_total += float(hv)
		health_count += 1
	return {
		"modules": modules,
		"processors": processors,
		"ports": ports,
		"inputs": inputs,
		"outputs": outputs,
		"belts": belts,
		"defense": factory_defense(system_id),
		"storage": factory_storage_bonus(system_id),
		"power_produced": float(power["produced"]),
		"power_used": float(power["used"]),
		"power_factor": float(power["factor"]),
		"ops": int(st.get("ops", 0)),
		"ops_per_min": int(st.get("ops_per_min", 0)),
		"health": (health_total / float(maxi(1, health_count))) * 100.0,
		"sold": int(st.get("sold", 0)),
		"shipped": int(st.get("shipped", 0)),
		"buffer": factory_buffer_items(system_id),
		"status": status,
		"cols": factory_cols(system_id),
		"rows": factory_rows(system_id),
		"damaged": factory_damaged_count(system_id),
		"repair_cost": factory_repair_cost(system_id),
		"raid_timer": float(st.get("raid_timer", 0.0)),
		"raid_wave": int(st.get("raid_wave", 0)),
		"raids_repelled": int(st.get("raids_repelled", 0)),
		"last_raid": String(st.get("last_raid", "")),
	}


func factory_module_total_all() -> int:
	var total := 0
	for sid in factory_state.keys():
		var st: Dictionary = factory_state[sid]
		var cells: Dictionary = st.get("cells", {})
		total += cells.size()
	return total


func hub_factory_preview(system_id: String = "") -> Dictionary:
	# A deterministic, non-simulated example floor shown at communal hubs.
	# It is never written to factory_state, never charged upkeep and never saved.
	if system_id.is_empty():
		system_id = current_system
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var cells: Dictionary = {
		"1,1": "generator",
		"1,4": "generator",
		"3,1": "delivery_point",
		"3,3": "ore_input",
		"4,3": "conveyor",
		"5,3": "refinery",
		"6,3": "conveyor",
		"7,3": "fabricator",
		"8,3": "conveyor",
		"9,3": "market_output",
		"2,5": "repair_crew",
		"5,5": "storage",
		"7,5": "turret",
		"9,5": "shield",
		"11,3": "trade_uplink",
		"11,5": "storage_bay",
	}
	var belts: Dictionary = {}
	for key in ["4,3", "6,3", "8,3"]:
		belts[key] = { "dir": 0, "items": { "hematite": 2, "coal": 1 } if key == "4,3" else { "iron": 2 } }
	var health: Dictionary = {}
	for key in cells.keys():
		health[key] = 1.0
	var buffers: Dictionary = {
		"3,1": { "in": {}, "out": { "hematite": 8, "coal": 6 } },
		"3,3": { "in": {}, "out": { "coal": 4, "hematite": 4 } },
		"5,3": { "in": { "hematite": 6, "coal": 3 }, "out": { "iron": 4 } },
		"7,3": { "in": { "iron": 4, "coal": 2 }, "out": { "steel": 2 } },
		"9,3": { "in": { "steel": 2 }, "out": {} },
	}
	return {
		"name": "NPC FABRICATION HALL  //  EXAMPLE LAYOUT",
		"system_id": system_id,
		"tier": tier,
		"cols": 16,
		"rows": 9,
		"cells": cells,
		"belts": belts,
		"health": health,
		"damaged": {},
		"buffers": buffers,
		"jobs": { "5,3": "iron", "7,3": "steel" },
		"progress": { "5,3": 0.62, "7,3": 0.28 },
	}


func factory_module_snapshot(system_id: String = "") -> Array:
	if system_id.is_empty():
		system_id = current_system
	var st := factory_for(system_id)
	var cells: Dictionary = st["cells"]
	var out: Array = []
	for key in cells.keys():
		var type := String(cells[key])
		var data := DB.factory_module_data(type)
		var pos := factory_parse_key(String(key))
		var entry := {
			"key": String(key),
			"x": pos.x,
			"y": pos.y,
			"type": type,
			"name": String(data.get("name", type)),
			"category": String(data.get("category", "")),
			"mode": String(data.get("mode", "")),
			"power": float(data.get("power", 0)),
			"health": factory_cell_health(system_id, String(key)),
		}
		if String(data.get("category", "")) == "processor":
			var recipe := DB.recipe_by_id(factory_recipe_at(system_id, pos.x, pos.y))
			if recipe.is_empty():
				recipe = _factory_pick_recipe(String(data.get("mode", "refine")), factory_building_buffer(system_id, String(key)).get("in", {}))
			entry["recipe"] = String(recipe.get("id", ""))
			entry["recipe_name"] = String(recipe.get("name", "AUTO"))
			entry["recipe_time"] = recipe_time(recipe) if not recipe.is_empty() else 0.0
			entry["inputs"] = recipe.get("inputs", {})
			entry["outputs"] = recipe.get("outputs", {})
			entry["buffer"] = factory_building_buffer(system_id, String(key))
		out.append(entry)
	return out


func factory_production_stats(system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	var factor := float(factory_power_stats(system_id).get("factor", 0.0))
	var output_items: Dictionary = {}
	var recipes: Array = []
	var cells: Dictionary = factory_cells(system_id)
	for key in cells.keys():
		var data := DB.factory_module_data(String(cells[key]))
		if String(data.get("category", "")) != "processor":
			continue
		var pos := factory_parse_key(String(key))
		var recipe := DB.recipe_by_id(factory_recipe_at(system_id, pos.x, pos.y))
		if recipe.is_empty():
			recipe = _factory_pick_recipe(String(data.get("mode", "refine")), factory_building_buffer(system_id, String(key)).get("in", {}))
		if recipe.is_empty():
			continue
		var health := factory_cell_health(system_id, String(key))
		var duration := maxf(1.0, recipe_time(recipe))
		var rate := 60.0 / duration * factor * health
		for item_id in recipe.get("outputs", {}):
			var iid := String(item_id)
			var per_min := float(recipe["outputs"][iid]) * rate
			output_items[iid] = float(output_items.get(iid, 0.0)) + per_min
		recipes.append({
			"module": String(key),
			"recipe": String(recipe.get("id", "")),
			"name": String(recipe.get("name", "")),
			"runs_per_min": rate,
			"inputs": recipe.get("inputs", {}),
			"outputs": recipe.get("outputs", {}),
		})
	var items: Array = []
	for iid in output_items.keys():
		items.append({"id": String(iid), "name": DB.item_name(String(iid)), "per_min": snappedf(float(output_items[iid]), 0.01)})
	items.sort_custom(func(a, b): return float(b["per_min"]) > float(a["per_min"]))
	return {"items": items, "recipes": recipes, "power_factor": factor}


func factory_snapshot() -> Dictionary:
	var systems: Array = []
	for sid in DB.system_ids_sorted():
		var system_id := String(sid)
		var data := DB.system_data(system_id)
		var has_factory := not factory_cells(system_id).is_empty()
		var outposts := outpost_count(system_id)
		var sites: Dictionary = platform_state.get(system_id, {})
		if not has_factory and outposts <= 0 and sites.is_empty() and not can_own_system(system_id):
			continue
		var platforms: Array = []
		for site_id in sites.keys():
			var pst: Dictionary = sites[site_id]
			platforms.append({
				"id": String(site_id),
				"name": String(pst.get("name", site_id)),
				"ore": String(pst.get("ore", "")),
				"secondary": String(pst.get("secondary", "")),
				"deployed": bool(pst.get("deployed", false)),
				"claimed": is_asteroid_claimed(system_id, String(site_id)),
				"reserve": int(pst.get("reserve", 0)),
				"delivered": int(pst.get("delivered", 0)),
				"yield": int(pst.get("yield", 0)),
				"cycle": float(pst.get("cycle", 0.0)),
				"claim_cost": asteroid_claim_cost(system_id, String(site_id)),
			})
		systems.append({
			"id": system_id,
			"name": String(data.get("name", system_id)),
			"tier": int(data.get("tier", 0)),
			"risk": system_risk(system_id),
			"generated": bool(data.get("generated", false)),
			"claimable": can_own_system(system_id),
			"outposts": outposts,
			"outpost_limit": OUTPOST_LIMIT_PER_SYSTEM,
			"outpost_level": outpost_level(system_id),
			"claims": claim_count(system_id),
			"factory": factory_summary(system_id),
			"modules": factory_module_snapshot(system_id),
			"production": factory_production_stats(system_id),
			"platforms": platforms,
		})
	return {
		"game": "Orebound",
		"generated_at": Time.get_datetime_string_from_system(true),
		"galaxy_seed": galaxy_seed,
		"current_system": current_system,
		"systems": systems,
	}


func factory_recipes_for(system_id: String, x: int, y: int) -> Array:
	var type := factory_module_at(system_id, x, y)
	var data := DB.factory_module_data(type)
	if String(data.get("category", "")) != "processor":
		return []
	var mode := String(data.get("mode", "refine"))
	var out: Array = []
	for recipe in DB.recipes_in(mode):
		if recipe_unlocked(recipe):
			out.append(recipe)
	return out


func factory_recipe_at(system_id: String, x: int, y: int) -> String:
	return String(factory_for(system_id)["recipes"].get(factory_key(x, y), ""))


func set_factory_recipe(system_id: String, x: int, y: int, recipe_id: String) -> bool:
	var type := factory_module_at(system_id, x, y)
	var data := DB.factory_module_data(type)
	if String(data.get("category", "")) != "processor":
		return false
	var st := factory_for(system_id)
	var key := factory_key(x, y)
	var recipe_name := "AUTO"
	if recipe_id.is_empty() or recipe_id == "auto":
		st["recipes"].erase(key)
	else:
		var recipe := DB.recipe_by_id(recipe_id)
		if recipe.is_empty() or String(recipe.get("category", "")) != String(data.get("mode", "refine")):
			return false
		if not recipe_unlocked(recipe):
			return false
		st["recipes"][key] = recipe_id
		recipe_name = String(recipe.get("name", recipe_id))
	st["progress"].erase(key)
	st["jobs"].erase(key)
	toast.emit("Machine recipe set to %s" % recipe_name, Color("#4fd1ff"))
	_notify()
	return true


func factory_expansion_materials(system_id: String = "") -> Dictionary:
	var level := int((factory_cols(system_id) - FACTORY_COLS) / 4)
	return { "steel": 8 + level * 4, "glass": 2 + level }


func factory_expansion_cost(system_id: String = "") -> int:
	var level := int((factory_cols(system_id) - FACTORY_COLS) / 4)
	return 2400 + level * 1800


func factory_expansion_reason(system_id: String = "") -> String:
	if factory_cols(system_id) >= FACTORY_MAX_COLS and factory_rows(system_id) >= FACTORY_MAX_ROWS:
		return "Maximum floor size"
	if credits < factory_expansion_cost(system_id):
		return "Not enough credits"
	if not has_crafting_items(factory_expansion_materials(system_id)):
		return "Missing materials"
	return ""


func expand_factory(system_id: String = "") -> bool:
	if system_id.is_empty():
		system_id = current_system
	var reason := factory_expansion_reason(system_id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var st := factory_for(system_id)
	credits -= factory_expansion_cost(system_id)
	for id in factory_expansion_materials(system_id):
		_consume_crafting_item(String(id), int(factory_expansion_materials(system_id)[id]))
	st["cols"] = mini(FACTORY_MAX_COLS, int(st.get("cols", FACTORY_COLS)) + 4)
	st["rows"] = mini(FACTORY_MAX_ROWS, int(st.get("rows", FACTORY_ROWS)) + 2)
	toast.emit("Factory floor expanded to %d x %d" % [int(st["cols"]), int(st["rows"])], Color("#6ee7a8"))
	_notify()
	return true


func _factory_buf_total(buf: Dictionary) -> int:
	var total := 0
	for count in buf.values():
		total += int(count)
	return total


func _factory_buf_has(buf: Dictionary, inputs: Dictionary, allow_coke: bool = true) -> bool:
	for id in inputs:
		var need := int(inputs[id])
		if String(id) == "coal" and allow_coke:
			var equivalent := int(buf.get("coal", 0)) \
				+ int(floor(float(int(buf.get("coke", 0))) * 10.0 / 3.0))
			if equivalent < need:
				return false
			continue
		if int(buf.get(String(id), 0)) < need:
			return false
	return true


func _factory_buf_take(buf: Dictionary, id: String, amount: int, allow_coke: bool = false) -> void:
	if id == "coal" and allow_coke:
		var coal_used := mini(int(buf.get("coal", 0)), amount)
		_factory_buf_take_raw(buf, "coal", coal_used)
		var remaining := amount - coal_used
		if remaining > 0:
			_factory_buf_take_raw(buf, "coke", int(ceil(float(remaining) * 0.3)))
		return
	_factory_buf_take_raw(buf, id, amount)


func _factory_buf_take_raw(buf: Dictionary, id: String, amount: int) -> void:
	var left := int(buf.get(id, 0)) - amount
	if left <= 0:
		buf.erase(id)
	else:
		buf[id] = left


func _factory_buf_add(buf: Dictionary, id: String, amount: int, cap: int) -> int:
	var room := cap - _factory_buf_total(buf)
	var add := mini(amount, room)
	if add > 0:
		buf[id] = int(buf.get(id, 0)) + add
	return add


func _factory_take_storage(system_id: String, id: String, amount: int) -> int:
	var store := _storage_for(system_id)
	var have := int(store.get(id, 0))
	var taken := mini(have, amount)
	if taken <= 0:
		return 0
	var left := have - taken
	if left <= 0:
		store.erase(id)
	else:
		store[id] = left
	return taken


func _factory_store_output(system_id: String, id: String, amount: int) -> int:
	var volume := maxi(1, DB.item_volume(id))
	var room := int(floor(float(storage_free(system_id)) / float(volume)))
	var put := mini(amount, room)
	if put > 0:
		var store := _storage_for(system_id)
		store[id] = int(store.get(id, 0)) + put
	return put


func _factory_input_item(id: String) -> bool:
	var cat := DB.item_category(id)
	return cat == "ore" or cat == "chemical"


func _factory_output_item(id: String) -> bool:
	var cat := DB.item_category(id)
	return cat == "refined" or cat == "component" or cat == "commodity"


func _factory_pick_recipe(mode: String, buffer: Dictionary) -> Dictionary:
	for recipe in DB.recipes_in(mode):
		if not recipe_unlocked(recipe):
			continue
		if _factory_buf_has(buffer, recipe.get("inputs", {}), _recipe_allows_coke(recipe)):
			return recipe
	return {}


func _factory_pull_one(system_id: String, st: Dictionary, key: String) -> bool:
	var buf: Dictionary = st["buffers"].get(key, { "in": {}, "out": {} })
	var out: Dictionary = buf.get("out", {})
	if _factory_buf_total(out) >= FACTORY_BUILDING_CAP:
		return false
	var store: Dictionary = station_storage.get(system_id, {})
	var candidates: Array = []
	for id in store.keys():
		var iid := String(id)
		if not _factory_input_item(iid):
			continue
		if int(store[id]) > 0:
			candidates.append(iid)
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(a, b): return String(a) < String(b))
	var cursor := int(st.get("pull_cursor_" + key, 0)) % candidates.size()
	var pick := String(candidates[cursor])
	st["pull_cursor_" + key] = cursor + 1
	if _factory_take_storage(system_id, pick, 1) > 0:
		_factory_buf_add(out, pick, 1, FACTORY_BUILDING_CAP)
		return true
	return false


func _factory_dir_offset(dir: int) -> Vector2i:
	match dir % 4:
		0:
			return Vector2i(1, 0)
		1:
			return Vector2i(0, 1)
		2:
			return Vector2i(-1, 0)
		_:
			return Vector2i(0, -1)


func _factory_belt_target(st: Dictionary, key: String) -> String:
	var cells: Dictionary = st["cells"]
	var belt: Dictionary = st["belts"].get(key, { "dir": 0 })
	var pos := factory_parse_key(key)
	var primary := factory_key(pos.x + _factory_dir_offset(int(belt.get("dir", 0))).x,
		pos.y + _factory_dir_offset(int(belt.get("dir", 0))).y)
	if cells.has(primary):
		return primary
	for offset in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var nkey := factory_key(pos.x + offset.x, pos.y + offset.y)
		if cells.has(nkey):
			return nkey
	return ""


func _factory_deliver(st: Dictionary, target: String, id: String, amount: int) -> int:
	var cells: Dictionary = st["cells"]
	if not cells.has(target):
		return 0
	if String(cells[target]) == "conveyor":
		var belt: Dictionary = st["belts"].get(target, { "items": {}, "dir": 0 })
		var items: Dictionary = belt.get("items", {})
		var add := _factory_buf_add(items, id, amount, FACTORY_BELT_CAP)
		belt["items"] = items
		st["belts"][target] = belt
		return add
	var buf: Dictionary = st["buffers"].get(target, { "in": {}, "out": {} })
	var inp: Dictionary = buf.get("in", {})
	var add := _factory_buf_add(inp, id, amount, FACTORY_BUILDING_CAP)
	buf["in"] = inp
	st["buffers"][target] = buf
	return add


func _factory_adjacent(st: Dictionary, key: String) -> Array:
	var cells: Dictionary = st["cells"]
	var pos := factory_parse_key(key)
	var out: Array = []
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nkey := factory_key(pos.x + offset.x, pos.y + offset.y)
		if cells.has(nkey):
			out.append(nkey)
	return out


func _factory_target_weight(data: Dictionary, prefer: String) -> int:
	var category := String(data.get("category", ""))
	var mode := String(data.get("mode", ""))
	if prefer == "processor":
		if category == "processor":
			return 3
		return 1 if category == "belt" else 0
	if prefer == "output_port":
		if category == "belt":
			return 3
		if category == "port" and mode != "input":
			return 2
		return 0
	return 1 if category == "belt" else 0


func _factory_push_one(st: Dictionary, key: String, prefer: String) -> bool:
	var cells: Dictionary = st["cells"]
	var buf: Dictionary = st["buffers"].get(key, { "in": {}, "out": {} })
	var out: Dictionary = buf.get("out", {})
	if out.is_empty():
		return false
	for id in out.keys():
		var iid := String(id)
		if int(out[iid]) <= 0:
			continue
		var targets: Array = _factory_adjacent(st, key)
		targets.sort_custom(func(a, b):
			var wa := _factory_target_weight(DB.factory_module_data(String(cells[a])), prefer)
			var wb := _factory_target_weight(DB.factory_module_data(String(cells[b])), prefer)
			return wa > wb
		)
		for target in targets:
			if _factory_deliver(st, String(target), iid, 1) > 0:
				_factory_buf_take(out, iid, 1)
				buf["out"] = out
				st["buffers"][key] = buf
				return true
	return false


func _factory_push_outputs(st: Dictionary) -> bool:
	var changed := false
	for key in st["cells"].keys():
		if float(st["health"].get(key, 1.0)) <= 0.02:
			continue
		var data := DB.factory_module_data(String(st["cells"][key]))
		var category := String(data.get("category", ""))
		var mode := String(data.get("mode", ""))
		var prefer := "processor" if mode in ["input", "delivery"] else "output_port"
		if category == "processor" or (category == "port" and mode in ["input", "delivery"]):
			if _factory_push_one(st, key, prefer):
				changed = true
	return changed


func _factory_move_belts(st: Dictionary) -> bool:
	var changed := false
	for key in st["belts"].keys():
		var belt: Dictionary = st["belts"][key]
		var items: Dictionary = belt.get("items", {})
		if items.is_empty():
			continue
		var type := String(st["cells"].get(key, ""))
		var data := DB.factory_module_data(type)
		var targets: Array = []
		if bool(data.get("split", false)):
			targets = _factory_adjacent(st, key)
		else:
			var target := _factory_belt_target(st, key)
			if not target.is_empty():
				targets = [target]
		if targets.is_empty():
			continue
		var cursor := int(st.get("split_cursor", 0))
		for offset in range(targets.size()):
			var target: String = String(targets[(cursor + offset) % targets.size()])
			var moved := false
			for id in items.keys():
				var iid := String(id)
				if int(items[iid]) <= 0:
					continue
				if _factory_deliver(st, target, iid, 1) > 0:
					_factory_buf_take(items, iid, 1)
					belt["items"] = items
					st["belts"][key] = belt
					st["split_cursor"] = (cursor + offset + 1) % maxi(1, targets.size())
					changed = true
					moved = true
					break
			if moved:
				break
	return changed


func _factory_sell_port(system_id: String, st: Dictionary, buf: Dictionary) -> bool:
	var items: Dictionary = buf.get("in", {})
	var changed := false
	for id in items.keys():
		var iid := String(id)
		if not _factory_output_item(iid):
			continue
		var count := int(items[iid])
		if count <= 0:
			continue
		var price := sell_price(iid, count, system_id)
		_factory_buf_take(items, iid, count)
		credits += price
		credits_earned += price
		sales_credits += price
		st["sold"] = int(st.get("sold", 0)) + price
		_economy._market_stock_add(system_id, iid, count)
		record_market_action(system_id, iid, count, false, "factory")
		changed = true
	buf["in"] = items
	return changed


func _factory_store_port(system_id: String, st: Dictionary, buf: Dictionary) -> bool:
	var items: Dictionary = buf.get("in", {})
	var changed := false
	for id in items.keys():
		var iid := String(id)
		if not _factory_output_item(iid):
			continue
		var count := int(items[iid])
		var put := _factory_store_output(system_id, iid, count)
		if put > 0:
			_factory_buf_take(items, iid, put)
			changed = true
	buf["in"] = items
	return changed


func _factory_ship_port(system_id: String, st: Dictionary, buf: Dictionary) -> bool:
	var destinations: Array = []
	for sid in discovered_systems:
		if String(sid) != system_id:
			destinations.append(String(sid))
	destinations.sort_custom(func(a, b): return storage_free(a) > storage_free(b))
	if destinations.is_empty():
		return _factory_store_port(system_id, st, buf)
	var items: Dictionary = buf.get("in", {})
	var changed := false
	for id in items.keys():
		var iid := String(id)
		if not _factory_output_item(iid):
			continue
		var count := int(items[iid])
		if count <= 0:
			continue
		var dest: String = destinations[0]
		var volume := maxi(1, DB.item_volume(iid))
		var room := int(floor(float(storage_free(dest)) / float(volume)))
		var moved := mini(count, room)
		if moved <= 0:
			continue
		var dest_store := _storage_for(dest)
		dest_store[iid] = int(dest_store.get(iid, 0)) + moved
		_factory_buf_take(items, iid, moved)
		st["shipped"] = int(st.get("shipped", 0)) + moved
		shipment_dispatched.emit(system_id, iid, moved, dest)
		changed = true
	buf["in"] = items
	return changed


func _factory_port_tick(system_id: String, st: Dictionary, cells: Dictionary) -> bool:
	if float(factory_power_stats(system_id).get("factor", 0.0)) <= 0.0:
		return false
	var changed := false
	for key in cells.keys():
		if float(st["health"].get(key, 1.0)) <= 0.02:
			continue
		var data := DB.factory_module_data(String(cells[key]))
		if String(data.get("category", "")) != "port":
			continue
		var mode := String(data.get("mode", ""))
		if mode in ["input", "delivery"]:
			if _factory_pull_one(system_id, st, key):
				changed = true
	changed = _factory_push_outputs(st) or changed
	changed = _factory_move_belts(st) or changed
	for key in cells.keys():
		if float(st["health"].get(key, 1.0)) <= 0.02:
			continue
		var data := DB.factory_module_data(String(cells[key]))
		var mode := String(data.get("mode", ""))
		if String(data.get("category", "")) != "port" or mode in ["input", "delivery"]:
			continue
		var buf: Dictionary = st["buffers"].get(key, { "in": {}, "out": {} })
		match mode:
			"market":
				changed = _factory_sell_port(system_id, st, buf) or changed
			"ship":
				changed = _factory_ship_port(system_id, st, buf) or changed
			_:
				changed = _factory_store_port(system_id, st, buf) or changed
		st["buffers"][key] = buf
	return changed


func _factory_process(system_id: String, st: Dictionary, cells: Dictionary, delta: float) -> bool:
	var power := factory_power_stats(system_id)
	var factor := float(power["factor"])
	if factor <= 0.0:
		return false
	var speed := factor * (1.0 + factory_upgrade_effect(system_id, "craft_speed"))
	var changed := false
	for key in cells.keys():
		var health := float(st["health"].get(key, 1.0))
		if health <= 0.02:
			continue
		var data := DB.factory_module_data(String(cells[key]))
		if String(data.get("category", "")) != "processor":
			continue
		var buf: Dictionary = st["buffers"].get(key, { "in": {}, "out": {} })
		var inp: Dictionary = buf.get("in", {})
		var out: Dictionary = buf.get("out", {})
		if _factory_buf_total(out) >= FACTORY_BUILDING_CAP:
			continue
		var recipe: Dictionary = {}
		var manual := String(st["recipes"].get(key, ""))
		if not manual.is_empty():
			recipe = DB.recipe_by_id(manual)
		if recipe.is_empty():
			recipe = _factory_pick_recipe(String(data.get("mode", "refine")), inp)
		if recipe.is_empty():
			st["jobs"].erase(key)
			continue
		if not _factory_buf_has(inp, recipe.get("inputs", {}), _recipe_allows_coke(recipe)):
			st["jobs"].erase(key)
			continue
		st["jobs"][key] = String(recipe.get("id", ""))
		var duration := maxf(1.0, recipe_time(recipe))
		var progress := float(st["progress"].get(key, 0.0)) + delta * speed * health
		if progress >= duration:
			var out_amount := 0
			for id in recipe.get("outputs", {}):
				out_amount += int(recipe["outputs"][id])
			if _factory_buf_total(out) + out_amount > FACTORY_BUILDING_CAP:
				progress = duration
				st["progress"][key] = progress
				continue
			for id in recipe.get("inputs", {}):
				_factory_buf_take(inp, String(id), int(recipe["inputs"][id]), _recipe_allows_coke(recipe))
			for id in recipe.get("outputs", {}):
				_factory_buf_add(out, String(id), int(recipe["outputs"][id]), FACTORY_BUILDING_CAP)
			buf["in"] = inp
			buf["out"] = out
			st["buffers"][key] = buf
			st["ops"] = int(st.get("ops", 0)) + 1
			st["ops_60"] = int(st.get("ops_60", 0)) + 1
			st["jobs"].erase(key)
			progress = 0.0
			changed = true
		st["progress"][key] = progress
	return changed


func _factory_trigger_raid(system_id: String, st: Dictionary) -> bool:
	st["raid_timer"] = randf_range(FACTORY_RAID_MIN, FACTORY_RAID_MAX)
	var defense := factory_defense(system_id)
	var threat := 18.0 + float(st.get("raid_wave", 0)) * 8.0 + randf_range(0.0, 12.0)
	threat += maxf(0.0, -float(faction_rep(DB.system_faction(system_id)))) * 0.15
	if defense >= threat:
		st["raid_wave"] = maxi(0, int(st.get("raid_wave", 0)) - 1)
		st["raids_repelled"] = int(st.get("raids_repelled", 0)) + 1
		st["last_raid"] = "Repelled a raid (defense %.0f vs threat %.0f)" % [defense, threat]
		if system_id == current_system:
			toast.emit("FACTORY DEFENSE REPELLED A RAID", Color("#6ee7a8"))
		return true
	var candidates: Array = []
	for key in st["cells"].keys():
		if float(st["health"].get(key, 1.0)) <= 0.02:
			continue
		if String(DB.factory_module_data(String(st["cells"][key])).get("category", "")) == "belt":
			continue
		candidates.append(key)
	var damage := clampi(1 + int((threat - defense) / 10.0), 1, 4)
	var damaged := 0
	for i in range(mini(damage, candidates.size())):
		var pick := String(candidates[randi() % candidates.size()])
		candidates.erase(pick)
		var health := float(st["health"].get(pick, 1.0))
		var next := maxf(0.05, health - randf_range(0.22, 0.55))
		st["health"][pick] = next
		if next <= 0.05:
			st["damaged"][pick] = true
		st["buffers"].erase(pick)
		st["progress"].erase(pick)
		st["jobs"].erase(pick)
		damaged += 1
	st["raid_wave"] = int(st.get("raid_wave", 0)) + 1
	st["last_raid"] = "Raiders damaged %d modules (wave %d)" % [damaged, int(st["raid_wave"])]
	if system_id == current_system:
		toast.emit("FACTORY RAID  //  %d MODULES DAMAGED" % damaged, Color("#ff6b6b"))
	factory_raid_alert.emit(system_id, maxi(1, damaged))
	return true


func _tick_factory_system(system_id: String, delta: float) -> bool:
	var st := factory_for(system_id)
	var cells: Dictionary = st["cells"]
	if cells.is_empty():
		st["status"] = "EMPTY"
		return false
	var changed := _factory_process(system_id, st, cells, delta)
	st["port_clock"] = float(st.get("port_clock", 0.0)) + delta
	var steps := int(st["port_clock"])
	if steps > 0:
		st["port_clock"] = float(st["port_clock"]) - float(steps)
		for i in range(mini(steps, 5)):
			if _factory_port_tick(system_id, st, cells):
				changed = true
	var has_machine := false
	for type in cells.values():
		if String(DB.factory_module_data(String(type)).get("category", "")) != "belt":
			has_machine = true
			break
	if has_machine:
		st["raid_timer"] = float(st.get("raid_timer", 180.0)) - delta
		if float(st["raid_timer"]) <= 0.0:
			changed = _factory_trigger_raid(system_id, st) or changed
	# Repair crews slowly restore damaged modules while powered.
	var repair_rate := 0.0
	for key in cells.keys():
		var rdata := DB.factory_module_data(String(cells[key]))
		if float(rdata.get("auto_repair", 0.0)) > 0.0:
			repair_rate += float(rdata["auto_repair"]) * float(st["health"].get(key, 1.0))
	if repair_rate > 0.0:
		repair_rate *= float(factory_power_stats(system_id).get("factor", 0.0))
		for key in st["health"].keys():
			var hv := float(st["health"][key])
			if hv < 1.0:
				hv = minf(1.0, hv + repair_rate * delta)
				st["health"][key] = hv
				if hv >= 0.999:
					st["damaged"].erase(key)
				changed = true
	# Throughput window.
	st["ops_60_timer"] = float(st.get("ops_60_timer", 0.0)) + delta
	if float(st["ops_60_timer"]) >= 60.0:
		st["ops_60_timer"] = 0.0
		st["ops_per_min"] = int(st.get("ops_60", 0))
		st["ops_60"] = 0
	if factory_damaged_count(system_id) > 0:
		st["status"] = "RAID DAMAGE"
	elif factory_power_stats(system_id).get("used", 0.0) > factory_power_stats(system_id).get("produced", 0.0):
		st["status"] = "POWER SHORTAGE"
	elif int(st.get("ops", 0)) > 0:
		st["status"] = "RUNNING"
	else:
		st["status"] = "IDLE"
	return changed


func _tick_factory(delta: float) -> void:
	if factory_state.is_empty():
		return
	var changed := false
	for sid in factory_state.keys():
		if _tick_factory_system(String(sid), delta):
			changed = true
	_factory_report += delta
	if changed and _factory_report >= 10.0:
		_factory_report = 0.0
		_notify()


func tick_factory(delta: float) -> void:
	_tick_factory(delta)


# ---------------------------------------------------------------- modular loadout

func module_equipped_count(module_id: String) -> int:
	return _outfitting.module_equipped_count(module_id)


func stored_module_count(module_id: String) -> int:
	return _outfitting.stored_module_count(module_id)


func slot_capacity(slot: String) -> int:
	return _outfitting.slot_capacity(slot)


func slot_used(slot: String) -> int:
	return _outfitting.slot_used(slot)


func module_requirements_met(module_id: String) -> bool:
	return _outfitting.module_requirements_met(module_id)


func can_acquire_module(module_id: String) -> bool:
	return _outfitting.can_acquire_module(module_id)


func acquire_module(module_id: String) -> bool:
	return _outfitting.acquire_module(module_id)


func unequip_module(module_id: String) -> bool:
	return _outfitting.unequip_module(module_id)


func equip_stored_module(module_id: String) -> bool:
	return _outfitting.equip_stored_module(module_id)


# ---------------------------------------------------------------- research

func can_research(id: String) -> bool:
	return _outfitting.can_research(id)


func blueprint_research_reason(id: String) -> String:
	return _outfitting.research_reason(id)


func research_blueprint(id: String) -> bool:
	return _outfitting.research_blueprint(id)


func fund_research() -> bool:
	return _outfitting.fund_research()


func blueprint_researched(id: String) -> bool:
	return _outfitting.blueprint_researched(id)


# ---------------------------------------------------------------- officers / escorts / haulers

func has_officer(id: String) -> bool:
	return _fleet.has_officer(id)


func officer_rotation_slot() -> int:
	return int(floor(playtime / OFFICER_ROTATION_INTERVAL))


func officer_rotation_seconds_left() -> float:
	return maxf(0.0, OFFICER_ROTATION_INTERVAL - fmod(playtime, OFFICER_ROTATION_INTERVAL))


func ensure_officer_rotation(station_key: String = "") -> Array:
	var key := station_key if not station_key.is_empty() else _active_station_key()
	var slot := officer_rotation_slot()
	var ids: Array = station_officers.get(key, []) if station_officers.get(key, []) is Array else []
	if int(officer_rotation.get(key, -1)) != slot:
		var pool: Array = []
		for row in DB.officers:
			var oid := String(row.get("id", ""))
			if not oid.is_empty() and not has_officer(oid):
				pool.append(oid)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s:%d:%d" % [key, galaxy_seed, slot])
		var chosen: Array = []
		var count := mini(OFFICER_ROTATION_SIZE, pool.size())
		for i in range(count):
			var pick := rng.randi() % pool.size()
			chosen.append(pool[pick])
			pool.remove_at(pick)
		station_officers[key] = chosen
		officer_rotation[key] = slot
		ids = chosen
	var out: Array = []
	for id in ids:
		var oid := String(id)
		if not has_officer(oid) and not DB.officer_by_id(oid).is_empty():
			out.append(oid)
	return out


func available_officers(station_key: String = "") -> Array:
	return ensure_officer_rotation(station_key)


func remove_officer_from_rotation(id: String) -> void:
	for key in station_officers.keys():
		var ids: Array = station_officers[key] if station_officers[key] is Array else []
		ids.erase(id)
		station_officers[key] = ids


func _normalize_officer_rotation() -> void:
	if not (station_officers is Dictionary):
		station_officers = {}
	if not (officer_rotation is Dictionary):
		officer_rotation = {}
	for key in station_officers.keys():
		var ids: Array = station_officers[key] if station_officers[key] is Array else []
		var clean: Array = []
		for id in ids:
			var oid := String(id)
			if not oid.is_empty() and not DB.officer_by_id(oid).is_empty() and oid not in clean:
				clean.append(oid)
		station_officers[key] = clean


func can_hire_officer(id: String) -> bool:
	return _fleet.can_hire_officer(id)


func hire_officer(id: String) -> bool:
	return _fleet.hire_officer(id)


func fire_officer(id: String) -> bool:
	return _fleet.fire_officer(id)


func can_commission_escort() -> bool:
	return _fleet.can_commission_escort()


func commission_escort() -> bool:
	return _fleet.commission_escort()


func cycle_escort_formation() -> String:
	var idx := maxi(0, ESCORT_FORMATIONS.find(escort_formation))
	escort_formation = String(ESCORT_FORMATIONS[(idx + 1) % ESCORT_FORMATIONS.size()])
	_notify()
	return escort_formation


func cycle_escort_order() -> String:
	var idx := maxi(0, ESCORT_ORDERS.find(escort_order))
	escort_order = String(ESCORT_ORDERS[(idx + 1) % ESCORT_ORDERS.size()])
	_notify()
	return escort_order


func escort_slot_offset(index: int) -> Vector2:
	## Local formation slot: x is forward/back (negative = behind the player),
	## y is the side offset. The escort AI rotates this by the player's heading.
	var i := maxi(0, index)
	var side_sign := 1.0
	match escort_formation:
		"line":
			return Vector2(-(130.0 + float(i) * 58.0), 0.0)
		"echelon":
			return Vector2(-(100.0 + float(i) * 46.0), 62.0 + float(i) * 58.0)
		"box":
			var row := int(i / 2)
			side_sign = -1.0 if i % 2 == 0 else 1.0
			return Vector2(-(120.0 + float(row) * 72.0), side_sign * (82.0 + float(row) * 22.0))
		_:
			side_sign = -1.0 if i % 2 == 1 else 1.0
			return Vector2(-(110.0 + float(i) * 42.0), side_sign * (70.0 + float(i) * 22.0))


func can_buy_hauler(id: String) -> bool:
	return _fleet.can_buy_hauler(id)


func buy_hauler(id: String) -> bool:
	return _fleet.buy_hauler(id)


func hauler_cycle_income(record: Dictionary) -> int:
	return _fleet.hauler_cycle_income(record)


func _tick_haulers(delta: float) -> void:
	_fleet.tick_haulers(delta)


func tick_haulers(delta: float) -> void:
	_fleet.tick_haulers(delta)


# ---------------------------------------------------------------- NPC corporation

func found_corporation(display_name: String = "") -> bool:
	return _corporation.found_corporation(display_name)


func corporation_upgrade_cost() -> int:
	return _corporation.upgrade_cost()


func can_upgrade_corporation() -> bool:
	return _corporation.can_upgrade_corporation()


func upgrade_corporation() -> bool:
	return _corporation.upgrade_corporation()


func corporation_capacity() -> int:
	return _corporation.corporation_capacity()


func corporation_fighter_cap() -> int:
	return _corporation.fighter_cap()


func corporation_crew_count() -> int:
	return _corporation.crew_count()


func corporation_payroll() -> int:
	return _corporation.payroll()


func corporation_applicant_rotation_left() -> float:
	return _corporation.applicant_rotation_seconds_left()


func corporation_applicants(station_key: String = "") -> Array:
	return _corporation.available_applicants(station_key)


func corporation_negotiation_offer(applicant: Dictionary) -> int:
	return _corporation.negotiation_offer(applicant)


func corporation_hire_applicant(station_key: String, applicant_id: String,
		offered_salary: int = -1) -> bool:
	return _corporation.hire_applicant(station_key, applicant_id, offered_salary)


func corporation_find_pilot(pilot_id: String) -> Dictionary:
	return _corporation.find_pilot(pilot_id)


func corporation_spare_hulls() -> Array:
	return _corporation.spare_hulls()


func corporation_assign_ship(pilot_id: String, ship_id: String) -> bool:
	return _corporation.assign_ship(pilot_id, ship_id)


func corporation_cycle_miner_assignment(pilot_id: String) -> String:
	return _corporation.cycle_miner_assignment(pilot_id)


func corporation_accept_crew_demand(pilot_id: String) -> bool:
	return _corporation.accept_crew_demand(pilot_id)


func corporation_dismiss_pilot(pilot_id: String) -> bool:
	return _corporation.dismiss_pilot(pilot_id)


func corporation_report_pilot_lost(pilot_id: String, reason: String = "destroyed in battle") -> bool:
	return _corporation.report_pilot_lost(pilot_id, reason)


func corporation_pilot_damage(pilot_id: String) -> float:
	return _corporation.pilot_damage(pilot_id)


func corporation_pilot_stats(record: Dictionary) -> Dictionary:
	return _corporation.pilot_stats(record)


func corporation_pilot_retreat_threshold(pilot_id: String) -> float:
	return _corporation.pilot_retreat_threshold(pilot_id)


func corporation_award_xp(pilot_id: String, amount: float) -> void:
	_corporation.award_pilot_xp(pilot_id, amount)


func corporation_create_commissioned_escort() -> Dictionary:
	return _corporation.create_commissioned_escort()


func corporation_force_miner_ambush(miner_id: String) -> bool:
	return _corporation.force_miner_ambush(miner_id)


func corporation_resolve_miner_ambush(miner_id: String, success: bool) -> bool:
	return _corporation.resolve_miner_ambush(miner_id, success)


func corporation_role_label(role: String) -> String:
	return _corporation.role_label(role)


func corporation_style_label(style: String) -> String:
	return _corporation.style_label(style)


func corporation_personality_label(personality: String) -> String:
	return _corporation.personality_label(personality)


func corporation_log_entries(limit: int = 8) -> Array:
	return _corporation.log_entries(limit)


func crew_upkeep() -> int:
	return _fleet.crew_upkeep()


func upkeep_penalty() -> float:
	return _fleet.upkeep_penalty()


func _tick_upkeep(delta: float) -> void:
	_fleet.tick_upkeep(delta)


func tick_upkeep(delta: float) -> void:
	_fleet.tick_upkeep(delta)


# ---------------------------------------------------------------- combat

func damage_player(amount: float) -> void:
	_combat.damage_player(amount)


func impact_damage(amount: float) -> void:
	## Collision damage bypasses the combat lock; a rock is not incoming fire.
	if amount <= 0.0 or debug_invulnerable:
		return
	_shield_delay = 4.0
	var absorbed := minf(shield, amount)
	shield -= absorbed
	var leftover := amount - absorbed
	if leftover > 0.0:
		damage_hull(leftover)
	changed.emit()


func register_kill(system_id: String, faction_id: String = "", hp_max: float = 60.0) -> Dictionary:
	var result: Dictionary = _combat.register_kill(system_id, faction_id, hp_max)
	_story.on_kill(system_id)
	return result


func _tick_combat(delta: float) -> void:
	_combat.tick_combat(delta)


func enter_combat(reason: String = "") -> void:
	_combat.enter_combat(reason)


func clear_combat() -> void:
	_combat.clear_combat()


func can_dock() -> bool:
	return not in_combat


func disrupt_sensors(seconds: float) -> void:
	sensor_disruption_timer = maxf(sensor_disruption_timer, seconds)


func apply_ship_slow(seconds: float) -> void:
	ship_slow_timer = maxf(ship_slow_timer, seconds)


func sensor_disruption_active() -> bool:
	return sensor_disruption_timer > 0.0


func ship_slow_active() -> bool:
	return ship_slow_timer > 0.0


func speed_multiplier() -> float:
	return 0.62 if ship_slow_active() else 1.0


# ---------------------------------------------------------------- storylines

func story_has_flag(flag: String) -> bool:
	return _story.has_flag(flag)


func story_set_flag(flag: String) -> void:
	_story.set_flag(flag)


func story_overview() -> Array:
	return _story.overview()


func story_contract_progress(c: Dictionary) -> Dictionary:
	return _story.contract_progress(c)


func story_objective_text(c: Dictionary) -> String:
	return _story.objective_text(c)


func story_turn_in_reason(c: Dictionary) -> String:
	return _story.story_turn_in_reason(c)


func story_complete_contract(c: Dictionary) -> bool:
	return _story.complete_contract(c)


func story_choose(story_id: String, choice_id: String) -> bool:
	return _story.choose(story_id, choice_id)


func story_codex_entries() -> Array:
	return _story.codex_entries()


func story_codex_entries_for(story_id: String) -> Array:
	return _story.codex_entries_for_story(story_id)


func signal_sites_for(system_id: String) -> Array:
	return _story.signal_sites_for(system_id)


func pending_signal_count(system_id: String) -> int:
	return _story.pending_signal_count(system_id)


func signal_node(node_id: String) -> Dictionary:
	return _story.signal_node(node_id)


func signal_scanned_count() -> int:
	return _story.signal_scanned_count()


func scan_signal_node(node_id: String) -> Dictionary:
	return _story.scan_signal(node_id)


func war_active(system_id: String = "") -> bool:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.war_active(sid)


func war_intensity(system_id: String = "") -> float:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.war_intensity(sid)


func war_spawn_bonus(system_id: String = "") -> int:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.war_spawn_bonus(sid)


func war_risk_bonus(system_id: String = "") -> float:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.war_risk_bonus(sid)


func war_blockade_bonus(system_id: String = "") -> float:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.war_blockade(sid)


func war_price_modifier(system_id: String, item_id: String) -> float:
	return _story.war_price_modifier(system_id, item_id)


func war_fronts() -> Array:
	return _story.war_fronts()


func war_kills() -> int:
	return _story.war_kills()


func story_war_phase() -> int:
	return int(story_state.get("war_phase", 0))


func station_state(system_id: String = "") -> Dictionary:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.station_state(sid)


func station_worst_need(system_id: String = "") -> Dictionary:
	var sid := system_id if not system_id.is_empty() else current_system
	return _story.station_worst_need(sid)


func station_supply_count() -> int:
	return _story.station_supply_count()


func station_need_modifier(system_id: String, item_id: String) -> float:
	return _story.station_need_modifier(system_id, item_id)


func station_charter_modifier(system_id: String, item_id: String) -> float:
	return _story.station_charter_modifier(system_id, item_id)


func deliver_station_supply(system_id: String, item_id: String, amount: int = 1) -> bool:
	return _story.deliver_supply(system_id, item_id, amount)


func dialogue_busy() -> bool:
	return not dialogue_active.is_empty() or not dialogue_queue.is_empty()


func queue_dialogue(lines: Array, source: String = "event") -> bool:
	if lines.is_empty():
		return false
	if not dialogue_busy():
		dialogue_source = source
	dialogue_queue.append_array(lines)
	if dialogue_active.is_empty():
		_advance_dialogue()
	return true


func start_intro_dialogue() -> bool:
	return queue_dialogue(_story.intro_dialogue(), "intro")


func advance_dialogue() -> void:
	_advance_dialogue()


func clear_dialogue() -> void:
	var source := dialogue_source
	dialogue_queue.clear()
	dialogue_active = {}
	dialogue_source = ""
	dialogue_finished.emit(source)


func _advance_dialogue() -> void:
	if dialogue_queue.is_empty():
		var source := dialogue_source
		dialogue_active = {}
		dialogue_source = ""
		dialogue_finished.emit(source)
		return
	dialogue_active = dialogue_queue.pop_front()
	dialogue_changed.emit(dialogue_active)


func queue_story_briefing(c: Dictionary) -> void:
	var sid := String(c.get("story_id", ""))
	var chapter := DB.story_chapter(sid, int(c.get("story_chapter", -1)))
	if chapter.is_empty():
		return
	queue_dialogue(_story.mission_briefing(String(chapter.get("id", ""))), "mission")


func queue_story_chapter_complete(story_id: String, chapter: Dictionary) -> void:
	queue_dialogue(_story.mission_complete_dialogue(String(chapter.get("id", ""))), "story")


func queue_story_ending(story_id: String, choice_id: String) -> void:
	queue_dialogue(_story.ending_dialogue(story_id, choice_id), "ending")


func queue_objective_dialogue(objective_id: String) -> void:
	queue_dialogue(_story.objective_dialogue(objective_id), "objective")


func queue_campaign_dialogue(step_id: String) -> void:
	queue_dialogue(_story.campaign_dialogue(step_id), "campaign")


func on_contract_completed(c: Dictionary) -> void:
	if String(c.get("type", "")) == "story":
		return
	queue_dialogue(_story.contract_dialogue(String(c.get("type", ""))), "contract")


func on_docked(system_id: String) -> void:
	if dialogue_busy():
		return
	var line := _story.docking_dialogue(system_id)
	if not line.is_empty():
		queue_dialogue([line], "docked")


func dialogue_character(character_id: String) -> Dictionary:
	return DB.character_by_id(character_id)


# ---------------------------------------------------------------- exploration

func anomaly_key(system_id: String, site_id: String) -> String:
	return _exploration.anomaly_key(system_id, site_id)


func anomaly_scanned(system_id: String, site_id: String) -> bool:
	return _exploration.anomaly_scanned(system_id, site_id)


func scan_anomaly(system_id: String, site_id: String, anomaly_id: String) -> Dictionary:
	return _exploration.scan_anomaly(system_id, site_id, anomaly_id)


func anomalies_scanned_count() -> int:
	return _exploration.anomalies_scanned_count()


# ---------------------------------------------------------------- NPC outposts

func intro_campaign_done() -> bool:
	return campaign_index >= 1 or "ch_first_light" in campaign_completed


func npc_project_for(system_id: String) -> Dictionary:
	return _outposts.project_for(system_id)


func npc_project_available(system_id: String) -> bool:
	return _outposts.available(system_id)


func npc_project_prompt(system_id: String, site_id: String, site_name: String) -> String:
	return _outposts.prompt(system_id, site_id, site_name)


func npc_project_start(system_id: String, site_id: String, site_name: String,
		ore: String, secondary: String) -> Dictionary:
	return _outposts.start(system_id, site_id, site_name, ore, secondary)


func npc_project_deliver(system_id: String, site_id: String) -> Dictionary:
	return _outposts.deliver(system_id, site_id)


func npc_outpost_built(system_id: String) -> bool:
	return _outposts.built(system_id)


func npc_outpost_price_modifier(system_id: String, item_id: String) -> float:
	return _outposts.price_modifier(system_id, item_id)


func npc_outpost_stock_bonus(system_id: String, item_id: String) -> int:
	return _outposts.stock_bonus(system_id, item_id)


func npc_outpost_summary(system_id: String) -> String:
	return _outposts.summary(system_id)


# ---------------------------------------------------------------- campaign

func campaign_current() -> Dictionary:
	return _exploration.campaign_current()


func campaign_goal_met() -> bool:
	return _exploration.campaign_goal_met()


func _check_campaign() -> void:
	_exploration.check_campaign()


# ---------------------------------------------------------------- price history / trade planner

func record_price_snapshot() -> void:
	_economy.record_price_snapshot()


func seed_price_history(points: int = MAX_PRICE_HISTORY) -> void:
	## Give every known market a readable series so charts are never empty on a
	## fresh run. The walk is deterministic per system/item.
	for sid in DB.system_ids():
		_seed_system_prices(String(sid), points)


func _seed_system_prices(sid: String, points: int = MAX_PRICE_HISTORY) -> void:
	var table: Dictionary = {}
	for iid in DB.buyable_ids():
		var item := String(iid)
		var price := float(maxi(1, _economy.sell_price(item, 1, sid)))
		var row: Array = []
		var seed_value: int = absi((item + ":" + sid).hash()) % 97
		for i in range(maxi(2, points)):
			seed_value = (seed_value * 37 + 13) % 101
			var drift := (float(seed_value) / 100.0 - 0.46) * maxf(1.0, price * 0.06)
			price = maxf(1.0, price + drift)
			row.append(int(round(price)))
		table[item] = row
	price_history[sid] = table


func price_history_for(system_id: String, item_id: String) -> Array:
	return _economy.price_history_for(system_id, item_id)


func price_trend(system_id: String, item_id: String) -> String:
	return _economy.price_trend(system_id, item_id)


func best_trade_routes(limit: int = 8) -> Array:
	return _economy.best_trade_routes(limit)


func available_trade_items() -> Array:
	var ids: Dictionary = {}
	for sid in discovered_systems:
		for ore in DB.ore_ids_in_system(String(sid)):
			ids[String(ore)] = true
	for id in DB.buy_prices.keys():
		ids[String(id)] = true
	for id in DB.items.keys():
		ids[String(id)] = true
	var out: Array = ids.keys()
	out.sort_custom(func(a, b): return DB.item_name(String(a)) < DB.item_name(String(b)))
	return out


func market_snapshot() -> Dictionary:
	var systems: Array = []
	for sid in DB.system_ids_sorted():
		var sid_s := String(sid)
		var items: Array = []
		for id in DB.buyable_ids():
			var iid := String(id)
			var stock_map: Dictionary = market_stock.get(sid_s, {})
			items.append({
				"id": iid,
				"name": DB.item_name(iid),
				"category": DB.item_category(iid),
				"buy": buy_price(iid, 1, sid_s),
				"sell": sell_price(iid, 1, sid_s),
				"stock": int(stock_map.get(iid, 80)),
				"pressure": market_pressure_for(sid_s, iid),
				"event_mod": event_price_modifier(sid_s, iid),
			})
		systems.append({
			"id": sid_s,
			"name": String(DB.system_data(sid_s).get("name", sid_s)),
			"faction": DB.system_faction(sid_s),
			"items": items,
		})
	return { "generated_at": Time.get_datetime_string_from_system(), "systems": systems }


# ---------------------------------------------------------------- smuggling / black market

func contraband_count() -> int:
	return _economy.contraband_count()


func black_market_buy_price(id: String) -> int:
	return _economy.black_market_buy_price(id)


func black_market_sell_price(id: String) -> int:
	return _economy.black_market_sell_price(id)


func buy_contraband(id: String, amount: int = 1) -> bool:
	return _economy.buy_contraband(id, amount)


func sell_contraband(id: String, amount: int = 1) -> int:
	return _economy.sell_contraband(id, amount)


func heat_for(system_id: String) -> float:
	return _economy.heat_for(system_id)


func enforcement_chance(system_id: String) -> float:
	return _economy.enforcement_chance(system_id)


func enforcement_scan(system_id: String = "") -> bool:
	return _economy.enforcement_scan(system_id)


func _tick_contraband(delta: float) -> void:
	_economy.tick_contraband(delta)


# ---------------------------------------------------------------- pressure

func blockade_level(system_id: String = "") -> float:
	return _economy.blockade_level(system_id) + _story.war_blockade(system_id)


func jump_risk(system_id: String) -> float:
	return _economy.jump_risk(system_id)


func _tick_shortages(delta: float) -> void:
	_economy.tick_shortages(delta)


func tick_shortages(delta: float) -> void:
	_economy.tick_shortages(delta)


func _generate_shortage_contract() -> void:
	_economy._generate_shortage_contract()


func next_dynamic_contract_id(item_id: String) -> String:
	_dynamic_contract_seq += 1
	return "dyn_%s_%d" % [item_id, _dynamic_contract_seq]


func _clear_dynamic_contracts() -> void:
	_economy.clear_dynamic_contracts()


func _register_dynamic_contracts() -> void:
	_economy.register_dynamic_contracts()


func ensure_clearance_site(contract_id: String, system_id: String) -> Dictionary:
	if contract_id.is_empty():
		return {}
	if clearance_sites.has(contract_id):
		var existing: Dictionary = clearance_sites[contract_id]
		return existing.duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("clearance:%s:%s:%d" % [contract_id, system_id, galaxy_seed])
	var angle := rng.randf() * TAU
	var distance := rng.randf_range(2400.0, 3800.0)
	var site := {
		"contract_id": contract_id,
		"system_id": system_id,
		"x": cos(angle) * distance,
		"y": sin(angle) * distance,
		"spawned": false,
	}
	clearance_sites[contract_id] = site
	return site.duplicate(true)


func clearance_site(contract_id: String) -> Dictionary:
	var site = clearance_sites.get(contract_id, {})
	return site.duplicate(true) if site is Dictionary else {}


func set_clearance_site_position(contract_id: String, x: float, y: float) -> void:
	if not clearance_sites.has(contract_id):
		return
	var site = clearance_sites[contract_id]
	if not (site is Dictionary):
		return
	site["x"] = x
	site["y"] = y
	clearance_sites[contract_id] = site


func mark_clearance_spawned(contract_id: String) -> void:
	if not clearance_sites.has(contract_id):
		return
	var site: Dictionary = clearance_sites[contract_id]
	site["spawned"] = true
	clearance_sites[contract_id] = site


func clear_clearance_site(contract_id: String) -> void:
	clearance_sites.erase(contract_id)


# ---------------------------------------------------------------- NPC requests

func generate_npc_offer(ship_name: String, faction_id: String, role: String, system_id: String) -> bool:
	if not npc_offer.is_empty() or _npc_offer_cooldown > 0.0:
		return false
	if DB.npc_requests.is_empty():
		return false
	var offer: Dictionary = {}
	if randf() < 0.38:
		offer = _build_npc_contract_offer(ship_name, role, system_id)
	if offer.is_empty():
		offer = _build_npc_trade_offer(ship_name, role, system_id)
	if offer.is_empty():
		return false
	offer["from_name"] = ship_name
	offer["faction"] = faction_id
	offer["system"] = system_id
	npc_offer = offer
	npc_offer_remaining = 45.0
	_npc_offer_cooldown = 75.0
	return true


func _build_npc_trade_offer(ship_name: String, role: String, system_id: String) -> Dictionary:
	var rows := _npc_rows("trades", role)
	if rows.is_empty():
		return {}
	var row := _pick_weighted(rows)
	if row.is_empty():
		return {}
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var items: Array = []
	for iid in row.get("items", []):
		var item := String(iid)
		if DB.has_item(item) and not DB.is_contraband(item) and DB.item_tier(item) <= tier + 1:
			items.append(item)
	if items.is_empty():
		return {}
	var item_id := String(items[randi() % items.size()])
	var amount_range: Array = row.get("amount", [1, 4])
	var amount := randi_range(int(amount_range[0]), int(amount_range[1]))
	var price_range: Array = row.get("price_mult", [1.0, 1.0])
	var mult := randf_range(float(price_range[0]), float(price_range[1]))
	var trade_kind := String(row.get("kind", "buy"))
	var base_price := sell_price(item_id, 1, system_id) if trade_kind == "buy" else buy_price(item_id, 1, system_id)
	var price := maxi(1, int(round(float(base_price) * mult)))
	var total := price * amount
	var text := ""
	if trade_kind == "buy":
		text = "%s wants to buy %d %s at %d cr each (%d cr total)." % [
			ship_name, amount, DB.item_name(item_id), price, total,
		]
	else:
		text = "%s is selling %d %s at %d cr each (%d cr total)." % [
			ship_name, amount, DB.item_name(item_id), price, total,
		]
	return {
		"kind": "trade",
		"template": String(row.get("id", "trade")),
		"trade": trade_kind,
		"item": item_id,
		"amount": amount,
		"price": price,
		"total": total,
		"system": system_id,
		"text": text,
	}


func _build_npc_contract_offer(ship_name: String, role: String, system_id: String) -> Dictionary:
	var rows := _npc_rows("contracts", role)
	if rows.is_empty():
		return {}
	var row := _pick_weighted(rows)
	if row.is_empty():
		return {}
	var ctype := String(row.get("type", ""))
	if ctype.is_empty():
		return {}
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var item_id := String(row.get("item", ""))
	if item_id.is_empty():
		var candidates: Array = []
		for iid in row.get("items", []):
			var item := String(iid)
			if not DB.has_item(item) or DB.item_tier(item) > tier + 1:
				continue
			if ctype == "processing":
				var recipe := DB.recipe_for_output(item)
				if recipe.is_empty() or not recipe_unlocked(recipe):
					continue
			candidates.append(item)
		if candidates.is_empty():
			return {}
		item_id = String(candidates[randi() % candidates.size()])
	var amount_range: Array = row.get("amount", [1, 4])
	var amount := randi_range(int(amount_range[0]), int(amount_range[1]))
	var time_range: Array = row.get("time", [300, 600])
	var limit := randi_range(int(time_range[0]), int(time_range[1]))
	var base_value := 250 * amount if ctype == "bounty" else DB.item_value(item_id) * amount
	var reward_range: Array = row.get("reward_mult", [1.3, 1.7])
	var reward := maxi(base_value + 50, int(round(float(base_value) * randf_range(
		float(reward_range[0]), float(reward_range[1])))))
	var rep := maxi(2, int(ceil(float(amount) / 3.0)))
	var text := ""
	match ctype:
		"extraction":
			text = "%s needs %d %s mined within %s. Reward %d cr." % [
				ship_name, amount, DB.item_name(item_id), format_time(float(limit)), reward,
			]
		"processing":
			text = "%s needs %d %s fabricated within %s. Reward %d cr." % [
				ship_name, amount, DB.item_name(item_id), format_time(float(limit)), reward,
			]
		"delivery":
			text = "%s needs %d %s delivered to %s within %s. Reward %d cr." % [
				ship_name, amount, DB.item_name(item_id),
				String(DB.system_data(system_id).get("name", system_id)), format_time(float(limit)), reward,
			]
		"bounty":
			text = "%s will pay for %d pirate kills within %s. Reward %d cr." % [
				ship_name, amount, format_time(float(limit)), reward,
			]
		_:
			return {}
	var title := "NPC Request: Pirate Sweep"
	if ctype != "bounty":
		title = "NPC Request: %s" % DB.item_name(item_id)
	var contract := {
		"id": "",
		"type": ctype,
		"tier": tier,
		"title": title,
		"item": item_id,
		"amount": amount,
		"reward": reward,
		"rep": rep,
		"time_limit": limit,
		"requires": [],
		"desc": "Direct request from %s." % ship_name,
		"dynamic": true,
		"npc_offer": true,
	}
	if ctype == "delivery":
		contract["system"] = system_id
	return {
		"kind": "contract",
		"template": String(row.get("id", "contract")),
		"contract": contract,
		"item": item_id,
		"amount": amount,
		"price": 0,
		"total": reward,
		"system": system_id,
		"text": text,
	}


func _npc_rows(kind: String, role: String) -> Array:
	var out: Array = []
	for row in DB.npc_requests.get(kind, []):
		if row is Dictionary and role in row.get("roles", []):
			out.append(row)
	return out


func _pick_weighted(rows: Array) -> Dictionary:
	if rows.is_empty():
		return {}
	var total := 0.0
	for row in rows:
		total += maxf(0.01, float(row.get("weight", 1)))
	var roll := randf() * total
	for row in rows:
		roll -= maxf(0.01, float(row.get("weight", 1)))
		if roll <= 0.0:
			return row
	return rows[rows.size() - 1]


func accept_npc_offer() -> bool:
	if npc_offer.is_empty():
		return false
	var ok := false
	if String(npc_offer.get("kind", "")) == "trade":
		ok = _accept_npc_trade_offer()
	elif String(npc_offer.get("kind", "")) == "contract":
		ok = _accept_npc_contract_offer()
	if ok:
		clear_npc_offer()
		_npc_offer_cooldown = 45.0
	return ok


func _accept_npc_trade_offer() -> bool:
	var item_id := String(npc_offer.get("item", ""))
	var amount := int(npc_offer.get("amount", 0))
	var total := int(npc_offer.get("total", 0))
	if item_id.is_empty() or amount <= 0:
		return false
	if String(npc_offer.get("trade", "")) == "buy":
		if item_count(item_id) < amount:
			toast.emit("Not enough %s for this trade" % DB.item_name(item_id), Color("#ff6b6b"))
			return false
		remove_item(item_id, amount)
		credits += total
		credits_earned += total
		sales_credits += total
		npc_trade(current_system, item_id, amount, String(npc_offer.get("faction", "")), false)
		var fid := String(npc_offer.get("faction", ""))
		if not fid.is_empty():
			add_faction_rep(fid, 1)
		toast.emit("Sold %d %s for %d cr" % [amount, DB.item_name(item_id), total], Color("#6ee7a8"))
	else:
		if credits < total:
			toast.emit("Not enough credits for this trade", Color("#ff6b6b"))
			return false
		var volume := DB.item_volume(item_id) * amount
		if free_capacity() < volume:
			toast.emit("Not enough cargo space for this trade", Color("#ff6b6b"))
			return false
		credits -= total
		add_item_force(item_id, amount)
		npc_trade(current_system, item_id, amount, String(npc_offer.get("faction", "")), true)
		toast.emit("Bought %d %s for %d cr" % [amount, DB.item_name(item_id), total], Color("#6ee7a8"))
	_notify()
	return true


func _accept_npc_contract_offer() -> bool:
	var contract: Dictionary = npc_offer.get("contract", {}).duplicate(true)
	if contract.is_empty():
		return false
	if not can_accept_contract(contract):
		toast.emit("No contract slot available", Color("#ff6b6b"))
		return false
	var id := next_dynamic_contract_id(String(contract.get("item", "npc")))
	contract["id"] = id
	dynamic_contracts.append(contract)
	DB.contracts.append(contract)
	DB._contract_index[id] = contract
	if not accept_contract(id):
		dynamic_contracts.erase(contract)
		DB.contracts.erase(contract)
		DB._contract_index.erase(id)
		return false
	toast.emit("NPC contract accepted: %s" % String(contract.get("title", id)), Color("#4fd1ff"))
	return true


func decline_npc_offer() -> void:
	if npc_offer.is_empty():
		return
	npc_offer = {}
	npc_offer_remaining = 0.0
	_npc_offer_cooldown = 20.0
	toast.emit("NPC request declined", Color("#7f90a8"))


func clear_npc_offer() -> void:
	npc_offer = {}
	npc_offer_remaining = 0.0


func _tick_npc_offer(delta: float) -> void:
	_npc_offer_cooldown = maxf(0.0, _npc_offer_cooldown - delta)
	if npc_offer.is_empty():
		return
	npc_offer_remaining -= delta
	if npc_offer_remaining <= 0.0:
		npc_offer = {}
		npc_offer_remaining = 0.0
		_npc_offer_cooldown = 20.0
		toast.emit("NPC request expired", Color("#7f90a8"))


func storage_capacity(system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = current_system
	var cap := BASE_STORAGE + 120 * discovered_systems.size()
	cap += STORAGE_EXPANSION_SIZE * int(storage_expansions.get(system_id, 0))
	cap += int(skill_effects().get("storage", 0))
	cap += 300 * outposts
	cap += 180 * int(outpost_levels.get(system_id, 0))
	cap += factory_storage_bonus(system_id)
	cap += int(factory_upgrade_effect(system_id, "storage"))
	return cap


func storage_used(system_id: String = "") -> int:
	var store := _storage_read(system_id if not system_id.is_empty() else current_system)
	var total := 0
	for id in store:
		total += DB.item_volume(id) * int(store[id])
	return total


func storage_free(system_id: String = "") -> int:
	return max(0, storage_capacity(system_id) - storage_used(system_id))


func storage_expansion_count(system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = current_system
	return int(storage_expansions.get(system_id, 0))


func storage_expansion_size() -> int:
	return STORAGE_EXPANSION_SIZE


func storage_expansion_limit() -> int:
	return STORAGE_EXPANSION_MAX


func storage_expansion_maxed(system_id: String = "") -> bool:
	return storage_expansion_count(system_id) >= STORAGE_EXPANSION_MAX


func storage_expansion_cost(system_id: String = "") -> int:
	return STORAGE_EXPANSION_BASE_COST \
		+ STORAGE_EXPANSION_COST_STEP * storage_expansion_count(system_id)


func buy_storage_expansion() -> bool:
	if current_station_key.is_empty():
		toast.emit("Dock at a station to buy storage", Color("#ff6b6b"))
		return false
	if storage_expansion_maxed(current_system):
		toast.emit("Station storage is already at maximum", Color("#ffcf6b"))
		return false
	var cost := storage_expansion_cost(current_system)
	if credits < cost:
		toast.emit("Need %d cr for the storage expansion" % cost, Color("#ff6b6b"))
		return false
	credits -= cost
	storage_expansions[current_system] = storage_expansion_count(current_system) + 1
	toast.emit("Station storage expanded  //  +%d capacity  //  -%d cr" % [
		STORAGE_EXPANSION_SIZE, cost,
	], Color("#6ee7a8"))
	_notify()
	return true


func set_nav_destination(system_id: String, kind: String, id: String, name: String,
		pos: Vector2 = Vector2.ZERO) -> void:
	nav_destination = {
		"system": system_id,
		"kind": kind,
		"id": id,
		"name": name,
		"pos": [pos.x, pos.y],
	}
	toast.emit("Destination set: %s" % name, Color("#4fd1ff"))
	_notify()


func clear_nav_destination() -> void:
	if nav_destination.is_empty():
		return
	nav_destination = {}
	toast.emit("Destination cleared", Color("#7f90a8"))
	_notify()


func nav_destination_name() -> String:
	return String(nav_destination.get("name", ""))


func nav_destination_pos() -> Vector2:
	var p: Array = nav_destination.get("pos", [0.0, 0.0])
	return Vector2(float(p[0]), float(p[1]))


func nav_destination_local() -> bool:
	## True when a concrete map destination (station, asteroid, jump point, …)
	## is set in the current system and can be highlighted in flight.
	if nav_destination.is_empty():
		return false
	if String(nav_destination.get("system", "")) != current_system:
		return false
	return String(nav_destination.get("kind", "")) != "system"


func storage_count(id: String, system_id: String = "") -> int:
	var store := _storage_read(system_id if not system_id.is_empty() else current_system)
	return int(store.get(id, 0))


func storage_items(system_id: String = "") -> Array:
	var store := _storage_read(system_id if not system_id.is_empty() else current_system)
	var ids: Array = store.keys()
	ids.sort_custom(func(a, b): return DB.item_name(a) < DB.item_name(b))
	return ids


func deposit_item(id: String, amount: int) -> int:
	if amount < 0:
		amount = item_count(id)
	amount = mini(amount, item_count(id))
	if amount <= 0:
		return 0
	var volume := maxi(1, DB.item_volume(id))
	var allowed := mini(amount, int(floor(float(storage_free()) / float(volume))))
	if allowed <= 0:
		toast.emit("Station storage is full", Color("#ff6b6b"))
		return 0
	items[id] = item_count(id) - allowed
	if items[id] <= 0:
		items.erase(id)
	var store := _storage_for(current_system)
	store[id] = int(store.get(id, 0)) + allowed
	_notify()
	return allowed


func withdraw_item(id: String, amount: int) -> int:
	if amount < 0:
		amount = storage_count(id)
	var store := _storage_for(current_system)
	amount = mini(amount, int(store.get(id, 0)))
	if amount <= 0:
		return 0
	var volume := maxi(1, DB.item_volume(id))
	var allowed := mini(amount, int(floor(float(free_capacity()) / float(volume))))
	if allowed <= 0:
		toast.emit("Cargo hold is full", Color("#ff6b6b"))
		return 0
	store[id] = int(store[id]) - allowed
	if store[id] <= 0:
		store.erase(id)
	items[id] = item_count(id) + allowed
	_notify()
	return allowed


func remove_storage_item(id: String, amount: int, system_id: String = "") -> int:
	var store := _storage_for(system_id if not system_id.is_empty() else current_system)
	var taken := mini(maxi(0, amount), int(store.get(id, 0)))
	if taken <= 0:
		return 0
	store[id] = int(store[id]) - taken
	if store[id] <= 0:
		store.erase(id)
	_notify()
	return taken


# ---------------------------------------------------------------- contracts

func contract_slots() -> int:
	return _contracts.contract_slots()


func contract_progress(c: Dictionary) -> Dictionary:
	return _contracts.contract_progress(c)


func contract_danger(c: Dictionary) -> Dictionary:
	return _contracts.contract_danger(c)


func contract_time_limit(c: Dictionary) -> float:
	return _contracts.contract_time_limit(c)


func contract_meta_for(id: String) -> Dictionary:
	return _contracts.contract_meta_for(id)


func contract_time_left(id: String) -> float:
	return _contracts.contract_time_left(id)


func contract_quick_bonus(id: String) -> int:
	return _contracts.contract_quick_bonus(id)


func contract_quick_bonus_left(id: String) -> float:
	return _contracts.contract_quick_bonus_left(id)


func can_accept_contract(c: Dictionary) -> bool:
	return _contracts.can_accept_contract(c)


func accept_contract(id: String) -> bool:
	return _contracts.accept_contract(id)


func can_turn_in_contract(c: Dictionary) -> bool:
	return _contracts.can_turn_in_contract(c)


func turn_in_reason(c: Dictionary) -> String:
	return _contracts.turn_in_reason(c)


func turn_in_contract(id: String) -> bool:
	return _contracts.turn_in_contract(id)


func contract_tick() -> void:
	_contracts.contract_tick()


func check_delivery_contracts() -> void:
	_contracts.check_delivery_contracts()


func format_time(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	var m := total / 60
	var s := total % 60
	if m >= 60:
		return "%dh %02dm" % [m / 60, m % 60]
	return "%d:%02d" % [m, s]


# ---------------------------------------------------------------- galaxy / seed

func ensure_galaxy() -> void:
	if generated_systems.is_empty():
		generate_galaxy(galaxy_seed)
	else:
		_inject_generated_systems()


func new_galaxy(seed_value: int) -> void:
	generate_galaxy(seed_value)


func generate_galaxy(seed_value: int) -> void:
	galaxy_seed = seed_value
	DB.unregister_generated_systems()
	generated_systems = _galaxy.generate(seed_value)
	_inject_generated_systems()
	if DB.system_data(current_system).is_empty():
		current_system = "sol"
	discovered_systems = discovered_systems.filter(func(id): return not DB.system_data(String(id)).is_empty())
	if "sol" not in discovered_systems:
		discovered_systems.append("sol")
	_prune_orphan_system_state()
	if not current_station_key.is_empty() and DB.system_data(current_station_key.split(":")[0]).is_empty():
		current_station_key = ""
	_notify()


func _prune_orphan_system_state() -> void:
	for dict in [outposts_by_system, outpost_levels, asteroid_claims, station_storage,
			depleted_asteroids, asteroid_respawn, asteroid_scans, system_ship_counts, contraband_heat,
			platform_state, factory_state, market_pressure, price_history, trade_orders]:
		if dict is Array:
			for i in range(dict.size() - 1, -1, -1):
				var entry = dict[i]
				if entry is Dictionary and DB.system_data(String(entry.get("system", entry.get("system_id", "")))).is_empty():
					var remaining := maxi(0, int(entry.get("amount", 0)) - int(entry.get("filled", 0)))
					if String(entry.get("side", "")) == "buy":
						credits += remaining * int(entry.get("price", 0))
					elif remaining > 0:
						add_item_force(String(entry.get("item", "")), remaining)
					dict.remove_at(i)
			continue
		for sid in dict.keys().duplicate():
			if DB.system_data(String(sid)).is_empty():
				dict.erase(sid)
	# Drop transient state that has no content, so read-only snapshots do not bloat saves.
	for sid in station_storage.keys().duplicate():
		if station_storage[sid] is Dictionary and station_storage[sid].is_empty():
			station_storage.erase(sid)
	for sid in factory_state.keys().duplicate():
		var st = factory_state[sid]
		if st is Dictionary and (st.get("cells", {}) as Dictionary).is_empty():
			factory_state.erase(sid)
	var rebuilt_outposts := 0
	for sid in outposts_by_system.keys():
		rebuilt_outposts += int(outposts_by_system[sid])
	outposts = rebuilt_outposts
	for key in market_stock.keys().duplicate():
		var sid := String(key).split(":")[0]
		if DB.system_data(sid).is_empty():
			market_stock.erase(key)


func _inject_generated_systems() -> void:
	for id in generated_systems.keys():
		var data = generated_systems[id]
		if data is Dictionary:
			_ensure_t0_resources(data)
		DB.register_generated_system(String(id), data)
	# Core data and systems restored from an older save may predate the T0 ore
	# guarantee. Normalising the first belt keeps every tier-0 recipe craftable.
	for id in DB.systems.keys():
		var data = DB.systems[id]
		if data is Dictionary:
			_ensure_t0_resources(data)


func _ensure_t0_resources(system_data: Dictionary) -> void:
	var belts: Array = system_data.get("belts", [])
	if belts.is_empty() or not (belts[0] is Dictionary):
		return
	var belt: Dictionary = belts[0]
	var weights = belt.get("weights", {})
	if not (weights is Dictionary):
		weights = {}
	for ore in T0_BASE_ORES:
		if not weights.has(ore):
			weights[ore] = 8
	belt["weights"] = weights
	belts[0] = belt
	system_data["belts"] = belts


func system_scale() -> float:
	return SYSTEM_SCALE


func system_risk(system_id: String = "") -> float:
	if system_id.is_empty():
		system_id = current_system
	return clampf(float(DB.system_data(system_id).get("risk", 0.0)) + _story.war_risk_bonus(system_id), 0.0, 0.95)


func is_core_system(system_id: String) -> bool:
	return DB.is_core_system(system_id)


func can_own_system(system_id: String = "") -> bool:
	if system_id.is_empty():
		system_id = current_system
	var data := DB.system_data(system_id)
	if bool(DB.balance.get("allow_t0_construction", false)) and int(data.get("tier", 99)) == 0:
		return true
	return bool(data.get("claimable", false)) and system_id != "sol"


func outpost_limit() -> int:
	return OUTPOST_LIMIT_PER_SYSTEM


func outpost_deploy_reason(system_id: String = "") -> String:
	if system_id.is_empty():
		system_id = current_system
	if not can_own_system(system_id):
		return "communal space - no player-owned factories"
	if outpost_count(system_id) >= OUTPOST_LIMIT_PER_SYSTEM:
		return "One player-owned factory per system"
	if item_count("outpost_kit") <= 0:
		return "No outpost kit aboard"
	return ""


func system_site(system_id: String, site_id: String) -> Dictionary:
	for site in DB.system_data(system_id).get("large_asteroids", []):
		if String(site.get("id", "")) == site_id:
			return site
	return {}


func is_asteroid_claimed(system_id: String, site_id: String) -> bool:
	var claims: Dictionary = asteroid_claims.get(system_id, {})
	return bool(claims.get(site_id, false))


func claim_count(system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = current_system
	return asteroid_claims.get(system_id, {}).size()


func asteroid_claim_cost(system_id: String, site_id: String) -> int:
	var site := system_site(system_id, site_id)
	if site.is_empty():
		return 0
	var st := platform_state_for(system_id, site_id)
	var reserve := int(st.get("reserve", site.get("reserve", 0)))
	var ore := String(st.get("ore", site.get("ore", "")))
	var value := maxi(1, DB.item_value(ore))
	return CLAIM_BASE_COST + int(round(float(reserve) * 0.35 * float(value)))


func asteroid_claim_reason(system_id: String, site_id: String) -> String:
	if not can_own_system(system_id):
		return "Communal system - asteroid claims unavailable"
	if system_site(system_id, site_id).is_empty():
		return "Unknown asteroid"
	if is_asteroid_claimed(system_id, site_id):
		return "Already claimed"
	if credits < asteroid_claim_cost(system_id, site_id):
		return "Not enough credits"
	return ""


func claim_asteroid(system_id: String, site_id: String) -> bool:
	var reason := asteroid_claim_reason(system_id, site_id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	credits -= asteroid_claim_cost(system_id, site_id)
	if not asteroid_claims.has(system_id):
		asteroid_claims[system_id] = {}
	asteroid_claims[system_id][site_id] = true
	toast.emit("Asteroid claim registered: %s" % String(system_site(system_id, site_id).get("name", site_id)), Color("#6ee7a8"))
	_notify()
	return true


func platform_claim_reason(system_id: String, site_id: String) -> String:
	if not can_own_system(system_id):
		return ""
	if not is_asteroid_claimed(system_id, site_id):
		return "Claim this asteroid before anchoring a platform"
	return ""


# ---------------------------------------------------------------- systems / travel

func jump_portal_direction(system_id: String) -> Vector2:
	var angle := float(absi(hash("jump_portal:%s" % system_id)) % 360) * PI / 180.0
	return Vector2(cos(angle), sin(angle))


func system_unlocked(id: String) -> bool:
	var data := DB.system_data(id)
	if data.is_empty():
		return false
	return jump_gate(id).is_empty()


func jump_gate(id: String) -> Dictionary:
	var data := DB.system_data(id)
	if data.is_empty():
		return {"kind": "unknown", "id": "", "name": "Unknown system"}
	var req := String(data.get("unlocked_by", ""))
	if not req.is_empty() and not has_skill(req):
		var skill := DB.skill_by_id(req)
		return {
			"kind": "skill",
			"id": req,
			"name": String(skill.get("name", req)),
			"detail": "Jump chart not learned",
		}
	var blueprint := String(data.get("unlocked_by_blueprint", ""))
	if not blueprint.is_empty() and not blueprint_researched(blueprint):
		var bp := DB.blueprint_by_id(blueprint)
		return {
			"kind": "blueprint",
			"id": blueprint,
			"name": String(bp.get("name", blueprint)),
			"detail": "Research not completed",
		}
	var story_flag := String(data.get("unlocked_by_story", ""))
	if not story_flag.is_empty() and not _story.has_flag(story_flag):
		return {
			"kind": "story",
			"id": story_flag,
			"name": "Quiet Signal route",
			"detail": "Complete the lattice triangulation",
		}
	return {}


func jump_reason(id: String) -> String:
	if id == current_system:
		return "Already here"
	var gate := jump_gate(id)
	if not gate.is_empty():
		return "TECH REQUIRED: %s  //  %s" % [String(gate.get("name", "")), String(gate.get("detail", ""))]
	if credits < jump_cost_to(id):
		return "Not enough credits"
	if fuel < JUMP_FUEL:
		return "Not enough fuel"
	return ""


func jump_cost_to(id: String) -> int:
	var base := int(DB.system_data(id).get("jump_cost", 0))
	var discount := Ledger.jump_discount(id)
	return maxi(0, int(round(float(base) * (1.0 - discount))))


func can_jump(id: String) -> bool:
	return jump_reason(id).is_empty()


func jump_route_active() -> bool:
	return not jump_route.is_empty() and jump_route_index < jump_route.size()


func jump_route_next() -> String:
	if not jump_route_active():
		return ""
	return String(jump_route[jump_route_index])


func add_jump_route(id: String) -> bool:
	if id.is_empty() or id == current_system or DB.system_data(id).is_empty():
		return false
	if not jump_route.is_empty() and String(jump_route[jump_route.size() - 1]) == id:
		return false
	jump_route.append(id)
	_notify()
	return true


func clear_jump_route() -> void:
	jump_route = []
	jump_route_index = 0
	autopilot_route_target_valid = false
	_notify()


func advance_jump_route(id: String) -> bool:
	if not jump_route_active() or id != jump_route_next():
		return false
	jump_route_index += 1
	if jump_route_index >= jump_route.size():
		jump_route = []
		jump_route_index = 0
		autopilot_route_target_valid = false
		toast.emit("JUMP ROUTE COMPLETE", Color("#6ee7a8"))
	_notify()
	return true


func jump_to(id: String) -> bool:
	var reason := jump_reason(id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	credits -= jump_cost_to(id)
	fuel = maxf(0.0, fuel - JUMP_FUEL)
	jumps += 1
	if id not in discovered_systems:
		discovered_systems.append(id)
	if not price_history.has(id):
		_seed_system_prices(id)
	current_system = id
	advance_jump_route(id)
	toast.emit("Fold complete: %s" % String(DB.system_data(id).get("name", id)), Color("#c79cff"))
	system_changed.emit(id)
	enforcement_scan(id)
	var risk := jump_risk(id)
	if risk > 0.0 and randf() < risk:
		var ambush := maxi(1, 1 + int(blockade_level(id)))
		toast.emit("BLOCKADE AMBUSH  //  %d raiders inbound" % ambush, Color("#ff6b6b"))
		pirate_ambush.emit(id, ambush)
	record_price_snapshot()
	_notify()
	return true


func respawn_speed_for_ships(ship_count: int) -> float:
	return clampf(1.0 + 0.5 * float(maxi(1, ship_count) - 1), 1.0, 8.0)


func respawn_delay_for_ships(ship_count: int) -> float:
	return clampf(ASTEROID_RESPAWN_BASE / respawn_speed_for_ships(ship_count),
		ASTEROID_RESPAWN_MIN, ASTEROID_RESPAWN_MAX)


func set_system_ship_count(system_id: String, ship_count: int) -> void:
	system_ship_counts[system_id] = maxi(1, ship_count)


func asteroid_scanned(system_id: String, asteroid_id: int) -> bool:
	var table: Dictionary = asteroid_scans.get(system_id, {})
	return table.has(str(asteroid_id))


func asteroid_scan_data(system_id: String, asteroid_id: int) -> Dictionary:
	var table: Dictionary = asteroid_scans.get(system_id, {})
	var data = table.get(str(asteroid_id), {})
	return data if data is Dictionary else {}


func mark_asteroid_scanned(system_id: String, asteroid_id: int, snapshot: Dictionary) -> void:
	if asteroid_id == -1:
		return
	if not asteroid_scans.has(system_id) or not (asteroid_scans[system_id] is Dictionary):
		asteroid_scans[system_id] = {}
	asteroid_scans[system_id][str(asteroid_id)] = snapshot.duplicate(true)
	_notify()


func mark_asteroid_depleted(system_id: String, asteroid_id: int, ship_count: int = 1) -> void:
	if not depleted_asteroids.has(system_id):
		depleted_asteroids[system_id] = []
	var arr: Array = depleted_asteroids[system_id]
	if not asteroid_id in arr:
		arr.append(asteroid_id)
	if not asteroid_respawn.has(system_id):
		asteroid_respawn[system_id] = {}
	if not system_ship_counts.has(system_id):
		system_ship_counts[system_id] = maxi(1, ship_count)
	var timers: Dictionary = asteroid_respawn[system_id]
	timers[str(asteroid_id)] = ASTEROID_RESPAWN_BASE


func asteroid_respawn_delay(system_id: String, asteroid_id: int) -> float:
	var timers: Dictionary = asteroid_respawn.get(system_id, {})
	var base_left := float(timers.get(str(asteroid_id), 0.0))
	if base_left <= 0.0:
		return 0.0
	var speed := respawn_speed_for_ships(int(system_ship_counts.get(system_id, 1)))
	return base_left / speed


func _tick_asteroid_respawn(delta: float) -> void:
	if asteroid_respawn.is_empty():
		return
	for system_id in asteroid_respawn.keys().duplicate():
		var timers = asteroid_respawn[system_id]
		if not (timers is Dictionary):
			asteroid_respawn.erase(system_id)
			continue
		for id_key in timers.keys().duplicate():
			var left := float(timers[id_key]) - delta * respawn_speed_for_ships(int(system_ship_counts.get(system_id, 1)))
			if left > 0.0:
				timers[id_key] = left
				continue
			var asteroid_id := int(id_key)
			timers.erase(id_key)
			var keep: Array = []
			for value in depleted_asteroids.get(system_id, []):
				if int(value) != asteroid_id:
					keep.append(value)
			depleted_asteroids[system_id] = keep
			asteroid_respawned.emit(system_id, asteroid_id)
		if timers.is_empty():
			asteroid_respawn.erase(system_id)


func tick_asteroid_respawn(delta: float) -> void:
	_tick_asteroid_respawn(delta)


func is_asteroid_depleted(system_id: String, asteroid_id: int) -> bool:
	var arr: Array = depleted_asteroids.get(system_id, [])
	for value in arr:
		if int(value) == asteroid_id:
			return true
	return false


func mark_outpost(system_id: String, force: bool = false) -> bool:
	if not force and not can_own_system(system_id):
		toast.emit("Sol is communal space - no player-owned factories", Color("#ff6b6b"))
		return false
	if outpost_count(system_id) >= OUTPOST_LIMIT_PER_SYSTEM:
		toast.emit("One player-owned factory per system", Color("#ff6b6b"))
		return false
	var count := outpost_count(system_id)
	outposts += 1
	outposts_by_system[system_id] = count + 1
	if not outpost_levels.has(system_id):
		outpost_levels[system_id] = 1
	return true


func outpost_count(system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = current_system
	var value = outposts_by_system.get(system_id, 0)
	if value is bool:
		return 1 if value else 0
	return int(value)


func outpost_level(system_id: String = "") -> int:
	if system_id.is_empty():
		system_id = current_system
	return int(outpost_levels.get(system_id, 0))


func outpost_upgrade_cost(system_id: String = "") -> int:
	var level := outpost_level(system_id)
	return 3200 + level * 2600


func outpost_upgrade_reason(system_id: String = "") -> String:
	if system_id.is_empty():
		system_id = current_system
	if outpost_count(system_id) <= 0:
		return "No outpost in this system"
	if outpost_level(system_id) >= 3:
		return "Maximum outpost tier"
	if credits < outpost_upgrade_cost(system_id):
		return "Not enough credits"
	var mats := { "steel": 6 + outpost_level(system_id) * 4, "hull_plate": 1 + outpost_level(system_id) }
	if not has_crafting_items(mats):
		return "Missing materials"
	return ""


func upgrade_outpost(system_id: String = "") -> bool:
	if system_id.is_empty():
		system_id = current_system
	var reason := outpost_upgrade_reason(system_id)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var level := outpost_level(system_id)
	var mats := { "steel": 6 + level * 4, "hull_plate": 1 + level }
	credits -= outpost_upgrade_cost(system_id)
	for id in mats:
		_consume_crafting_item(String(id), int(mats[id]))
	outpost_levels[system_id] = level + 1
	toast.emit("Outpost upgraded to Tier %d" % (level + 1), Color("#6ee7a8"))
	_notify()
	return true


# ---------------------------------------------------------------- static asteroid platforms

func register_platform_site(system_id: String, site: Dictionary) -> void:
	## Seed a large asteroid from system data. Existing save state wins, but the
	## production settings are backfilled so older saves work with new content.
	var id := String(site.get("id", ""))
	if id.is_empty():
		return
	if not platform_state.has(system_id):
		platform_state[system_id] = {}
	var sites: Dictionary = platform_state[system_id]
	if not sites.has(id):
		sites[id] = {
			"name": String(site.get("name", id)),
			"deployed": false,
			"reserve": int(site.get("reserve", 0)),
			"progress": 0.0,
			"delivered": 0,
			"ore": String(site.get("ore", "")),
			"secondary": String(site.get("secondary", "")),
			"yield": maxi(1, int(site.get("yield", 1))),
			"cycle": maxf(1.0, float(site.get("cycle", 8.0))),
			"secondary_chance": clampf(float(site.get("secondary_chance", 0.0)), 0.0, 1.0),
		}
		return
	var st: Dictionary = sites[id]
	for key in ["name", "ore", "secondary", "yield", "cycle", "secondary_chance"]:
		if not st.has(key):
			st[key] = site.get(key, false)


func platform_state_for(system_id: String, site_id: String) -> Dictionary:
	var sites: Dictionary = platform_state.get(system_id, {})
	return sites.get(site_id, {})


func platform_deployed(system_id: String, site_id: String) -> bool:
	return bool(platform_state_for(system_id, site_id).get("deployed", false))


func platform_reserve(system_id: String, site_id: String) -> int:
	return int(platform_state_for(system_id, site_id).get("reserve", 0))


func platform_delivered(system_id: String, site_id: String) -> int:
	return int(platform_state_for(system_id, site_id).get("delivered", 0))


func platform_progress(system_id: String, site_id: String) -> float:
	var st := platform_state_for(system_id, site_id)
	if not bool(st.get("deployed", false)):
		return 0.0
	return clampf(float(st.get("progress", 0.0)) / maxf(0.001, float(st.get("cycle", 8.0))), 0.0, 1.0)


func factory_station_name(system_id: String = "") -> String:
	if system_id.is_empty():
		system_id = current_system
	if outpost_count(system_id) > 0:
		return "FRONTIER FACTORY OUTPOST"
	var sys := DB.system_data(system_id)
	var defs: Array = sys.get("stations", [])
	if defs.is_empty() and not sys.get("station", {}).is_empty():
		defs = [sys.get("station")]
	if not defs.is_empty():
		return String(defs[0].get("name", "Station")).to_upper()
	return "STATION"


func deploy_platform(system_id: String, site_id: String) -> bool:
	var st := platform_state_for(system_id, site_id)
	if st.is_empty():
		return false
	if bool(st.get("deployed", false)):
		toast.emit("A platform is already anchored here", Color("#ffcf6b"))
		return false
	if int(st.get("reserve", 0)) <= 0:
		toast.emit("This asteroid is exhausted", Color("#ff6b6b"))
		return false
	var claim_reason := platform_claim_reason(system_id, site_id)
	if not claim_reason.is_empty():
		toast.emit(claim_reason, Color("#ff6b6b"))
		return false
	st["deployed"] = true
	st["progress"] = 0.0
	toast.emit("Platform online at %s" % String(st.get("name", site_id)), Color("#6ee7a8"))
	_notify()
	return true


func platform_summary(system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	var sites: Dictionary = platform_state.get(system_id, {})
	var online := 0
	var delivered := 0
	var exhausted := 0
	for id in sites:
		var st: Dictionary = sites[id]
		if bool(st.get("deployed", false)):
			online += 1
			delivered += int(st.get("delivered", 0))
			if int(st.get("reserve", 0)) <= 0:
				exhausted += 1
	return {
		"online": online,
		"delivered": delivered,
		"exhausted": exhausted,
		"sites": sites.size(),
	}


func colony_key(system_id: String, planet_name: String) -> String:
	return "%s|%s" % [system_id, planet_name]


func _planet_record(system_id: String, planet_name: String) -> Dictionary:
	for planet in DB.system_data(system_id).get("planets", []):
		if String(planet.get("name", "")) == planet_name:
			return planet
	return {}


func colony_for(system_id: String, planet_name: String) -> Dictionary:
	var key := colony_key(system_id, planet_name)
	var colony = colonies.get(key, {})
	return colony if colony is Dictionary else {}


func colony_level(system_id: String, planet_name: String) -> int:
	return int(colony_for(system_id, planet_name).get("level", 0))


func colony_ore(system_id: String, planet_name: String) -> String:
	var existing := colony_for(system_id, planet_name)
	if not existing.is_empty():
		return String(existing.get("ore", ""))
	var ores: Array = DB.ore_ids_in_system(system_id)
	if ores.is_empty():
		return ""
	var idx := absi(hash("colony:%s:%s" % [system_id, planet_name])) % ores.size()
	return String(ores[idx])


func _colony_planet_index(system_id: String, planet_name: String) -> int:
	var planets: Array = DB.system_data(system_id).get("planets", [])
	for i in range(planets.size()):
		if String(planets[i].get("name", "")) == planet_name:
			return i
	return -1


func colony_build_cost(system_id: String, planet_name: String) -> int:
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var idx := maxi(0, _colony_planet_index(system_id, planet_name))
	return 1400 + tier * 900 + idx * 250


func colony_build_materials(system_id: String, planet_name: String) -> Dictionary:
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var idx := maxi(0, _colony_planet_index(system_id, planet_name))
	return {
		"steel": 4 + tier * 2 + idx,
		"hull_plate": 1 + tier,
		"circuits": 2 + tier,
	}


func colony_upgrade_cost(system_id: String, planet_name: String) -> int:
	var level := colony_level(system_id, planet_name)
	if level <= 0:
		return colony_build_cost(system_id, planet_name)
	return 1600 + level * 1200 + int(DB.system_data(system_id).get("tier", 0)) * 700


func colony_upgrade_materials(system_id: String, planet_name: String) -> Dictionary:
	var level := maxi(1, colony_level(system_id, planet_name))
	var tier := int(DB.system_data(system_id).get("tier", 0))
	return {
		"steel": 3 + level * 2 + tier,
		"hull_plate": 1 + level,
		"circuits": 1 + level,
	}


func colony_reason(system_id: String, planet_name: String, upgrading: bool = false) -> String:
	if _planet_record(system_id, planet_name).is_empty():
		return "No colony site on this world"
	if not can_own_system(system_id):
		return "Communal space does not allow colonies"
	if system_id != current_system:
		return "Fly to %s to build here" % String(DB.system_data(system_id).get("name", system_id))
	var level := colony_level(system_id, planet_name)
	if upgrading:
		if level <= 0:
			return "No colony established here yet"
		if level >= COLONY_MAX_LEVEL:
			return "Maximum colony tier"
		if credits < colony_upgrade_cost(system_id, planet_name):
			return "Not enough credits"
		if not has_crafting_items(colony_upgrade_materials(system_id, planet_name)):
			return "Missing materials"
	else:
		if level > 0:
			return "Colony already established"
		if credits < colony_build_cost(system_id, planet_name):
			return "Not enough credits"
		if not has_crafting_items(colony_build_materials(system_id, planet_name)):
			return "Missing materials"
	return ""


func build_colony(system_id: String, planet_name: String) -> bool:
	var reason := colony_reason(system_id, planet_name)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var cost := colony_build_cost(system_id, planet_name)
	var materials := colony_build_materials(system_id, planet_name)
	credits -= cost
	for id in materials:
		_consume_crafting_item(String(id), int(materials[id]))
	var ore := colony_ore(system_id, planet_name)
	colonies[colony_key(system_id, planet_name)] = {
		"level": 1, "progress": 0.0, "delivered": 0, "ore": ore,
	}
	toast.emit("COLONY FOUNDED  //  %s  //  %s" % [
		planet_name.to_upper(), DB.item_name(ore).to_upper(),
	], Color("#6ee7a8"))
	_notify()
	return true


func upgrade_colony(system_id: String, planet_name: String) -> bool:
	var reason := colony_reason(system_id, planet_name, true)
	if not reason.is_empty():
		toast.emit(reason, Color("#ff6b6b"))
		return false
	var cost := colony_upgrade_cost(system_id, planet_name)
	var materials := colony_upgrade_materials(system_id, planet_name)
	credits -= cost
	for id in materials:
		_consume_crafting_item(String(id), int(materials[id]))
	var key := colony_key(system_id, planet_name)
	var colony: Dictionary = colonies[key]
	colony["level"] = mini(COLONY_MAX_LEVEL, int(colony.get("level", 1)) + 1)
	colonies[key] = colony
	toast.emit("COLONY UPGRADED  //  %s  //  LEVEL %d" % [
		planet_name.to_upper(), int(colony["level"]),
	], Color("#6ee7a8"))
	_notify()
	return true


func colony_summary(system_id: String = "") -> Dictionary:
	if system_id.is_empty():
		system_id = current_system
	var count := 0
	var levels := 0
	var delivered := 0
	for key in colonies.keys():
		var parts := String(key).split("|", true, 1)
		if parts.size() != 2 or String(parts[0]) != system_id:
			continue
		var colony: Dictionary = colonies[key]
		if int(colony.get("level", 0)) <= 0:
			continue
		count += 1
		levels += int(colony.get("level", 0))
		delivered += int(colony.get("delivered", 0))
	return { "count": count, "levels": levels, "delivered": delivered }


func tick_colonies(delta: float) -> void:
	## Public so the world can step colony production in tests.
	_tick_colonies(delta)


func _tick_colonies(delta: float) -> void:
	var dirty := false
	for key in colonies.keys():
		var parts := String(key).split("|", true, 1)
		if parts.size() != 2:
			continue
		var system_id := String(parts[0])
		var colony: Dictionary = colonies[key]
		var level := int(colony.get("level", 0))
		if level <= 0:
			continue
		var cycle := maxf(1.0, COLONY_CYCLE)
		var progress := float(colony.get("progress", 0.0)) + delta
		if progress >= cycle:
			progress -= cycle
			var got := _deliver_colony_output(system_id, colony)
			if got > 0:
				colony["delivered"] = int(colony.get("delivered", 0)) + got
				dirty = true
			else:
				progress = cycle
		colony["progress"] = progress
		colonies[key] = colony
	if dirty:
		_notify()


func _deliver_colony_output(system_id: String, colony: Dictionary) -> int:
	var ore := String(colony.get("ore", ""))
	if ore.is_empty() or not DB.has_item(ore):
		return 0
	var output := maxi(1, int(colony.get("level", 1)))
	var to_factory := _factory_deliver_platform_ore(system_id, ore, output)
	var remaining := output - to_factory
	if remaining <= 0:
		return to_factory
	var volume := maxi(1, DB.item_volume(ore))
	var put := mini(remaining, int(floor(float(storage_free(system_id)) / float(volume))))
	if put > 0:
		var store := _storage_for(system_id)
		store[ore] = int(store.get(ore, 0)) + put
	return to_factory + put


func tick_platforms(delta: float) -> void:
	## Public so the world can step production in tests; the autoload also ticks.
	_tick_platforms(delta)


func _tick_platforms(delta: float) -> void:
	_platform_clock += delta
	var dirty := false
	for sys_id in platform_state.keys():
		var sites: Dictionary = platform_state[sys_id]
		for id in sites.keys():
			var st: Dictionary = sites[id]
			if not bool(st.get("deployed", false)) or int(st.get("reserve", 0)) <= 0:
				continue
			var cycle := maxf(1.0, float(st.get("cycle", 8.0)))
			var progress := float(st.get("progress", 0.0)) + delta
			if progress >= cycle:
				progress -= cycle
				var got := _deliver_platform_output(sys_id, st)
				if got > 0:
					st["delivered"] = int(st.get("delivered", 0)) + got
					st["reserve"] = maxi(0, int(st.get("reserve", 0)) - got)
					dirty = true
					var notice_key := "%s:%s" % [sys_id, id]
					if _platform_clock >= float(_platform_notice_at.get(notice_key, -999.0)) + 18.0:
						_platform_notice_at[notice_key] = _platform_clock
						toast.emit("%s shipped %d %s to %s" % [
							String(st.get("name", id)), got,
							DB.item_name(String(st.get("ore", ""))), factory_station_name(sys_id),
						], Color("#5ce0c0"))
				else:
					# Storage full: hold at the end of the cycle and retry.
					progress = cycle
			st["progress"] = progress
	if dirty:
		_notify()


func _factory_delivery_key(system_id: String) -> String:
	var st: Dictionary = factory_state.get(system_id, {})
	var cells: Dictionary = st.get("cells", {})
	for key in cells.keys():
		if String(cells[key]) == "delivery_point":
			return String(key)
	return ""


func _factory_deliver_platform_ore(system_id: String, item_id: String, amount: int) -> int:
	var key := _factory_delivery_key(system_id)
	if key.is_empty():
		return 0
	var st: Dictionary = factory_state[system_id]
	var buf: Dictionary = st["buffers"].get(key, { "in": {}, "out": {} })
	var out: Dictionary = buf.get("out", {})
	var added := _factory_buf_add(out, item_id, amount, FACTORY_BUILDING_CAP)
	buf["out"] = out
	st["buffers"][key] = buf
	return added


func _deliver_platform_output(system_id: String, st: Dictionary) -> int:
	var total := 0
	var ore := String(st.get("ore", ""))
	if not ore.is_empty() and DB.has_item(ore):
		var volume := maxi(1, DB.item_volume(ore))
		var output := maxi(1, int(round(float(st.get("yield", 1)) *
			(1.0 + factory_upgrade_effect(system_id, "platform_yield")))))
		var to_factory := _factory_deliver_platform_ore(system_id, ore, output)
		total += to_factory
		var remaining := output - to_factory
		var put := mini(remaining, int(floor(float(storage_free(system_id)) / float(volume))))
		if put > 0:
			var store := _storage_for(system_id)
			store[ore] = int(store.get(ore, 0)) + put
			total += put
	var secondary := String(st.get("secondary", ""))
	if total > 0 and not secondary.is_empty() and DB.has_item(secondary):
		if randf() <= clampf(float(st.get("secondary_chance", 0.0)), 0.0, 1.0):
			var volume := maxi(1, DB.item_volume(secondary))
			var amount := maxi(1, int(ceil(float(total) * 0.5)))
			var to_factory := _factory_deliver_platform_ore(system_id, secondary, amount)
			total += to_factory
			var remaining := amount - to_factory
			var put := mini(remaining, int(floor(float(storage_free(system_id)) / float(volume))))
			if put > 0:
				var store := _storage_for(system_id)
				store[secondary] = int(store.get(secondary, 0)) + put
				total += put
	return total


# ---------------------------------------------------------------- objectives

func objective_required_resources(o: Dictionary) -> Array:
	## Compact requirement list for the selected objective. Counts include both
	## ship cargo and this system's station storage.
	var goal: Dictionary = o.get("goal", {})
	var out: Array = []
	match String(goal.get("type", "")):
		"item":
			var item_id := String(goal.get("id", ""))
			var need := int(goal.get("amount", 0))
			if not item_id.is_empty() and need > 0:
				out.append({ "id": item_id, "have": owned_item_count(item_id), "need": need })
		"items":
			for req in goal.get("items", []):
				if not (req is Dictionary):
					continue
				var req_id := String(req.get("id", ""))
				var req_need := int(req.get("amount", 1))
				if not req_id.is_empty() and req_need > 0:
					out.append({ "id": req_id, "have": owned_item_count(req_id), "need": req_need })
	return out


func objective_progress(o: Dictionary) -> Dictionary:
	var goal: Dictionary = o.get("goal", {})
	var need := int(goal.get("amount", 0))
	var have := 0
	match String(goal.get("type", "")):
		"mined":
			have = mined_total
		"item":
			have = owned_item_count(String(goal.get("id", "")))
		"credits_earned":
			have = credits_earned
		"sales_credits":
			have = sales_credits
		"outposts":
			have = outposts
		"ships_built":
			have = ships_built
		"owned_ships":
			have = owned_ships.size()
		"licenses":
			have = maxi(0, hull_licenses.size() - 1)
		"module":
			have = module_equipped_count(String(goal.get("id", "")))
		"skill":
			have = 1 if has_skill(String(goal.get("id", ""))) else 0
		"skills":
			have = skills.size()
		"contracts":
			have = completed_contracts.size()
		"systems":
			have = discovered_systems.size()
		"items":
			var reqs: Array = goal.get("items", [])
			need = reqs.size()
			for req in reqs:
				var req_id := String(req.get("id", ""))
				if owned_item_count(req_id) >= int(req.get("amount", 1)):
					have += 1
	if need > 0:
		have = mini(have, need)
	return { "have": have, "need": need }


func _check_objectives() -> void:
	if DB.objectives.is_empty():
		return
	for o in DB.objectives:
		var id := String(o["id"])
		if id in completed:
			continue
		if not objective_available(o):
			continue
		var progress := objective_progress(o)
		var ok := int(progress["need"]) > 0 \
			and int(progress["have"]) >= int(progress["need"])
		if not ok:
			continue
		completed.append(id)
		var reward := int(o.get("reward", 0))
		if reward > 0:
			credits += reward
		skill_points += 1
		var reward_text := "  (+%d cr, +1 skill)" % reward if reward > 0 else "  (+1 skill)"
		toast.emit("Objective complete: %s%s" % [String(o["text"]), reward_text], Color("#6ee7a8"))
		objective_completed.emit(id)
		queue_objective_dialogue(id)


func objective_available(o: Dictionary) -> bool:
	var role := String(o.get("requires_ship_role", ""))
	return role.is_empty() or ship_role() == role


func next_objective() -> Dictionary:
	for o in DB.objectives:
		if String(o["id"]) in completed:
			continue
		if not objective_available(o):
			continue
		return o
	return {}


func set_active_objective(id: String) -> void:
	if id in completed:
		return
	for o in DB.objectives:
		if String(o.get("id", "")) == id and objective_available(o):
			if active_objective != id:
				active_objective = id
				_notify()
			return


func active_objective_data() -> Dictionary:
	if not active_objective.is_empty() and active_objective not in completed:
		for o in DB.objectives:
			if String(o.get("id", "")) == active_objective and objective_available(o):
				return o
	return next_objective()


func is_valid_avatar(id: String) -> bool:
	return id in AVATAR_IDS or id in LEGACY_AVATAR_IDS


func avatar_path(id: String) -> String:
	## Rendered pilot portraits are PNG/JPG/WebP; the eight original story
	## portraits remain SVG and are still accepted for old saves.
	var safe_id := id if is_valid_avatar(id) else String(AVATAR_IDS[0])
	for ext in [".png", ".jpg", ".webp", ".svg"]:
		var path := "res://assets/portraits/%s%s" % [safe_id, ext]
		if ResourceLoader.exists(path):
			return path
	return "res://assets/portraits/%s.svg" % String(LEGACY_AVATAR_IDS[0])


func avatar_label(id: String) -> String:
	if id in AVATAR_IDS:
		return "Pilot %02d" % (AVATAR_IDS.find(id) + 1)
	return id.capitalize()


func random_avatar_id() -> String:
	return String(AVATAR_IDS[randi() % AVATAR_IDS.size()])


func random_pilot_name() -> String:
	return "%s %s" % [
		String(PILOT_FIRST_NAMES[randi() % PILOT_FIRST_NAMES.size()]),
		String(PILOT_LAST_NAMES[randi() % PILOT_LAST_NAMES.size()]),
	]


func sanitize_pilot_name(value: String) -> String:
	var cleaned := value.strip_edges().replace("\n", " ").replace("\t", " ").replace("\r", " ")
	while cleaned.contains("  "):
		cleaned = cleaned.replace("  ", " ")
	cleaned = cleaned.substr(0, 24).strip_edges()
	return cleaned if not cleaned.is_empty() else "Pilot"


func set_player_name(value: String) -> void:
	var cleaned := sanitize_pilot_name(value)
	if player_name != cleaned:
		player_name = cleaned
		_notify()


func player_avatar_path() -> String:
	return avatar_path(player_avatar)


func set_player_avatar(id: String) -> void:
	if not is_valid_avatar(id):
		return
	if player_avatar != id:
		player_avatar = id
		_notify()


func cycle_player_avatar() -> String:
	var index := AVATAR_IDS.find(player_avatar)
	player_avatar = String(AVATAR_IDS[(index + 1) % AVATAR_IDS.size()])
	_notify()
	return player_avatar


func current_objective_part() -> String:
	var o := next_objective()
	return String(o.get("part", "")) if not o.is_empty() else ""


func objectives_for_part(part: String) -> Array:
	var out: Array = []
	for o in DB.objectives:
		if String(o.get("part", "")) != part:
			continue
		if not objective_available(o):
			continue
		out.append(o)
	return out


# ---------------------------------------------------------------- lifecycle

func _notify() -> void:
	_check_objectives()
	_check_campaign()
	changed.emit()


func bump() -> void:
	_notify()


func cycle_ui_scale() -> void:
	var scales := [0.85, 1.0, 1.15, 1.3]
	var current := float(settings.get("ui_scale", 1.0))
	var idx := scales.find(current)
	settings["ui_scale"] = scales[(idx + 1) % scales.size()]
	apply_ui_scale()
	_notify()


func apply_ui_scale() -> void:
	var requested := float(settings.get("ui_scale", 1.0))
	if is_mobile():
		# Use a 1280x720 logical surface for handhelds. This is the mobile
		# baseline recommended by the Godot guidelines and makes 10-13px UI
		# text physically readable on 1080p+ phones and tablets. The existing
		# UI scale cycles the logical surface for accessibility.
		var mobile_scale := clampf(requested, 0.85, 1.15)
		var design := Vector2(1280.0 / mobile_scale, 720.0 / mobile_scale)
		get_window().content_scale_size = Vector2i(roundi(design.x), roundi(design.y))
		get_window().content_scale_factor = 1.0
		return
	get_window().content_scale_size = Vector2i(1600, 900)
	var win := get_window().size
	var room := minf(float(win.x) / 1600.0, float(win.y) / 900.0)
	get_window().content_scale_factor = clampf(requested, 0.85, maxf(0.85, room))


func is_mobile() -> bool:
	return force_mobile or is_real_mobile()


func is_real_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


func touch_controls_mode() -> String:
	var mode := String(settings.get("touch_controls", "auto"))
	return mode if mode in ["auto", "on", "off"] else "auto"


func touch_controls_visible() -> bool:
	## True when the on-screen control overlay should be available. Used by the
	## HUD to reserve thumb space and move the minimap out of the way.
	var mode := touch_controls_mode()
	if mode == "off":
		return false
	if mode == "on":
		return true
	if is_mobile() or DisplayServer.is_touchscreen_available():
		return true
	for arg in OS.get_cmdline_user_args():
		if String(arg) == "--touch":
			return true
	return false


func cycle_touch_controls() -> void:
	var order := ["auto", "on", "off"]
	var index := order.find(touch_controls_mode())
	settings["touch_controls"] = order[(index + 1) % order.size()]
	_notify()


func display_safe_insets(viewport_size: Vector2) -> Vector4:
	## Left, top, right and bottom insets in the game's logical coordinates.
	## Android/iOS notches and rounded corners are reported in physical pixels by
	## DisplayServer; scale them into the current 2D viewport.
	if not is_real_mobile():
		return Vector4.ZERO
	var screen := DisplayServer.screen_get_size()
	if screen.x <= 0 or screen.y <= 0:
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var sx := viewport_size.x / float(screen.x)
	var sy := viewport_size.y / float(screen.y)
	return Vector4(
		maxf(0.0, float(safe.position.x)) * sx,
		maxf(0.0, float(safe.position.y)) * sy,
		maxf(0.0, float(screen.x - safe.end.x)) * sx,
		maxf(0.0, float(screen.y - safe.end.y)) * sy)


func toggle_high_contrast() -> void:
	settings["high_contrast"] = not bool(settings.get("high_contrast", false))
	_notify()


func toggle_captions() -> void:
	settings["captions"] = not bool(settings.get("captions", true))
	_notify()


func toggle_music() -> void:
	settings["music"] = not bool(settings.get("music", true))
	if is_instance_valid(Audio):
		Audio.music_enabled = bool(settings["music"])
	_notify()


func visual_quality_options() -> Array:
	return ["auto", "high", "balanced", "low"]


func resolved_visual_quality() -> String:
	## `auto` targets the platform: phones get the cheaper tier, desktop the full
	## stack. An explicit tier always wins.
	var mode := String(settings.get("visual_quality", "auto"))
	if mode in ["low", "balanced", "high"]:
		return mode
	return "balanced" if is_mobile() else "high"


func cycle_visual_quality() -> void:
	var order := visual_quality_options()
	var index := order.find(String(settings.get("visual_quality", "auto")))
	settings["visual_quality"] = order[(index + 1) % order.size()]
	_notify()


func toggle_flight_3d() -> void:
	settings["flight_3d"] = not bool(settings.get("flight_3d", true))
	_notify()


func reset_ui_layout() -> void:
	ui_layout = { "win_rect": [18.0, 52.0, 1188.0, 792.0], "tab": 0, "contract_type": "extraction" }
	_notify()


func rebind_action(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)
	key_bindings[action] = keycode
	toast.emit("%s rebound to %s" % [action.capitalize(), OS.get_keycode_string(keycode)], Color("#4fd1ff"))
	_notify()
	return true


func apply_key_bindings() -> void:
	for action in key_bindings.keys():
		if not InputMap.has_action(String(action)):
			continue
		for ev in InputMap.action_get_events(String(action)):
			if ev is InputEventKey:
				InputMap.action_erase_event(String(action), ev)
		var ev := InputEventKey.new()
		ev.physical_keycode = int(key_bindings[action])
		InputMap.action_add_event(String(action), ev)


func reset_run() -> void:
	_save_extras = {}
	credits = int(DB.balance.get("economy", {}).get("starting_credits", 250))
	items = {}
	fuel = 100.0
	fuel_regen_rate = 0.0
	hull = 100.0
	cargo_capacity = 60
	mined_total = 0
	credits_earned = 0
	sales_credits = 0
	outposts = 0
	ships_built = 0
	jumps = 0
	jump_route = []
	jump_route_index = 0
	autopilot_route_target_valid = false
	upgrades = _default_upgrades()
	completed = []
	active_objective = ""
	player_avatar = "pilot_01"
	player_name = "Pilot"
	researched_laser_mk2 = false
	playtime = 0.0
	current_system = "sol"
	discovered_systems = ["sol"]
	current_ship = "kestrel"
	owned_ships = ["kestrel"]
	hull_licenses = ["license_general_s"]
	ship_storage = {}
	current_station_key = ""
	current_station_npc = false
	ui_capture_text = false
	ui_menu_open = false
	autopilot_enabled = false
	skills = []
	skill_points = 1
	reputation = 0
	station_storage = {}
	storage_expansions = {}
	depleted_asteroids = {}
	asteroid_respawn = {}
	asteroid_scans = {}
	system_ship_counts = {}
	outposts_by_system = {}
	outpost_levels = {}
	asteroid_claims = {}
	starmap_pins = []
	nav_destination = {}
	starmap_filters = { "core": true, "deep": true, "claims": true, "property": true, "pins": true }
	active_contracts = []
	completed_contracts = []
	failed_contracts = []
	contract_meta = {}
	clearance_sites = {}
	pending_cargo_transfers = []
	npc_offer = {}
	npc_offer_remaining = 0.0
	_npc_offer_cooldown = 0.0
	mined_by_item = {}
	crafted_by_item = {}
	tracked_recipe = ""
	craft_job = {}
	craft_queue = []
	platform_state = {}
	colonies = {}
	_platform_notice_at = {}
	_platform_clock = 0.0
	market_pressure = {}
	market_stock = {}
	faction_reputation = {}
	faction_wealth = {}
	active_events = []
	economy_feed = []
	_event_timer = 30.0
	shield = 30.0
	kills = 0
	bounty_credits = 0
	_shield_delay = 0.0
	in_combat = false
	combat_timer = 0.0
	sensor_disruption_timer = 0.0
	ship_slow_timer = 0.0
	loadout = { "weapon": [], "shield": [], "engine": [], "utility": [] }
	stored_modules = {}
	factory_state = {}
	_factory_report = 0.0
	upkeep_timer = 60.0
	unpaid_wages = 0
	_shortage_timer = 120.0
	campaign_index = 0
	campaign_completed = []
	npc_outpost_projects = {}
	_story.reset_state()
	_clear_dynamic_contracts()
	dynamic_contracts = []
	_dynamic_contract_seq = 0
	_story.ensure_chapter_missions()
	dialogue_queue = []
	dialogue_active = {}
	dialogue_source = ""
	researched_blueprints = []
	research_points = 1
	officers = []
	station_officers = {}
	officer_rotation = {}
	escorts = []
	escort_formation = "wedge"
	escort_order = "screen"
	haulers = []
	_hauler_seq = 0
	corp_founded = false
	corp_name = ""
	corp_tag = ""
	corp_level = 1
	corp_seq = 0
	corp_applicants = {}
	corp_applicant_rotation = {}
	corp_miners = []
	corp_log = []
	corp_pay_timer = 60.0
	corp_forced_ambush_chance = -1.0
	anomalies_scanned = []
	price_history = {}
	_history_timer = 20.0
	seed_price_history()
	contraband_heat = {}
	enforcement_fines = 0
	trade_orders = []
	_order_seq = 0
	_order_timer = ORDER_TICK
	ship_insurance = {}
	autopilot_enabled = false
	ui_capture_text = false
	ui_menu_open = false
	if not Net.active():
		Ledger.deserialize({})
	recalculate_stats(true)
	_notify()


func to_dict() -> Dictionary:
	var data := {
		"credits": credits,
		"items": items.duplicate(true),
		"fuel": fuel,
		"fuel_max": fuel_max,
		"hull": hull,
		"hull_max": hull_max,
		"cargo_capacity": cargo_capacity,
		"mined_total": mined_total,
		"credits_earned": credits_earned,
		"sales_credits": sales_credits,
		"outposts": outposts,
		"ships_built": ships_built,
		"jumps": jumps,
		"jump_route": jump_route.duplicate(),
		"jump_route_index": jump_route_index,
		"upgrades": upgrades.duplicate(true),
		"completed": completed.duplicate(),
		"active_objective": active_objective,
		"player_avatar": player_avatar,
		"player_name": player_name,
		"researched_laser_mk2": researched_laser_mk2,
		"playtime": playtime,
		"current_system": current_system,
		"discovered_systems": discovered_systems.duplicate(),
		"current_ship": current_ship,
		"owned_ships": owned_ships.duplicate(),
		"hull_licenses": hull_licenses.duplicate(),
		"ship_storage": ship_storage.duplicate(true),
		"skills": skills.duplicate(),
		"skill_points": skill_points,
		"reputation": reputation,
		"station_storage": station_storage.duplicate(true),
		"storage_expansions": storage_expansions.duplicate(),
		"depleted_asteroids": depleted_asteroids.duplicate(true),
		"asteroid_respawn": asteroid_respawn.duplicate(true),
		"asteroid_scans": asteroid_scans.duplicate(true),
		"outposts_by_system": outposts_by_system.duplicate(true),
		"outpost_levels": outpost_levels.duplicate(true),
		"asteroid_claims": asteroid_claims.duplicate(true),
		"galaxy_seed": galaxy_seed,
		"generated_systems": generated_systems.duplicate(true),
		"starmap_pins": starmap_pins.duplicate(true),
		"nav_destination": nav_destination.duplicate(true),
		"starmap_filters": starmap_filters.duplicate(true),
		"active_contracts": active_contracts.duplicate(),
		"completed_contracts": completed_contracts.duplicate(),
		"failed_contracts": failed_contracts.duplicate(),
		"contract_meta": contract_meta.duplicate(true),
		"clearance_sites": clearance_sites.duplicate(true),
		"mined_by_item": mined_by_item.duplicate(true),
		"crafted_by_item": crafted_by_item.duplicate(true),
		"tracked_recipe": tracked_recipe,
		"craft_job": craft_job.duplicate(true),
		"craft_queue": craft_queue.duplicate(true),
		"platform_state": platform_state.duplicate(true),
		"colonies": colonies.duplicate(true),
		"market_pressure": market_pressure.duplicate(true),
		"market_stock": market_stock.duplicate(true),
		"faction_reputation": faction_reputation.duplicate(true),
		"faction_wealth": faction_wealth.duplicate(true),
		"active_events": active_events.duplicate(true),
		"economy_feed": economy_feed.duplicate(),
		"event_timer": _event_timer,
		"shield": shield,
		"shield_max": shield_max,
		"kills": kills,
		"bounty_credits": bounty_credits,
		"loadout": loadout.duplicate(true),
		"stored_modules": stored_modules.duplicate(true),
		"factory_state": factory_state.duplicate(true),
		"dynamic_contracts": dynamic_contracts.duplicate(true),
		"dynamic_contract_seq": _dynamic_contract_seq,
		"upkeep_timer": upkeep_timer,
		"unpaid_wages": unpaid_wages,
		"shortage_timer": _shortage_timer,
		"version": SaveService.VERSION,
		"ledger": Ledger.serialize(),
		"researched_blueprints": researched_blueprints.duplicate(),
		"research_points": research_points,
		"officers": officers.duplicate(),
		"station_officers": station_officers.duplicate(true),
		"officer_rotation": officer_rotation.duplicate(true),
		"escorts": escorts.duplicate(true),
		"escort_formation": escort_formation,
		"escort_order": escort_order,
		"haulers": haulers.duplicate(true),
		"hauler_seq": _hauler_seq,
		"corp_founded": corp_founded,
		"corp_name": corp_name,
		"corp_tag": corp_tag,
		"corp_level": corp_level,
		"corp_seq": corp_seq,
		"corp_applicants": corp_applicants.duplicate(true),
		"corp_applicant_rotation": corp_applicant_rotation.duplicate(true),
		"corp_miners": corp_miners.duplicate(true),
		"corp_log": corp_log.duplicate(),
		"corp_pay_timer": corp_pay_timer,
		"anomalies_scanned": anomalies_scanned.duplicate(),
		"campaign_index": campaign_index,
		"campaign_completed": campaign_completed.duplicate(),
		"npc_outpost_projects": npc_outpost_projects.duplicate(true),
		"story_state": story_state.duplicate(true),
		"price_history": price_history.duplicate(true),
		"contraband_heat": contraband_heat.duplicate(true),
		"enforcement_fines": enforcement_fines,
		"trade_orders": trade_orders.duplicate(true),
		"order_seq": _order_seq,
		"ship_insurance": ship_insurance.duplicate(true),
		"autopilot_enabled": autopilot_enabled,
		"settings": settings.duplicate(true),
		"key_bindings": key_bindings.duplicate(true),
		"ui_layout": ui_layout.duplicate(true),
		"factory_view": factory_view.duplicate(true),
		"pending_cargo_transfers": pending_cargo_transfers.duplicate(true),
	}
	for key in _save_extras:
		if not data.has(key):
			var value = _save_extras[key]
			data[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	return data


func from_dict(d: Dictionary) -> void:
	d = SaveService.migrate(d)
	if d.has("ledger") and (not Net.active() or Net.is_host) and d["ledger"] is Dictionary:
		Ledger.deserialize(d["ledger"])
	_save_extras = {}
	var known := to_dict().keys()
	for key in d:
		if String(key) != "version" and String(key) not in known:
			var value = d[key]
			_save_extras[String(key)] = value.duplicate(true) \
				if value is Dictionary or value is Array else value
	galaxy_seed = int(d.get("galaxy_seed", DEFAULT_GALAXY_SEED))
	var saved_generated = d.get("generated_systems", {})
	if saved_generated is Dictionary and not saved_generated.is_empty():
		generated_systems = saved_generated
		DB.unregister_generated_systems()
		_inject_generated_systems()
	else:
		ensure_galaxy()
	credits = int(d.get("credits", 250))
	items = d.get("items", {})
	fuel = float(d.get("fuel", 100.0))
	fuel_regen_rate = 0.0
	in_combat = false
	combat_timer = 0.0
	sensor_disruption_timer = 0.0
	ship_slow_timer = 0.0
	fuel_max = float(d.get("fuel_max", 120.0))
	hull = float(d.get("hull", -1.0))
	hull_max = float(d.get("hull_max", 100.0))
	cargo_capacity = int(d.get("cargo_capacity", 60))
	mined_total = int(d.get("mined_total", 0))
	credits_earned = int(d.get("credits_earned", 0))
	sales_credits = int(d.get("sales_credits", 0))
	outposts = int(d.get("outposts", 0))
	ships_built = int(d.get("ships_built", 0))
	jumps = int(d.get("jumps", 0))
	jump_route = []
	for id in d.get("jump_route", []):
		var route_id := String(id)
		if not route_id.is_empty() and not DB.system_data(route_id).is_empty():
			jump_route.append(route_id)
	jump_route_index = clampi(int(d.get("jump_route_index", 0)), 0, jump_route.size())
	autopilot_route_target_valid = false
	upgrades = d.get("upgrades", {})
	if not (upgrades is Dictionary):
		upgrades = {}
	_normalize_upgrades()
	completed = d.get("completed", [])
	active_objective = String(d.get("active_objective", ""))
	player_avatar = String(d.get("player_avatar", "pilot_01"))
	if not is_valid_avatar(player_avatar):
		player_avatar = String(AVATAR_IDS[0])
	player_name = sanitize_pilot_name(String(d.get("player_name", "Pilot")))
	researched_laser_mk2 = bool(d.get("researched_laser_mk2", false))
	playtime = float(d.get("playtime", 0.0))

	current_system = String(d.get("current_system", "sol"))
	if DB.system_data(current_system).is_empty():
		current_system = "sol"
	discovered_systems = d.get("discovered_systems", ["sol"])
	if discovered_systems.is_empty() or not discovered_systems.has("sol"):
		discovered_systems.append("sol")
	discovered_systems = discovered_systems.filter(func(id): return not DB.system_data(String(id)).is_empty())
	if "sol" not in discovered_systems:
		discovered_systems.append("sol")

	current_ship = String(d.get("current_ship", "kestrel"))
	if DB.ship_data(current_ship).is_empty():
		current_ship = "kestrel"
	owned_ships = d.get("owned_ships", ["kestrel"])
	hull_licenses = d.get("hull_licenses", ["license_general_s"])
	if not hull_licenses.has("license_general_s"):
		hull_licenses.append("license_general_s")
	if owned_ships.is_empty() or not owned_ships.has("kestrel"):
		owned_ships.append("kestrel")
	if current_ship not in owned_ships:
		owned_ships.append(current_ship)
	var clean_ships: Array = []
	for sid in owned_ships:
		if not DB.ship_data(String(sid)).is_empty() and String(sid) not in clean_ships:
			clean_ships.append(String(sid))
	owned_ships = clean_ships
	var clean_licenses: Array = []
	for lid in hull_licenses:
		if not DB.hull_license_data(String(lid)).is_empty() and String(lid) not in clean_licenses:
			clean_licenses.append(String(lid))
	hull_licenses = clean_licenses
	if not hull_licenses.has("license_general_s"):
		hull_licenses.append("license_general_s")
	ship_storage = d.get("ship_storage", {})
	if not (ship_storage is Dictionary):
		ship_storage = {}
	_normalize_ship_storage()

	skills = d.get("skills", [])
	skill_points = int(d.get("skill_points", 1))
	reputation = int(d.get("reputation", 0))

	station_storage = d.get("station_storage", {})
	storage_expansions = d.get("storage_expansions", {})
	if not (storage_expansions is Dictionary):
		storage_expansions = {}
	depleted_asteroids = d.get("depleted_asteroids", {})
	if not (depleted_asteroids is Dictionary):
		depleted_asteroids = {}
	asteroid_respawn = d.get("asteroid_respawn", {})
	if not (asteroid_respawn is Dictionary):
		asteroid_respawn = {}
	asteroid_scans = d.get("asteroid_scans", {})
	if not (asteroid_scans is Dictionary):
		asteroid_scans = {}
	# Backfill respawn timers for saves made before timed resource recovery.
	for sid in depleted_asteroids.keys():
		var sid_s := String(sid)
		if not asteroid_respawn.has(sid_s):
			asteroid_respawn[sid_s] = {}
		var timers: Dictionary = asteroid_respawn[sid_s]
		for value in depleted_asteroids[sid]:
			var id_key := str(int(value))
			if not timers.has(id_key):
				timers[id_key] = ASTEROID_RESPAWN_BASE
	asteroid_claims = d.get("asteroid_claims", {})
	if not (asteroid_claims is Dictionary):
		asteroid_claims = {}
	starmap_pins = d.get("starmap_pins", [])
	if not (starmap_pins is Array):
		starmap_pins = []
	nav_destination = d.get("nav_destination", {})
	if not (nav_destination is Dictionary):
		nav_destination = {}
	var saved_filters = d.get("starmap_filters", {})
	starmap_filters = { "core": true, "deep": true, "claims": true, "property": true, "pins": true }
	if saved_filters is Dictionary:
		for key in starmap_filters.keys():
			starmap_filters[key] = bool(saved_filters.get(key, true))
	outposts_by_system = d.get("outposts_by_system", {})
	outpost_levels = d.get("outpost_levels", {})
	if not (outpost_levels is Dictionary):
		outpost_levels = {}
	for sid in outposts_by_system.keys():
		var value = outposts_by_system[sid]
		if value is bool:
			outposts_by_system[sid] = 1 if value else 0
		if not outpost_levels.has(sid):
			outpost_levels[sid] = 1
	if outposts <= 0:
		for count in outposts_by_system.values():
			outposts += int(count)
	active_contracts = d.get("active_contracts", [])
	completed_contracts = d.get("completed_contracts", [])
	failed_contracts = d.get("failed_contracts", [])
	contract_meta = d.get("contract_meta", {})
	clearance_sites = d.get("clearance_sites", {})
	if not (clearance_sites is Dictionary):
		clearance_sites = {}
	pending_cargo_transfers = []
	var saved_transfers = d.get("pending_cargo_transfers", [])
	if saved_transfers is Array:
		for p in saved_transfers:
			if p is Dictionary and int(p.get("amount", 0)) > 0:
				add_item_force(String(p.get("item", "")), int(p.get("amount", 0)))
	npc_offer = {}
	npc_offer_remaining = 0.0
	_npc_offer_cooldown = 0.0
	mined_by_item = d.get("mined_by_item", {})
	crafted_by_item = d.get("crafted_by_item", {})
	tracked_recipe = String(d.get("tracked_recipe", ""))
	if not tracked_recipe.is_empty() and DB.recipe_by_id(tracked_recipe).is_empty():
		tracked_recipe = ""
	craft_job = d.get("craft_job", {})
	if not (craft_job is Dictionary):
		craft_job = {}
	craft_queue = d.get("craft_queue", [])
	if not (craft_queue is Array):
		craft_queue = []
	craft_queue = craft_queue.filter(func(job): return job is Dictionary)
	platform_state = d.get("platform_state", {})
	if not (platform_state is Dictionary):
		platform_state = {}
	colonies = d.get("colonies", {})
	if not (colonies is Dictionary):
		colonies = {}
	_platform_notice_at = {}
	_platform_clock = 0.0
	market_pressure = d.get("market_pressure", {})
	if not (market_pressure is Dictionary):
		market_pressure = {}
	market_stock = d.get("market_stock", {})
	if not (market_stock is Dictionary):
		market_stock = {}
	faction_reputation = d.get("faction_reputation", {})
	if not (faction_reputation is Dictionary):
		faction_reputation = {}
	faction_wealth = d.get("faction_wealth", {})
	if not (faction_wealth is Dictionary):
		faction_wealth = {}
	active_events = d.get("active_events", [])
	if not (active_events is Array):
		active_events = []
	economy_feed = d.get("economy_feed", [])
	if not (economy_feed is Array):
		economy_feed = []
	_event_timer = float(d.get("event_timer", 30.0))
	shield = float(d.get("shield", 30.0))
	_shield_delay = 0.0
	shield_max = float(d.get("shield_max", 30.0))
	kills = int(d.get("kills", 0))
	bounty_credits = int(d.get("bounty_credits", 0))
	loadout = d.get("loadout", { "weapon": [], "shield": [], "engine": [], "utility": [] })
	if not (loadout is Dictionary):
		loadout = { "weapon": [], "shield": [], "engine": [], "utility": [] }
	for slot in ["weapon", "shield", "engine", "utility"]:
		if not loadout.has(slot) or not (loadout[slot] is Array):
			loadout[slot] = []
	stored_modules = d.get("stored_modules", {})
	if not (stored_modules is Dictionary):
		stored_modules = {}
	factory_state = d.get("factory_state", {})
	if not (factory_state is Dictionary):
		factory_state = {}
	_factory_report = 0.0
	upkeep_timer = float(d.get("upkeep_timer", 60.0))
	unpaid_wages = int(d.get("unpaid_wages", 0))
	_shortage_timer = float(d.get("shortage_timer", 120.0))
	_clear_dynamic_contracts()
	dynamic_contracts = d.get("dynamic_contracts", [])
	if not (dynamic_contracts is Array):
		dynamic_contracts = []
	_dynamic_contract_seq = int(d.get("dynamic_contract_seq", dynamic_contracts.size()))
	_register_dynamic_contracts()
	researched_blueprints = d.get("researched_blueprints", [])
	if not (researched_blueprints is Array):
		researched_blueprints = []
	research_points = int(d.get("research_points", 1))
	officers = d.get("officers", [])
	if not (officers is Array):
		officers = []
	station_officers = d.get("station_officers", {})
	officer_rotation = d.get("officer_rotation", {})
	_normalize_officer_rotation()
	escorts = d.get("escorts", [])
	if not (escorts is Array):
		escorts = []
	escort_formation = String(d.get("escort_formation", "wedge"))
	if escort_formation not in ESCORT_FORMATIONS:
		escort_formation = "wedge"
	escort_order = String(d.get("escort_order", "screen"))
	if escort_order not in ESCORT_ORDERS:
		escort_order = "screen"
	haulers = d.get("haulers", [])
	if not (haulers is Array):
		haulers = []
	_hauler_seq = int(d.get("hauler_seq", haulers.size()))
	corp_founded = bool(d.get("corp_founded", false))
	corp_name = String(d.get("corp_name", ""))
	corp_tag = String(d.get("corp_tag", ""))
	corp_level = clampi(int(d.get("corp_level", 1)), 1, 3)
	corp_seq = int(d.get("corp_seq", 0))
	corp_applicants = d.get("corp_applicants", {})
	if not (corp_applicants is Dictionary):
		corp_applicants = {}
	corp_applicant_rotation = d.get("corp_applicant_rotation", {})
	if not (corp_applicant_rotation is Dictionary):
		corp_applicant_rotation = {}
	corp_miners = d.get("corp_miners", [])
	if not (corp_miners is Array):
		corp_miners = []
	corp_log = d.get("corp_log", [])
	if not (corp_log is Array):
		corp_log = []
	corp_pay_timer = float(d.get("corp_pay_timer", 60.0))
	_corporation.normalize_all()
	anomalies_scanned = d.get("anomalies_scanned", [])
	if not (anomalies_scanned is Array):
		anomalies_scanned = []
	campaign_index = int(d.get("campaign_index", 0))
	campaign_completed = d.get("campaign_completed", [])
	if not (campaign_completed is Array):
		campaign_completed = []
	npc_outpost_projects = d.get("npc_outpost_projects", {})
	if not (npc_outpost_projects is Dictionary):
		npc_outpost_projects = {}
	_outposts.normalize_loaded()
	story_state = d.get("story_state", {})
	if not (story_state is Dictionary):
		story_state = {}
	var had_dialogue := not dialogue_active.is_empty()
	dialogue_queue = []
	dialogue_active = {}
	dialogue_source = ""
	if had_dialogue:
		dialogue_changed.emit({})
	_story.ensure_state()
	_story.refresh_war()
	_story.ensure_chapter_missions()
	price_history = d.get("price_history", {})
	if not (price_history is Dictionary):
		price_history = {}
	if price_history.is_empty():
		seed_price_history()
	_history_timer = 20.0
	contraband_heat = d.get("contraband_heat", {})
	if not (contraband_heat is Dictionary):
		contraband_heat = {}
	enforcement_fines = int(d.get("enforcement_fines", 0))
	trade_orders = d.get("trade_orders", [])
	if not (trade_orders is Array):
		trade_orders = []
	_order_seq = int(d.get("order_seq", trade_orders.size()))
	_order_timer = ORDER_TICK
	ship_insurance = d.get("ship_insurance", {})
	if not (ship_insurance is Dictionary):
		ship_insurance = {}
	autopilot_enabled = bool(d.get("autopilot_enabled", false))
	current_station_key = ""
	current_station_npc = false
	ui_capture_text = false
	ui_menu_open = false
	settings = d.get("settings", settings)
	if not (settings is Dictionary):
		settings = {
			"ui_scale": 1.0,
			"high_contrast": false,
			"captions": true,
			"music": true,
			"touch_controls": "auto",
			"visual_quality": "auto",
			"flight_3d": true,
		}
	if not settings.has("visual_quality"):
		settings["visual_quality"] = "auto"
	if not settings.has("flight_3d"):
		settings["flight_3d"] = true
	key_bindings = d.get("key_bindings", {})
	if not (key_bindings is Dictionary):
		key_bindings = {}
	apply_key_bindings()
	ui_layout = d.get("ui_layout", ui_layout)
	if not (ui_layout is Dictionary):
		ui_layout = { "win_rect": [18.0, 52.0, 1188.0, 792.0], "tab": 0, "contract_type": "extraction" }
	factory_view = d.get("factory_view", factory_view)
	if not (factory_view is Dictionary):
		factory_view = { "orbit": -0.75, "pitch": -0.9, "zoom": 0.0 }

	# Backfill timers for contracts saved by builds before deadlines existed.
	for cid in active_contracts:
		var key := String(cid)
		var c := DB.contract_by_id(key)
		if c.is_empty():
			continue
		var saved_meta: Variant = contract_meta.get(key, {})
		var meta: Dictionary = saved_meta if saved_meta is Dictionary else {}
		if String(c.get("type", "")) == "bounty":
			if meta.has("kills_base"):
				if not meta.has("kills_progress"):
					meta["kills_progress"] = maxi(0, kills - int(meta.get("kills_base", kills)))
			else:
				meta["kills_base"] = kills
				if not meta.has("kills_progress"):
					meta["kills_progress"] = 0
		if contract_meta.has(key) and meta.has("deadline") and meta.has("bonus_deadline"):
			if meta != contract_meta[key]:
				contract_meta[key] = meta
			continue
		var limit := contract_time_limit(c)
		if not meta.has("deadline"):
			meta["deadline"] = playtime + limit
		if not meta.has("bonus"):
			meta["bonus"] = int(round(float(c.get("reward", 0)) * 0.25))
		if not meta.has("bonus_deadline"):
			meta["bonus_deadline"] = playtime + limit * 0.5
		contract_meta[key] = meta

	_prune_orphan_system_state()
	recalculate_stats(hull < 0.0)
	_notify()


func use_test_save_paths() -> void:
	save_path = "user://selftest_save.json"
	backup_path = "user://selftest_clone_backup.json"


func use_default_save_paths() -> void:
	save_path = DEFAULT_SAVE_PATH
	backup_path = DEFAULT_BACKUP_PATH


func _write_json_atomic(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("[Game] cannot write save file: %s" % tmp)
		return false
	f.store_string(text)
	f.flush()
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	if dir.file_exists(path):
		dir.remove(path + ".bak")
		dir.rename(path, path + ".bak")
	if dir.rename(tmp, path) != OK:
		push_error("[Game] cannot finalize save file: %s" % path)
		return false
	return true


func save_game() -> bool:
	if not _write_json_atomic(save_path, JSON.stringify(to_dict(), "\t")):
		toast.emit("Save failed", Color("#ff6b6b"))
		return false
	toast.emit("Game saved", Color("#4fd1ff"))
	return true


func clone_backup() -> bool:
	var data := to_dict()
	data["clone_saved_at"] = Time.get_datetime_string_from_system()
	if not _write_json_atomic(backup_path, JSON.stringify(data, "\t")):
		toast.emit("Clone backup failed", Color("#ff6b6b"))
		return false
	toast.emit("Clone backup written", Color("#6ee7a8"))
	return true


func has_clone_backup() -> bool:
	return FileAccess.file_exists(backup_path)


func load_clone_backup() -> bool:
	if not FileAccess.file_exists(backup_path):
		toast.emit("No clone backup found", Color("#ff6b6b"))
		return false
	var f := FileAccess.open(backup_path, FileAccess.READ)
	if f == null:
		toast.emit("Clone backup is unreadable", Color("#ff6b6b"))
		return false
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not (json.data is Dictionary):
		f.close()
		toast.emit("Clone backup is corrupt", Color("#ff6b6b"))
		return false
	f.close()
	from_dict(json.data)
	system_changed.emit(current_system)
	ship_changed.emit(current_ship)
	toast.emit("Clone backup restored", Color("#6ee7a8"))
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		toast.emit("No save file found", Color("#ff6b6b"))
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		toast.emit("Save file is unreadable", Color("#ff6b6b"))
		return false
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not (json.data is Dictionary):
		toast.emit("Save file is corrupt", Color("#ff6b6b"))
		f.close()
		return false
	f.close()
	from_dict(json.data)
	system_changed.emit(current_system)
	ship_changed.emit(current_ship)
	toast.emit("Game loaded", Color("#4fd1ff"))
	return true
