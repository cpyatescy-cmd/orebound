extends Control
## Full-screen loading splash shown while a new run is initialized.

signal finished()
signal closed()

const DURATION := 1.7
const FADE_TIME := 0.35
const STATUS_LABELS := [
	"AUTHENTICATING PILOT",
	"SPOOLING JUMP DRIVE",
	"SEEDING ASTEROID BELTS",
	"CALIBRATING SCANNERS",
	"FINALIZING FLIGHT PLANE",
	"READY FOR LAUNCH",
]
const TIPS := [
	"Mine asteroids with E and scan them with R.",
	"Press M for the local system map and current cargo.",
	"Dock at stations with F to trade, refine and fabricate.",
	"Hostile salvage that will not fit drops as recoverable pods.",
	"Refined ore can be made while away from the station.",
	"Gather hull materials and fabricate parts at a station.",
]
const ACCENT := Color("#4fd1ff")
const GREEN := Color("#6ee7a8")
const GOLD := Color("#ffcf6b")
const MUTED := Color("#7f90a8")
const TEXT := Color("#dbe7f3")

var pilot_name := "Pilot"
var avatar_id := "pilot_01"
var seed_value := 0
var fresh_run := true
var progress := 0.0
var _elapsed := 0.0
var _t := 0.0
var _finished := false
var _fading := false
var _fade_t := 0.0
var _font: Font
var _avatar_tex: Texture2D
var _planet_tex: Texture2D
var _stars: Array = []
var _tip := ""
var _seed_text := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	_font = ThemeDB.fallback_font
	_load_assets()
	queue_redraw()


func setup(p_name: String, p_avatar: String, p_seed: int, p_fresh: bool = true) -> void:
	pilot_name = Game.sanitize_pilot_name(p_name)
	avatar_id = p_avatar if Game.is_valid_avatar(p_avatar) else String(Game.AVATAR_IDS[0])
	seed_value = p_seed
	fresh_run = p_fresh
	_font = ThemeDB.fallback_font
	_load_assets()
	queue_redraw()


func _load_assets() -> void:
	_avatar_tex = null
	var path := Game.avatar_path(avatar_id)
	if ResourceLoader.exists(path):
		_avatar_tex = load(path) as Texture2D
	_planet_tex = null
	var planet_path := "res://assets/art3d/planets/sol_sol_belt_prime_disc.png"
	if ResourceLoader.exists(planet_path):
		_planet_tex = load(planet_path) as Texture2D
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 41703
	_stars.clear()
	for i in range(180):
		_stars.append({
			"p": Vector2(rng.randf(), rng.randf()),
			"r": rng.randf_range(0.7, 2.1),
			"a": rng.randf_range(0.25, 0.95),
			"speed": rng.randf_range(0.4, 1.8),
			"phase": rng.randf() * TAU,
		})
	var tip_rng := RandomNumberGenerator.new()
	tip_rng.seed = seed_value * 31 + 17
	_tip = String(TIPS[tip_rng.randi() % TIPS.size()])
	_seed_text = "%06d" % absi(seed_value)


func _process(delta: float) -> void:
	if _fading:
		_fade_t += delta
		modulate.a = clampf(1.0 - _fade_t / FADE_TIME, 0.0, 1.0)
		queue_redraw()
		if _fade_t >= FADE_TIME:
			closed.emit()
			queue_free()
		return
	_t += delta
	_elapsed += delta
	progress = clampf(_elapsed / DURATION, 0.0, 1.0)
	if progress >= 1.0 and not _finished:
		_finished = true
		finished.emit()
	queue_redraw()


func dismiss() -> void:
	if _fading:
		return
	_fading = true
	_fade_t = 0.0


