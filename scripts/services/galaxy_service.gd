extends RefCounted
## Deterministic, seed-based galaxy generation for the deep-space frontier.
## Core systems stay hand-authored in data/systems.json; this service builds the
## uncharted, higher-risk systems that sit beyond them. The same seed always
## produces the same systems, names, belts, claims and ore bodies.

const NAME_A := [
	"Kepler", "Nyx", "Cinder", "Vesper", "Halcyon", "Orpheus", "Draco", "Morrow",
	"Talos", "Erebus", "Sable", "Aurora", "Corvus", "Lethe", "Manticore", "Onyx",
	"Pike", "Rook", "Sabik", "Tethys", "Umbra", "Vela", "Wraith", "Yildun",
]
const NAME_B := [
	"Reach", "Verge", "Deep", "Expanse", "Drift", "Shelf", "Trench", "Hollow",
	"Grave", "Frontier", "Wake", "Shallows", "Divide", "Basin", "Span", "Rift",
]
const STATION_A := ["Relay", "Waypoint", "Anchorage", "Listening Post", "Depot", "Beacon"]
const STAR_COLORS := ["#ff9c70", "#bcd8ff", "#d8b4ff", "#ffe0a0", "#9cffd8", "#ffb4d8", "#c8d8ff"]
const PLANET_BASES := ["#2c5478", "#6b3b33", "#354a7d", "#3f5d52", "#4b3a67", "#5a4632", "#334f5c"]
const PLANET_ACCENTS := ["#4f89b8", "#a35d4a", "#6d8fc9", "#79a08a", "#8065a8", "#a67c52", "#5f8fa8"]
const ORE_POOL := [
	"hematite", "coal", "quartz", "chalcopyrite", "limestone", "bauxite", "ice",
	"rutile", "chromite", "pentlandite", "cobalt", "lithium", "methane_ice",
	"rare_earth", "platinum", "iridium", "ilmenite",
]
const T0_ORES := ["coal", "hematite", "chalcopyrite", "bauxite", "quartz", "limestone", "ice", "rutile", "ilmenite", "chromite", "pentlandite", "cobalt", "lithium", "methane_ice", "rare_earth", "platinum", "iridium"]
## Balanced tier spread for a new galaxy. Higher tiers are generated first so
## the frontier seed remains stable; two extra systems are added at tiers 0-4
## so the starmap does not collapse to a single tier-0/tier-1 entry.
const TIER_PLAN := [5, 6, 7, 8, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4]
const TIER_RISK := [0.0, 0.05, 0.09, 0.12, 0.18, 0.24, 0.30, 0.38, 0.46]
const TIER_UNLOCKS := ["", "astrogation1", "astrogation2", "astrogation3", "astrogation4",
	"astrogation5", "astrogation6", "astrogation7", "astrogation7"]


