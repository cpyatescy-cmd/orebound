extends Node2D
## Lightweight proxy for another player's ship. The authoritative client sends
## position/rotation snapshots; this node only renders them.

var display_name := "Pilot"
var accent := Color("#4fd1ff")
var hostile := false
var peer_id := 0
var ship_system := ""
var credits := 0
var _label: Label
var _t := 0.0
var _hit_flash := 0.0


func configure(p_peer: int, p_name: String, p_accent: Color, p_hostile: bool) -> void:
	peer_id = p_peer
	display_name = p_name
	accent = p_accent
	hostile = p_hostile
	queue_redraw()


func _ready() -> void:
	z_index = 4
	_label = Label.new()
	_label.text = display_name
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", accent)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_label.position = Vector2(-70, -42)
	_label.size = Vector2(140, 20)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	queue_redraw()


func set_identity(p_name: String, p_hostile: bool) -> void:
	display_name = p_name
	hostile = p_hostile
	if _label != null:
		_label.text = p_name
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	queue_redraw()


func take_damage(amount: float) -> void:
	## Weapons hit the proxy; the authoritative player applies the damage.
	if amount <= 0.0 or not hostile or not Net.pvp_allowed(Game.current_system):
		return
	_hit_flash = 0.22
	Net.report_pvp_damage(peer_id, amount)
	queue_redraw()


func _draw() -> void:
	if _hit_flash > 0.0:
		draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.25, 0.35, _hit_flash * 2.2))
	var glow := Color(1.0, 0.35, 0.35, 0.22) if hostile else Color(accent.r, accent.g, accent.b, 0.22)
	draw_circle(Vector2.ZERO, 18.0 + 2.0 * sin(_t * 2.2), glow)
	var hull := PackedVector2Array([
		Vector2(20, 0), Vector2(10, -5), Vector2(-10, -7), Vector2(-16, -3),
		Vector2(-16, 3), Vector2(-10, 7), Vector2(10, 5),
	])
	draw_colored_polygon(hull, Color(0.14, 0.2, 0.28, 0.96))
	var loop := hull.duplicate()
	loop.append(hull[0])
	draw_polyline(loop, accent, 1.5, true)
	draw_line(Vector2(-10, 0), Vector2(12, 0), Color(accent.r, accent.g, accent.b, 0.7), 1.0)
	draw_circle(Vector2(11, 0), 2.4, accent)
	if _label != null:
		_label.add_theme_color_override("font_color", Color("#ff6b6b") if hostile else accent)
