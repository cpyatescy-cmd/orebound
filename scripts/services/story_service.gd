extends RefCounted
## Story domain: the First Light introduction and the three long arcs.
##
## The four storylines are data-driven from data/storylines.json. First Light
## teaches controls, characters and world lore, and unlocks the Quiet Signal,
## the Cinder War and the Freeholder Ledger. Each chapter can expose a normal
## contract on the board, a world signal node, a war front or a station need.
## State lives in Game.story_state so save/load, reset and the UI all read the
## same source of truth.

const SUPPLY_ITEMS := ["food", "water", "medicine", "fuel_cell"]


func reset_state() -> void:
	Game.story_state = {}
	ensure_state()
	refresh_war()


func ensure_state() -> void:
	var st: Dictionary = Game.story_state
	var expected_sites := 0
	var expected_fronts := 0
	for story in DB.storylines:
		expected_sites += (story.get("signal_sites", []) as Array).size()
		expected_fronts += (story.get("war_fronts", []) as Array).size()
	var systems_ready := true
	var station_table = st.get("stations", null)
	if station_table is Dictionary:
		for system_id in DB.systems.keys():
			if not (station_table as Dictionary).has(String(system_id)):
				systems_ready = false
				break
	else:
		systems_ready = false
	if bool(st.get("initialized", false)) and int(st.get("schema", 0)) == 1 \
			and systems_ready \
			and int(st.get("story_count", 0)) >= DB.storylines.size() \
			and int(st.get("site_count", 0)) >= expected_sites \
			and int(st.get("front_count", 0)) >= expected_fronts \
			and st.get("progress", null) is Dictionary \
			and st.get("flags", null) is Dictionary \
			and st.get("codex", null) is Array \
			and st.get("choices", null) is Dictionary \
			and st.get("signal_sites", null) is Dictionary \
			and st.get("signal_scanned", null) is Array \
			and st.get("seen_dialogue", null) is Array \
			and st.get("contract_prompt_count", null) is Dictionary \
			and st.get("war", null) is Dictionary \
			and st.get("stations", null) is Dictionary:
		return
	if not (st.get("progress", null) is Dictionary):
		st["progress"] = {}
	if not (st.get("flags", null) is Dictionary):
		st["flags"] = {}
	if not (st.get("codex", null) is Array):
		st["codex"] = []
	if not (st.get("choices", null) is Dictionary):
		st["choices"] = {}
	if not (st.get("signal_sites", null) is Dictionary):
		st["signal_sites"] = {}
	if not (st.get("signal_scanned", null) is Array):
		st["signal_scanned"] = []
	if not (st.get("seen_dialogue", null) is Array):
		st["seen_dialogue"] = []
	if not (st.get("contract_prompt_count", null) is Dictionary):
		st["contract_prompt_count"] = {}
	if not st.has("last_docked_prompt"):
		st["last_docked_prompt"] = -90.0
	if not st.has("docked_prompt_count"):
		st["docked_prompt_count"] = 0
	if not (st.get("war", null) is Dictionary):
		st["war"] = {}
	if not (st.get("stations", null) is Dictionary):
		st["stations"] = {}
	if not st.has("war_phase"):
		st["war_phase"] = 0
	if not st.has("war_kills"):
		st["war_kills"] = 0
	if not st.has("station_supply"):
		st["station_supply"] = 0
	if not st.has("war_resolution"):
		st["war_resolution"] = ""

	for story in DB.storylines:
		var sid := String(story.get("id", ""))
		var chapters: Array = story.get("chapters", [])
		if not st.progress.has(sid):
			st.progress[sid] = 0
		st.progress[sid] = clampi(int(st.progress[sid]), 0, chapters.size())
		for site in story.get("signal_sites", []):
			var node_id := String(site.get("id", ""))
			if node_id.is_empty():
				continue
			if not st.signal_sites.has(node_id):
				st.signal_sites[node_id] = {
					"id": node_id,
					"system": String(site.get("system", "")),
					"x": float(site.get("x", 0.0)),
					"y": float(site.get("y", 0.0)),
					"name": String(site.get("name", "Signal Echo")),
					"story": sid,
					"scanned": false,
				}
		for front in story.get("war_fronts", []):
			var system_id := String(front.get("system", ""))
			if system_id.is_empty():
				continue
			if not st.war.has(system_id):
				st.war[system_id] = {
					"system": system_id,
					"base_intensity": float(front.get("base_intensity", 0.3)),
					"intensity": 0.0,
					"target_intensity": 0.0,
					"controller": String(front.get("controller", "contest")),
					"phase": 0,
					"battles": 0,
				}

	# Older saves predate the First Light introduction. If a pilot already made
	# progress in a long arc, do not lock them out of their own run.
	var legacy_story_active := false
	for legacy_id in ["quiet_signal", "cinder_war", "freeholder_ledger"]:
		if int(st.progress.get(String(legacy_id), 0)) > 0:
			legacy_story_active = true
	if legacy_story_active and not bool(st.flags.get("intro_campaign_complete", false)):
		st.flags["intro_campaign_complete"] = true

	for system_id in st.stations.keys().duplicate():
		if DB.system_data(String(system_id)).is_empty():
			st.stations.erase(system_id)
	for system_id in st.war.keys().duplicate():
		if DB.system_data(String(system_id)).is_empty():
			st.war.erase(system_id)
	for node_id in st.signal_sites.keys().duplicate():
		var node: Dictionary = st.signal_sites[node_id]
		if DB.system_data(String(node.get("system", ""))).is_empty():
			st.signal_sites.erase(node_id)
			st.signal_scanned.erase(node_id)

	for sid in DB.systems.keys():
		var system_id := String(sid)
		if st.stations.has(system_id):
			var existing: Dictionary = st.stations[system_id]
			if not (existing.get("needs", null) is Dictionary):
				existing["needs"] = _default_needs()
			continue
		var profile := DB.station_profile(system_id)
		var needs: Dictionary = profile.get("needs", _default_needs())
		st.stations[system_id] = {
			"prosperity": float(profile.get("prosperity", 50.0)),
			"morale": float(profile.get("morale", 50.0)),
			"population": int(profile.get("population", 1)),
			"charter": String(profile.get("charter", DB.system_faction(system_id))),
			"needs": needs.duplicate(true),
			"supplied": 0,
			"last_event": 0.0,
		}

	st["initialized"] = true
	st["schema"] = 1
	st["system_count"] = DB.systems.size()
	st["story_count"] = DB.storylines.size()
	st["site_count"] = st.signal_sites.size()
	st["front_count"] = st.war.size()
	Game.story_state = st


