extends Control
class_name SystemMap
## Local-system schematic for the station Star Map tab. Shows the star, planets,
## stations, large/dynamic asteroids and jump points. Ships are never drawn.

const BG := Color(0.015, 0.035, 0.062, 0.98)
const GRID := Color(0.18, 0.34, 0.48, 0.22)
const LINE := Color(0.25, 0.45, 0.62, 0.7)
const TEXT := Color("#dbe7f3")
const MUTED := Color("#7f90a8")
const ACCENT := Color("#4fd1ff")
const GOLD := Color("#ffcf6b")
const GREEN := Color("#6ee7a8")
const RED := Color("#ff6b6b")
const FactoryTooltipScript := preload("res://scripts/ui/factory_tooltip.gd")

var main
var system_id := "sol"
var live_world := true
var _t := 0.0
var _tip
var _touch_hold_time := 0.0
var _touch_entry: Dictionary = {}
var _touch_pos := Vector2.ZERO
var _touch_holding := false
var _zoom := 1.0
var _pan := Vector2.ZERO
var _dragging := false
var _drag_moved := false
var _drag_last := Vector2.ZERO
var _press_pos := Vector2.ZERO
var selected_key := ""

signal entry_picked(entry: Dictionary)


func _ready() -> void:
	custom_minimum_size = Vector2(640, 420)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tip = FactoryTooltipScript.new()
	add_child(_tip)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _touch_holding and _tip != null and not _tip.visible:
		_touch_hold_time += delta
		if _touch_hold_time >= 0.45:
			var text := entry_text(_touch_entry)
			if not text.is_empty():
				_tip.show_name(text, _touch_pos)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		_zoom_by(event.factor)
		accept_event()
		return
	if event is InputEventPanGesture:
		_zoom_by(1.0 - event.delta.y * 0.004)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(1.15)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(1.0 / 1.15)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				_dragging = true
				_drag_moved = false
				_drag_last = event.position
				_press_pos = event.position
				accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_dragging = false
			if not _drag_moved:
				var pick := entry_at(event.position)
				if not pick.is_empty():
					selected_key = String(pick.get("key", ""))
					entry_picked.emit(pick)
			accept_event()
		return
	if event is InputEventMouseMotion:
		if _dragging:
			var delta: Vector2 = event.position - _drag_last
			_drag_last = event.position
			if event.position.distance_to(_press_pos) > 4.0:
				_drag_moved = true
			if _drag_moved:
				_pan_by(delta)
				accept_event()
				return
		tooltip_text = entry_text(entry_at(event.position))
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_drag_moved = false
			_drag_last = event.position
			_press_pos = event.position
			_touch_entry = entry_at(event.position)
			_touch_pos = event.position
			_touch_hold_time = 0.0
			_touch_holding = not _touch_entry.is_empty()
			if _tip != null:
				_tip.hide_tip()
			accept_event()
			return
		if _dragging:
			_dragging = false
			_touch_holding = false
			if _tip != null:
				_tip.hide_tip()
			if not _drag_moved:
				var pick := entry_at(event.position)
				if not pick.is_empty():
					selected_key = String(pick.get("key", ""))
					entry_picked.emit(pick)
			accept_event()
		return
	if event is InputEventScreenDrag and _dragging:
		var delta: Vector2 = event.position - _drag_last
		_drag_last = event.position
		if event.position.distance_to(_press_pos) > 6.0:
			_drag_moved = true
		if _drag_moved:
			_pan_by(delta)
			_touch_holding = false
			if _tip != null:
				_tip.hide_tip()
			accept_event()
			return
		_touch_pos = event.position
		var next := entry_at(event.position)
		if String(next.get("key", "")) != String(_touch_entry.get("key", "")):
			_touch_hold_time = 0.0
			_touch_entry = next
			if _tip != null:
				_tip.hide_tip()
		return


func _pan_by(delta: Vector2) -> void:
	_pan += delta
	_clamp_pan()
	queue_redraw()


func _pan_limit() -> Vector2:
	## Content fills the smaller axis at zoom 1; the free space on each axis
	## becomes the drag range, so panning works immediately without exposing
	## blank space beyond the map.
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var margin := 34.0
	var side := minf(maxf(10.0, size.x - margin * 2.0), maxf(10.0, size.y - margin * 2.0)) * _zoom
	return Vector2(absf(size.x - side), absf(size.y - side)) * 0.5