func _status_for_progress(p: float) -> String:
	if p >= 0.999:
		return String(STATUS_LABELS[STATUS_LABELS.size() - 1])
	var index := int(floor(p * float(STATUS_LABELS.size() - 1)))
	return String(STATUS_LABELS[clampi(index, 0, STATUS_LABELS.size() - 2)])


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		w = 1600.0
		h = 900.0
	if _font == null:
		_font = ThemeDB.fallback_font
	# deep space backdrop with soft bands
	draw_rect(Rect2(0, 0, w, h), Color("#030812"))
	for i in range(8):
		var t := float(i) / 7.0
		draw_rect(Rect2(0, h * t, w, h * 0.145),
			Color(0.03, 0.09 + t * 0.02, 0.15 + t * 0.03, 0.16))
	# nebula glows
	for i in range(7):
		var cx := w * (0.62 + 0.055 * float(i))
		var cy := h * (0.30 + 0.045 * float(i % 3))
		draw_circle(Vector2(cx, cy), w * (0.085 - 0.006 * float(i)),
			Color(0.10, 0.28, 0.42, 0.045))
	for i in range(5):
		draw_circle(Vector2(w * (0.20 + 0.05 * i), h * (0.25 + 0.05 * (i % 2))),
			w * 0.07, Color(0.22, 0.38, 0.58, 0.032))
	# twinkling stars
	for star in _stars:
		var p: Vector2 = star["p"]
		var twinkle := 0.55 + 0.45 * sin(_t * float(star["speed"]) * 1.6 + float(star["phase"]))
		draw_circle(Vector2(p.x * w, p.y * h), float(star["r"]),
			Color(0.76, 0.88, 1.0, float(star["a"]) * twinkle))
	# huge textured planet on the right, partially off-screen
	var pr := minf(h * 0.44, w * 0.26)
	var planet_center := Vector2(w * 0.80, h * 0.44)
	for ring in range(3):
		var rr := pr * (1.18 + 0.18 * float(ring))
		draw_arc(planet_center, rr, -0.5 + _t * 0.03 * (1.0 if ring % 2 == 0 else -1.0),
			2.6 + _t * 0.02, 96, Color(0.31, 0.82, 1.0, 0.10 - 0.02 * ring), 1.2, true)
	if _planet_tex != null:
		draw_texture_rect(_planet_tex,
			Rect2(planet_center.x - pr, planet_center.y - pr, pr * 2.0, pr * 2.0), false,
			Color(1.0, 1.0, 1.0, 0.92))
	else:
		draw_circle(planet_center, pr, Color(0.10, 0.30, 0.42, 0.9))
		draw_circle(planet_center + Vector2(-pr * 0.2, -pr * 0.2), pr * 0.55,
			Color(0.24, 0.52, 0.66, 0.6))
	# scanline / grid accents
	for y in range(0, int(h), 4):
		draw_line(Vector2(0, y), Vector2(w, y), Color(0.4, 0.8, 1.0, 0.012), 1.0)
	var scan_y := fmod(_t * 70.0, h)
	draw_line(Vector2(0, scan_y), Vector2(w, scan_y), Color(0.31, 0.82, 1.0, 0.08), 2.0)
	# header
	draw_string(_font, Vector2(w * 0.055, h * 0.085), "ORE  BOUND", HORIZONTAL_ALIGNMENT_LEFT,
		-1, 26, ACCENT)
	draw_string(_font, Vector2(w * 0.055, h * 0.085 + 22),
		"FLIGHT SYSTEMS  //  NEW RUN INITIALIZATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(_font, Vector2(w * 0.55, h * 0.085), "LAUNCH CHECKLIST", HORIZONTAL_ALIGNMENT_LEFT,
		-1, 10, GOLD)
	var stage := _status_for_progress(progress)
	draw_string(_font, Vector2(w * 0.55, h * 0.085 + 20), stage, HORIZONTAL_ALIGNMENT_LEFT,
		-1, 11, TEXT)
	draw_line(Vector2(w * 0.055, h * 0.135), Vector2(w * 0.945, h * 0.135),
		Color(0.31, 0.82, 1.0, 0.18), 1.0)
	# main left card
	var card_x := w * 0.055
	var card_y := h * 0.19
	var card_w := minf(w * 0.52, 690.0)
	var card_h := h * 0.635
	draw_rect(Rect2(card_x, card_y, card_w, card_h), Color(0.018, 0.04, 0.07, 0.84))
	draw_rect(Rect2(card_x, card_y, card_w, card_h), Color(0.18, 0.40, 0.52, 0.55), false, 1.0)
	draw_line(Vector2(card_x, card_y), Vector2(card_x + 58, card_y), ACCENT, 2.0)
	draw_line(Vector2(card_x, card_y), Vector2(card_x, card_y + 58), ACCENT, 2.0)
	draw_line(Vector2(card_x + card_w - 58, card_y + card_h),
		Vector2(card_x + card_w, card_y + card_h), ACCENT, 2.0)
	draw_line(Vector2(card_x + card_w, card_y + card_h - 58),
		Vector2(card_x + card_w, card_y + card_h), ACCENT, 2.0)
	var left_pad := 34.0
	draw_string(_font, Vector2(card_x + left_pad, card_y + 52),
		"DEPARTING TO", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(_font, Vector2(card_x + left_pad, card_y + 96),
		"SOL BELT", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, ACCENT)
	draw_string(_font, Vector2(card_x + left_pad, card_y + 118),
		"NEW RUN  //  SEED %s  //  SECTOR 0" % _seed_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	# pilot portrait panel
	var port_size := 152.0
	var port_pos := Vector2(card_x + left_pad, card_y + 152.0)
	draw_rect(Rect2(port_pos.x - 4, port_pos.y - 4, port_size + 8, port_size + 8),
		Color(0.03, 0.08, 0.12, 0.98))
	if _avatar_tex != null:
		draw_texture_rect(_avatar_tex, Rect2(port_pos, Vector2(port_size, port_size)), false)
	else:
		draw_rect(Rect2(port_pos, Vector2(port_size, port_size)), Color(0.08, 0.16, 0.22))
		draw_string(_font, port_pos + Vector2(port_size * 0.5 - 14, port_size * 0.6),
			pilot_name.substr(0, 1).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, ACCENT)
	draw_rect(Rect2(port_pos.x - 4, port_pos.y - 4, port_size + 8, port_size + 8),
		Color(0.31, 0.82, 1.0, 0.55), false, 1.5)
	draw_line(port_pos + Vector2(-14, -14), port_pos + Vector2(24, -14), ACCENT, 2.0)
	draw_line(port_pos + Vector2(-14, -14), port_pos + Vector2(-14, 24), ACCENT, 2.0)
	draw_line(port_pos + Vector2(port_size + 14, port_size + 14),
		port_pos + Vector2(port_size - 24, port_size + 14), ACCENT, 2.0)
	draw_line(port_pos + Vector2(port_size + 14, port_size + 14),
		port_pos + Vector2(port_size + 14, port_size - 24), ACCENT, 2.0)
	# pilot info
	var info_x := port_pos.x + port_size + 26.0
	draw_string(_font, Vector2(info_x, port_pos.y + 28),
		"PILOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(_font, Vector2(info_x, port_pos.y + 62),
		pilot_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT,
		maxf(60.0, card_x + card_w - left_pad - info_x), 23, TEXT)
	draw_line(Vector2(info_x, port_pos.y + 76), Vector2(card_x + card_w - left_pad, port_pos.y + 76),
		Color(0.31, 0.82, 1.0, 0.16), 1.0)
	draw_string(_font, Vector2(info_x, port_pos.y + 102),
		"VESSEL  //  KESTREL-7 SURVEYOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT)
	draw_string(_font, Vector2(info_x, port_pos.y + 124),
		"CLASS S  //  GENERAL PURPOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(_font, Vector2(info_x, port_pos.y + 148),
		"STATUS  //  READY", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GREEN)
	# progress rail
	var bar_x := card_x + left_pad
	var bar_y := card_y + card_h - 150.0
	var bar_w := card_w - left_pad * 2.0
	draw_string(_font, Vector2(bar_x, bar_y - 20),
		"INITIALIZING FLIGHT ENVIRONMENT", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
	draw_string(_font, Vector2(bar_x + bar_w - 48, bar_y - 20),
		"%d%%" % int(round(progress * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)
	draw_rect(Rect2(bar_x, bar_y, bar_w, 14), Color(0.02, 0.05, 0.09, 0.98))
	draw_rect(Rect2(bar_x, bar_y, bar_w, 14), Color(0.22, 0.42, 0.54, 0.55), false, 1.0)
	var fill_w := maxf(0.0, (bar_w - 4.0) * progress)
	if fill_w > 0.5:
		draw_rect(Rect2(bar_x + 2, bar_y + 2, fill_w, 10), ACCENT.lerp(GREEN, progress))
		var shine_x := bar_x + 2 + fmod(_t * 150.0, maxf(1.0, fill_w))
		draw_rect(Rect2(shine_x, bar_y + 2, minf(26.0, maxf(0.0, bar_x + 2 + fill_w - shine_x)), 10),
			Color(1.0, 1.0, 1.0, 0.30))
	for i in range(1, 10):
		var tick_x := bar_x + bar_w * float(i) / 10.0
		draw_line(Vector2(tick_x, bar_y), Vector2(tick_x, bar_y + 14),
			Color(0.02, 0.05, 0.09, 0.7), 1.0)
	draw_string(_font, Vector2(bar_x, bar_y + 38), stage, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TEXT)
	draw_string(_font, Vector2(bar_x, bar_y + 62), "TIP  //  " + _tip.to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	# footer
	draw_line(Vector2(w * 0.055, h * 0.885), Vector2(w * 0.945, h * 0.885),
		Color(0.31, 0.82, 1.0, 0.16), 1.0)
	draw_string(_font, Vector2(w * 0.055, h * 0.925),
		"ORE BOUND  //  %s  //  ALL SYSTEMS NOMINAL" % Game.VERSION.to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)
	draw_string(_font, Vector2(w * 0.68, h * 0.925),
		"STAND BY FOR LAUNCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD)
	# subtle vignette bars
	draw_rect(Rect2(0, 0, w, 14), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0, h - 14, w, 14), Color(0, 0, 0, 0.35))
