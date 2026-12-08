extends Node
## Audio - procedural UI/combat blips so the vertical slice has feedback without
## shipping binary sound assets. The generator is skipped on the headless
## server, where there is no audio device and no need for playback.

const MIX_RATE := 22050.0
const VOICES := 3

var _enabled := false
var _players: Array = []
var _voice := 0
var _music_player: AudioStreamPlayer
var _music_playback
var _music_time := 0.0
var _music_intensity := 0.0
var music_enabled := true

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
	if _enabled:
		_music_player = AudioStreamPlayer.new()
		var music_stream := AudioStreamGenerator.new()
		music_stream.mix_rate = MIX_RATE
		music_stream.buffer_length = 2.0
		_music_player.stream = music_stream
		_music_player.volume_db = -24.0
		add_child(_music_player)
		_music_player.play()
		_music_playback = _music_player.get_stream_playback()
	if is_instance_valid(Game):
		Game.ship_lost.connect(func():
			play("explosion")
			play("alarm")
		)
		Game.system_changed.connect(func(_id): play("jump"))
		Game.objective_completed.connect(func(_id): play("chime"))


func _process(delta: float) -> void:
	if not _enabled or not music_enabled or _music_playback == null:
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
	_play_kind(kind, -14.0, 0.0)


func play_at(kind: String, source: Vector2, max_distance: float = 850.0) -> void:
	## Positional variant: volume and pan fall off with distance from the
	## player's ship, and sounds beyond max_distance are silent.
	if not _enabled:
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
