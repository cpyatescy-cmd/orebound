extends RefCounted
class_name VisualAssets
## Resolver for optional presentation assets. No art ships by default: every
## lookup returns an empty set and the views keep drawing procedural vector
## art. When an asset folder exists, the view switches to a normal-mapped
## sprite instead.
##
## Layout:
##   assets/visuals/ships/<ship_id>/albedo.png|normal.png|specular.png
##   assets/visuals/stations/<tier>/...
##   assets/visuals/asteroids/<ore_id>/...   (falls back to asteroids/rock)
##
## Art is authored top-down with +X pointing forward, at PIXELS_PER_UNIT pixels
## per world unit.

const ROOT := "res://assets/visuals/"
const PIXELS_PER_UNIT := 8.0
const LAYERS := ["albedo", "normal", "specular"]

static var _cache: Dictionary = {}


static func load_set(asset_id: String) -> Dictionary:
	if _cache.has(asset_id):
		return _cache[asset_id]
	var entry := { "albedo": null, "normal": null, "specular": null }
	if not asset_id.is_empty():
		for layer in LAYERS:
			var path := "%s%s/%s.png" % [ROOT, asset_id, layer]
			if not ResourceLoader.exists(path):
				continue
			var resource = load(path)
			if resource is Texture2D:
				entry[layer] = resource
	_cache[asset_id] = entry
	return entry


static func has(asset_id: String) -> bool:
	return load_set(asset_id).get("albedo") != null


static func first_available(ids: Array) -> String:
	for id in ids:
		var key := String(id)
		if has(key):
			return key
	return ""


static func canvas_texture(asset_id: String) -> CanvasTexture:
	var set := load_set(asset_id)
	if set.get("albedo") == null:
		return null
	var texture := CanvasTexture.new()
	texture.diffuse_texture = set["albedo"]
	if set.get("normal") != null:
		texture.normal_texture = set["normal"]
	if set.get("specular") != null:
		texture.specular_texture = set["specular"]
	texture.specular_shininess = 18.0
	return texture


static func sprite_scale() -> Vector2:
	return Vector2.ONE / PIXELS_PER_UNIT


static func put_for_test(asset_id: String, entry: Dictionary) -> void:
	_cache[asset_id] = entry


static func forget(asset_id: String) -> void:
	_cache.erase(asset_id)


static func clear_cache() -> void:
	_cache.clear()
