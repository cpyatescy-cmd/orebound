extends Node
## Presentation stack for the 2D flight view: filmic glow, colour grading, a
## vignette and a procedural nebula backdrop. Everything is generated at
## runtime, so the project still ships without art assets.
##
## The stack is split into quality tiers because the game runs on the GL
## Compatibility renderer on phones. `low` keeps the original flat look,
## `balanced` adds glow and one nebula layer, `high` adds a second layer and
## stronger grading.

const VIGNETTE_SHADER := preload("res://assets/shaders/vignette.gdshader")
const NEBULA_SCRIPT := preload("res://scripts/world/nebula_backdrop.gd")
const TIERS := ["low", "balanced", "high"]

var tier := "balanced"
var flight3d := false

var _main: Node
var _environment_node: WorldEnvironment
var _environment: Environment
var _overlay: CanvasLayer
var _vignette: ColorRect
var _backdrop_layer: CanvasLayer
var _backdrops: Array = []
var _system_id := ""
var _system_data: Dictionary = {}
var _elapsed := 0.0
var _light_texture: Texture2D


func _process(delta: float) -> void:
	if _backdrops.is_empty():
		return
	_elapsed += delta
	var cam := camera_center()
	for backdrop in _backdrops:
		if is_instance_valid(backdrop):
			backdrop.update_drift(cam, _elapsed)


func attach(main: Node) -> void:
	## Called once the flight scene exists. Safe to call again after a rebuild.
	if main == null or DisplayServer.get_name() == "headless":
		return
	_main = main
	tier = Game.resolved_visual_quality()
	_ensure_environment()
	_ensure_overlay()
	_apply_quality()
	set_process(true)


func apply_system(system_id: String, data: Dictionary) -> void:
	## Rebuilds the nebula for a system. Called from Main after the world is built.
	if _main == null or DisplayServer.get_name() == "headless" or flight3d:
		return
	_system_data = data.duplicate(true)
	if system_id == _system_id and not _backdrops.is_empty():
		return
	_system_id = system_id
	_elapsed = 0.0
	_clear_backdrops()
	if tier == "low":
		return
	_ensure_backdrop_layer()
	var star := Color(String(data.get("star_color", "#fff0c0")))
	var seed_value := absi(hash(system_id))
	var layers := 2 if tier == "high" else 1
	for i in range(layers):
		var backdrop: ColorRect = NEBULA_SCRIPT.new()
		backdrop.parallax = 0.06 + 0.05 * float(i)
		backdrop.detail = 2.0 + 0.7 * float(i)
		backdrop.seed_value = seed_value + i * 97
		backdrop.tint_a = Color(0.05, 0.07, 0.16).lerp(star, 0.12 + 0.06 * float(i))
		backdrop.tint_b = Color(0.3, 0.12, 0.36).lerp(star, 0.28 + 0.1 * float(i)).darkened(0.1)
		backdrop.density = 0.55 if i == 0 else 0.34
		backdrop.drift_speed = Vector2(0.0018, 0.0009) * (1.0 + float(i) * 0.6)
		_backdrop_layer.add_child(backdrop)
		_backdrops.append(backdrop)


func refresh() -> void:
	## Re-reads the setting and re-applies it without restarting the game.
	if _main == null:
		return
	tier = Game.resolved_visual_quality()
	_apply_quality()
	if not _system_id.is_empty():
		var id := _system_id
		_system_id = ""
		apply_system(id, _system_data)


func set_flight3d(enabled: bool) -> void:
	## The 3D view owns its own WorldEnvironment; disable the 2D film stack and
	## nebula layers so they do not draw over the 3D render.
	flight3d = enabled
	if is_instance_valid(_environment_node):
		_environment_node.environment = null if enabled else _environment
	if is_instance_valid(_backdrop_layer):
		_backdrop_layer.visible = not enabled
	if is_instance_valid(_overlay):
		_overlay.visible = not enabled
	if not enabled and tier != "low":
		apply_system(Game.current_system, DB.system_data(Game.current_system))


