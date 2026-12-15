extends Node
## Audio - FMOD Studio for desktop with procedural synthesis as a fallback.
##
## Gameplay calls semantic kinds (`pulse`, `explosion`, `music`), never engine
## APIs. When the FMOD extension and banks are available the calls become FMOD
## events; otherwise the original procedural generator keeps the slice audible.
## The generator is skipped on the headless server, where there is no audio
## device and no need for playback.

const MIX_RATE := 22050.0
const VOICES := 3

const FMOD_BANK_DIR := "res://assets/audio/fmod/banks/Desktop"
const FMOD_BANKS := [
	"Master.strings.bank", "Master.bank", "SFX.bank", "Music.bank",
	"UI.bank", "Ambient.bank",
]
const FMOD_EVENTS := {
	"pulse": "event:/Weapons/Pulse",
	"laser": "event:/Weapons/Pulse",
	"missile": "event:/Weapons/Missile",
	"plasma": "event:/Weapons/Plasma",
	"drone": "event:/Weapons/Drone",
	"hit": "event:/Combat/Impact",
	"impact": "event:/Combat/Impact",
	"explosion": "event:/Combat/Explosion",
	"collapse": "event:/Combat/Collapse",
	"alarm": "event:/Ship/Alarm",
	"jump": "event:/Ship/Jump",
	"warp_spool": "event:/Ship/WarpSpool",
	"click": "event:/UI/Click",
	"confirm": "event:/UI/Confirm",
	"error": "event:/UI/Error",
	"scan": "event:/UI/Scan",
	"chime": "event:/UI/Chime",
	"engine": "event:/Ship/Engine",
	"mining": "event:/World/MiningLaser",
	"station": "event:/World/StationAmbience",
	"anomaly": "event:/World/AnomalyHum",
	"music_explore": "event:/Music/Explore",
	"music_combat": "event:/Music/Combat",
}
const FMOD_3D_KINDS := [
	"pulse", "laser", "missile", "plasma", "drone", "hit", "impact",
	"explosion", "collapse", "jump", "engine", "mining", "station", "anomaly",
]
## 2D world units per 3D metre. Mirrors Flight3DView.WORLD_SCALE so positional
## audio lands on the same spot as the mirrored 3D ship.
const FMOD_WORLD_SCALE := 0.035

var _enabled := false
var _players: Array = []
var _voice := 0
var _music_player: AudioStreamPlayer
var _music_playback
var _music_time := 0.0
var _music_intensity := 0.0
var music_enabled := true

var _fmod_ready := false
var _fmod_server: Object
var _fmod_banks: Array = []
var _fmod_oneshots: Array = []
var _fmod_engine: Object
var _fmod_music_explore: Object
var _fmod_music_combat: Object
var _fmod_loops: Dictionary = {}
var _fmod_music_mix := 0.0
var _fmod_engine_volume := 0.0
var _fmod_last_listener := Transform3D()
var _fmod_last_engine_volume := -1.0
var _fmod_last_engine_pitch := -1.0
var _fmod_last_engine_transform := Transform3D()
var _fmod_last_music_explore := -1.0
var _fmod_last_music_combat := -1.0

const MUSIC_CHORDS := [
	[55.00, 65.41, 82.41, 110.00],
	[65.41, 77.78, 98.00, 130.81],
	[49.00, 58.27, 73.42, 98.00],
	[58.27, 69.30, 87.31, 116.54],
]
const MUSIC_CHORD_SECONDS := 8.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = DisplayServer.get_name() != "headless"
	if _enabled:
		_init_fmod()
	if _enabled and not _fmod_ready:
		_init_procedural()
	if is_instance_valid(Game):
		Game.ship_lost.connect(func():
			play("explosion")
			play("alarm")
		)
		Game.system_changed.connect(func(_id): play("jump"))
		Game.objective_completed.connect(func(_id): play("chime"))


