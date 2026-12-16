extends Node2D
class_name Station
## A dockable industrial station. Hubs are large modular mining/refining
## platforms: a central spine, three processing blocks, radial trusses, a
## segmented outer ring, solar wings and docking bays. Outposts are compact
## frontier rigs with drill arms and storage tanks.

var station_name := "Station"
var tier := "hub"                 ## "hub", "commerce", "mining" or "outpost"
var role := "hub"
var visual := ""
var system_id := "sol"
var docking_radius := 240.0
var accent := Color("#4fd1ff")
var description := ""

var _t := 0.0
var _name_label: Label
var _factory_timer := 0.0
var _factory_defense := 0.0
var _factory_modules := 0
var _factory_damaged := 0
var _collision_body: StaticBody2D
var _collision_shape: CollisionShape2D
var _collision_radius_current := -1.0
var _collision_enabled := false


func _ready() -> void:
	add_to_group("stations")
	_ensure_view()
	if tier == "outpost":
		accent = Color("#6ee7a8")
	elif role == "commerce" or tier == "commerce":
		accent = Color("#ffcf6b")
	elif role == "mining" or tier == "mining":
		accent = Color("#5ce0c0")
	var hub_like := tier in ["hub", "commerce"]
	_name_label = Label.new()
	_name_label.text = station_name.to_upper()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", accent)
	_name_label.add_theme_constant_override("outline_size", 4)
	_name_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.04, 0.95))
	_name_label.position = Vector2(-130, -142 if hub_like else -104)
	_name_label.size = Vector2(260, 22)
	add_child(_name_label)
	_push_view()


func _process(delta: float) -> void:
	_t += delta
	_factory_timer -= delta
	if _collision_enabled:
		_refresh_collision()
	if _factory_timer <= 0.0:
		_factory_timer = 0.6
		var summary := Game.factory_summary(system_id)
		_factory_defense = float(summary.get("defense", 0.0))
		_factory_modules = int(summary.get("modules", 0))
		_factory_damaged = int(summary.get("damaged", 0))
	_push_view()



var _view: StationView


func collision_radius() -> float:
	return PropModelLibrary.station_collision_radius(visual, tier)


func enable_collision() -> void:
	_collision_enabled = true
	_refresh_collision()


func _refresh_collision() -> void:
	var want := collision_radius()
	if _collision_body == null or not is_instance_valid(_collision_body):
		_collision_body = StaticBody2D.new()
		_collision_body.name = "StationHull"
		_collision_body.collision_layer = 1
		_collision_body.collision_mask = 0
		_collision_shape = CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = want
		_collision_shape.shape = circle
		_collision_body.add_child(_collision_shape)
		add_child(_collision_body)
		_collision_radius_current = want
		return
	if absf(want - _collision_radius_current) > 0.5 and _collision_shape != null \
			and is_instance_valid(_collision_shape) and _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = want
		_collision_radius_current = want


func _ensure_view() -> void:
	if _view != null:
		return
	_view = StationView.new()
	add_child(_view)


func visual_state() -> Dictionary:
	return {
		"tier": tier,
		"visual": visual,
		"accent": accent,
		"docking_radius": docking_radius,
		"t": _t,
		"factory_defense": _factory_defense,
		"factory_modules": _factory_modules,
		"factory_damaged": _factory_damaged,
	}


func _push_view() -> void:
	if _view == null:
		return
	_view.apply_state(visual_state())