func quality_rank() -> int:
	return TIERS.find(tier)


func decorate_station(station: Node2D) -> void:
	## A soft practical light so stations read as lit structures against space.
	if tier == "low" or station == null or DisplayServer.get_name() == "headless":
		return
	var tint := Color("#4fd1ff")
	var accent = station.get("accent")
	if accent is Color:
		tint = accent
	var light := PointLight2D.new()
	light.texture = light_texture()
	light.color = tint
	light.energy = 0.55
	light.texture_scale = 5.0
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.shadow_enabled = false
	light.z_index = -3
	station.add_child(light)


func decorate_ship(ship: Node2D) -> void:
	## Engine plume light; Ship drives its energy while thrusting.
	if tier == "low" or ship == null or DisplayServer.get_name() == "headless":
		return
	var tint := Color("#4fd1ff")
	var accent = ship.get("accent")
	if accent is Color:
		tint = accent
	var light := PointLight2D.new()
	light.texture = light_texture()
	light.color = tint
	light.energy = 0.0
	light.enabled = false
	light.texture_scale = 0.7
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.shadow_enabled = false
	light.position = Vector2(-24, 0)
	ship.add_child(light)
	ship.set("engine_light", light)


func light_texture() -> Texture2D:
	if _light_texture != null:
		return _light_texture
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	_light_texture = texture
	return _light_texture


func camera_center() -> Vector2:
	if _main == null or not is_instance_valid(_main):
		return Vector2.ZERO
	var viewport := _main.get_viewport()
	if viewport == null:
		return Vector2.ZERO
	var cam := viewport.get_camera_2d()
	return cam.get_screen_center_position() if cam != null else Vector2.ZERO


func _ensure_environment() -> void:
	if is_instance_valid(_environment_node):
		return
	_environment_node = WorldEnvironment.new()
	_environment_node.name = "VisualEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CANVAS
	environment.background_canvas_max_layer = 0
	environment.glow_enabled = true
	environment.glow_intensity = 0.8
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 0.5
	environment.adjustment_enabled = true
	_environment = environment
	_environment_node.environment = environment
	_main.add_child(_environment_node)


func _ensure_overlay() -> void:
	if is_instance_valid(_overlay):
		return
	_overlay = CanvasLayer.new()
	_overlay.name = "VisualOverlay"
	# Layer 1 with the HUD; added before the HUD so the vignette draws under it.
	_overlay.layer = 1
	_main.add_child(_overlay)
	_vignette = ColorRect.new()
	_vignette.name = "Vignette"
	_vignette.color = Color.WHITE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = VIGNETTE_SHADER
	_vignette.material = material
	_overlay.add_child(_vignette)


func _ensure_backdrop_layer() -> void:
	if is_instance_valid(_backdrop_layer):
		return
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.name = "NebulaBackdrop"
	_backdrop_layer.layer = -1
	_main.add_child(_backdrop_layer)


func _clear_backdrops() -> void:
	for backdrop in _backdrops:
		if is_instance_valid(backdrop):
			backdrop.queue_free()
	_backdrops.clear()


func _apply_quality() -> void:
	if not is_instance_valid(_environment_node) or _environment == null:
		return
	var high := tier == "high"
	var low := tier == "low"
	var environment := _environment
	environment.glow_enabled = not low
	environment.glow_intensity = 1.1 if high else 0.8
	environment.glow_bloom = 0.03 if high else 0.02
	environment.glow_hdr_threshold = 0.25 if high else 0.35
	environment.adjustment_enabled = not low
	environment.adjustment_contrast = 1.06 if high else 1.02
	environment.adjustment_saturation = 1.12 if high else 1.04
	if is_instance_valid(_vignette):
		_vignette.visible = not low
		var material := _vignette.material as ShaderMaterial
		if material != null:
			material.set_shader_parameter("strength", 0.46 if high else 0.28)
			material.set_shader_parameter("softness", 0.6 if high else 0.75)
