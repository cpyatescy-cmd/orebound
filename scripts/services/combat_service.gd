extends RefCounted
## Combat domain: player damage, shield regeneration and kill bounties.

func damage_player(amount: float) -> void:
	if amount <= 0.0:
		return
	enter_combat("incoming fire")
	if Game.debug_invulnerable:
		return
	Game._shield_delay = 4.0
	var absorbed := minf(Game.shield, amount)
	Game.shield -= absorbed
	var leftover := amount - absorbed
	if leftover > 0.0:
		Game.damage_hull(leftover)
	Game.changed.emit()


func register_kill(system_id: String, faction_id: String = "", hp_max: float = 60.0) -> void:
	Game.kills += 1
	for cid in Game.active_contracts:
		var contract := DB.contract_by_id(String(cid))
		if String(contract.get("type", "")) == "bounty":
			var saved_meta: Variant = Game.contract_meta.get(String(cid), {})
			var meta: Dictionary = saved_meta if saved_meta is Dictionary else {}
			meta["kills_progress"] = int(meta.get("kills_progress", 0)) + 1
			Game.contract_meta[String(cid)] = meta
	var bounty := (140 + int(DB.system_data(system_id).get("tier", 0)) * 60) * DB.balance_mult("economy", "bounty")
	bounty = int(round(bounty))
	Game.bounty_credits += bounty
	Game.credits += bounty
	Game.credits_earned += bounty
	if not faction_id.is_empty():
		Game.add_faction_rep(faction_id, -1)
	var size_id := DB.salvage_size_for_hp(hp_max)
	var loot := _roll_salvage(size_id)
	var taken: Dictionary = {}
	for id in loot:
		var added := Game.add_item(String(id), int(loot[id]))
		if added > 0:
			taken[String(id)] = added
	var loot_text := _loot_text(taken)
	Game.log_economy("PIRATE DESTROYED  //  %d cr bounty  //  %s" % [bounty, size_id.to_upper()])
	Game.toast.emit("Hostile destroyed  (+%d cr bounty)  //  %s" % [bounty, loot_text], Color("#6ee7a8"))
	Game._notify()


func _roll_salvage(size_id: String) -> Dictionary:
	var tier := DB.salvage_tier(size_id)
	var table: Dictionary = tier.get("items", {})
	if table.is_empty():
		return {}
	var keys := table.keys()
	var rolls := maxi(1, int(tier.get("rolls", 1)))
	var out: Dictionary = {}
	for _i in range(rolls):
		var item_id := String(keys[randi() % keys.size()])
		var amounts: Array = table[item_id]
		var low := int(amounts[0])
		var high := int(amounts[1])
		var amount := randi_range(mini(low, high), maxi(low, high))
		amount = int(round(float(amount) * DB.balance_mult("economy", "salvage")))
		if amount > 0:
			out[item_id] = int(out.get(item_id, 0)) + amount
	return out


func _loot_text(taken: Dictionary) -> String:
	if taken.is_empty():
		return "SALVAGE LOST  //  CARGO FULL"
	var parts := PackedStringArray()
	for id in taken:
		parts.append("%s x%d" % [DB.item_name(String(id)), int(taken[id])])
	return "SALVAGE: " + ", ".join(parts)


func enter_combat(_reason: String = "") -> void:
	var was_in_combat := Game.in_combat
	Game.in_combat = true
	Game.combat_timer = Game.COMBAT_HOLD_SECONDS
	if not was_in_combat:
		Game.toast.emit("COMBAT ACTIVE  //  DOCKING LOCKED", Color("#ff6b6b"))
		Game.changed.emit()


func clear_combat() -> void:
	if not Game.in_combat and Game.combat_timer <= 0.0:
		return
	Game.in_combat = false
	Game.combat_timer = 0.0
	Game.changed.emit()


func tick_combat(delta: float) -> void:
	if Game._shield_delay > 0.0:
		Game._shield_delay -= delta
	elif Game.shield < Game.shield_max:
		Game.shield = minf(Game.shield_max, Game.shield + 2.5 * delta)
	if Game.combat_timer > 0.0:
		Game.combat_timer = maxf(0.0, Game.combat_timer - delta)
		if Game.combat_timer <= 0.0:
			Game.in_combat = false
			Game.toast.emit("COMBAT CLEAR  //  DOCKING AVAILABLE", Color("#6ee7a8"))
			Game.changed.emit()