func _default_needs() -> Dictionary:
	return { "food": 0.2, "water": 0.2, "medicine": 0.2, "fuel": 0.2 }


# ------------------------------------------------------------------ story flags

func has_flag(flag: String) -> bool:
	if flag.is_empty():
		return false
	ensure_state()
	return bool(Game.story_state.flags.get(flag, false))


func set_flag(flag: String) -> void:
	if flag.is_empty():
		return
	ensure_state()
	if bool(Game.story_state.flags.get(flag, false)):
		return
	Game.story_state.flags[flag] = true
	if flag.begins_with("cinder_"):
		refresh_war()


func choice_made(story_id: String) -> String:
	ensure_state()
	return String(Game.story_state.choices.get(story_id, ""))


func has_codex(entry_id: String) -> bool:
	ensure_state()
	return entry_id in Game.story_state.codex


func unlock_codex(entry_id: String) -> void:
	if entry_id.is_empty() or has_codex(entry_id):
		return
	if DB.codex_by_id(entry_id).is_empty():
		return
	Game.story_state.codex.append(entry_id)
	var entry := DB.codex_by_id(entry_id)
	Game.toast.emit("CODEX  //  %s" % String(entry.get("title", entry_id)), Color("#c79cff"))
	Game.changed.emit()


func codex_entries() -> Array:
	ensure_state()
	var out: Array = []
	for id in Game.story_state.codex:
		var entry := DB.codex_by_id(String(id))
		if not entry.is_empty():
			out.append(entry)
	return out


# ------------------------------------------------------------------ story chapters / contracts

func chapter_index(story_id: String) -> int:
	ensure_state()
	return int(Game.story_state.progress.get(story_id, 0))


func story_unlocked(story_id: String) -> bool:
	var story := DB.storyline_by_id(story_id)
	if story.is_empty():
		return false
	var flag := String(story.get("unlock_flag", ""))
	if not flag.is_empty() and not has_flag(flag):
		return false
	var flag_list = story.get("unlock_flags", [])
	if flag_list is Array:
		for required in flag_list:
			if not has_flag(String(required)):
				return false
	var campaign := String(story.get("unlock_campaign", ""))
	if not campaign.is_empty() and campaign not in Game.campaign_completed:
		return false
	return true


func story_unlock_text(story_id: String) -> String:
	return String(DB.storyline_by_id(story_id).get("unlock_text", "Continue the campaign."))


func current_chapter(story_id: String) -> Dictionary:
	return DB.story_chapter(story_id, chapter_index(story_id))


func story_contract_id(story_id: String, index: int) -> String:
	return "story_%s_%d" % [story_id, index + 1]


func chapter_contract(story_id: String) -> Dictionary:
	return DB.contract_by_id(story_contract_id(story_id, chapter_index(story_id)))


