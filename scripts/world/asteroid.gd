extends StaticBody2D
class_name Asteroid
## A single mineable rock. Ore type, richness and hardness are set by the world
## builder. The ore colour and ID tag make each resource readable at a glance;
## face shading is calculated from the system star and nearby station lights.

signal depleted(asteroid: Asteroid)

const VOLATILE_DEFAULT_RADIUS := 260.0
const VOLATILE_MIN_SCALE := 0.25
const STONE_INSTABILITY_CHANCE := 0.16
const STONE_INSTABILITY_MIN := 0.06
const STONE_INSTABILITY_MAX := 0.14
const COLLAPSE_WARNING_AT := 0.75

var ore_id := "hematite"
var asteroid_id: int = -1
var richness := 40.0
var max_richness := 40.0
var radius := 24.0
var hardness := 1.0
var patches: Array = []
var scanned := false
var last_mined_ore := "hematite"
var stone_mined := 0.0
var instability := 0.0

var _points := PackedVector2Array()
var _craters: Array = []
var _body := Color(0.6, 0.5, 0.4)
var _rng := RandomNumberGenerator.new()
var _vanishing := false
var _volatile := false
var _t := 0.0
var _burst_t := -1.0
var _label: Label


func configure(p_ore: String, p_richness: float, p_radius: float, p_seed: int, p_id: int = -1) -> void:
	configure_patches([{
		"ore": p_ore,
		"amount": p_richness,
		"pos": [0.0, 0.0],
		"radius": 0.46,
	}], p_radius, p_seed, p_id, false)


func configure_patches(patch_specs: Array, p_radius: float, p_seed: int, p_id: int = -1,
		p_scanned: bool = false) -> void:
	asteroid_id = p_id
	radius = p_radius
	_rng.seed = p_seed
	scanned = p_scanned
	patches = []
	var hardest := 0.0
	var total := 0.0
	for raw in patch_specs:
		if not (raw is Dictionary):
			continue
		var spec: Dictionary = raw
		var ore := String(spec.get("ore", "hematite"))
		var amount := maxf(1.0, float(spec.get("amount", 1.0)))
		var pos_arr: Array = spec.get("pos", [0.0, 0.0])
		var patch := {
			"ore": ore,
			"amount": amount,
			"remaining": amount,
			"pos": Vector2(float(pos_arr[0]), float(pos_arr[1])),
			"radius": clampf(float(spec.get("radius", 0.35)), 0.12, 0.55),
		}
		patches.append(patch)
		total += amount
		hardest = maxf(hardest, float(DB.item_value(ore)))
	if patches.is_empty():
		patches.append({
			"ore": "hematite", "amount": 20.0, "remaining": 20.0,
			"pos": Vector2.ZERO, "radius": 0.46,
		})
		total = 20.0
	richness = total
	max_richness = total
	ore_id = _dominant_ore()
	hardness = 1.0 + clampf(hardest / 60.0, 0.0, 0.7)
	_volatile = has_volatile()
	last_mined_ore = ore_id
	if is_inside_tree():
		_refresh_visuals()


func _dominant_ore() -> String:
	var best := "hematite"
	var best_amount := -1.0
	for patch in patches:
		if float(patch.get("remaining", 0.0)) > best_amount:
			best_amount = float(patch.get("remaining", 0.0))
			best = String(patch.get("ore", "hematite"))
	return best


func remaining_total() -> float:
	var total := 0.0
	for patch in patches:
		total += maxf(0.0, float(patch.get("remaining", 0.0)))
	return total


func is_exhausted() -> bool:
	return remaining_total() <= 0.01


func _ready() -> void:
	add_to_group("asteroids")
	_build_shape()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius * 0.9
	shape.shape = circle
	add_child(shape)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-72, -radius - 30)
	_label.size = Vector2(144, 22)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.9))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_refresh_visuals()
	set_process(_volatile)
	queue_redraw()