func _init_procedural() -> void:
	for i in range(VOICES):
		var player := AudioStreamPlayer.new()
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = MIX_RATE
		stream.buffer_length = 1.5
		player.stream = stream
		player.volume_db = -14.0
		add_child(player)
		player.play()
		_players.append({ "player": player, "playback": player.get_stream_playback() })
	_music_player = AudioStreamPlayer.new()
	var music_stream := AudioStreamGenerator.new()
	music_stream.mix_rate = MIX_RATE
	music_stream.buffer_length = 2.0
	_music_player.stream = music_stream
	_music_player.volume_db = -24.0
	add_child(_music_player)
	_music_player.play()
	_music_playback = _music_player.get_stream_playback()


func _init_fmod() -> void:
	var server := Engine.get_singleton("FmodServer")
	if server == null:
		return
	_fmod_server = server
	_select_fmod_driver(server)
	for bank_name in FMOD_BANKS:
		var path: String = FMOD_BANK_DIR + "/" + bank_name
		if not FileAccess.file_exists(path):
			push_warning("FMOD bank missing: %s" % path)
			_fmod_abort()
			return
		var bank = server.call("load_bank", path, 0)
		if bank == null:
			push_warning("FMOD could not load bank: %s" % path)
			_fmod_abort()
			return
		_fmod_banks.append(bank)
	for kind in FMOD_EVENTS:
		if not bool(server.call("check_event_path", FMOD_EVENTS[kind])):
			push_warning("FMOD event missing: %s" % FMOD_EVENTS[kind])
			_fmod_abort()
			return
	_set_fmod_bus("Music", -4.0)
	_set_fmod_bus("SFX", -2.0)
	_set_fmod_bus("UI", -3.0)
	_set_fmod_bus("Ambient", -6.0)
	_fmod_engine = server.call("create_event_instance", "event:/Ship/Engine")
	if _fmod_engine != null:
		_fmod_engine.set("volume", 0.0)
		_fmod_engine.call("start")
	_fmod_music_explore = server.call("create_event_instance", "event:/Music/Explore")
	_fmod_music_combat = server.call("create_event_instance", "event:/Music/Combat")
	for music in [_fmod_music_explore, _fmod_music_combat]:
		if music != null:
			music.set("volume", 0.0)
			music.call("start")
	_fmod_ready = true
	print("FMOD audio ready: %d banks, %d semantic events" % [_fmod_banks.size(),
		FMOD_EVENTS.size()])


func _fmod_abort() -> void:
	_fmod_ready = false
	_fmod_banks.clear()
	_fmod_server = null


func _select_fmod_driver(server: Object) -> void:
	## FMOD auto-picks driver 0, which can be a disconnected Bluetooth headset.
	## Prefer the same device Godot uses, then the desktop speakers, then 0.
	var drivers = server.call("get_available_drivers")
	if not drivers is Array or (drivers as Array).is_empty():
		return
	var target := -1
	var godot_device := AudioServer.get_output_device()
	if godot_device != "Default":
		for driver in drivers:
			if String(driver.get("name", "")) == godot_device:
				target = int(driver.get("id", -1))
				break
	if target < 0:
		for driver in drivers:
			var driver_name := String(driver.get("name", ""))
			if driver_name.contains("Speakers") and not driver_name.contains("Steam") \
					and not driver_name.contains("NVIDIA"):
				target = int(driver.get("id", -1))
				break
	if target < 0:
		target = int((drivers as Array)[0].get("id", 0))
	if target != int(server.call("get_driver")):
		server.call("set_driver", target)


func _set_fmod_bus(bus_name: String, volume_db: float) -> void:
	if _fmod_server == null:
		return
	var bus = _fmod_server.call("get_bus", "bus:/" + bus_name)
	if bus != null:
		bus.set("volume", volume_db)


