extends RefCounted
## Versioned save migration. Keeps the save schema concerns out of Game and gives
## future content updates a single place to add migrations.

const VERSION := 2


static func migrate(d) -> Dictionary:
	if not (d is Dictionary):
		return {}
	var data: Dictionary = d.duplicate(true)
	if not data.has("version"):
		data["version"] = 1
	if int(data.get("version", 1)) < 2:
		if not data.has("factory_state") or not (data["factory_state"] is Dictionary):
			data["factory_state"] = {}
		if not data.has("upkeep_timer"):
			data["upkeep_timer"] = 60.0
		if not data.has("unpaid_wages"):
			data["unpaid_wages"] = 0
		data["version"] = 2
	return data