func ensure_chapter_missions() -> void:
	ensure_state()
	_prune_story_contracts()
	for story in DB.storylines:
		var sid := String(story.get("id", ""))
		if not story_unlocked(sid):
			continue
		var index := chapter_index(sid)
		var chapter := DB.story_chapter(sid, index)
		if chapter.is_empty() or chapter.has("choices"):
			continue
		var mission: Dictionary = chapter.get("mission", {})
		if mission.is_empty():
			continue
		var cid := story_contract_id(sid, index)
		if cid in Game.active_contracts or cid in Game.completed_contracts:
			continue
		if cid in Game.failed_contracts:
			Game.failed_contracts.erase(cid)
		if not DB.contract_by_id(cid).is_empty():
			continue
		var objective: Dictionary = chapter.get("objective", {})
		var objective_type := String(objective.get("type", ""))
		var target_system := String(mission.get("system", ""))
		if objective_type == "system" and target_system.is_empty():
			target_system = String(objective.get("id", ""))
		var contract := {
			"id": cid,
			"type": "story",
			"story": true,
			"story_id": sid,
			"story_chapter": index,
			"tier": int(mission.get("tier", chapter.get("tier", 1))),
			"title": String(mission.get("title", chapter.get("name", "Story Mission"))),
			"desc": String(mission.get("desc", chapter.get("text", ""))),
			"item": String(objective.get("item", "")),
			"amount": maxi(1, int(objective.get("amount", 1))),
			"system": target_system,
			"reward": int(mission.get("reward", 1200)),
			"rep": int(mission.get("rep", 3)),
			"time_limit": float(mission.get("time_limit", 999999.0)),
			"requires": [],
			"objective": objective.duplicate(true),
		}
		Game.dynamic_contracts.append(contract)
		DB.contracts.append(contract)
		DB._contract_index[cid] = contract
		Game.toast.emit("STORY MISSION POSTED  //  %s" % String(contract["title"]), Color("#c79cff"))
		Game.changed.emit()


func _prune_story_contracts() -> void:
	var keep_dynamic: Array = []
	for c in Game.dynamic_contracts:
		if c is Dictionary and bool(c.get("story", false)):
			var sid := String(c.get("story_id", ""))
			var idx := int(c.get("story_chapter", -1))
			if idx >= 0 and idx < chapter_index(sid):
				DB._contract_index.erase(String(c.get("id", "")))
				continue
		keep_dynamic.append(c)
	Game.dynamic_contracts = keep_dynamic
	var keep_db: Array = []
	for c in DB.contracts:
		if c is Dictionary and bool(c.get("story", false)):
			var sid := String(c.get("story_id", ""))
			var idx := int(c.get("story_chapter", -1))
			if idx >= 0 and idx < chapter_index(sid):
				continue
		keep_db.append(c)
	DB.contracts = keep_db


func contract_progress(c: Dictionary) -> Dictionary:
	var objective: Dictionary = c.get("objective", {})
	var otype := String(objective.get("type", ""))
	var need := maxi(1, int(objective.get("amount", c.get("amount", 1))))
	var meta: Dictionary = Game.contract_meta.get(String(c.get("id", "")), {})
	var st := _st()
	var have := 0
	match otype:
		"anomalies":
			have = Game.anomalies_scanned_count() - int(meta.get("anomalies_base", 0))
		"signal":
			have = signal_scanned_count() - int(meta.get("signal_base", 0))
		"signal_total":
			have = signal_scanned_count()
		"kills":
			have = Game.kills - int(meta.get("kills_base", 0))
		"war_kills":
			have = int(st.get("war_kills", 0)) - int(meta.get("war_kills_base", 0))
		"items":
			var item_id := String(objective.get("item", c.get("item", "")))
			have = Game.item_count(item_id) + Game.storage_count(item_id)
		"system":
			have = 1 if Game.current_system == String(objective.get("id", "")) else 0
		"modules":
			have = Game.factory_module_total_all()
		"outposts":
			have = Game.outposts
		"station_supply":
			have = int(st.get("station_supply", 0)) - int(meta.get("supply_base", 0))
		"flag":
			have = 1 if has_flag(String(objective.get("id", ""))) else 0
		"choice":
			have = 1 if not choice_made(String(c.get("story_id", ""))).is_empty() else 0
	var clamped := clampi(have, 0, need)
	return { "have": clamped, "need": need, "done": have >= need }


func story_turn_in_reason(c: Dictionary) -> String:
	var p := contract_progress(c)
	if not bool(p["done"]):
		var objective: Dictionary = c.get("objective", {})
		if String(objective.get("type", "")) == "system":
			var sys := DB.system_data(String(objective.get("id", "")))
			return "Travel to %s  //  %d / %d" % [String(sys.get("name", objective.get("id", ""))), int(p["have"]), int(p["need"])]
		return "Incomplete: %d / %d  //  %s" % [int(p["have"]), int(p["need"]), objective_text(c)]
	return ""


