extends Node2D
class_name UnitView
## Base class for presentation views. The simulation node owns state and pushes
## it here; this node owns rendering. When a matching asset set exists and the
## quality tier allows it, a Sprite2D with diffuse/normal/specular maps replaces
## the procedural drawing. Otherwise the subclass draws vector art as before.
##
## The sprite node is created lazily, so a project with no art allocates exactly
## the nodes it did before the seam existed.

var sprite: Sprite2D
var asset_id := ""
var sprite_ready := false

var _quality := ""


func ensure_sprite(id: String, scale: Vector2) -> void:
	var quality := Game.resolved_visual_quality()
	if id == asset_id and quality == _quality:
		if sprite != null:
			sprite.scale = scale
		return
	asset_id = id
	_quality = quality
	sprite_ready = false
	if sprite != null:
		sprite.visible = false
		sprite.texture = null
	if quality == "low" or id.is_empty():
		return
	var texture := VisualAssets.canvas_texture(id)
	if texture == null:
		return
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.centered = true
		sprite.show_behind_parent = true
		sprite.visible = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(sprite)
	sprite.texture = texture
	sprite.scale = scale
	sprite.visible = true
	sprite_ready = true
