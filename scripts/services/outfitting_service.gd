extends RefCounted
## Outfitting domain: fitted ship modules and blueprint research.

func module_equipped_count(module_id: String) -> int:
	var total := 0
	for slot in Game.loadout:
		for mid in Game.loadout[slot]:
			if String(mid) == module_id:
				total += 1
	return total


func stored_module_count(module_id: String) -> int:
	return int(Game.stored_modules.get(module_id, 0))


func slot_capacity(slot: String) -> int:
	return Game.module_slot_capacity(slot)


func slot_used(slot: String) -> int:
	return Game.module_slot_used(slot)


func module_requirements_met(module_id: String) -> bool:
	for req in DB.module_data(module_id).get("requires", []):
		if not Game.requirement_met(String(req)):
			return false
	return true


func can_acquire_module(module_id: String) -> bool:
	var data := DB.module_data(module_id)
	if data.is_empty() or not module_requirements_met(module_id):
		return false
	if Game.credits < Game.module_cost(module_id):
		return false
	return Game.module_fits_current_ship(module_id)


func acquire_module(module_id: String) -> bool:
	var data := DB.module_data(module_id)
	if data.is_empty():
		return false
	if not module_requirements_met(module_id):
		Game.toast.emit("Module locked: research or skill required", Color("#ff6b6b"))
		return false
	var slot := String(data.get("slot", "utility"))
	if not Game.module_fits_current_ship(module_id):
		Game.toast.emit("No free %s mount for %s-size module" % [slot, String(data.get("size", "s")).to_upper()],
			Color("#ff6b6b"))
		return false
	if Game.credits < Game.module_cost(module_id):
		Game.toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	Game.credits -= Game.module_cost(module_id)
	if not Game.loadout.has(slot):
		Game.loadout[slot] = []
	Game.loadout[slot].append(module_id)
	Game.recalculate_stats(false)
	Game.toast.emit("Installed %s" % String(data.get("name", module_id)), Color("#4fd1ff"))
	Game._notify()
	return true


func unequip_module(module_id: String) -> bool:
	for slot in Game.loadout:
		var arr: Array = Game.loadout[slot]
		var idx := arr.find(module_id)
		if idx >= 0:
			arr.remove_at(idx)
			Game.stored_modules[module_id] = stored_module_count(module_id) + 1
			Game.recalculate_stats(false)
			Game.toast.emit("Stored %s" % String(DB.module_data(module_id).get("name", module_id)), Color("#7f90a8"))
			Game._notify()
			return true
	return false


func equip_stored_module(module_id: String) -> bool:
	if stored_module_count(module_id) <= 0:
		return false
	var slot := String(DB.module_data(module_id).get("slot", "utility"))
	if not Game.module_fits_current_ship(module_id):
		Game.toast.emit("No free %s mount for this module size" % slot, Color("#ff6b6b"))
		return false
	Game.stored_modules[module_id] = stored_module_count(module_id) - 1
	if Game.stored_modules[module_id] <= 0:
		Game.stored_modules.erase(module_id)
	if not Game.loadout.has(slot):
		Game.loadout[slot] = []
	Game.loadout[slot].append(module_id)
	Game.recalculate_stats(false)
	Game._notify()
	return true


func can_research(id: String) -> bool:
	return research_reason(id).is_empty()


func research_reason(id: String) -> String:
	var bp := DB.blueprint_by_id(id)
	if bp.is_empty():
		return "Unknown blueprint"
	if not Game.research_unlocked():
		return Game.research_unlock_reason()
	if id in Game.researched_blueprints:
		return "Already researched"
	var point_cost := Game.research_point_cost(id)
	if Game.research_points < point_cost:
		return "Need %d research points" % point_cost
	var credit_cost := Game.research_credit_cost(id)
	if Game.credits < credit_cost:
		return "Need %d credits" % credit_cost
	for req in bp.get("requires", []):
		if String(req) not in Game.researched_blueprints:
			var parent := DB.blueprint_by_id(String(req))
			return "Requires blueprint: %s" % String(parent.get("name", req))
	return ""


func research_blueprint(id: String) -> bool:
	var reason := research_reason(id)
	if not reason.is_empty():
		Game.toast.emit(reason, Color("#ff6b6b"))
		return false
	var bp := DB.blueprint_by_id(id)
	Game.research_points -= Game.research_point_cost(id)
	Game.credits -= Game.research_credit_cost(id)
	Game.researched_blueprints.append(id)
	Game.recalculate_stats(false)
	Game.toast.emit("Research complete: %s" % String(bp.get("name", id)), Color("#c79cff"))
	Game._notify()
	return true


func fund_research() -> bool:
	if not Game.research_unlocked():
		Game.toast.emit(Game.research_unlock_reason(), Color("#ff6b6b"))
		return false
	var cost := Game.fund_research_cost()
	if Game.credits < cost:
		Game.toast.emit("Not enough credits", Color("#ff6b6b"))
		return false
	Game.credits -= cost
	Game.research_points += 1
	Game.toast.emit("Research grant purchased  (+1 point)", Color("#c79cff"))
	Game._notify()
	return true


func blueprint_researched(id: String) -> bool:
	return id in Game.researched_blueprints