func _refresh_visuals() -> void:
	var dominant := _dominant_ore()
	if scanned:
		_body = Color(0.40, 0.38, 0.36).lerp(DB.item_color(dominant), 0.62)
	else:
		_body = Color(0.42, 0.41, 0.39)
	if _label != null:
		_label.text = _tag_text()
		_label.add_theme_color_override("font_color", _body.lightened(0.35))
	queue_redraw()


func _tag_text() -> String:
	if is_exhausted():
		return "DEPLETED"
	if not scanned:
		return "UNSCANNED" + ("  !" if _volatile else "")
	var count := 0
	for patch in patches:
		if float(patch.get("remaining", 0.0)) > 0.01:
			count += 1
	var tag := "%s %d" % [_dominant_ore().substr(0, 4).to_upper(), int(ceil(remaining_total()))]
	if count > 1:
		tag = "%d ORES %d" % [count, int(ceil(remaining_total()))]
	if _volatile:
		tag += " !"
	return tag


func scan_snapshot() -> Dictionary:
	var out: Array = []
	for patch in patches:
		var pos: Vector2 = patch.get("pos", Vector2.ZERO)
		out.append({
			"ore": String(patch.get("ore", "hematite")),
			"amount": float(patch.get("amount", 0.0)),
			"pos": [pos.x, pos.y],
			"radius": float(patch.get("radius", 0.35)),
		})
	return { "patches": out, "dominant": _dominant_ore(), "volatile": _volatile }


func mark_scanned() -> void:
	if scanned:
		return
	scanned = true
	_refresh_visuals()


func apply_scan_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var raw = snapshot.get("patches", [])
	if raw is Array and not (raw as Array).is_empty():
		var specs: Array = []
		for entry in raw:
			if entry is Dictionary:
				specs.append(entry)
		if not specs.is_empty():
			configure_patches(specs, radius, _rng.seed, asteroid_id, true)
			return
	scanned = true
	_refresh_visuals()


func patch_summary() -> String:
	if not scanned:
		return "UNSCANNED"
	var parts: PackedStringArray = []
	for patch in patches:
		var left := int(ceil(float(patch.get("remaining", 0.0))))
		if left <= 0:
			continue
		parts.append("%s %d" % [DB.item_name(String(patch.get("ore", ""))).to_upper(), left])
	if parts.is_empty():
		return "DEPLETED"
	return "  •  ".join(parts)


func has_volatile() -> bool:
	for patch in patches:
		if not DB.item_volatile(String(patch.get("ore", ""))).is_empty():
			return true
	return false


func volatile_ore() -> String:
	for patch in patches:
		var ore := String(patch.get("ore", ""))
		if not DB.item_volatile(ore).is_empty():
			return ore
	return ""


func _process(delta: float) -> void:
	_t += delta
	if _burst_t >= 0.0:
		_burst_t += delta
		if _burst_t > 0.6:
			_burst_t = -1.0
	queue_redraw()


func _build_shape() -> void:
	_points = PackedVector2Array()
	var verts := _rng.randi_range(9, 13)
	var offset := _rng.randf() * TAU
	for i in range(verts):
		var a := offset + TAU * float(i) / float(verts) + _rng.randf_range(-0.16, 0.16)
		var r := radius * _rng.randf_range(0.74, 1.12)
		_points.append(Vector2(cos(a), sin(a)) * r)

	_craters = []
	for i in range(_rng.randi_range(2, 4)):
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.1, 0.52) * radius
		_craters.append({
			"pos": Vector2(cos(a), sin(a)) * d,
			"r": _rng.randf_range(0.12, 0.26) * radius,
		})


func _light_direction() -> Vector2:
	# The star at world origin is the key light; nearby stations add fill light.
	var light := Vector2.ZERO
	var to_star := -global_position
	if to_star.length() > 1.0:
		light += to_star.normalized() * 1.7
	else:
		light += Vector2.RIGHT * 1.7
	for s in get_tree().get_nodes_in_group("stations"):
		if not is_instance_valid(s):
			continue
		var d := Vector2(s.global_position) - global_position
		var dist := d.length()
		if dist > 1.0 and dist < 1000.0:
			light += (d / dist) * ((1000.0 - dist) / 1000.0) * 1.1
	if light.length_squared() < 0.001:
		return Vector2.RIGHT
	return light.normalized()