func _process(delta: float) -> void:
	if not _enabled:
		return
	if _fmod_ready:
		_fmod_server.call("update")
		_update_fmod(delta)
		return
	if not music_enabled or _music_playback == null:
		return
	var target := 1.0 if (is_instance_valid(Game) and Game.in_combat) else 0.0
	_music_intensity = lerpf(_music_intensity, target, clampf(delta * 0.8, 0.0, 1.0))
	var frames := mini(2048, int(_music_playback.get_frames_available()))
	for i in range(frames):
		var sample := _music_sample()
		_music_playback.push_frame(Vector2(sample.x, sample.y))


func _music_sample() -> Vector2:
	## Slow four-chord pad, a sparse bell arpeggio and a sub pulse. Combat adds
	## a heartbeat bass and tightens the arp without changing the chord bed.
	_music_time += 1.0 / MIX_RATE
	var t := _music_time
	var chord_index := int(t / MUSIC_CHORD_SECONDS) % MUSIC_CHORDS.size()
	var chord: Array = MUSIC_CHORDS[chord_index]
	var chord_t := fmod(t, MUSIC_CHORD_SECONDS) / MUSIC_CHORD_SECONDS
	var fade := clampf(chord_t / 0.12, 0.0, 1.0) * clampf((1.0 - chord_t) / 0.18, 0.0, 1.0)
	var left := 0.0
	var right := 0.0
	for voice in range(chord.size()):
		var freq := float(chord[voice])
		var detune := 0.08 * float(voice + 1)
		var amp := 0.045 / (1.0 + float(voice) * 0.35)
		var slide := 1.0 + 0.0012 * sin(t * 0.11 + float(voice))
		left += sin(TAU * (freq - detune) * slide * t) * amp * fade
		right += sin(TAU * (freq + detune) * slide * t) * amp * fade
	var root := float(chord[0])
	left += sin(TAU * root * 0.5 * t) * 0.035 * fade
	right += sin(TAU * root * 0.5 * t) * 0.035 * fade

	var arp_step := 1.5 - 0.55 * _music_intensity
	var note_t := fmod(t, arp_step)
	var note_index := int(t / arp_step)
	var arp_freq := float(chord[(note_index + 1) % chord.size()]) * 2.0
	var bell := sin(TAU * arp_freq * note_t) * exp(-note_t * 3.4) * 0.05
	bell += sin(TAU * arp_freq * 2.0 * note_t) * exp(-note_t * 6.0) * 0.018
	left += bell * 0.85
	right += bell

	if _music_intensity > 0.01:
		var beat := fmod(t, 0.5)
		var thump := sin(TAU * 54.0 * beat) * exp(-beat * 9.0) * 0.075 * _music_intensity
		left += thump
		right += thump
	var swell := 0.82 + 0.18 * sin(t * 0.06)
	return Vector2(left * swell, right * swell)


func play(kind: String) -> void:
	if _fmod_ready:
		_fmod_play(kind, null, 0.0)
		return
	_play_kind(kind, -14.0, 0.0)


func play_at(kind: String, source: Vector2, max_distance: float = 850.0) -> void:
	## Positional variant: volume and pan fall off with distance from the
	## player's ship, and sounds beyond max_distance are silent.
	if not _enabled:
		return
	if _fmod_ready:
		_fmod_play(kind, source, max_distance)
		return
	var listener = _listener_position()
	if listener == null:
		_play_kind(kind, -10.0, 0.0)
		return
	var dist := source.distance_to(listener)
	if dist > max_distance:
		return
	var falloff := clampf(dist / max_distance, 0.0, 1.0)
	var volume_db := lerpf(-6.0, -34.0, falloff)
	var pan := clampf((source.x - listener.x) / max_distance, -1.0, 1.0)
	_play_kind(kind, volume_db, pan)