func objective_text(c: Dictionary) -> String:
	var objective: Dictionary = c.get("objective", {})
	var amount := maxi(1, int(objective.get("amount", 1)))
	match String(objective.get("type", "")):
		"anomalies":
			return "Scan %d anomal%s" % [amount, "y" if amount == 1 else "ies"]
		"signal":
			return "Scan %d signal node%s" % [amount, "" if amount == 1 else "s"]
		"signal_total":
			return "Scan %d signal nodes in total" % amount
		"kills":
			return "Destroy %d hostile%s" % [amount, "" if amount == 1 else "s"]
		"war_kills":
			return "Destroy %d hostile%s in a war front" % [amount, "" if amount == 1 else "s"]
		"items":
			return "Deliver %d %s" % [amount, DB.item_name(String(objective.get("item", c.get("item", ""))))]
		"system":
			var sys := DB.system_data(String(objective.get("id", "")))
			return "Travel to %s" % String(sys.get("name", objective.get("id", "")))
		"modules":
			return "Build %d factory modules" % amount
		"outposts":
			return "Deploy %d outpost%s" % [amount, "" if amount == 1 else "s"]
		"station_supply":
			return "Deliver %d station suppl%s" % [amount, "y" if amount == 1 else "ies"]
		"flag":
			return "Complete the previous decision"
		"choice":
			return "Choose an outcome"
	return "Complete the story operation"


func complete_contract(c: Dictionary) -> bool:
	var sid := String(c.get("story_id", ""))
	var index := int(c.get("story_chapter", -1))
	if sid.is_empty() or index != chapter_index(sid):
		return false
	var chapter := DB.story_chapter(sid, index)
	if chapter.is_empty():
		return false
	var objective: Dictionary = c.get("objective", {})
	if String(objective.get("type", "")) == "items" and bool(objective.get("consume", true)):
		_consume_item(String(objective.get("item", c.get("item", ""))), int(objective.get("amount", 1)))
	Game.story_state.progress[sid] = index + 1
	_apply_chapter(sid, chapter, index)
	ensure_chapter_missions()
	Game.changed.emit()
	return true


func _apply_chapter(sid: String, chapter: Dictionary, index: int = -1) -> void:
	for flag in chapter.get("sets_flags", []):
		set_flag(String(flag))
	unlock_codex(String(chapter.get("codex", "")))
	var reward: Dictionary = chapter.get("reward", {})
	Game.credits += int(reward.get("credits", 0))
	Game.credits_earned += int(reward.get("credits", 0))
	Game.research_points += int(reward.get("research", 0))
	Game.skill_points += int(reward.get("skill", 0))
	var faction := String(chapter.get("faction", ""))
	if not faction.is_empty():
		Game.add_faction_rep(faction, int(chapter.get("rep", 0)))
	refresh_war()
	Game.toast.emit("STORY  //  %s  //  %s" % [
		String(DB.storyline_by_id(sid).get("name", sid)).to_upper(),
		String(chapter.get("name", "Chapter complete")),
	], Color("#c79cff"))
	Game.queue_story_chapter_complete(sid, chapter)
	if index >= 0:
		var next_chapter := DB.story_chapter(sid, index + 1)
		if not next_chapter.is_empty() and next_chapter.has("choices"):
			Game.queue_dialogue(mission_briefing(String(next_chapter.get("id", ""))), "choice")


func choose(story_id: String, choice_id: String) -> bool:
	if not story_unlocked(story_id):
		return false
	var index := chapter_index(story_id)
	var chapter := DB.story_chapter(story_id, index)
	if chapter.is_empty() or not chapter.has("choices"):
		return false
	var picked: Dictionary = {}
	for choice in chapter.get("choices", []):
		if String(choice.get("id", "")) == choice_id:
			picked = choice
			break
	if picked.is_empty():
		return false
	Game.story_state.progress[story_id] = index + 1
	Game.story_state.choices[story_id] = choice_id
	unlock_codex(String(chapter.get("codex", "")))
	for flag in picked.get("flags", []):
		set_flag(String(flag))
	unlock_codex(String(picked.get("codex", "")))
	var reward: Dictionary = picked.get("reward", {})
	Game.credits += int(reward.get("credits", 0))
	Game.credits_earned += int(reward.get("credits", 0))
	Game.research_points += int(reward.get("research", 0))
	Game.skill_points += int(reward.get("skill", 0))
	var faction := String(picked.get("faction", ""))
	if not faction.is_empty():
		Game.add_faction_rep(faction, int(picked.get("rep", 0)))
	if picked.has("war_resolution"):
		Game.story_state.war_resolution = String(picked.get("war_resolution", ""))
	if picked.has("charter"):
		var charter := String(picked.get("charter", ""))
		for system_id in Game.story_state.stations.keys():
			Game.story_state.stations[system_id]["charter"] = charter
	refresh_war()
	ensure_chapter_missions()
	Game.toast.emit("STORY DECISION  //  %s" % String(picked.get("name", choice_id)), Color("#c79cff"))
	Game.queue_story_ending(story_id, choice_id)
	Game.changed.emit()
	return true


func _consume_item(item_id: String, amount: int) -> void:
	if item_id.is_empty() or amount <= 0:
		return
	var from_cargo := mini(amount, Game.item_count(item_id))
	if from_cargo > 0:
		Game.remove_item(item_id, from_cargo)
	var from_storage := amount - from_cargo
	if from_storage > 0:
		Game.remove_storage_item(item_id, from_storage)


# ------------------------------------------------------------------ signal nodes

func signal_sites_for(system_id: String) -> Array:
	ensure_state()
	var out: Array = []
	for node in Game.story_state.signal_sites.values():
		if String(node.get("system", "")) == system_id:
			out.append(node.duplicate(true))
	return out