func _draw() -> void:
	if _points.is_empty():
		return
	var light := _light_direction()
	var center := Vector2.ZERO

	# Individual facets: each gets its own Lambert-style shade from the light.
	for i in range(_points.size()):
		var p0: Vector2 = _points[i]
		var p1: Vector2 = _points[(i + 1) % _points.size()]
		var mid := (p0 + p1) * 0.5
		var normal := (mid - center).normalized()
		var lit := clampf(normal.dot(light), -1.0, 1.0)
		var face := _body.darkened(0.22)
		if lit > 0.0:
			face = _body.lightened(0.10 + 0.34 * lit)
		else:
			face = face.darkened(0.16 * -lit)
		draw_colored_polygon(PackedVector2Array([center, p0, p1]), face)

	var outline := _points.duplicate()
	outline.append(_points[0])
	draw_polyline(outline, _body.lightened(0.42), 1.6, true)

	for c in _craters:
		var pos: Vector2 = c["pos"]
		var cr: float = c["r"]
		draw_circle(pos, cr, _body.darkened(0.35))
		draw_circle(pos + light * cr * 0.18, cr * 0.62, _body.darkened(0.22))
		draw_arc(pos, cr, 0.0, TAU, 16, Color(1, 1, 1, 0.10), 1.0)

	# Ore patches: hidden seams until the rock is scanned, then coloured deposits.
	for patch in patches:
		var pp: Vector2 = patch.get("pos", Vector2.ZERO) * radius * 0.78
		var pr := maxf(3.0, float(patch.get("radius", 0.35)) * radius * 0.62)
		if float(patch.get("remaining", 0.0)) <= 0.01:
			continue
		if scanned:
			var pc := DB.item_color(String(patch.get("ore", "hematite")))
			draw_circle(pp, pr, Color(pc.r, pc.g, pc.b, 0.45))
			draw_circle(pp + light * pr * 0.12, pr * 0.58, Color(pc.r, pc.g, pc.b, 0.75))
			draw_arc(pp, pr, 0.0, TAU, 18, Color(pc.r, pc.g, pc.b, 0.95), 1.2)
		else:
			draw_circle(pp, pr, Color(0.16, 0.16, 0.17, 0.45))
			draw_arc(pp, pr, 0.0, TAU, 18, Color(0.55, 0.55, 0.56, 0.25), 1.0)

	if _volatile:
		var pulse := 0.28 + 0.24 * (0.5 + 0.5 * sin(_t * 4.0))
		draw_arc(Vector2.ZERO, radius * 1.2, 0.0, TAU, 32, Color(1.0, 0.52, 0.28, pulse), 2.0)
		draw_circle(Vector2(radius * 0.45, -radius * 0.62), 3.0, Color(1.0, 0.55, 0.25, 0.85))

	if _burst_t >= 0.0:
		var p := clampf(_burst_t / 0.6, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius * (1.1 + p * 2.2), 0.0, TAU, 32, Color(1.0, 0.72, 0.35, 1.0 - p), 3.0)
		draw_circle(Vector2.ZERO, radius * p * 1.4, Color(1.0, 0.85, 0.6, (1.0 - p) * 0.35))


func mine(amount: int, by_player: bool = true, source_position = null) -> int:
	## Legacy contract used by NPC ships and tests: drains patches in order.
	if _vanishing:
		return 0
	var left := amount
	var got_total := 0
	for i in range(patches.size()):
		if left <= 0:
			break
		var got := mine_patch(i, left, by_player, source_position)
		left -= got
		got_total += got
	return got_total