func start_loop(kind: String, source = null) -> void:
	## Starts a banked loop event. `source` is a Vector2 for a positioned loop,
	## or null for a loop that follows the player (mining beam, engine).
	if not _fmod_ready or _fmod_loops.has(kind):
		return
	var path := String(FMOD_EVENTS.get(kind, ""))
	if path.is_empty():
		return
	var event = _fmod_server.call("create_event_instance", path)
	if event == null:
		return
	if kind in FMOD_3D_KINDS:
		event.call("set_3d_attributes", _fmod_transform(source))
	event.set("volume", 1.0)
	event.call("start")
	_fmod_loops[kind] = { "event": event, "source": source,
		"last": source if source is Vector2 else null }


func stop_loop(kind: String) -> void:
	if not _fmod_loops.has(kind):
		return
	var data: Dictionary = _fmod_loops[kind]
	_fmod_loops.erase(kind)
	var event = data.get("event")
	if event != null:
		event.call("stop", 0)
		event.call("release")


func fmod_available() -> bool:
	return _fmod_ready


func _fmod_play(kind: String, source, max_distance: float) -> void:
	var path := String(FMOD_EVENTS.get(kind, ""))
	if path.is_empty():
		return
	var event = _fmod_server.call("create_event_instance", path)
	if event == null:
		return
	if kind in FMOD_3D_KINDS:
		event.call("set_3d_attributes", _fmod_transform(source))
	if source is Vector2 and max_distance > 0.0:
		var listener = _listener_position()
		if listener != null:
			var falloff := clampf((source as Vector2).distance_to(listener) / max_distance,
				0.0, 1.0)
			event.set("volume", lerpf(1.0, 0.4, falloff))
	event.call("start")
	_fmod_oneshots.append(event)


func _fmod_transform(source):
	if source is Vector2:
		var p: Vector2 = source
		return Transform3D(Basis(), Vector3(p.x, 0.0, p.y) * FMOD_WORLD_SCALE)
	if source is Vector3:
		return Transform3D(Basis(), source)
	return _fmod_listener_transform()


func _fmod_listener_transform() -> Transform3D:
	var ship = get_tree().get_first_node_in_group("ship")
	if ship is Node2D and is_instance_valid(ship):
		var node := ship as Node2D
		var angle := PI * 0.5 - node.global_rotation
		return Transform3D(Basis(Vector3.UP, angle),
			Vector3(node.global_position.x, 0.0, node.global_position.y) * FMOD_WORLD_SCALE)
	return Transform3D.IDENTITY


func _update_fmod(delta: float) -> void:
	var listener := _fmod_listener_transform()
	if not listener.is_equal_approx(_fmod_last_listener):
		_fmod_server.call("set_listener_transform3d", 0, listener)
		_fmod_last_listener = listener
	_update_fmod_engine(delta)
	_update_fmod_music(delta)
	for kind in _fmod_loops.keys():
		var data: Dictionary = _fmod_loops[kind]
		var event = data.get("event")
		if event == null:
			_fmod_loops.erase(kind)
			continue
		var source = data.get("source")
		if kind in FMOD_3D_KINDS and source is Vector2 and data.get("last") != source:
			event.call("set_3d_attributes", _fmod_transform(source))
			data["last"] = source
	_cleanup_fmod_oneshots()


