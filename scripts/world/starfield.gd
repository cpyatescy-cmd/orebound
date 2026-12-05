extends Node2D
class_name Starfield
## Two of these are created by the world builder at different parallax factors
## to fake depth without a texture. Stars are drawn once in a huge local rect.

var factor := 0.4          ## 0 = fixed to the camera, 1 = fixed in the world
var star_count := 450
var tint := Color(0.75, 0.85, 1.0)
var span := 9000.0
var seed_value := 1337

var _positions: PackedVector2Array = PackedVector2Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _alphas: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	z_index = -100
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(star_count):
		_positions.append(Vector2(rng.randf_range(-span, span), rng.randf_range(-span, span)))
		_sizes.append(rng.randf_range(0.8, 2.6))
		_alphas.append(rng.randf_range(0.18, 0.9))
	queue_redraw()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	position = cam.get_screen_center_position() * factor


func _draw() -> void:
	for i in range(_positions.size()):
		var c := tint
		c.a = _alphas[i]
		draw_circle(_positions[i], _sizes[i], c)
