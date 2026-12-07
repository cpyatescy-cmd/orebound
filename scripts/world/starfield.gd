extends Node2D
class_name Starfield
## Two of these are created by the world builder at different parallax factors
## to fake depth without a texture. Stars are drawn once in a huge local rect.
## Bright stars get a soft halo and a slight colour temperature so the field
## reads as a photograph rather than a uniform dot grid.

var factor := 0.4          ## 0 = fixed to the camera, 1 = fixed in the world
var star_count := 450
var tint := Color(0.75, 0.85, 1.0)
var brightness := 1.0
var span := 9000.0
var seed_value := 1337

var _positions: PackedVector2Array = PackedVector2Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _alphas: PackedFloat32Array = PackedFloat32Array()
var _colours: Array = []


func _ready() -> void:
	z_index = -100
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Weighted stellar classes: mostly white/blue-white, some warm giants.
	var palette := [
		Color(0.72, 0.82, 1.0),
		Color(0.92, 0.95, 1.0),
		Color(1.0, 0.88, 0.7),
		Color(1.0, 0.74, 0.56),
	]
	for i in range(star_count):
		_positions.append(Vector2(rng.randf_range(-span, span), rng.randf_range(-span, span)))
		_sizes.append(rng.randf_range(0.9, 2.9))
		_alphas.append(rng.randf_range(0.22, 1.0))
		_colours.append(palette[_star_class(rng)])
	queue_redraw()


func _star_class(rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if roll < 0.42:
		return 0
	if roll < 0.78:
		return 1
	if roll < 0.94:
		return 2
	return 3


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	position = cam.get_screen_center_position() * factor


func _draw() -> void:
	for i in range(_positions.size()):
		var c: Color = _colours[i] * tint
		c.a = minf(1.0, _alphas[i] * brightness)
		if c.a > 0.72:
			var halo := c
			halo.a *= 0.16
			draw_circle(_positions[i], _sizes[i] * 3.1, halo)
		draw_circle(_positions[i], _sizes[i], c)
