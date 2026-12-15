extends Node2D
## Visible player-corporation mining pilot ship. Flies between the local station
## and a belt mining site; stops and calls for help when ambushed.

const ACCENT := Color("#6ee7a8")
const WARN := Color("#ff6b6b")

var main
var miner_id := ""
var display_name := "Miner"
var color := ACCENT
var route_from := Vector2.ZERO
var route_to := Vector2.ZERO
var target := Vector2.ZERO
var speed := 110.0
var ambushed := false
var _returning := false
var _wait := 0.0
var _t := 0.0
var _label: Label


func configure(p_main, record: Dictionary, from_pos: Vector2, to_pos: Vector2) -> void:
	main = p_main
	miner_id = String(record.get("id", ""))
	display_name = String(record.get("name", "Miner"))
	route_from = from_pos
	route_to = to_pos
	position = from_pos
	target = to_pos
	ambushed = bool(record.get("ambush", false))


func _ready() -> void:
	add_to_group("corp_miners")
	z_index = 4
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-70, -34)
	_label.size = Vector2(140, 14)
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_refresh_label()


func set_ambush(active: bool) -> void:
	ambushed = active
	_refresh_label()
	queue_redraw()


func _refresh_label() -> void:
	if _label == null or not is_instance_valid(_label):
		return
	if ambushed:
		_label.text = "%s // AMBUSHED" % display_name.to_upper()
		_label.add_theme_color_override("font_color", WARN)
	else:
		_label.text = "%s // CORP MINER" % display_name.to_upper()
		_label.add_theme_color_override("font_color", color)


func _process(delta: float) -> void:
	_t += delta
	if ambushed:
		_label.position = Vector2(-70, -34).rotated(-rotation)
		_label.rotation = -rotation
		queue_redraw()
		return
	if target == Vector2.ZERO:
		return
	var to_target := target - global_position
	var dist := to_target.length()
	if dist <= 26.0:
		if _wait <= 0.0:
			_wait = 2.4
		_wait -= delta
		if _wait <= 0.0:
			_returning = not _returning
			target = route_from if _returning else route_to
			_wait = 0.0
		return
	global_position += to_target / dist * minf(speed * delta, dist)
	rotation = lerp_angle(rotation, to_target.angle(), clampf(delta * 2.4, 0.0, 1.0))
	if _label != null and is_instance_valid(_label):
		_label.position = Vector2(-70, -34).rotated(-rotation)
		_label.rotation = -rotation
	queue_redraw()


func _draw() -> void:
	var hull := Color(0.22, 0.28, 0.32, 0.98)
	var hull_color := WARN if ambushed else color
	# Compact mining vessel silhouette.
	draw_colored_polygon(PackedVector2Array([
		Vector2(20, 0), Vector2(5, -10), Vector2(-14, -9), Vector2(-18, 0),
		Vector2(-14, 9), Vector2(5, 10),
	]), hull)
	draw_line(Vector2(4, -8), Vector2(17, -3), hull_color, 1.6)
	draw_line(Vector2(4, 8), Vector2(17, 3), hull_color, 1.6)
	draw_rect(Rect2(Vector2(-6, -4), Vector2(8, 8)), hull.lightened(0.18))
	# Forward mining head.
	draw_colored_polygon(PackedVector2Array([
		Vector2(20, 0), Vector2(28, -5), Vector2(28, 5),
	]), hull_color.darkened(0.15))
	draw_circle(Vector2(26, 0), 2.2, hull_color.lightened(0.35))
	draw_circle(Vector2(-18, -4), 1.4, Color("#ff6b6b"))
	draw_circle(Vector2(-18, 4), 1.4, Color("#6ee7a8"))
	draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(hull_color.r, hull_color.g, hull_color.b, 0.28), 1.2)
	if ambushed:
		var pulse := 1.0 + 0.12 * sin(_t * 6.0)
		draw_arc(Vector2.ZERO, 30.0 * pulse, 0.0, TAU, 32, Color(1.0, 0.35, 0.35, 0.75), 1.8)