func _update_fmod_engine(delta: float) -> void:
	if _fmod_engine == null:
		return
	var ship = get_tree().get_first_node_in_group("ship")
	var target := 0.0
	var pitch := 1.0
	if ship is Node2D and is_instance_valid(ship):
		var velocity = ship.get("velocity")
		var speed := (velocity as Vector2).length() if velocity is Vector2 else 0.0
		var max_speed := 560.0
		var limit = ship.get("max_speed")
		if limit != null:
			max_speed = maxf(1.0, float(limit))
		var t := clampf(speed / max_speed, 0.0, 1.0)
		target = 0.16 + 0.55 * t
		if bool(ship.get("thrusting")):
			target += 0.12
		pitch = lerpf(0.78, 1.28, t)
	_fmod_engine_volume = lerpf(_fmod_engine_volume, target, clampf(delta * 4.0, 0.0, 1.0))
	if absf(_fmod_engine_volume - _fmod_last_engine_volume) > 0.01:
		_fmod_engine.set("volume", _fmod_engine_volume)
		_fmod_last_engine_volume = _fmod_engine_volume
	if absf(pitch - _fmod_last_engine_pitch) > 0.01:
		_fmod_engine.set("pitch", pitch)
		_fmod_last_engine_pitch = pitch
	var listener := _fmod_listener_transform()
	if not listener.is_equal_approx(_fmod_last_engine_transform):
		_fmod_engine.call("set_3d_attributes", listener)
		_fmod_last_engine_transform = listener


func _update_fmod_music(delta: float) -> void:
	var target := 1.0 if (is_instance_valid(Game) and Game.in_combat) else 0.0
	_fmod_music_mix = lerpf(_fmod_music_mix, target, clampf(delta * 0.8, 0.0, 1.0))
	var level := 1.0 if music_enabled else 0.0
	if _fmod_music_explore != null:
		var explore_volume := (1.0 - _fmod_music_mix) * 0.55 * level
		if absf(explore_volume - _fmod_last_music_explore) > 0.01:
			_fmod_music_explore.set("volume", explore_volume)
			_fmod_last_music_explore = explore_volume
	if _fmod_music_combat != null:
		var combat_volume := _fmod_music_mix * 0.65 * level
		if absf(combat_volume - _fmod_last_music_combat) > 0.01:
			_fmod_music_combat.set("volume", combat_volume)
			_fmod_last_music_combat = combat_volume


func _cleanup_fmod_oneshots() -> void:
	for i in range(_fmod_oneshots.size() - 1, -1, -1):
		var event = _fmod_oneshots[i]
		if event == null or int(event.call("get_playback_state")) == 2:
			if event != null:
				event.call("release")
			_fmod_oneshots.remove_at(i)


func _listener_position():
	var ship = get_tree().get_first_node_in_group("ship")
	if ship is Node2D and is_instance_valid(ship):
		return (ship as Node2D).global_position
	return null


func _play_kind(kind: String, volume_db: float, pan: float) -> void:
	if not _enabled or _players.is_empty():
		return
	match kind:
		"pulse", "laser":
			# Short low-mid cannon thump with a transient click, replacing the
			# old high sine "laser" tone.
			_sweep(260.0, 90.0, 0.14, 0.30, volume_db, pan)
			_noise(0.05, 0.10, 8.0, volume_db, pan)
		"hit":
			_sweep(150.0, 55.0, 0.11, 0.32, volume_db, pan, true)
		"missile":
			# Launch whoosh with a rising hiss and a short exhaust tail.
			_noise(0.18, 0.12, 3.0, volume_db, pan)
			_sweep(520.0, 160.0, 0.30, 0.24, volume_db, pan)
		"plasma":
			# Bottled discharge: low hum, bright crack, long decay.
			_sweep(120.0, 60.0, 0.28, 0.30, volume_db, pan)
			_tone(90.0, 0.34, 0.16, false, volume_db, pan)
			_noise(0.12, 0.10, 6.0, volume_db, pan)
		"drone":
			# Tight servo chirp so autonomous fire reads differently from guns.
			_tone(880.0, 0.06, 0.18, true, volume_db, pan)
			_tone(1320.0, 0.05, 0.12, false, volume_db, pan)
		"explosion":
			_noise(0.75, 0.55, 2.2, volume_db, pan)
			_sweep(95.0, 32.0, 0.85, 0.32, volume_db, pan)
		"collapse":
			# Long descending rumble, distinct from a ship explosion.
			_noise(1.2, 0.35, 1.8, volume_db, pan)
			_sweep(240.0, 28.0, 1.25, 0.36, volume_db, pan)
		"alarm":
			_tone(210.0, 0.28, 0.30, true, volume_db, pan)
			_tone(320.0, 0.22, 0.22, true, volume_db, pan)
		"jump":
			_tone(240.0, 0.18, 0.20, false, volume_db, pan)
			_tone(420.0, 0.24, 0.18, false, volume_db, pan)
		"warp_spool":
			_sweep(80.0, 780.0, 1.4, 0.30, volume_db, pan)
			_sweep(120.0, 1040.0, 1.8, 0.16, volume_db, pan)
			_noise(0.6, 0.12, 2.5, volume_db, pan)
		"chime":
			_tone(620.0, 0.12, 0.22, false, volume_db, pan)
			_tone(930.0, 0.16, 0.16, false, volume_db, pan)
		"scan":
			_tone(520.0, 0.10, 0.18, false, volume_db, pan)
		_:
			_tone(440.0, 0.07, 0.16, false, volume_db, pan)


