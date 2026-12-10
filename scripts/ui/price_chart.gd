extends Control
## Minimal price-history chart for the Market and Trade tabs. The default is a
## line chart; set `candle` for green/red candlesticks built from consecutive
## price snapshots.

var history: Array = []
var color := Color("#4fd1ff")
var candle := false


func _ready() -> void:
	custom_minimum_size = Vector2(0, 120)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.04, 0.055, 0.92))
	for i in range(1, 5):
		var gy := size.y * float(i) / 5.0
		draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(0.12, 0.22, 0.28, 0.55), 1.0)
	if history.size() < 2:
		draw_string(ThemeDB.fallback_font, Vector2(12, size.y * 0.5), "Collecting price history...",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.5, 0.6, 0.7))
		return
	if candle:
		_draw_candles()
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


func _draw_candles() -> void:
	var up := Color("#4dffa0")
	var down := Color("#ff5470")
	var lo := INF
	var hi := -INF
	for v in history:
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	if is_equal_approx(lo, hi):
		hi = lo + 1.0
	var span := hi - lo
	lo -= span * 0.12
	hi += span * 0.12
	var pad_top := 12.0
	var pad_bottom := 10.0
	var plot_h := size.y - pad_top - pad_bottom
	var candles := history.size() - 1
	var step := size.x / float(maxi(1, candles))
	var body_w := clampf(step * 0.56, 1.5, 11.0)
	var hi_val := -INF
	var lo_val := INF
	for i in range(candles):
		var open := float(history[i])
		var close := float(history[i + 1])
		var high := maxf(open, close) + span * 0.10
		var low := minf(open, close) - span * 0.10
		hi_val = maxf(hi_val, high)
		lo_val = minf(lo_val, low)
		var x := step * (float(i) + 0.5)
		var y_high := _price_y(high, lo, hi, pad_top, plot_h)
		var y_low := _price_y(low, lo, hi, pad_top, plot_h)
		var y_open := _price_y(open, lo, hi, pad_top, plot_h)
		var y_close := _price_y(close, lo, hi, pad_top, plot_h)
		var hue := up if close >= open else down
		draw_line(Vector2(x, y_high), Vector2(x, y_low), hue, 1.0, true)
		var body_h := maxf(3.0, absf(y_close - y_open))
		var mid_y := (y_open + y_close) * 0.5
		var top := mid_y - body_h * 0.5
		draw_rect(Rect2(x - body_w * 0.5, top, body_w, body_h), hue)
	var last := float(history[history.size() - 1])
	var last_y := _price_y(last, lo, hi, pad_top, plot_h)
	draw_line(Vector2(0, last_y), Vector2(size.x, last_y), Color(0.33, 0.9, 1.0, 0.65), 1.0, true)
	draw_circle(Vector2(size.x - 3, last_y), 2.5, Color("#54e6ff"))
	draw_string(ThemeDB.fallback_font, Vector2(8, 13), "%d" % int(hi_val),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.65, 0.75))
	draw_string(ThemeDB.fallback_font, Vector2(8, size.y - 4), "%d" % int(lo_val),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.65, 0.75))


func _price_y(value: float, lo: float, hi: float, pad_top: float, plot_h: float) -> float:
	return pad_top + (1.0 - (value - lo) / maxf(0.001, hi - lo)) * plot_h