func pending_signal_count(system_id: String) -> int:
	var total := 0
	for node in signal_sites_for(system_id):
		if not bool(node.get("scanned", false)):
			total += 1
	return total


func signal_node(node_id: String) -> Dictionary:
	ensure_state()
	var node = Game.story_state.signal_sites.get(node_id, {})
	return node.duplicate(true) if node is Dictionary else {}


func signal_scanned_count() -> int:
	ensure_state()
	return Game.story_state.signal_scanned.size()


func scan_signal(node_id: String) -> Dictionary:
	ensure_state()
	var node = Game.story_state.signal_sites.get(node_id, {})
	if not (node is Dictionary) or node.is_empty() or bool(node.get("scanned", false)):
		return {}
	node["scanned"] = true
	Game.story_state.signal_sites[node_id] = node
	if node_id not in Game.story_state.signal_scanned:
		Game.story_state.signal_scanned.append(node_id)
	Game.credits += 140
	Game.credits_earned += 140
	Game.research_points += 1
	unlock_codex("codex_signal_02")
	Game.toast.emit("SIGNAL NODE  //  %s  //  +1 research" % String(node.get("name", node_id)).to_upper(), Color("#c79cff"))
	Game.changed.emit()
	return node


# ------------------------------------------------------------------ war fronts

func refresh_war() -> void:
	ensure_state()
	var phase := 0
	if has_flag("cinder_war_open"):
		phase = 1
	if has_flag("cinder_war_escalated"):
		phase = 2
	if has_flag("cinder_false_flag"):
		phase = 3
	Game.story_state.war_phase = phase
	var resolution := String(Game.story_state.get("war_resolution", ""))
	for story in DB.storylines:
		if String(story.get("id", "")) != "cinder_war":
			continue
		for front in story.get("war_fronts", []):
			var system_id := String(front.get("system", ""))
			var ws: Dictionary = Game.story_state.war.get(system_id, {})
			if ws.is_empty():
				continue
			var base := float(front.get("base_intensity", 0.3))
			var multiplier := 0.0
			if phase == 1:
				multiplier = 1.0
			elif phase == 2:
				multiplier = 1.35
			elif phase >= 3:
				multiplier = 0.6
			if not resolution.is_empty():
				multiplier = 0.12
			ws["base_intensity"] = base
			ws["target_intensity"] = base * multiplier
			ws["phase"] = phase
			ws["controller"] = String(front.get("controller", "contest"))
			if not resolution.is_empty():
				ws["controller"] = resolution
			Game.story_state.war[system_id] = ws


func war_active(system_id: String) -> bool:
	ensure_state()
	if int(Game.story_state.get("war_phase", 0)) <= 0:
		return false
	var ws: Dictionary = Game.story_state.war.get(system_id, {})
	return float(ws.get("intensity", 0.0)) >= 0.08


func war_state(system_id: String) -> Dictionary:
	ensure_state()
	var ws = Game.story_state.war.get(system_id, {})
	return ws.duplicate(true) if ws is Dictionary else {}


func war_intensity(system_id: String) -> float:
	var ws := war_state(system_id)
	return float(ws.get("intensity", 0.0)) if war_active(system_id) else 0.0


func war_spawn_bonus(system_id: String) -> int:
	return clampi(int(round(war_intensity(system_id) * 5.0)), 0, 5)


func war_risk_bonus(system_id: String) -> float:
	return war_intensity(system_id) * 0.12


func war_blockade(system_id: String) -> float:
	return war_intensity(system_id) * 0.8


func war_price_modifier(system_id: String, item_id: String) -> float:
	var intensity := war_intensity(system_id)
	if intensity <= 0.0:
		return 0.0
	match DB.item_category(item_id):
		"component":
			return 0.2 * intensity
		"refined":
			return 0.12 * intensity
		"commodity":
			return 0.16 * intensity
		"chemical":
			return 0.08 * intensity
		"ore":
			return 0.05 * intensity
	return 0.0


func war_kills() -> int:
	ensure_state()
	return int(Game.story_state.get("war_kills", 0))


func on_kill(system_id: String) -> void:
	if not war_active(system_id):
		return
	ensure_state()
	Game.story_state.war_kills = int(Game.story_state.get("war_kills", 0)) + 1
	var ws: Dictionary = Game.story_state.war.get(system_id, {})
	if not ws.is_empty():
		ws["battles"] = int(ws.get("battles", 0)) + 1
		ws["intensity"] = maxf(0.08, float(ws.get("intensity", 0.0)) - 0.003)
		Game.story_state.war[system_id] = ws