func _clamp_pan() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var limit := _pan_limit()
	_pan.x = clampf(_pan.x, -limit.x, limit.x)
	_pan.y = clampf(_pan.y, -limit.y, limit.y)


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, 0.7, 2.8)
	_clamp_pan()
	queue_redraw()


func entries() -> Array:
	var out: Array = []
	var data := DB.system_data(system_id)
	if data.is_empty():
		return out
	var scale := _world_scale()
	var star_color := Color(String(data.get("star_color", "#fff0c0")))
	out.append({
		"key": "star", "kind": "star", "name": String(data.get("name", system_id)),
		"pos": Vector2.ZERO, "radius": 7.0, "color": star_color,
	})
	for planet in data.get("planets", []):
		var ppos: Array = planet.get("pos", [0.0, 0.0])
		out.append({
			"key": "planet:%s" % String(planet.get("name", "")),
			"kind": "planet", "name": String(planet.get("name", "Planet")),
			"pos": Vector2(float(ppos[0]), float(ppos[1])) * scale,
			"radius": maxf(4.0, float(planet.get("radius", 300.0)) * 1.45 * 0.18),
			"color": Color(String(planet.get("base", "#2c5478"))),
		})
	if live_world and main != null and "stations" in main and not main.stations.is_empty():
		for station in main.stations:
			if not is_instance_valid(station):
				continue
			out.append({
				"key": "station:%s" % String(station.station_name),
				"kind": "station", "name": String(station.station_name),
				"pos": station.position, "tier": String(station.tier),
				"color": station.accent,
			})
	else:
		for station in data.get("stations", []):
			var spos: Array = station.get("pos", [0.0, 0.0])
			out.append({
				"key": "station:%s" % String(station.get("name", "")),
				"kind": "station", "name": String(station.get("name", "Station")),
				"pos": Vector2(float(spos[0]), float(spos[1])) * scale,
				"tier": String(station.get("tier", "hub")), "color": ACCENT,
			})
	if live_world and main != null and "large_asteroids" in main and not main.large_asteroids.is_empty():
		for rock in main.large_asteroids:
			if not is_instance_valid(rock):
				continue
			out.append({
				"key": "large:%s" % String(rock.site_id), "kind": "large_asteroid",
				"name": String(rock.display_name), "pos": rock.position,
				"radius": maxf(3.0, float(rock.radius) * 0.08),
				"ore": String(rock.ore_id), "secondary": String(rock.secondary_id),
				"color": DB.item_color(String(rock.ore_id)),
			})
	else:
		for site in data.get("large_asteroids", []):
			var apos: Array = site.get("pos", [0.0, 0.0])
			var ore := String(site.get("ore", "hematite"))
			out.append({
				"key": "large:%s" % String(site.get("id", "")), "kind": "large_asteroid",
				"name": String(site.get("name", "Large Asteroid")),
				"pos": Vector2(float(apos[0]), float(apos[1])) * scale,
				"radius": maxf(3.0, float(site.get("radius", 200.0)) * 0.08),
				"ore": ore, "secondary": String(site.get("secondary", "")),
				"color": DB.item_color(ore),
			})
	if live_world and main != null and "anomalies" in main:
		for site in main.anomalies:
			if not is_instance_valid(site):
				continue
			out.append({
				"key": "anomaly:%s" % String(site.site_id), "kind": "anomaly",
				"name": String(site.display_name), "pos": site.position,
				"color": site.color, "radius": maxf(3.0, float(site.radius) * 0.12),
				"anomaly_id": String(site.anomaly_id),
			})
	var unscanned := 0
	if live_world and main != null and "asteroids" in main:
		for rock in main.asteroids:
			if not is_instance_valid(rock):
				continue
			if not rock.scanned:
				unscanned += 1
			out.append({
				"key": "asteroid:%d" % int(rock.asteroid_id), "kind": "asteroid",
				"name": "Asteroid", "pos": rock.position,
				"radius": maxf(1.6, float(rock.radius) * 0.06),
				"scanned": bool(rock.scanned), "ore": String(rock.ore_id),
				"patches": rock.patches.duplicate(true),
				"color": DB.item_color(String(rock.ore_id)) if rock.scanned else Color("#9fb3c8"),
			})
	out.append({
		"key": "asteroids:summary", "kind": "asteroid_summary",
		"count": out.filter(func(e): return String(e.get("kind", "")) == "asteroid").size(),
		"unscanned": unscanned,
	})
	var jump_index := 0
	for sid in Game.discovered_systems:
		var dest := String(sid)
		if dest == system_id or DB.system_data(dest).is_empty():
			continue
		var dest_data := DB.system_data(dest)
		var gp: Array = dest_data.get("galaxy_pos", [0.0, 0.0])
		var cur_gp: Array = data.get("galaxy_pos", [0.0, 0.0])
		var delta := Vector2(float(gp[0]) - float(cur_gp[0]), float(gp[1]) - float(cur_gp[1]))
		var angle := atan2(delta.y, delta.x) if delta.length() > 0.001 \
			else TAU * float(jump_index) / maxf(1.0, float(Game.discovered_systems.size() - 1))
		out.append({
			"key": "jump:%s" % dest, "kind": "jump", "name": String(dest_data.get("name", dest)),
			"pos": Vector2(cos(angle), sin(angle)) * _extent() * 0.92,
			"unlocked": Game.jump_gate(dest).is_empty(),
			"color": GREEN if Game.jump_gate(dest).is_empty() else RED,
		})
		jump_index += 1
	out.append({
		"key": "jump:portal", "kind": "jump", "name": "Jump Portal",
		"pos": Game.jump_portal_direction(system_id) * _extent() * 0.84,
		"unlocked": true, "color": ACCENT,
	})
	return out


