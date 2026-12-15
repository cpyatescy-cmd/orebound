extends RefCounted
## Exploration domain: anomaly salvage and the narrative campaign chain.

func anomaly_key(system_id: String, site_id: String) -> String:
	return "%s:%s" % [system_id, site_id]


func exploration_sites_for(system_id: String) -> Array:
	## Fixed risk-banded exploration sites in Low-Sec/Null-Sec systems.
	var data := DB.system_data(system_id)
	if data.is_empty():
		return []
	var tier := int(data.get("tier", 0))
	if tier < 2:
		return []
	var risk := clampf(float(data.get("risk", 0.0)), 0.0, 1.0)
	var count := clampi(1 + (tier - 2) / 2 + (1 if risk >= 0.25 else 0), 1, 5)
	var kinds := ["wreck_field", "rich_ore_cache", "wreck_field", "abandoned_station",
		"abandoned_station"]
	var out: Array = []
	for depth in range(1, count + 1):
		var kind := String(kinds[clampi(depth - 1, 0, kinds.size() - 1)])
		if DB.anomaly_by_id(kind).is_empty():
			continue
		out.append({
			"id": "explore_%d" % depth,
			"anomaly_id": kind,
			"depth": depth,
			"tier": tier,
			"risk": risk,
		})
	return out


func exploration_site(system_id: String, site_id: String) -> Dictionary:
	for site in exploration_sites_for(system_id):
		if String(site.get("id", "")) == site_id:
			return site
	return {}


func anomaly_depth_multiplier(system_id: String, site_id: String) -> float:
	var site := exploration_site(system_id, site_id)
	if site.is_empty():
		return 1.0
	return 1.0 + 0.40 * float(maxi(0, int(site.get("depth", 1)) - 1))


func anomaly_scanned(system_id: String, site_id: String) -> bool:
	return anomaly_key(system_id, site_id) in Game.anomalies_scanned


func scan_anomaly(system_id: String, site_id: String, anomaly_id: String) -> Dictionary:
	if anomaly_scanned(system_id, site_id):
		return {}
	var data := DB.anomaly_by_id(anomaly_id)
	if data.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(anomaly_key(system_id, site_id))
	var depth_mult := anomaly_depth_multiplier(system_id, site_id)
	var site_info := exploration_site(system_id, site_id)
	var salvaged: Array = []
	for entry in data.get("loot", []):
		if rng.randf() > float(entry.get("chance", 1.0)):
			continue
		var item_id := String(entry.get("item", ""))
		var amount := maxi(1, int(round(float(entry.get("amount", 1)) * depth_mult)))
		if DB.item_volume(item_id) > 0:
			amount = maxi(1, int(round(float(amount) * Game.salvage_multiplier())))
		var added := Game.add_item(item_id, amount)
		if added < amount:
			var store := Game._storage_for(system_id)
			var volume := maxi(1, DB.item_volume(item_id))
			var room := int(floor(float(Game.storage_free(system_id)) / float(volume)))
			var overflow := mini(amount - added, room)
			if overflow > 0:
				store[item_id] = int(store.get(item_id, 0)) + overflow
		salvaged.append("%s x%d" % [DB.item_name(item_id), amount])
	var credits_range: Array = data.get("credits", [0, 0])
	var base_credits := rng.randi_range(int(credits_range[0]), int(credits_range[1]))
	var found_credits := int(round(float(base_credits) * depth_mult))
	var research_range: Array = data.get("research", [0, 0])
	var base_research := rng.randi_range(int(research_range[0]), int(research_range[1]))
	var found_research := int(round(float(base_research) * depth_mult)) \
		if base_research > 0 else 0
	var damage_range: Array = data.get("hull_damage", [0, 0])
	var hazard := float(rng.randi_range(int(damage_range[0]), int(damage_range[1])))
	if found_credits > 0:
		Game.credits += found_credits
		Game.credits_earned += found_credits
	if found_research > 0:
		Game.research_points += found_research
	if hazard > 0.0:
		Game.damage_hull(hazard)
	Game.anomalies_scanned.append(anomaly_key(system_id, site_id))
	var result := {
		"name": String(data.get("name", anomaly_id)),
		"loot": salvaged,
		"credits": found_credits,
		"research": found_research,
		"damage": hazard,
		"micro_jump": bool(data.get("micro_jump", false)),
		"depth": int(site_info.get("depth", 0)),
		"depth_multiplier": depth_mult,
	}
	var summary := PackedStringArray()
	if not salvaged.is_empty():
		summary.append(", ".join(salvaged))
	if found_credits > 0:
		summary.append("%d cr" % found_credits)
	if found_research > 0:
		summary.append("%d research" % found_research)
	Game.toast.emit("SALVAGED %s  //  %s" % [result["name"].to_upper(), "   ".join(summary)], Color("#5ce0c0"))
	Game._notify()
	return result


func anomalies_scanned_count() -> int:
	return Game.anomalies_scanned.size()


func campaign_current() -> Dictionary:
	return DB.campaign_step(Game.campaign_index)


func campaign_goal_met() -> bool:
	var step := campaign_current()
	if step.is_empty():
		return false
	var goal: Dictionary = step.get("goal", {})
	match String(goal.get("type", "")):
		"mined":
			return Game.mined_total >= int(goal.get("amount", 0))
		"outposts":
			return Game.outposts >= int(goal.get("amount", 0))
		"contracts":
			return Game.completed_contracts.size() >= int(goal.get("amount", 0))
		"systems":
			return Game.discovered_systems.size() >= int(goal.get("amount", 0))
		"kills":
			return Game.kills >= int(goal.get("amount", 0))
		"modules":
			return Game.factory_module_total_all() >= int(goal.get("amount", 0))
		"anomalies":
			return anomalies_scanned_count() >= int(goal.get("amount", 0))
		"system":
			return String(goal.get("id", "")) in Game.discovered_systems
	return false


func check_campaign() -> void:
	var step := campaign_current()
	if step.is_empty() or not campaign_goal_met():
		return
	var reward: Dictionary = step.get("reward", {})
	Game.campaign_completed.append(String(step.get("id", "")))
	Game.campaign_index += 1
	Game.credits += int(reward.get("credits", 0))
	Game.credits_earned += int(reward.get("credits", 0))
	Game.research_points += int(reward.get("research", 0))
	Game.skill_points += int(reward.get("skill", 0))
	Game.toast.emit("CAMPAIGN: %s  //  +%d cr, +%d research, +%d skill" % [
		String(step.get("name", "Step complete")),
		int(reward.get("credits", 0)), int(reward.get("research", 0)), int(reward.get("skill", 0)),
	], Color("#c79cff"))
	Game.queue_campaign_dialogue(String(step.get("id", "")))
