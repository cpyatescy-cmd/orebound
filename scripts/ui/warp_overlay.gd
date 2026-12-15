extends Control
## Full-screen cosmetic warp effects drawn above the world but below the HUD:
## spool-up glow, radial star streaks and arrival fade.

var phase := ""
var progress := 0.0
var alpha := 0.0
var streaks := 0.0
var _elapsed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(delta: float) -> void:
	_elapsed += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var center := size * 0.5
	if streaks > 0.001:
		var rng := RandomNumberGenerator.new()
		rng.seed = 918273
		var max_reach := size.length() * 0.75
		for i in range(84):
			var angle := TAU * float(i) / 84.0 + rng.randf_range(-0.025, 0.025)
			var speed := rng.randf_range(0.55, 1.0)
			var dir := Vector2(cos(angle), sin(angle))
			var inner := 70.0 + progress * 780.0 * speed + 28.0 * sin(_elapsed * 7.0 + float(i))
			var length := (80.0 + 480.0 * speed + 360.0 * progress) * streaks
			var start := center + dir * inner
			var finish := center + dir * minf(max_reach, inner + length)
			var shade := 0.72 + 0.28 * speed
			draw_line(start, finish,
				Color(0.78 * shade, 0.93 * shade, 1.0, (0.20 + 0.55 * progress) * streaks),
				1.0 + 2.4 * streaks * speed)
	if alpha > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.58, 0.82, 1.0, alpha * 0.55))
		var halo := maxf(size.x, size.y)
		draw_circle(center, halo * 0.30, Color(0.86, 0.96, 1.0, alpha * 0.28))
		draw_circle(center, halo * 0.12, Color(1.0, 1.0, 1.0, alpha * 0.34))