func _take_playback(volume_db: float, _pan: float):
	if _players.is_empty():
		return null
	var voice: Dictionary = _players[_voice % _players.size()]
	_voice += 1
	var player: AudioStreamPlayer = voice.get("player")
	var playback = voice.get("playback")
	if player == null or playback == null:
		return null
	player.volume_db = volume_db
	return playback


func _tone(freq: float, duration: float, volume: float, square: bool,
		volume_db: float = -14.0, pan: float = 0.0) -> void:
	var playback = _take_playback(volume_db, pan)
	if playback == null:
		return
	var frames := int(clampf(duration, 0.02, 1.4) * MIX_RATE)
	for i in range(frames):
		var t := float(i) / MIX_RATE
		var envelope := 1.0 - float(i) / float(maxi(1, frames))
		var wave := sin(TAU * freq * t)
		if square:
			wave = 1.0 if wave >= 0.0 else -1.0
		var sample := wave * envelope * volume
		var left := sample * sqrt(maxf(0.0, 0.5 * (1.0 - pan)))
		var right := sample * sqrt(maxf(0.0, 0.5 * (1.0 + pan)))
		playback.push_frame(Vector2(left, right))


func _sweep(start_freq: float, end_freq: float, duration: float, volume: float,
		volume_db: float = -14.0, pan: float = 0.0, square: bool = false) -> void:
	var playback = _take_playback(volume_db, pan)
	if playback == null:
		return
	var frames := int(clampf(duration, 0.02, 1.4) * MIX_RATE)
	for i in range(frames):
		var t := float(i) / MIX_RATE
		var progress := t / maxf(0.001, duration)
		var freq := lerpf(start_freq, end_freq, clampf(progress, 0.0, 1.0))
		var envelope := pow(1.0 - float(i) / float(maxi(1, frames)), 1.6)
		var wave := sin(TAU * freq * t)
		if square:
			wave = 1.0 if wave >= 0.0 else -1.0
		var sample := wave * envelope * volume
		var left := sample * sqrt(maxf(0.0, 0.5 * (1.0 - pan)))
		var right := sample * sqrt(maxf(0.0, 0.5 * (1.0 + pan)))
		playback.push_frame(Vector2(left, right))


func _noise(duration: float, volume: float, decay: float,
		volume_db: float = -14.0, pan: float = 0.0) -> void:
	var playback = _take_playback(volume_db, pan)
	if playback == null:
		return
	var frames := int(clampf(duration, 0.02, 1.4) * MIX_RATE)
	for i in range(frames):
		var envelope := pow(1.0 - float(i) / float(maxi(1, frames)), decay)
		var sample := randf_range(-1.0, 1.0) * envelope * volume
		var left := sample * sqrt(maxf(0.0, 0.5 * (1.0 - pan)))
		var right := sample * sqrt(maxf(0.0, 0.5 * (1.0 + pan)))
		playback.push_frame(Vector2(left, right))