func generate(seed_value: int, count: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Dictionary = {}
	var used_names: Dictionary = {}
	var used_ids: Dictionary = {}
	if count < 0:
		count = TIER_PLAN.size()
	for i in range(count):
		var tier := int(TIER_PLAN[i]) if i < TIER_PLAN.size() else clampi(5 + i / 3, 5, 8)
		var id := _unique_id(rng, used_ids)
		var sys_name := _unique_name(rng, used_names)
		out[id] = _make_system(rng, id, sys_name, tier, i, count)
	return out


func _unique_id(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt in range(2, 1000):
		var id := "deep_%02d_%d" % [rng.randi_range(10, 99), attempt]
		if not used.has(id):
			used[id] = true
			return id
	return "deep_overflow_%d" % used.size()


func _unique_name(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt in range(0, 80):
		var name := "%s %s" % [NAME_A[rng.randi() % NAME_A.size()], NAME_B[rng.randi() % NAME_B.size()]]
		if not used.has(name):
			used[name] = true
			return name
	return "Uncharted Expanse %d" % rng.randi_range(100, 999)


func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _make_system(rng: RandomNumberGenerator, id: String, sys_name: String, tier: int,
		index: int, total: int) -> Dictionary:
	var radius := rng.randf_range(240.0, 460.0)
	var station_name := "%s %s" % [STATION_A[rng.randi() % STATION_A.size()], sys_name.split(" ")[0]]
	var orbit := rng.randf_range(1500.0, 2400.0)
	var station_ang := rng.randf() * TAU
	var planet_ang := station_ang + rng.randf_range(0.7, 1.6)
	var beacon_ang := station_ang + PI + rng.randf_range(-0.8, 0.8)
	var orbit_radius := orbit + rng.randf_range(400.0, 1200.0)

	var ore_weights: Dictionary = {}
	var pool := ORE_POOL.duplicate()
	_shuffle(pool, rng)
	for oi in range(rng.randi_range(6, 10)):
		ore_weights[pool[oi % pool.size()]] = rng.randi_range(6, 24)
	if ore_weights.is_empty():
		ore_weights["hematite"] = 12
	for ore in T0_ORES:
		if not ore_weights.has(ore):
			ore_weights[ore] = rng.randi_range(8, 14)

	var belts: Array = []
	var belt_count := 2 + (1 if tier >= 7 else 0)
	for bi in range(belt_count):
		var inner := 0.0
		var outer := 0.0
		var center := [0.0, 0.0]
		if bi == 0:
			inner = rng.randf_range(1100.0, 1500.0)
			outer = inner + rng.randf_range(650.0, 1050.0)
		else:
			var ca := rng.randf() * TAU
			var cd := rng.randf_range(2300.0, 3300.0)
			center = [cos(ca) * cd, sin(ca) * cd]
			inner = rng.randf_range(320.0, 620.0)
			outer = inner + rng.randf_range(380.0, 780.0)
		var weights: Dictionary = {}
		var local_pool := ore_weights.keys()
		_shuffle(local_pool, rng)
		for oi in range(rng.randi_range(3, mini(6, local_pool.size()))):
			weights[local_pool[oi]] = rng.randi_range(8, 26)
		if weights.is_empty():
			weights = ore_weights.duplicate()
		if bi == 0:
			for ore in T0_ORES:
				if not weights.has(ore):
					weights[ore] = rng.randi_range(6, 12)
		belts.append({
			"name": "%s %s" % [sys_name.split(" ")[0], ["Inner", "Outer", "Deep"][mini(bi, 2)] + " Belt"],
			"center": center,
			"inner": inner,
			"outer": outer,
			"count": rng.randi_range(26, 42),
			"weights": weights,
		})

	var large: Array = []
	var large_count := rng.randi_range(2, 3)
	for li in range(large_count):
		var ore_keys := ore_weights.keys()
		var ore := String(ore_keys[rng.randi() % ore_keys.size()])
		var secondary := String(ore_keys[rng.randi() % ore_keys.size()])
		if secondary == ore and ore_keys.size() > 1:
			secondary = String(ore_keys[(ore_keys.find(ore) + 1) % ore_keys.size()])
		var la := rng.randf() * TAU
		var ld := rng.randf_range(1400.0, 3300.0)
		large.append({
			"id": "%s_site_%d" % [id, li],
			"name": "%s %s" % [sys_name.split(" ")[0], ["Deep", "Shelf", "Crown", "Spur"][li % 4]],
			"pos": [cos(la) * ld, sin(la) * ld],
			"radius": rng.randf_range(180.0, 260.0),
			"ore": ore,
			"secondary": secondary,
			"reserve": rng.randi_range(3600, 6200),
			"yield": rng.randi_range(4, 7),
			"cycle": rng.randf_range(6.0, 9.5),
			"secondary_chance": rng.randf_range(0.25, 0.5),
		})

	var prices: Dictionary = {}
	for item_id in ["food", "medicine", "machine_tools", "luxury_goods"]:
		prices[item_id] = snappedf(rng.randf_range(0.65, 1.95), 0.05)
	for ore in ore_weights.keys():
		if rng.randf() < 0.5:
			prices[String(ore)] = snappedf(rng.randf_range(0.62, 1.25), 0.05)

	var map_angle := TAU * float(index) / float(maxi(1, total)) + rng.randf_range(-0.18, 0.18)
	var map_dist := 0.55 + float(tier) * 0.16 + rng.randf_range(-0.05, 0.06)
	var galaxy_pos := [cos(map_angle) * map_dist, sin(map_angle) * map_dist]
	var risk_skill: String = String(TIER_UNLOCKS[clampi(tier, 0, TIER_UNLOCKS.size() - 1)])
	var core := tier <= 4
	var description := ""
	if core:
		description = "A charted %s system with %d asteroid belts, regular traffic and open claims." % [
			["home", "near-core", "core", "developed", "frontier"][clampi(tier, 0, 4)], belts.size(),
		]
	else:
		description = "Uncharted %s space. %s asteroid belts, high-risk traffic and open claims for anyone bold enough to hold them." % [
			["frontier", "deep-void", "dark-sector", "rim"][clampi(tier - 5, 0, 3)], tier - 3,
		]
	var faction_pool := ["freeholders", "syndicate", "concord"]
	if tier >= 5:
		faction_pool = ["rustjaw", "hollow", "syndicate", "freeholders"]
	elif tier >= 3:
		faction_pool = ["hollow", "freeholders", "syndicate", "concord"]
	var system_faction := String(faction_pool[rng.randi() % faction_pool.size()])

	return {
		"name": sys_name,
		"tier": tier,
		"faction": system_faction,
		"description": description,
		"star_color": STAR_COLORS[rng.randi() % STAR_COLORS.size()],
		"star_radius": radius,
		"planet": {
			"pos": [cos(planet_ang) * orbit, sin(planet_ang) * orbit],
			"radius": rng.randf_range(280.0, 480.0),
			"base": PLANET_BASES[rng.randi() % PLANET_BASES.size()],
			"accent": PLANET_ACCENTS[rng.randi() % PLANET_ACCENTS.size()],
		},
		"station": {
			"pos": [cos(station_ang) * orbit_radius, sin(station_ang) * orbit_radius],
			"name": station_name,
		},
		"beacon": {"pos": [cos(beacon_ang) * orbit_radius, sin(beacon_ang) * orbit_radius]},
		"belts": belts,
		"large_asteroids": large,
		"prices": prices,
		"jump_cost": 150 + tier * 45,
		"unlocked_by": risk_skill,
		"claimable": true,
		"core": core,
		"risk": float(TIER_RISK[clampi(tier, 0, TIER_RISK.size() - 1)]),
		"generated": true,
		"galaxy_pos": galaxy_pos,
	}