func mine_patch(index: int, amount: int, by_player: bool = false, source_position = null) -> int:
	## Removes up to `amount` from one patch. Returns the units removed.
	if _vanishing or index < 0 or index >= patches.size():
		return 0
	var patch: Dictionary = patches[index]
	var left := maxf(0.0, float(patch.get("remaining", 0.0)))
	var got := mini(amount, int(ceil(left)))
	if got <= 0:
		return 0
	patch["remaining"] = left - float(got)
	patches[index] = patch
	last_mined_ore = String(patch.get("ore", ore_id))
	ore_id = _dominant_ore()
	richness = remaining_total()
	var frac := clampf(richness / maxf(max_richness, 0.001), 0.0, 1.0)
	scale = Vector2.ONE * (0.42 + 0.58 * frac)
	if _label != null:
		_label.text = _tag_text()

	if by_player:
		_try_burst(source_position, patch)
	if is_exhausted():
		implode()
	queue_redraw()
	return got


func mine_stone(amount: int) -> Dictionary:
	## Cuts barren rock from the asteroid body, outside the ore patches. Each
	## unit can propagate a fracture; instability accumulates until the rock
	## breaks up regardless of how much ore is left.
	var result := {
		"mined": 0,
		"warning": false,
		"collapsed": instability >= 1.0,
	}
	if _vanishing or amount <= 0:
		return result
	stone_mined += float(amount)
	var before := instability
	for _i in range(amount):
		if randf() < STONE_INSTABILITY_CHANCE:
			instability = minf(1.0, instability + randf_range(STONE_INSTABILITY_MIN, STONE_INSTABILITY_MAX))
			if instability >= 1.0:
				break
	result["mined"] = amount
	result["warning"] = before < COLLAPSE_WARNING_AT and instability >= COLLAPSE_WARNING_AT
	result["collapsed"] = instability >= 1.0
	queue_redraw()
	return result


func add_instability(amount: float) -> bool:
	## Direct hook for scripted collapses and tests. Returns true when the
	## rock crosses the warning threshold on this call.
	var before := instability
	instability = clampf(instability + amount, 0.0, 1.0)
	queue_redraw()
	return before < COLLAPSE_WARNING_AT and instability >= COLLAPSE_WARNING_AT


func burst_damage_at(distance: float) -> float:
	var v := DB.item_volatile(volatile_ore())
	if v.is_empty():
		return 0.0
	var base := float(v.get("burst_damage", 0.0))
	var blast_radius := maxf(1.0, float(v.get("burst_radius", VOLATILE_DEFAULT_RADIUS)))
	var surface_distance := maxf(0.0, distance - radius * scale.x)
	var falloff := clampf(1.0 - surface_distance / blast_radius, VOLATILE_MIN_SCALE, 1.0)
	return base * falloff


func _try_burst(source_position = null, patch: Dictionary = {}) -> void:
	if not _volatile or _vanishing:
		return
	var ore := String(patch.get("ore", volatile_ore()))
	var v := DB.item_volatile(ore)
	if v.is_empty() or randf() > float(v.get("burst_chance", 0.0)):
		return
	var distance := 0.0
	if source_position != null:
		distance = global_position.distance_to(source_position)
	var dmg := burst_damage_at(distance)
	var burst_item := String(v.get("burst_item", ""))
	var burst_amount := int(v.get("burst_amount", 0))
	if not burst_item.is_empty() and burst_amount > 0 and DB.has_item(burst_item):
		Game.add_item(burst_item, burst_amount)
	Game.damage_hull(dmg)
	_burst_t = 0.0
	set_process(true)
	var range_tag := ""
	if source_position != null:
		range_tag = "  //  %d m blast" % int(distance)
	Game.toast.emit("VOLATILE BURST! +%d %s, hull -%d%s" % [
		burst_amount, DB.item_name(burst_item), int(dmg), range_tag,
	], Color("#ff9f43"))


func implode() -> void:
	if _vanishing:
		return
	_vanishing = true
	collision_layer = 0
	if _label != null:
		_label.hide()
	depleted.emit(self)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", scale * 0.05, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.chain().tween_callback(queue_free)


func _deplete() -> void:
	implode()

