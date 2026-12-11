extends Node2D
class_name CargoCanister
## A jettisoned cargo pod. Main handles the actual pickup so range checks and
## cargo-capacity rules stay in one place.

var item_id := ""
var amount := 0
var owner_name := ""
var credits := 0
var ttl := 180.0
var drift := Vector2.ZERO
var _t := 0.0


func configure(p_item_id: String, p_amount: int, p_owner: String = "", p_credits: int = 0) -> void:
	item_id = p_item_id
	amount = p_amount
	owner_name = p_owner
	credits = p_credits
	z_index = 8


func _process(delta: float) -> void:
	_t += delta
	ttl -= delta
	position += drift * delta
	rotation += delta * 0.35
	if ttl <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if (item_id.is_empty() or amount <= 0) and credits <= 0:
		return
	var color := DB.item_color(item_id) if not item_id.is_empty() else Color("#ffcf6b")
	var pulse := 0.8 + 0.2 * sin(_t * 3.5)
	var halo := color
	halo.a = 0.16
	draw_circle(Vector2.ZERO, 22.0 * pulse, halo)
	draw_arc(Vector2.ZERO, 22.0 * pulse, 0.0, TAU, 32, color, 2.0)
	draw_circle(Vector2.ZERO, 8.0, color)
	var parts := PackedStringArray()
	if not item_id.is_empty() and amount > 0:
		parts.append("%s x%d" % [DB.item_name(item_id), amount])
	if credits > 0:
		parts.append("%d cr" % credits)
	draw_string(ThemeDB.fallback_font, Vector2(-70, 46), "  ".join(parts),
		HORIZONTAL_ALIGNMENT_CENTER, 140, 11, Color("#dbe7f3"))