func war_fronts() -> Array:
	ensure_state()
	var out: Array = []
	for system_id in Game.story_state.war.keys():
		var ws: Dictionary = Game.story_state.war[system_id]
		if int(Game.story_state.get("war_phase", 0)) <= 0:
			continue
		out.append({
			"system": String(system_id),
			"name": String(DB.system_data(String(system_id)).get("name", system_id)),
			"intensity": float(ws.get("intensity", 0.0)),
			"phase": int(ws.get("phase", 0)),
			"controller": String(ws.get("controller", "contest")),
			"battles": int(ws.get("battles", 0)),
			"active": war_active(String(system_id)),
		})
	out.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))
	return out


# ------------------------------------------------------------------ station needs / ledger

func station_state(system_id: String) -> Dictionary:
	ensure_state()
	var stn = Game.story_state.stations.get(system_id, {})
	return stn.duplicate(true) if stn is Dictionary else {}


func station_worst_need(system_id: String) -> Dictionary:
	ensure_state()
	var stn = Game.story_state.stations.get(system_id, {})
	if not (stn is Dictionary) or stn.is_empty():
		return {}
	var needs: Dictionary = stn.get("needs", {})
	var worst := ""
	var worst_value := 0.0
	for key in needs.keys():
		var value := float(needs[key])
		if value > worst_value:
			worst_value = value
			worst = String(key)
	return { "key": worst, "value": worst_value }


func station_supply_count() -> int:
	ensure_state()
	return int(Game.story_state.get("station_supply", 0))


func station_need_modifier(system_id: String, item_id: String) -> float:
	var stn := station_state(system_id)
	if stn.is_empty():
		return 0.0
	var needs: Dictionary = stn.get("needs", {})
	var need := 0.0
	match item_id:
		"food":
			need = float(needs.get("food", 0.0))
		"water", "ice":
			need = float(needs.get("water", 0.0))
		"medicine":
			need = float(needs.get("medicine", 0.0))
		"fuel_cell", "hydrogen", "coke":
			need = float(needs.get("fuel", 0.0))
		"luxury_goods":
			need = maxf(0.0, 1.0 - float(stn.get("prosperity", 50.0)) / 100.0) * 0.5
		_:
			return 0.0
	return need * 0.42


func station_charter_modifier(system_id: String, item_id: String) -> float:
	var stn := station_state(system_id)
	if stn.is_empty():
		return 0.0
	var charter := String(stn.get("charter", ""))
	var category := DB.item_category(item_id)
	match charter:
		"independent":
			if category in ["commodity", "chemical"]:
				return -0.05
		"concord":
			if category in ["ore", "refined"]:
				return 0.03
		"syndicate":
			if category == "component":
				return -0.06
			if category == "ore":
				return 0.04
	return 0.0


func deliver_supply(system_id: String, item_id: String, amount: int = 1) -> bool:
	if item_id not in SUPPLY_ITEMS:
		return false
	amount = maxi(1, amount)
	var have := Game.item_count(item_id) + Game.storage_count(item_id)
	if have < amount:
		Game.toast.emit("Not enough %s aboard or in storage" % DB.item_name(item_id), Color("#ff6b6b"))
		return false
	var from_cargo := mini(amount, Game.item_count(item_id))
	if from_cargo > 0:
		Game.remove_item(item_id, from_cargo)
	var from_storage := amount - from_cargo
	if from_storage > 0:
		Game.remove_storage_item(item_id, from_storage)
	ensure_state()
	var stn: Dictionary = Game.story_state.stations.get(system_id, {})
	if stn.is_empty():
		return false
	var needs: Dictionary = stn.get("needs", _default_needs())
	var need_key := "fuel"
	match item_id:
		"food":
			need_key = "food"
		"water":
			need_key = "water"
		"medicine":
			need_key = "medicine"
	needs[need_key] = maxf(0.0, float(needs.get(need_key, 0.0)) - 0.12 * amount)
	stn["needs"] = needs
	stn["prosperity"] = minf(100.0, float(stn.get("prosperity", 50.0)) + 1.5 * amount)
	stn["morale"] = minf(100.0, float(stn.get("morale", 50.0)) + 1.0 * amount)
	stn["supplied"] = int(stn.get("supplied", 0)) + amount
	Game.story_state.stations[system_id] = stn
	Game.story_state.station_supply = int(Game.story_state.get("station_supply", 0)) + amount
	Game.toast.emit("STATION SUPPLY  //  %s x%d delivered to %s" % [
		DB.item_name(item_id), amount, String(DB.system_data(system_id).get("name", system_id)),
	], Color("#6ee7a8"))
	Game.changed.emit()
	return true


# ------------------------------------------------------------------ character dialogue

func seen_dialogue(line_id: String) -> bool:
	if line_id.is_empty():
		return false
	ensure_state()
	return line_id in Game.story_state.seen_dialogue


func mark_dialogue_seen(line_id: String) -> void:
	if line_id.is_empty():
		return
	ensure_state()
	if line_id not in Game.story_state.seen_dialogue:
		Game.story_state.seen_dialogue.append(line_id)


func intro_dialogue() -> Array:
	ensure_state()
	var out: Array = []
	for line in DB.dialogue_section("intro"):
		var row: Dictionary = line
		var line_id := String(row.get("id", ""))
		if seen_dialogue(line_id):
			continue
		out.append(_enrich_line(row, "intro"))
		mark_dialogue_seen(line_id)
	return out


