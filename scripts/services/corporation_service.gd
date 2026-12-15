extends RefCounted
## Local NPC corporation: founding, applicant recruitment, salary negotiation,
## fighter/miner pilots, morale, XP, hangar ship assignment, and independent
## mining deliveries with pirate ambush events.

const FOUND_COST := 500
const UPGRADE_COSTS := [0, 1600, 3600]
const MAX_LEVEL := 3
const APPLICANT_ROTATION_INTERVAL := 240.0
const APPLICANT_COUNT := 3
const MINING_CYCLE_SECONDS := 900.0
const AMBUSH_SECONDS := 45.0
const PAYROLL_INTERVAL := 60.0
const DEMAND_SECONDS := 120.0

const FIRST_NAMES := [
	"Ada", "Bram", "Cora", "Dax", "Elin", "Faro", "Gia", "Hale", "Iris", "Jax",
	"Kael", "Lena", "Milo", "Nadia", "Orin", "Pia", "Quin", "Rhea", "Soren", "Tess",
]
const LAST_NAMES := [
	"Vale", "Rourke", "Sato", "Mercer", "Kerr", "Ibarra", "Dunn", "Halcyon", "Voss",
	"Tarrow", "Okoro", "Vane", "Solis", "Pike", "Ward", "Fenn", "Cross", "Lyra",
]
const COMBAT_STYLES := ["gun", "missile", "plasma", "drone"]
const STYLE_LABELS := {
	"gun": "Gunner", "missile": "Missileer", "plasma": "Plasma", "drone": "Drone Handler",
}
const PERSONALITIES := ["loyal", "driven", "cautious", "calm", "greedy"]
const PERSONALITY_INFO := {
	"loyal": { "label": "Loyal", "floor": 0.78, "morale": 82.0, "retreat": 0.24 },
	"driven": { "label": "Driven", "floor": 0.82, "morale": 76.0, "retreat": 0.26 },
	"cautious": { "label": "Cautious", "floor": 0.88, "morale": 74.0, "retreat": 0.42 },
	"calm": { "label": "Calm", "floor": 0.85, "morale": 80.0, "retreat": 0.30 },
	"greedy": { "label": "Greedy", "floor": 0.96, "morale": 66.0, "retreat": 0.34 },
}
const ROLE_LABELS := { "fighter": "Fighter Pilot", "miner": "Mining Pilot" }


