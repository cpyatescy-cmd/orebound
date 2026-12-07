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
			stream.buffer_length = 0.5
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
		Game.ship_lost.connect(func(): play("alarm"))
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
	if not _enabled or _players.is_empty():
		return
	match kind:
		"laser":
			_tone(880.0, 0.06, 0.32, true)
		"hit":
			_tone(150.0, 0.09, 0.35, true)
		"alarm":
			_tone(210.0, 0.28, 0.30, true)
			_tone(320.0, 0.22, 0.22, true)
		"jump":
			_tone(240.0, 0.18, 0.20, false)
			_tone(420.0, 0.24, 0.18, false)
		"chime":
			_tone(620.0, 0.12, 0.22, false)
			_tone(930.0, 0.16, 0.16, false)
		"scan":
			_tone(520.0, 0.10, 0.18, false)
		_:
			_tone(440.0, 0.07, 0.16, false)


func _tone(freq: float, duration: float, volume: float, square: bool) -> void:
	if _players.is_empty():
		return
	var voice: Dictionary = _players[_voice % _players.size()]
	_voice += 1
	var playback = voice.get("playback")
	if playback == null:
		return
	var frames := int(clampf(duration, 0.02, 0.4) * MIX_RATE)
	for i in range(frames):
		var t := float(i) / MIX_RATE
		var envelope := 1.0 - float(i) / float(maxi(1, frames))
		var wave := sin(TAU * freq * t)
		if square:
			wave = 1.0 if wave >= 0.0 else -1.0
		var sample := wave * envelope * volume
		playback.push_frame(Vector2(sample, sample))
