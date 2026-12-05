extends Control
## Minimal price-history line chart for the Trade tab.

var history: Array = []
var color := Color("#4fd1ff")


func _ready() -> void:
	custom_minimum_size = Vector2(0, 120)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.09, 0.9))
	for i in range(1, 4):
		var y := size.y * float(i) / 4.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.15, 0.26, 0.36, 0.5), 1.0)
	if history.size() < 2:
		draw_string(ThemeDB.fallback_font, Vector2(12, size.y * 0.5), "Collecting price history...",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.6, 0.7))
		return
	var lo := INF
	var hi := -INF
	for v in history:
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	if is_equal_approx(lo, hi):
		hi = lo + 1.0
	var points := PackedVector2Array()
	for i in range(history.size()):
		var x := size.x * float(i) / float(maxi(1, history.size() - 1))
		var y := size.y - (float(history[i]) - lo) / (hi - lo) * (size.y - 14.0) - 7.0
		points.append(Vector2(x, y))
	draw_polyline(points, color, 2.0, true)
	draw_circle(points[points.size() - 1], 3.5, color)
	draw_string(ThemeDB.fallback_font, Vector2(8, 14), "%d" % int(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.65, 0.75))
	draw_string(ThemeDB.fallback_font, Vector2(8, size.y - 5), "%d" % int(lo), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.65, 0.75))
