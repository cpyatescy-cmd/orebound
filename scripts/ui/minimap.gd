extends Control
class_name Minimap
## A 2D radar of the star system. Reads live nodes from the "asteroids" and
## "stations" groups so it never needs to be kept in sync manually.

var main
var _pulse := 0.0

const MAP_RADIUS := 92.0
const WORLD_RADIUS := 6500.0
const ACCENT := Color("#4fd1ff")


func anomaly_reveal_range() -> float:
	# Reveal salvage contacts at scanner range, not from across the system.
	return Ship.SCAN_RANGE + Game.scan_range_bonus()


func anomaly_visible_at(distance: float) -> bool:
	return distance <= anomaly_reveal_range()


func _ready() -> void:
	custom_minimum_size = Vector2(200, 200)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, 10.0)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var radius := WORLD_RADIUS
	if main != null and "world_bound" in main and float(main.world_bound) > 1.0:
		radius = float(main.world_bound)
	var k := MAP_RADIUS / maxf(1.0, radius)

	draw_circle(c, MAP_RADIUS + 3.0, Color(0.02, 0.04, 0.08, 0.85))
	draw_arc(c, MAP_RADIUS, 0.0, TAU, 64, Color(0.28, 0.44, 0.6, 0.7), 1.5)
	draw_arc(c, MAP_RADIUS * 0.5, 0.0, TAU, 48, Color(0.28, 0.44, 0.6, 0.25), 1.0)

	# star
	draw_circle(c, 5.0, Color(1.0, 0.85, 0.45))

	# asteroids
	var tracked_ores: Array = []
	var tracked_recipe := Game.tracked_recipe_data()
	if not tracked_recipe.is_empty() and String(tracked_recipe.get("category", "")) == "refine":
		tracked_ores = Game.tracked_recipe_base_ores()
	for a in get_tree().get_nodes_in_group("asteroids"):
		if not is_instance_valid(a):
			continue
		var col := DB.item_color(a.ore_id) if a.scanned else Color(0.56, 0.60, 0.64)
		var ap: Vector2 = c + a.position * k
		draw_circle(ap, 1.4, Color(col.r, col.g, col.b, 0.85))
		if not tracked_ores.is_empty():
			for patch in a.patches:
				if float(patch.get("remaining", 0.0)) > 0.01 and tracked_ores.has(String(patch.get("ore", ""))):
					var ring := 4.0 + 1.4 * sin(_pulse * 4.0)
					draw_arc(ap, ring, 0.0, TAU, 16, Color(1.0, 0.81, 0.42, 0.9), 1.4)
					break

	# large static asteroids / platform sites
	for rock in get_tree().get_nodes_in_group("large_asteroids"):
		if not is_instance_valid(rock):
			continue
		var lp: Vector2 = c + rock.position * k
		var lcol := DB.item_color(rock.ore_id)
		draw_arc(lp, 6.0, 0.0, TAU, 20, Color(lcol.r, lcol.g, lcol.b, 0.9), 1.5)
		draw_circle(lp, 2.3, lcol)
		if not tracked_ores.is_empty() and (tracked_ores.has(String(rock.ore_id))
			or tracked_ores.has(String(rock.secondary_id))):
			var ring := 8.5 + 1.6 * sin(_pulse * 4.0)
			draw_arc(lp, ring, 0.0, TAU, 22, Color(1.0, 0.81, 0.42, 0.9), 1.5)
		if Game.platform_deployed(Game.current_system, rock.site_id):
			draw_arc(lp, 9.0, 0.0, TAU, 20, Color(0.36, 0.88, 0.75, 0.7), 1.0)
		if Game.is_asteroid_claimed(Game.current_system, rock.site_id):
			var d := PackedVector2Array([lp + Vector2(0, -8), lp + Vector2(3, -5), lp + Vector2(0, -2), lp + Vector2(-3, -5)])
			draw_colored_polygon(d, Color(0.43, 0.9, 0.65, 0.95))

	# stations
	for s in get_tree().get_nodes_in_group("stations"):
		if not is_instance_valid(s):
			continue
		var p: Vector2 = c + s.position * k
		draw_circle(p, 5.0, Color(s.accent.r, s.accent.g, s.accent.b, 0.25))
		draw_circle(p, 3.0, s.accent)
		if String(s.tier) == "outpost":
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.81, 0.42, 0.95))
			draw_arc(p, 7.0, 0.0, TAU, 16, Color(1.0, 0.81, 0.42, 0.55), 1.0)

	# faction traffic
	for n in get_tree().get_nodes_in_group("npc_ships"):
		if not is_instance_valid(n):
			continue
		var np: Vector2 = c + n.position * k
		var col: Color = n.color
		var tri := PackedVector2Array([
			np + Vector2(4, 0), np + Vector2(-3, 2.5), np + Vector2(-3, -2.5),
		])
		draw_colored_polygon(tri, Color(col.r, col.g, col.b, 0.9))

	# anomalies / salvage sites, hidden until the player is close enough to
	# resolve them on the scanner
	for a in get_tree().get_nodes_in_group("anomalies"):
		if not is_instance_valid(a):
			continue
		if main == null or not is_instance_valid(main.ship):
			continue
		if not anomaly_visible_at(a.global_position.distance_to(main.ship.global_position)):
			continue
		var ap: Vector2 = c + a.position * k
		var acol: Color = a.color
		var dia := PackedVector2Array([
			ap + Vector2(0, -5), ap + Vector2(5, 0), ap + Vector2(0, 5), ap + Vector2(-5, 0),
		])
		draw_colored_polygon(dia, Color(acol.r, acol.g, acol.b, 0.9))
		draw_arc(ap, 7.0, 0.0, TAU, 16, Color(acol.r, acol.g, acol.b, 0.45), 1.0)

	# player-specific pirate clearance sites
	for poi in get_tree().get_nodes_in_group("pirate_pois"):
		if not is_instance_valid(poi):
			continue
		var pp: Vector2 = c + poi.position * k
		var mark := PackedVector2Array([
			pp + Vector2(0, -6), pp + Vector2(6, 0), pp + Vector2(0, 6), pp + Vector2(-6, 0),
		])
		draw_colored_polygon(mark, Color(1.0, 0.28, 0.28, 0.95))
		draw_arc(pp, 9.0, 0.0, TAU, 18, Color(1.0, 0.28, 0.28, 0.55), 1.0)

	# Quiet Signal lattice nodes
	for sn in get_tree().get_nodes_in_group("signal_nodes"):
		if not is_instance_valid(sn):
			continue
		var sp: Vector2 = c + sn.position * k
		var sc: Color = sn.color
		var sd := PackedVector2Array([
			sp + Vector2(0, -7), sp + Vector2(7, 0), sp + Vector2(0, 7), sp + Vector2(-7, 0),
		])
		draw_colored_polygon(sd, Color(sc.r, sc.g, sc.b, 0.95))
		draw_arc(sp, 10.0, 0.0, TAU, 20, Color(sc.r, sc.g, sc.b, 0.55), 1.1)

	# hostiles / escorts
	for h in get_tree().get_nodes_in_group("hostiles"):
		if not is_instance_valid(h):
			continue
		var hp: Vector2 = c + h.position * k
		draw_circle(hp, 3.2, Color(1.0, 0.35, 0.35, 0.95))
		draw_arc(hp, 6.0, 0.0, TAU, 16, Color(1.0, 0.35, 0.35, 0.4), 1.0)
	for e in get_tree().get_nodes_in_group("escorts"):
		if not is_instance_valid(e):
			continue
		var ep: Vector2 = c + e.position * k
		draw_circle(ep, 2.2, ACCENT)
	for p in get_tree().get_nodes_in_group("patrols"):
		if not is_instance_valid(p):
			continue
		var pp: Vector2 = c + p.position * k
		draw_circle(pp, 3.0, Color(0.35, 0.8, 1.0, 0.9))
		draw_arc(pp, 5.0, 0.0, TAU, 12, Color(0.35, 0.8, 1.0, 0.35), 1.0)

	# player logistics traffic
	for l in get_tree().get_nodes_in_group("logistics_ships"):
		if not is_instance_valid(l):
			continue
		var lp: Vector2 = c + l.position * k
		draw_rect(Rect2(lp - Vector2(2, 2), Vector2(4, 4)), Color(0.43, 0.9, 0.65, 0.85))

	# survey beacon
	if main != null and main.has_method("outpost_count") and main.outpost_count() < 3:
		var bp: Vector2 = c + main.claim_pos * k
		draw_arc(bp, 6.0, 0.0, TAU, 20, Color(0.43, 0.9, 0.65), 1.5)

	# selected map destination highlight
	if Game.nav_destination_local():
		var dp: Vector2 = c + Game.nav_destination_pos() * k
		var d_wave := 0.5 + 0.5 * sin(_pulse * 4.0)
		draw_arc(dp, 8.0 + 3.5 * d_wave, 0.0, TAU, 24,
			Color(1.0, 0.81, 0.42, 0.95), 1.8, true)
		draw_arc(dp, 13.0 - 2.5 * d_wave, 0.0, TAU, 24,
			Color(1.0, 0.81, 0.42, 0.36), 1.0, true)
		draw_circle(dp, 2.8, Color(1.0, 0.86, 0.54, 1.0))

	# player
	if main != null and is_instance_valid(main.ship):
		var sp: Vector2 = c + main.ship.global_position * k
		var dir := Vector2.RIGHT.rotated(main.ship.rotation)
		var tri := PackedVector2Array([
			sp + dir * 7.5,
			sp + dir.rotated(2.5) * 4.5,
			sp + dir.rotated(-2.5) * 4.5,
		])
		draw_colored_polygon(tri, Color.WHITE)
		draw_arc(sp, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.25), 1.0)