func mission_briefing(chapter_id: String) -> Array:
	var lines := _chapter_lines(chapter_id, "intro")
	for line in lines:
		mark_dialogue_seen(String(line.get("id", "")))
	return lines


func mission_complete_dialogue(chapter_id: String) -> Array:
	var lines := _chapter_lines(chapter_id, "complete")
	for line in lines:
		mark_dialogue_seen(String(line.get("id", "")))
	return lines


func objective_dialogue(objective_id: String) -> Array:
	ensure_state()
	var source = DB.dialogue_objectives().get(objective_id, [])
	if not (source is Array):
		return []
	var out: Array = []
	for line in source:
		var row: Dictionary = line
		var line_id := String(row.get("id", ""))
		if seen_dialogue(line_id):
			continue
		out.append(_enrich_line(row, "objective"))
		mark_dialogue_seen(line_id)
	return out


func contract_dialogue(contract_type: String) -> Array:
	ensure_state()
	var source = DB.dialogue_contracts().get(contract_type, [])
	if not (source is Array) or source.is_empty():
		return []
	var counters: Dictionary = Game.story_state.contract_prompt_count
	var index := int(counters.get(contract_type, 0))
	counters[contract_type] = index + 1
	Game.story_state.contract_prompt_count = counters
	var picked: Dictionary = source[index % source.size()]
	return [_enrich_line(picked, "contract")]


func campaign_dialogue(step_id: String) -> Array:
	ensure_state()
	var source = DB.dialogue_campaign().get(step_id, [])
	if not (source is Array):
		return []
	var out: Array = []
	for line in source:
		var row: Dictionary = line
		var line_id := String(row.get("id", ""))
		if seen_dialogue(line_id):
			continue
		out.append(_enrich_line(row, "campaign"))
		mark_dialogue_seen(line_id)
	return out


func docking_dialogue(system_id: String) -> Dictionary:
	ensure_state()
	if Game.playtime - float(Game.story_state.get("last_docked_prompt", 0.0)) < 90.0:
		return {}
	var candidates: Array = []
	for line in DB.dialogue_section("docked"):
		var row: Dictionary = line
		if bool(row.get("repeatable", false)):
			continue
		if seen_dialogue(String(row.get("id", ""))):
			continue
		if not _docked_conditions_met(row, system_id):
			continue
		candidates.append(row)
	var repeat_fallback := false
	if candidates.is_empty():
		repeat_fallback = true
		for line in DB.dialogue_section("docked"):
			var row: Dictionary = line
			if not bool(row.get("repeatable", false)):
				continue
			if not _docked_conditions_met(row, system_id):
				continue
			candidates.append(row)
	if candidates.is_empty():
		return {}
	var pick: Dictionary
	if repeat_fallback:
		pick = candidates[int(Game.story_state.get("docked_prompt_count", 0)) % candidates.size()]
	else:
		pick = candidates[0]
	Game.story_state.last_docked_prompt = Game.playtime
	Game.story_state.docked_prompt_count = int(Game.story_state.get("docked_prompt_count", 0)) + 1
	if not bool(pick.get("repeatable", false)):
		mark_dialogue_seen(String(pick.get("id", "")))
	return _enrich_line(pick, "docked")


func ending_dialogue(story_id: String, choice_id: String) -> Array:
	var key := "%s:%s" % [story_id, choice_id]
	var source = DB.dialogue_endings().get(key, [])
	if not (source is Array):
		return []
	var out: Array = []
	for line in source:
		var row: Dictionary = line
		out.append(_enrich_line(row, "ending"))
		mark_dialogue_seen(String(row.get("id", "")))
	return out


func _chapter_lines(chapter_id: String, key: String) -> Array:
	var chapter := DB.dialogue_chapter(chapter_id)
	var source = chapter.get(key, [])
	if not (source is Array):
		return []
	var out: Array = []
	for line in source:
		var row: Dictionary = line
		var line_id := String(row.get("id", ""))
		if seen_dialogue(line_id):
			continue
		out.append(_enrich_line(row, "chapter"))
	return out


func _docked_conditions_met(line: Dictionary, system_id: String) -> bool:
	var required_system := String(line.get("system", ""))
	if not required_system.is_empty() and required_system != system_id:
		return false
	for flag in line.get("requires_flags", []):
		if not has_flag(String(flag)):
			return false
	for flag in line.get("forbids_flags", []):
		if has_flag(String(flag)):
			return false
	return true


func _enrich_line(line: Dictionary, source: String) -> Dictionary:
	var out: Dictionary = line.duplicate(true)
	var character := DB.character_by_id(String(out.get("speaker", "")))
	out["speaker_name"] = String(character.get("name", out.get("speaker", "COMMS")))
	out["speaker_role"] = String(character.get("role", "Incoming transmission"))
	out["speaker_color"] = String(character.get("color", "#4fd1ff"))
	out["speaker_portrait"] = String(character.get("portrait", ""))
	out["dialogue_source"] = source
	return out


