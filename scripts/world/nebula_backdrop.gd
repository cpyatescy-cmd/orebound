extends ColorRect
class_name NebulaBackdrop
## Screen-space nebula generated from engine noise. No texture assets: a
## NoiseTexture2D feeds the shader and the camera position scrolls it for
## parallax. Sits on a CanvasLayer behind the flight view.

const SHADER := preload("res://assets/shaders/nebula.gdshader")

var parallax := 0.1
var drift_speed := Vector2(0.0018, 0.0009)
var seed_value := 7
var tint_a := Color(0.04, 0.06, 0.14)
var tint_b := Color(0.2, 0.1, 0.3)
var density := 0.4
var detail := 2.2

var _material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.1
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	_material.set_shader_parameter("noise_tex", texture)
	_material.set_shader_parameter("tint_a", tint_a)
	_material.set_shader_parameter("tint_b", tint_b)
	_material.set_shader_parameter("density", density)
	_material.set_shader_parameter("detail", detail)
	material = _material


func update_drift(camera_center: Vector2, elapsed: float) -> void:
	if _material == null:
		return
	_material.set_shader_parameter("drift",
		camera_center * (parallax / 4200.0) + drift_speed * elapsed)