func entry_at(point: Vector2) -> Dictionary:
	var t := _transform()
	var best: Dictionary = {}
	var best_d := INF
	for entry in entries():
		if not entry.has("pos"):
			continue
		var kind := String(entry.get("kind", ""))
		if kind == "asteroid_summary":
			continue
		var screen := Vector2(t["center"]) + (Vector2(entry["pos"]) - Vector2(t["zero"])) * float(t["scale"])
		var radius := _screen_radius(entry)
		var d := point.distance_to(screen)
		if d <= maxf(10.0, radius + 5.0) and d < best_d:
			best = entry
			best_d = d
	return best


func entry_text(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	var kind := String(entry.get("kind", ""))
	match kind:
		"star":
			return "STAR  //  %s" % String(entry.get("name", ""))
		"planet":
			return "PLANET  //  %s" % String(entry.get("name", ""))
		"station":
			return "STATION  //  %s  //  %s" % [
				String(entry.get("name", "")), String(entry.get("tier", "")).to_upper(),
			]
		"large_asteroid":
			var secondary := String(entry.get("secondary", ""))
			var extra := "  //  %s trace" % DB.item_name(secondary) if not secondary.is_empty() else ""
			return "LARGE ASTEROID  //  %s  //  %s%s" % [
				String(entry.get("name", "")), DB.item_name(String(entry.get("ore", ""))), extra,
			]
		"asteroid":
			if not bool(entry.get("scanned", false)):
				return "UNSCANNED ASTEROID  //  SCAN WITH R"
			var parts := PackedStringArray()
			for patch in entry.get("patches", []):
				var remaining := int(float(patch.get("remaining", 0.0)))
				if remaining > 0:
					parts.append("%s %d" % [DB.item_name(String(patch.get("ore", ""))), remaining])
			return "SCANNED ASTEROID  //  %s" % ("   ".join(parts) if not parts.is_empty() else "DEPLETED")
		"jump":
			return "JUMP POINT  //  %s  //  %s" % [
				String(entry.get("name", "")), "OPEN" if bool(entry.get("unlocked", false)) else "LOCKED",
			]
		"anomaly":
			return "EXPLORATION SITE  //  %s" % String(entry.get("name", "Site"))
	return ""


func _draw() -> void:
	var t := _transform()
	var center := Vector2(t["center"])
	var scale := float(t["scale"])
	var extent := _extent()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var star_rng := RandomNumberGenerator.new()
	star_rng.seed = 73317
	for i in range(110):
		var sp := Vector2(star_rng.randf() * size.x, star_rng.randf() * size.y)
		var twinkle := 0.5 + 0.5 * sin(_t * 1.4 + float(i) * 1.9)
		draw_circle(sp, 0.6 + star_rng.randf() * 1.2,
			Color(0.66, 0.82, 1.0, 0.10 + 0.30 * twinkle))
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1.0, 1.0)), LINE, false, 1.0)
	for ring in [0.25, 0.5, 0.75, 1.0]:
		draw_arc(center, extent * scale * ring, 0.0, TAU, 96, GRID, 1.0)
	draw_line(Vector2(center.x - extent * scale, center.y), Vector2(center.x + extent * scale, center.y),
		GRID, 1.0)
	draw_line(Vector2(center.x, center.y - extent * scale), Vector2(center.x, center.y + extent * scale),
		GRID, 1.0)

	var draw_entries := entries()
	var faction_id := DB.system_faction(system_id)
	var faction_color := DB.faction_color(faction_id)
	draw_circle(center, extent * scale * 0.97, Color(faction_color.r, faction_color.g, faction_color.b, 0.025))
	for entry in draw_entries:
		if not entry.has("pos") or String(entry.get("kind", "")) != "planet":
			continue
		var p_screen := center + (Vector2(entry["pos"]) - Vector2(t["zero"])) * scale
		var orbit_r := p_screen.distance_to(center)
		if orbit_r > 4.0:
			draw_arc(center, orbit_r, 0.0, TAU, 96,
				Color(faction_color.r, faction_color.g, faction_color.b, 0.20), 1.0)
			draw_arc(center, orbit_r, -0.25, 0.25, 12, Color(0.65, 0.85, 1.0, 0.30), 1.2)

	var star_data := DB.system_data(system_id)
	var star_color := Color(String(star_data.get("star_color", "#fff0c0")))
	draw_circle(center, 46.0, Color(star_color.r, star_color.g, star_color.b, 0.06))
	draw_circle(center, 28.0, Color(star_color.r, star_color.g, star_color.b, 0.13))
	for r in range(10):
		var ray_angle := float(r) * TAU / 10.0 + _t * 0.18
		var ray_dir := Vector2(cos(ray_angle), sin(ray_angle))
		draw_line(center + ray_dir * 17.0,
			center + ray_dir * (28.0 + 5.0 * sin(_t * 2.0 + float(r))),
			Color(star_color.r, star_color.g, star_color.b, 0.30), 1.3)

	for entry in draw_entries:
		if not entry.has("pos"):
			continue
		var kind := String(entry.get("kind", ""))
		if kind == "asteroid_summary":
			continue
		var screen := center + (Vector2(entry["pos"]) - Vector2(t["zero"])) * scale
		var color := Color(entry.get("color", TEXT))
		if String(entry.get("key", "")) == selected_key:
			draw_arc(screen, maxf(10.0, _screen_radius(entry) + 6.0), 0.0, TAU, 32,
				Color(1.0, 0.81, 0.42, 0.95), 2.0)
			draw_circle(screen, maxf(4.0, _screen_radius(entry) + 2.0),
				Color(1.0, 0.81, 0.42, 0.12))
		match kind:
			"jump":
				var out_dir := (screen - center).normalized()
				var tip := screen + out_dir * 6.0
				var left := Vector2(-(tip - screen).y, (tip - screen).x).normalized() * 4.5
				draw_arc(screen, 10.0 + 1.5 * sin(_t * 2.2), 0.0, TAU, 24,
					Color(color.r, color.g, color.b, 0.35), 1.2)
				draw_line(center + out_dir * 32.0, screen - out_dir * 8.0,
					Color(color.r, color.g, color.b, 0.12), 1.0)
				draw_colored_polygon(PackedVector2Array([tip, screen + left, screen - left]), color)
				draw_circle(screen, 3.5, color.lightened(0.25))
				draw_string(ThemeDB.fallback_font, screen + Vector2(7, 4),
					"JUMP " + String(entry.get("name", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
					9, color)
			"planet":
				var pr := _screen_radius(entry)
				draw_circle(screen, pr * 2.2, Color(color.r, color.g, color.b, 0.07))
				draw_circle(screen, pr + 3.0, Color(color.r, color.g, color.b, 0.16))
				draw_circle(screen, pr, color.darkened(0.42))
				draw_circle(screen + Vector2(-pr * 0.20, -pr * 0.18), pr * 0.86, color)
				draw_circle(screen + Vector2(pr * 0.34, pr * 0.18), pr * 0.74,
					Color(0.015, 0.03, 0.06, 0.56))
				draw_arc(screen, pr + 2.4, -PI * 0.9, PI * 0.15, 24,
					Color(color.lightened(0.5), 0.55 + 0.15 * sin(_t * 1.7)), 1.3)
				draw_string(ThemeDB.fallback_font, screen + Vector2(0, pr + 12),
					String(entry.get("name", "")), HORIZONTAL_ALIGNMENT_CENTER, 0, 9, MUTED)
			"station":
				var r := 5.0
				var pts := PackedVector2Array([
					screen + Vector2(0, -r), screen + Vector2(r, 0),
					screen + Vector2(0, r), screen + Vector2(-r, 0),
				])
				draw_circle(screen, 9.0 + 1.5 * sin(_t * 2.8), Color(color.r, color.g, color.b, 0.10))
				draw_colored_polygon(pts, color)
				var outline := pts.duplicate()
				outline.append(pts[0])
				draw_polyline(outline, Color(0.02, 0.05, 0.09), 1.0)
				draw_string(ThemeDB.fallback_font, screen + Vector2(8, 4),
					String(entry.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TEXT)
			"large_asteroid":
				var rr := _screen_radius(entry)
				draw_circle(screen, rr, color)
				draw_arc(screen, rr, 0.0, TAU, 24, Color(0.02, 0.05, 0.09, 0.9), 1.0)
				draw_string(ThemeDB.fallback_font, screen + Vector2(0, rr + 12),
					"%s // %s" % [String(entry.get("name", "")), DB.item_name(String(entry.get("ore", "")))],
					HORIZONTAL_ALIGNMENT_CENTER, 0, 9, MUTED)
			"asteroid":
				var ar := _screen_radius(entry)
				if bool(entry.get("scanned", false)):
					draw_circle(screen, ar, color)
				else:
					draw_arc(screen, ar, 0.0, TAU, 16, Color("#9fb3c8"), 1.2)
			"anomaly":
				var acolor := Color(entry.get("color", GOLD))
				var ad := 5.5 + 1.2 * sin(_t * 2.6)
				var adia := PackedVector2Array([
					screen + Vector2(0, -ad), screen + Vector2(ad, 0),
					screen + Vector2(0, ad), screen + Vector2(-ad, 0),
				])
				draw_colored_polygon(adia, Color(acolor.r, acolor.g, acolor.b, 0.85))
				draw_arc(screen, ad + 4.0, 0.0, TAU, 20, Color(acolor.r, acolor.g, acolor.b, 0.45), 1.1)
				draw_string(ThemeDB.fallback_font, screen + Vector2(8, 4),
					String(entry.get("name", "Site")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, acolor)
			"star":
				draw_circle(screen, 16.0, Color(color.r, color.g, color.b, 0.16))
				draw_circle(screen, 10.0, Color(color.r, color.g, color.b, 0.34))
				draw_circle(screen, 6.0, color)
	if live_world and main != null and is_instance_valid(main.ship):
		var zero: Vector2 = t["zero"]
		var ship_pos: Vector2 = main.ship.global_position
		var player_screen: Vector2 = center + (ship_pos - zero) * scale
		var heading: Vector2 = Vector2.RIGHT.rotated(float(main.ship.rotation))
		var side: Vector2 = heading.orthogonal() * 4.0
		draw_circle(player_screen, 9.0, Color(0.35, 0.9, 1.0, 0.14))
		draw_colored_polygon(PackedVector2Array([
			player_screen + heading * 7.0, player_screen - heading * 4.0 + side,
			player_screen - heading * 4.0 - side,
		]), Color("#4fd1ff"))

func _screen_radius(entry: Dictionary) -> float:
	var t := _transform()
	if String(entry.get("kind", "")) == "station":
		return 5.0
	if String(entry.get("kind", "")) == "star":
		return 10.0
	var world_radius := float(entry.get("radius", 3.0))
	var screen := world_radius * float(t["scale"])
	var kind := String(entry.get("kind", ""))
	if kind == "planet":
		return clampf(screen, 4.0, 26.0)
	if kind == "large_asteroid":
		return clampf(screen, 4.0, 16.0)
	return clampf(screen, 1.6, 4.5)


func _world_scale() -> float:
	if main != null and "world_scale" in main:
		return float(main.world_scale)
	return 1.0


func _extent() -> float:
	if main != null and "world_bound" in main and float(main.world_bound) > 1.0:
		return float(main.world_bound)
	return 6500.0


func _transform() -> Dictionary:
	var margin := 34.0
	var extent := _extent()
	var usable := Vector2(maxf(10.0, size.x - margin * 2.0), maxf(10.0, size.y - margin * 2.0))
	var scale := minf(usable.x, usable.y) / maxf(1.0, extent * 2.0) * _zoom
	return {"center": size * 0.5 + _pan, "zero": Vector2.ZERO, "scale": scale, "extent": extent}