# ------------------------------------------------------------------ tick

func tick(delta: float) -> void:
	ensure_state()
	ensure_chapter_missions()
	_tick_war(delta)
	_tick_stations(delta)


func _tick_war(delta: float) -> void:
	for system_id in Game.story_state.war.keys():
		var ws: Dictionary = Game.story_state.war[system_id]
		var current := float(ws.get("intensity", 0.0))
		var target := float(ws.get("target_intensity", 0.0))
		ws["intensity"] = move_toward(current, target, delta * 0.012)
		Game.story_state.war[system_id] = ws


func _tick_stations(delta: float) -> void:
	for system_id in Game.story_state.stations.keys():
		var stn: Dictionary = Game.story_state.stations[system_id]
		var needs: Dictionary = stn.get("needs", _default_needs())
		var population := maxf(1.0, float(stn.get("population", 1)))
		var rate := 0.00035 * (1.0 + population * 0.12) * delta
		var total := 0.0
		for key in needs.keys():
			needs[key] = clampf(float(needs[key]) + rate, 0.0, 1.0)
			total += float(needs[key])
		var average := total / maxf(1.0, float(needs.size()))
		var prosperity := float(stn.get("prosperity", 50.0))
		var morale := float(stn.get("morale", 50.0))
		if average > 0.65:
			prosperity -= delta * 0.014
			morale -= delta * 0.02
		elif average < 0.35:
			prosperity += delta * 0.006
			morale += delta * 0.004
		stn["prosperity"] = clampf(prosperity, 0.0, 100.0)
		stn["morale"] = clampf(morale, 0.0, 100.0)
		stn["needs"] = needs
		var last_event := float(stn.get("last_event", 0.0))
		if Game.playtime - last_event > 260.0:
			var event_id := ""
			if float(needs.get("water", 0.0)) > 0.86:
				event_id = "water_crisis"
			elif float(needs.get("medicine", 0.0)) > 0.88:
				event_id = "consumer_boom"
			elif float(needs.get("food", 0.0)) > 0.86:
				event_id = "consumer_boom"
			elif float(needs.get("fuel", 0.0)) > 0.88:
				event_id = "military_buildup"
			if not event_id.is_empty():
				Game.force_event(event_id, String(system_id), 240.0)
				stn["last_event"] = Game.playtime
		Game.story_state.stations[system_id] = stn


# ------------------------------------------------------------------ overview / UI

func overview() -> Array:
	ensure_state()
	var out: Array = []
	for story in DB.storylines:
		var sid := String(story.get("id", ""))
		var index := chapter_index(sid)
		var chapters: Array = story.get("chapters", [])
		var chapter := DB.story_chapter(sid, index)
		var completed := index >= chapters.size()
		var locked := not story_unlocked(sid)
		var mission_id := "" if completed or locked else story_contract_id(sid, index)
		var mission := DB.contract_by_id(mission_id) if not mission_id.is_empty() else {}
		var progress := { "have": 0, "need": 0, "done": false }
		var objective := ""
		if not chapter.is_empty():
			objective = objective_text(chapter)
			if chapter.has("choices"):
				progress = { "have": 0, "need": 1, "done": false }
			elif not mission.is_empty():
				progress = contract_progress(mission)
		var choices: Array = []
		if not chapter.is_empty() and chapter.has("choices") and not locked:
			choices = chapter.get("choices", [])
		out.append({
			"id": sid,
			"name": String(story.get("name", sid)),
			"tagline": String(story.get("tagline", "")),
			"color": String(story.get("color", "#c79cff")),
			"index": index,
			"total": chapters.size(),
			"chapter": chapter,
			"chapter_name": String(chapter.get("name", "Complete")),
			"chapter_text": String(chapter.get("text", "")),
			"objective": objective,
			"progress": progress,
			"completed": completed,
			"locked": locked,
			"unlock_text": story_unlock_text(sid),
			"mission_id": mission_id,
			"mission": mission,
			"choices": choices,
			"choice_made": choice_made(sid),
			"active": bool(mission_id in Game.active_contracts) if not mission_id.is_empty() else false,
			"can_accept": (not mission.is_empty() and not mission_id.is_empty()
				and mission_id not in Game.active_contracts
				and mission_id not in Game.completed_contracts),
			"codex": codex_entries_for_story(sid),
		})
	return out


func codex_entries_for_story(story_id: String) -> Array:
	var out: Array = []
	for entry in codex_entries():
		if String(entry.get("story", "")) == story_id:
			out.append(entry)
	return out


func story_status_text(story_id: String) -> String:
	var index := chapter_index(story_id)
	var chapter := DB.story_chapter(story_id, index)
	if chapter.is_empty():
		return "COMPLETE"
	return "%d/%d  %s" % [index + 1, DB.story_chapters(story_id).size(), String(chapter.get("name", ""))]


func _st() -> Dictionary:
	if Game.story_state.is_empty():
		ensure_state()
	return Game.story_state