func found_corporation(display_name: String = "") -> bool:
	if bool(Game.corp_founded):
		return false
	if Game.credits < FOUND_COST:
		Game.toast.emit("Founding a corporation costs %d cr" % FOUND_COST, Color("#ff6b6b"))
		return false
	Game.credits -= FOUND_COST
	Game.corp_founded = true
	Game.corp_name = display_name.strip_edges() if not display_name.strip_edges().is_empty() \
		else "Wayfarer Combine"
	Game.corp_tag = _make_tag(Game.corp_name)
	Game.corp_level = 1
	Game.corp_seq = maxi(0, int(Game.corp_seq))
	_log("Corporation %s [%s] founded" % [Game.corp_name, Game.corp_tag])
	Game.toast.emit("CORPORATION FOUNDED  //  %s [%s]" % [Game.corp_name, Game.corp_tag],
		Color("#6ee7a8"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func _make_tag(display_name: String) -> String:
	var letters := ""
	for ch in display_name.to_upper():
		if ch >= "A" and ch <= "Z":
			letters += ch
		if letters.length() >= 3:
			break
	return letters if not letters.is_empty() else "CORP"


func upgrade_cost() -> int:
	var level := clampi(int(Game.corp_level), 1, MAX_LEVEL)
	if level >= MAX_LEVEL:
		return 0
	return int(UPGRADE_COSTS[level])


func can_upgrade_corporation() -> bool:
	if not bool(Game.corp_founded):
		return false
	var cost := upgrade_cost()
	return cost > 0 and Game.credits >= cost


func upgrade_corporation() -> bool:
	if not can_upgrade_corporation():
		Game.toast.emit("Corporation upgrade unavailable", Color("#ff6b6b"))
		return false
	var cost := upgrade_cost()
	Game.credits -= cost
	Game.corp_level = clampi(int(Game.corp_level) + 1, 1, MAX_LEVEL)
	_log("Corporation upgraded to level %d" % int(Game.corp_level))
	Game.toast.emit("CORPORATION LEVEL %d  //  crew capacity %d" % [
		int(Game.corp_level), corporation_capacity()], Color("#6ee7a8"))
	Game._notify()
	return true


func corporation_capacity() -> int:
	return 6 + (clampi(int(Game.corp_level), 1, MAX_LEVEL) - 1) * 3


func fighter_cap() -> int:
	return 2 + clampi(int(Game.corp_level), 1, MAX_LEVEL)


func crew_count() -> int:
	return Game.escorts.size() + Game.corp_miners.size()


func applicant_rotation_slot() -> int:
	return int(floor(Game.playtime / APPLICANT_ROTATION_INTERVAL))


func applicant_rotation_seconds_left() -> float:
	return maxf(0.0, APPLICANT_ROTATION_INTERVAL - fmod(Game.playtime, APPLICANT_ROTATION_INTERVAL))


func _station_key(station_key: String = "") -> String:
	if not station_key.is_empty():
		return station_key
	if not String(Game.current_station_key).is_empty():
		return String(Game.current_station_key)
	return "%s:station" % String(Game.current_system)


func available_applicants(station_key: String = "") -> Array:
	var key := _station_key(station_key)
	var slot := applicant_rotation_slot()
	if int(Game.corp_applicant_rotation.get(key, -1)) != slot \
			or not Game.corp_applicants.has(key):
		_generate_applicants(key, slot)
	return Game.corp_applicants.get(key, [])


func _generate_applicants(station_key: String, slot: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("corp_applicants:%s:%d:%d" % [station_key, Game.galaxy_seed, slot])
	var list: Array = []
	var corp_level := clampi(int(Game.corp_level), 1, MAX_LEVEL)
	for i in range(APPLICANT_COUNT):
		var role := "fighter" if i % 2 == 0 else "miner"
		var first := String(FIRST_NAMES[rng.randi() % FIRST_NAMES.size()])
		var last := String(LAST_NAMES[rng.randi() % LAST_NAMES.size()])
		var level := clampi(1 + rng.randi_range(0, 1) + (corp_level - 1), 1, 5)
		var style := String(COMBAT_STYLES[rng.randi() % COMBAT_STYLES.size()])
		var personality := String(PERSONALITIES[rng.randi() % PERSONALITIES.size()])
		var salary_ask := _base_salary(role, level, style, personality, rng)
		var pdata: Dictionary = PERSONALITY_INFO[personality]
		var floor_salary := int(ceil(float(salary_ask) * float(pdata["floor"])))
		var portrait := String(Game.AVATAR_IDS[rng.randi() % Game.AVATAR_IDS.size()])
		list.append({
			"id": "app_%s_%d_%d" % [station_key.hash() & 0xffff, slot, i],
			"role": role,
			"name": "%s %s" % [first, last],
			"portrait": portrait,
			"level": level,
			"combat_style": style,
			"personality": personality,
			"salary_ask": salary_ask,
			"salary_floor": floor_salary,
			"portrait_color": _portrait_color(portrait),
		})
	Game.corp_applicants[station_key] = list
	Game.corp_applicant_rotation[station_key] = slot


func _portrait_color(portrait: String) -> String:
	var colors := {
		"vey": "#4fd1ff", "rine": "#6ee7a8", "toma": "#ffcf6b", "mara": "#ff8a5c",
		"sable": "#c79cff", "ilo": "#9fd8c8", "vex": "#ffb454", "cinder": "#ff6b6b",
	}
	return String(colors.get(portrait, "#4fd1ff"))


func _base_salary(role: String, level: int, style: String, personality: String,
		rng: RandomNumberGenerator) -> int:
	var base := 38.0 if role == "fighter" else 32.0
	if role == "fighter":
		match style:
			"missile": base += 6.0
			"plasma": base += 10.0
			"drone": base += 4.0
		if personality == "greedy":
			base += 8.0
		elif personality == "loyal":
			base -= 4.0
	base += float(level - 1) * 14.0
	base *= rng.randf_range(0.92, 1.12)
	return maxi(15, int(round(base)))


func find_applicant(applicant_id: String, station_key: String = "") -> Dictionary:
	for app in available_applicants(station_key):
		if app is Dictionary and String(app.get("id", "")) == applicant_id:
			return app
	return {}


func negotiation_offer(applicant: Dictionary) -> int:
	var ask := int(applicant.get("salary_ask", 40))
	var low := int(round(float(ask) * 0.85))
	return maxi(1, mini(ask, int(ceil(float(low) / 5.0)) * 5))


func can_hire_applicant(applicant: Dictionary, offered_salary: int) -> bool:
	if not bool(Game.corp_founded):
		return false
	if applicant.is_empty():
		return false
	if crew_count() >= corporation_capacity():
		return false
	if String(applicant.get("role", "fighter")) == "fighter" and Game.escorts.size() >= fighter_cap():
		return false
	if offered_salary < int(applicant.get("salary_floor", 1)):
		return false
	return true


func hire_applicant(station_key: String, applicant_id: String,
		offered_salary: int = -1) -> bool:
	var key := _station_key(station_key)
	var applicant := find_applicant(applicant_id, key)
	if applicant.is_empty():
		return false
	var offer := int(applicant.get("salary_ask", 0)) if offered_salary < 0 else offered_salary
	if not bool(Game.corp_founded):
		Game.toast.emit("Found a corporation before recruiting pilots", Color("#ff6b6b"))
		return false
	if offer < int(applicant.get("salary_floor", 0)):
		Game.toast.emit("%s rejected the offer (wants at least %d cr/min)" % [
			String(applicant.get("name", "Applicant")), int(applicant.get("salary_floor", 0))],
			Color("#ff6b6b"))
		return false
	if not can_hire_applicant(applicant, offer):
		var reason := "Crew roster is full"
		if String(applicant.get("role", "")) == "fighter" and Game.escorts.size() >= fighter_cap():
			reason = "Fighter wing is full (upgrade the corporation to expand)"
		Game.toast.emit(reason, Color("#ff6b6b"))
		return false
	Game.corp_seq += 1
	var record := _make_pilot_from_applicant(applicant, offer)
	if String(applicant.get("role", "fighter")) == "miner":
		Game.corp_miners.append(record)
	else:
		Game.escorts.append(record)
	var list: Array = Game.corp_applicants.get(key, [])
	list.erase(applicant)
	Game.corp_applicants[key] = list
	_log("Recruited %s (%s, %s) at %d cr/min" % [
		String(record["name"]), role_label(String(record["role"])),
		style_label(String(record["combat_style"])), int(record["salary"])])
	Game.toast.emit("%s JOINED THE CORPORATION  //  %s  //  %d cr/min" % [
		String(record["name"]).to_upper(), role_label(String(record["role"])).to_upper(),
		int(record["salary"])], Color("#6ee7a8"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func _make_pilot_from_applicant(applicant: Dictionary, salary: int) -> Dictionary:
	var role := String(applicant.get("role", "fighter"))
	var personality := String(applicant.get("personality", "calm"))
	var pdata: Dictionary = PERSONALITY_INFO.get(personality, PERSONALITY_INFO["calm"])
	var record := {
		"id": "pilot_%d" % int(Game.corp_seq),
		"role": role,
		"name": String(applicant.get("name", "Pilot")),
		"portrait": String(applicant.get("portrait", "vey")),
		"level": int(applicant.get("level", 1)),
		"xp": 0.0,
		"combat_style": String(applicant.get("combat_style", "gun")),
		"personality": personality,
		"salary": salary,
		"morale": float(pdata.get("morale", 75.0)),
		"assigned_ship": "",
		"assigned_miner": "",
		"demand_salary": 0,
		"demand_timer": 0.0,
	}
	if role == "miner":
		record["system_id"] = String(Game.current_system)
		record["cycle_timer"] = mining_cycle_seconds()
		record["status"] = "mining"
		record["cargo_ore"] = _pick_system_ore(String(Game.current_system), record["id"])
		record["cargo_amount"] = 0
		record["ambush"] = false
		record["ambush_timer"] = 0.0
		record["delivered_total"] = 0
		record["lost"] = false
	return record


func create_commissioned_escort() -> Dictionary:
	Game.corp_seq += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("legacy_escort:%d:%d" % [Game.galaxy_seed, int(Game.corp_seq)])
	var first := String(FIRST_NAMES[rng.randi() % FIRST_NAMES.size()])
	var last := String(LAST_NAMES[rng.randi() % LAST_NAMES.size()])
	var style := String(COMBAT_STYLES[rng.randi() % COMBAT_STYLES.size()])
	var personality := String(PERSONALITIES[rng.randi() % PERSONALITIES.size()])
	var pdata: Dictionary = PERSONALITY_INFO[personality]
	var record := {
		"id": "pilot_%d" % int(Game.corp_seq),
		"role": "fighter",
		"name": "%s %s" % [first, last],
		"portrait": String(Game.AVATAR_IDS[rng.randi() % Game.AVATAR_IDS.size()]),
		"level": 1,
		"xp": 0.0,
		"combat_style": style,
		"personality": personality,
		"salary": 45,
		"morale": float(pdata.get("morale", 75.0)),
		"assigned_ship": "",
		"assigned_miner": "",
		"demand_salary": 0,
		"demand_timer": 0.0,
	}
	return record


func role_label(role: String) -> String:
	return String(ROLE_LABELS.get(role, role.capitalize()))


func style_label(style: String) -> String:
	return String(STYLE_LABELS.get(style, style.capitalize()))


func personality_label(personality: String) -> String:
	return String((PERSONALITY_INFO.get(personality, {}) as Dictionary).get("label", personality.capitalize()))


func ensure_pilot_defaults(record: Dictionary, fallback_role: String = "fighter") -> void:
	if not record.has("id") or String(record.get("id", "")).is_empty():
		Game.corp_seq += 1
		record["id"] = "pilot_%d" % int(Game.corp_seq)
	if not record.has("role"):
		record["role"] = fallback_role
	if not record.has("portrait"):
		record["portrait"] = String(Game.AVATAR_IDS[absi(String(record.get("name", "Pilot")).hash()) % Game.AVATAR_IDS.size()])
	if not record.has("level"):
		record["level"] = 1
	if not record.has("xp"):
		record["xp"] = 0.0
	if not record.has("combat_style"):
		record["combat_style"] = "gun"
	if not record.has("personality"):
		record["personality"] = "calm"
	if not record.has("salary"):
		record["salary"] = 45 if String(record.get("role", "fighter")) == "fighter" else 40
	if not record.has("morale"):
		record["morale"] = 75.0
	if not record.has("assigned_ship"):
		record["assigned_ship"] = ""
	if not record.has("assigned_miner"):
		record["assigned_miner"] = ""
	if not record.has("demand_salary"):
		record["demand_salary"] = 0
	if not record.has("demand_timer"):
		record["demand_timer"] = 0.0
	if String(record.get("role", "fighter")) == "miner":
		if not record.has("system_id"):
			record["system_id"] = String(Game.current_system)
		if not record.has("cycle_timer"):
			record["cycle_timer"] = mining_cycle_seconds()
		if not record.has("status"):
			record["status"] = "mining"
		if not record.has("cargo_ore"):
			record["cargo_ore"] = _pick_system_ore(String(record.get("system_id", Game.current_system)), String(record.get("id", "")))
		if not record.has("cargo_amount"):
			record["cargo_amount"] = 0
		if not record.has("ambush"):
			record["ambush"] = false
		if not record.has("ambush_timer"):
			record["ambush_timer"] = 0.0
		if not record.has("delivered_total"):
			record["delivered_total"] = 0
		if not record.has("lost"):
			record["lost"] = false
	if not record.has("damage"):
		var stats := pilot_stats(record)
		record["damage"] = float(stats.get("damage", 5.0))


func normalize_all() -> void:
	for record in Game.escorts:
		if record is Dictionary:
			ensure_pilot_defaults(record, "fighter")
	for record in Game.corp_miners:
		if record is Dictionary:
			ensure_pilot_defaults(record, "miner")
	if String(Game.corp_tag).is_empty() and bool(Game.corp_founded):
		Game.corp_tag = _make_tag(String(Game.corp_name))


func find_pilot(pilot_id: String) -> Dictionary:
	if pilot_id.is_empty():
		return {}
	for record in Game.escorts:
		if record is Dictionary and String(record.get("id", "")) == pilot_id:
			return record
	for record in Game.corp_miners:
		if record is Dictionary and String(record.get("id", "")) == pilot_id:
			return record
	return {}


func pilot_stats(record: Dictionary) -> Dictionary:
	var role := String(record.get("role", "fighter"))
	var level := maxi(1, int(record.get("level", 1)))
	var style := String(record.get("combat_style", "gun"))
	var personality := String(record.get("personality", "calm"))
	var pdata: Dictionary = PERSONALITY_INFO.get(personality, PERSONALITY_INFO["calm"])
	var damage := 4.2 + float(level) * 1.35
	var accuracy := 0.72 + float(level) * 0.018
	var hp_max := 58.0 + float(level) * 10.0
	var speed := 205.0 + float(level) * 4.0
	match style:
		"missile":
			damage *= 1.14
			accuracy += 0.04
		"plasma":
			damage *= 1.30
			accuracy -= 0.04
		"drone":
			damage *= 0.88
			accuracy += 0.10
			speed += 12.0
		"gun":
			damage *= 1.0
	hp_max += maxf(0.0, float(record.get("morale", 75.0)) - 50.0) * 0.12
	var assigned_ship := String(record.get("assigned_ship", ""))
	if not assigned_ship.is_empty():
		var ship := DB.ship_data(assigned_ship)
		var size_id := String(ship.get("size", "s"))
		var size_rank := ["s", "m", "l", "xl"].find(size_id)
		var mult: float = [1.0, 1.18, 1.42, 1.70][clampi(size_rank, 0, 3)]
		damage *= mult
		hp_max *= mult
	if role == "miner":
		damage = 1.5
		hp_max *= 0.85
		speed = 150.0
	return {
		"damage": damage,
		"accuracy": clampf(accuracy, 0.35, 0.96),
		"hp_max": hp_max,
		"speed": speed,
		"retreat_at": float(pdata.get("retreat", 0.30)),
		"combat_style": style,
	}


func pilot_damage(pilot_id: String) -> float:
	var rec := find_pilot(pilot_id)
	if rec.is_empty():
		return 5.0
	return float(rec.get("damage", pilot_stats(rec).get("damage", 5.0)))


func pilot_retreat_threshold(pilot_id: String) -> float:
	var rec := find_pilot(pilot_id)
	if rec.is_empty():
		return 0.30
	return float(pilot_stats(rec).get("retreat_at", 0.30))


func award_pilot_xp(pilot_id: String, amount: float) -> void:
	var rec := find_pilot(pilot_id)
	if rec.is_empty() or amount <= 0.0:
		return
	rec["xp"] = float(rec.get("xp", 0.0)) + amount
	var leveled := false
	while true:
		var level := maxi(1, int(rec.get("level", 1)))
		var need := float(level * 100)
		if float(rec["xp"]) < need or level >= 8:
			break
		rec["xp"] = float(rec["xp"]) - need
		rec["level"] = level + 1
		rec["damage"] = float(pilot_stats(rec).get("damage", 5.0))
		leveled = true
	if leveled:
		_log("%s reached level %d" % [String(rec.get("name", "Pilot")), int(rec.get("level", 1))])
		Game.toast.emit("%s PROMOTED TO LEVEL %d" % [
			String(rec.get("name", "PILOT")).to_upper(), int(rec.get("level", 1))], Color("#ffcf6b"))
		Game._notify()


func spare_hulls() -> Array:
	var assigned: Dictionary = {}
	for rec in Game.escorts + Game.corp_miners:
		if rec is Dictionary:
			var sid := String(rec.get("assigned_ship", ""))
			if not sid.is_empty():
				assigned[sid] = true
	var out: Array = []
	for sid in Game.owned_ships:
		var id := String(sid)
		if id != String(Game.current_ship) and not assigned.has(id) and id not in out:
			out.append(id)
	return out


func assign_ship(pilot_id: String, ship_id: String) -> bool:
	var rec := find_pilot(pilot_id)
	if rec.is_empty():
		return false
	if ship_id.is_empty():
		return unassign_ship(pilot_id)
	if ship_id == String(Game.current_ship) or ship_id not in Game.owned_ships:
		Game.toast.emit("That hull is not available", Color("#ff6b6b"))
		return false
	for other in Game.escorts + Game.corp_miners:
		if other is Dictionary and String(other.get("assigned_ship", "")) == ship_id:
			Game.toast.emit("That hull is already assigned", Color("#ff6b6b"))
			return false
	var old := String(rec.get("assigned_ship", ""))
	if not old.is_empty():
		_return_hull(old)
	Game.owned_ships.erase(ship_id)
	Game._remove_ship_from_all_storage(ship_id)
	rec["assigned_ship"] = ship_id
	rec["damage"] = float(pilot_stats(rec).get("damage", 5.0))
	_log("%s assigned %s" % [String(rec.get("name", "Pilot")), DB.ship_name(ship_id)])
	Game.toast.emit("%s ASSIGNED  //  %s" % [
		String(rec.get("name", "Pilot")).to_upper(), DB.ship_name(ship_id).to_upper()], Color("#4fd1ff"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func unassign_ship(pilot_id: String) -> bool:
	var rec := find_pilot(pilot_id)
	if rec.is_empty() or String(rec.get("assigned_ship", "")).is_empty():
		return false
	var ship_id := String(rec["assigned_ship"])
	rec["assigned_ship"] = ""
	_return_hull(ship_id)
	Game.toast.emit("%s returned to the hangar" % DB.ship_name(ship_id), Color("#7f90a8"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func _return_hull(ship_id: String) -> void:
	if ship_id.is_empty() or ship_id == String(Game.current_ship):
		return
	if ship_id not in Game.owned_ships:
		Game.owned_ships.append(ship_id)


func cycle_miner_assignment(pilot_id: String) -> String:
	var rec := find_pilot(pilot_id)
	if rec.is_empty() or String(rec.get("role", "fighter")) != "fighter":
		return ""
	var options: Array = [""]
	for miner in Game.corp_miners:
		if miner is Dictionary:
			options.append(String(miner.get("id", "")))
	var current := String(rec.get("assigned_miner", ""))
	var idx := maxi(0, options.find(current))
	var next_id := String(options[(idx + 1) % options.size()])
	rec["assigned_miner"] = next_id
	if next_id.is_empty():
		Game.toast.emit("%s returned to wing escort" % String(rec.get("name", "Pilot")), Color("#7f90a8"))
	else:
		var miner := find_pilot(next_id)
		Game.toast.emit("%s ordered to escort %s" % [
			String(rec.get("name", "Pilot")), String(miner.get("name", "Miner"))], Color("#4fd1ff"))
	Game._notify()
	return next_id


func assign_escorts_to_miner(miner_id: String, count: int = 1) -> int:
	var assigned := 0
	for rec in Game.escorts:
		if rec is Dictionary and count > 0 and String(rec.get("assigned_miner", "")).is_empty():
			rec["assigned_miner"] = miner_id
			assigned += 1
			count -= 1
	return assigned


func assigned_escort_count(miner_id: String) -> int:
	var count := 0
	for rec in Game.escorts:
		if rec is Dictionary and String(rec.get("assigned_miner", "")) == miner_id:
			count += 1
	return count


func accept_crew_demand(pilot_id: String) -> bool:
	var rec := find_pilot(pilot_id)
	if rec.is_empty() or int(rec.get("demand_salary", 0)) <= 0:
		return false
	rec["salary"] = int(rec["demand_salary"])
	rec["demand_salary"] = 0
	rec["demand_timer"] = 0.0
	rec["morale"] = maxf(float(rec.get("morale", 60.0)), 68.0)
	_log("%s pay raise accepted (%d cr/min)" % [String(rec.get("name", "Pilot")), int(rec["salary"])])
	Game.toast.emit("PAY RAISE ACCEPTED  //  %s" % String(rec.get("name", "Pilot")).to_upper(), Color("#6ee7a8"))
	Game._notify()
	return true


func dismiss_pilot(pilot_id: String) -> bool:
	var rec := find_pilot(pilot_id)
	if rec.is_empty():
		return false
	var ship_id := String(rec.get("assigned_ship", ""))
	if not ship_id.is_empty():
		_return_hull(ship_id)
	Game.escorts.erase(rec)
	Game.corp_miners.erase(rec)
	_log("Dismissed %s" % String(rec.get("name", "Pilot")))
	Game.toast.emit("%s left the corporation" % String(rec.get("name", "Pilot")), Color("#7f90a8"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func report_pilot_lost(pilot_id: String, reason: String = "destroyed in battle") -> bool:
	var rec := find_pilot(pilot_id)
	if rec.is_empty():
		return false
	var had_ship := String(rec.get("assigned_ship", ""))
	Game.escorts.erase(rec)
	Game.corp_miners.erase(rec)
	var msg := "%s lost (%s)" % [String(rec.get("name", "Pilot")), reason]
	if not had_ship.is_empty():
		msg += "  //  %s lost" % DB.ship_name(had_ship)
	_log(msg)
	Game.toast.emit("CREW LOST  //  " + msg, Color("#ff6b6b"))
	Game.corp_roster_changed.emit()
	Game._notify()
	return true


func resolve_pilot_loss_if_present(pilot_id: String, reason: String = "destroyed in battle") -> bool:
	return report_pilot_lost(pilot_id, reason)


func payroll() -> int:
	var total := 0
	for rec in Game.escorts:
		if rec is Dictionary:
			total += int(rec.get("salary", 45))
		else:
			total += 45
	for rec in Game.corp_miners:
		if rec is Dictionary:
			total += int(rec.get("salary", 40))
		else:
			total += 40
	return total


func mining_cycle_seconds() -> float:
	var corp_cfg = DB.balance.get("corporation", {})
	if corp_cfg is Dictionary:
		return maxf(30.0, float((corp_cfg as Dictionary).get("mining_cycle_seconds", MINING_CYCLE_SECONDS)))
	return MINING_CYCLE_SECONDS


func _pick_system_ore(system_id: String, seed_text: String) -> String:
	var data := DB.system_data(system_id)
	var weights: Dictionary = {}
	var belts: Array = data.get("belts", [])
	if not belts.is_empty() and belts[0] is Dictionary:
		var raw = (belts[0] as Dictionary).get("weights", {})
		if raw is Dictionary:
			weights = raw
	if weights.is_empty():
		return "hematite"
	var keys: Array = weights.keys()
	keys.sort()
	var idx := absi(hash("%s:%s:%s" % [system_id, seed_text, str(Game.galaxy_seed)])) % keys.size()
	return String(keys[idx])


func _roll_miner_ambush(rec: Dictionary) -> bool:
	var system_id := String(rec.get("system_id", Game.current_system))
	var data := DB.system_data(system_id)
	var risk := clampf(float(data.get("risk", 0.0)) + float(Game.system_risk(system_id)), 0.0, 1.0)
	var tier := int(data.get("tier", 0))
	var chance := clampf(0.06 + risk * 0.45 + float(tier) * 0.015, 0.06, 0.55)
	var escorts := assigned_escort_count(String(rec.get("id", "")))
	chance *= clampf(1.0 - 0.22 * float(escorts), 0.15, 1.0)
	if float(Game.corp_forced_ambush_chance) >= 0.0:
		chance = float(Game.corp_forced_ambush_chance)
	return randf() < chance


func force_miner_ambush(miner_id: String) -> bool:
	var rec := find_pilot(miner_id)
	if rec.is_empty() or String(rec.get("role", "")) != "miner":
		return false
	if bool(rec.get("ambush", false)):
		return false
	_begin_ambush(rec)
	return true


func _begin_ambush(rec: Dictionary) -> void:
	rec["ambush"] = true
	rec["status"] = "ambushed"
	rec["ambush_timer"] = AMBUSH_SECONDS
	var system_id := String(rec.get("system_id", Game.current_system))
	var data := DB.system_data(system_id)
	var tier := int(data.get("tier", 1))
	var count := clampi(1 + tier / 2 + int(rec.get("level", 1)) / 3, 1, 4)
	rec["ambush_count"] = count
	_log("%s ambushed in %s" % [String(rec.get("name", "Miner")), system_id])
	Game.toast.emit("CORP MINER AMBUSHED  //  %s  //  %s" % [
		String(rec.get("name", "Miner")).to_upper(), String(data.get("name", system_id)).to_upper()],
		Color("#ff6b6b"))
	Game.corp_miner_ambushed.emit(String(rec.get("id", "")), system_id, count)
	Game._notify()


func _deliver_miner_cargo(rec: Dictionary) -> bool:
	var system_id := String(rec.get("system_id", Game.current_system))
	var ore := String(rec.get("cargo_ore", "hematite"))
	if ore.is_empty():
		ore = "hematite"
	var amount := maxi(1, int(rec.get("cargo_amount", 0)))
	if amount <= 0:
		var level := maxi(1, int(rec.get("level", 1)))
		amount = 8 + level * 3 + int(maxf(0.0, float(rec.get("morale", 70.0)) - 50.0) * 0.08)
		var ship_id := String(rec.get("assigned_ship", ""))
		if not ship_id.is_empty():
			var size_id := String(DB.ship_data(ship_id).get("size", "s"))
			var rank := ["s", "m", "l", "xl"].find(size_id)
			amount += [0, 4, 8, 14][clampi(rank, 0, 3)]
	var volume := maxi(1, DB.item_volume(ore))
	var free_units := int(floor(float(Game.storage_free(system_id)) / float(volume)))
	if free_units < amount:
		# Storage full: keep the cargo and try again later.
		rec["cargo_amount"] = amount
		rec["cycle_timer"] = 60.0
		return false
	var store := Game._storage_for(system_id)
	store[ore] = int(store.get(ore, 0)) + amount
	rec["delivered_total"] = int(rec.get("delivered_total", 0)) + amount
	rec["cargo_amount"] = 0
	rec["cycle_timer"] = mining_cycle_seconds()
	rec["status"] = "mining"
	rec["ambush"] = false
	rec["ambush_timer"] = 0.0
	rec["cargo_ore"] = _pick_system_ore(system_id, "%s:%d" % [
		String(rec.get("id", "")), int(rec.get("delivered_total", 0))])
	award_pilot_xp(String(rec.get("id", "")), 30.0)
	_log("%s delivered %d %s to %s storage" % [
		String(rec.get("name", "Miner")), amount, DB.item_name(ore),
		String(DB.system_data(system_id).get("name", system_id))])
	if system_id == String(Game.current_system) or randf() < 0.25:
		Game.toast.emit("CORP MINER DELIVERY  //  %s x%d  //  %s" % [
			DB.item_name(ore).to_upper(), amount,
			String(DB.system_data(system_id).get("name", system_id)).to_upper()], Color("#6ee7a8"))
	Game._notify()
	return true


func resolve_miner_ambush(miner_id: String, success: bool) -> bool:
	var rec := find_pilot(miner_id)
	if rec.is_empty() or String(rec.get("role", "")) != "miner":
		return false
	if not bool(rec.get("ambush", false)):
		return false
	if success:
		if not _deliver_miner_cargo(rec):
			# Delivery failed but the pilot survived and keeps mining.
			rec["ambush"] = false
			rec["status"] = "mining"
			rec["ambush_timer"] = 0.0
		rec["morale"] = minf(100.0, float(rec.get("morale", 70.0)) + 6.0)
		award_pilot_xp(miner_id, 50.0)
		_log("%s survived pirate ambush" % String(rec.get("name", "Miner")))
		Game.toast.emit("MINER DEFENDED  //  %s" % String(rec.get("name", "Miner")).to_upper(),
			Color("#6ee7a8"))
	else:
		report_pilot_lost(miner_id, "lost to pirates on a mining run")
	Game._notify()
	return true


func _assigned_fighter_power(miner_id: String) -> float:
	var power := 0.0
	for rec in Game.escorts:
		if rec is Dictionary and String(rec.get("assigned_miner", "")) == miner_id:
			var stats := pilot_stats(rec)
			power += float(stats.get("damage", 5.0)) * float(rec.get("level", 1)) * 0.5
	return power


func _auto_resolve_ambush(rec: Dictionary) -> bool:
	var system_id := String(rec.get("system_id", Game.current_system))
	var tier := int(DB.system_data(system_id).get("tier", 0))
	var defense := _assigned_fighter_power(String(rec.get("id", "")))
	var threshold := 5.0 + float(tier) * 4.0 + float(int(rec.get("ambush_count", 1))) * 3.0
	if system_id != String(Game.current_system) and defense >= threshold:
		resolve_miner_ambush(String(rec.get("id", "")), true)
		return true
	resolve_miner_ambush(String(rec.get("id", "")), false)
	return true


func tick(delta: float) -> void:
	Game.corp_pay_timer -= delta
	if Game.corp_pay_timer <= 0.0:
		Game.corp_pay_timer += PAYROLL_INTERVAL
		_tick_morale(PAYROLL_INTERVAL)
	for rec in Game.corp_miners.duplicate():
		if not (rec is Dictionary):
			continue
		if bool(rec.get("ambush", false)):
			rec["ambush_timer"] = float(rec.get("ambush_timer", AMBUSH_SECONDS)) - delta
			if float(rec["ambush_timer"]) <= 0.0:
				_auto_resolve_ambush(rec)
			continue
		rec["cycle_timer"] = float(rec.get("cycle_timer", mining_cycle_seconds())) - delta
		if float(rec["cycle_timer"]) <= 0.0:
			if _roll_miner_ambush(rec):
				_begin_ambush(rec)
			else:
				if not _deliver_miner_cargo(rec):
					pass


func _tick_morale(delta: float) -> void:
	for rec in (Game.escorts + Game.corp_miners).duplicate():
		if not (rec is Dictionary):
			continue
		var delta_morale := -6.0 if int(Game.unpaid_wages) > 0 else 0.5
		rec["morale"] = clampf(float(rec.get("morale", 75.0)) + delta_morale, 0.0, 100.0)
		if int(rec.get("demand_salary", 0)) > 0:
			rec["demand_timer"] = float(rec.get("demand_timer", DEMAND_SECONDS)) - delta
			if float(rec["demand_timer"]) <= 0.0:
				var leaving: Dictionary = rec
				var who := String(leaving.get("name", "Pilot"))
				var ship_id := String(leaving.get("assigned_ship", ""))
				if not ship_id.is_empty():
					_return_hull(ship_id)
				Game.escorts.erase(leaving)
				Game.corp_miners.erase(leaving)
				_log("%s left the corporation over pay" % who)
				Game.toast.emit("%s LEFT THE CORPORATION  //  unpaid or unhappy" % who.to_upper(),
					Color("#ff6b6b"))
				Game.corp_roster_changed.emit()
		elif float(rec.get("morale", 75.0)) <= 25.0:
			var raise := int(ceil(float(rec.get("salary", 40)) * 1.25))
			rec["demand_salary"] = raise
			rec["demand_timer"] = DEMAND_SECONDS
			_log("%s demands a raise to %d cr/min" % [String(rec.get("name", "Pilot")), raise])
			Game.toast.emit("PAY DEMAND  //  %s wants %d cr/min" % [
				String(rec.get("name", "Pilot")).to_upper(), raise], Color("#ffcf6b"))
	Game._notify()


func log_entries(limit: int = 8) -> Array:
	if limit <= 0:
		return []
	return Game.corp_log.slice(0, mini(limit, Game.corp_log.size()))


func _log(text: String) -> void:
	if text.is_empty():
		return
	Game.corp_log.push_front(text)
	while Game.corp_log.size() > 24:
		Game.corp_log.pop_back()
