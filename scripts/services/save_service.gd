extends RefCounted
## Versioned save migration. Keeps the save schema concerns out of Game and gives
## future content updates a single place to add migrations.
##
## Backward compatibility: every migration fills new fields with safe defaults, so
## older saves keep loading. Forward compatibility: unknown fields from a newer
## save are preserved by Game and written back on the next save.

const VERSION := 3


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
	if int(data.get("version", 2)) < 3:
		if not data.has("storage_expansions") or not (data["storage_expansions"] is Dictionary):
			data["storage_expansions"] = {}
		if not data.has("nav_destination") or not (data["nav_destination"] is Dictionary):
			data["nav_destination"] = {}
		if not data.has("craft_job") or not (data["craft_job"] is Dictionary):
			data["craft_job"] = {}
		data["version"] = 3
	return data
