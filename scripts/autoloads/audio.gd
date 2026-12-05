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
var _music_phase := 0.0
var music_enabled := true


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
	var frames := mini(2048, int(_music_playback.get_frames_available()))
	for i in range(frames):
		_music_phase += TAU * (55.0 + 12.0 * sin(_music_phase * 0.0007)) / MIX_RATE
		var a := sin(_music_phase) * 0.10
		var b := sin(_music_phase * 1.5) * 0.05
		var c := sin(_music_phase * 2.0 + 1.2) * 0.035
		var sample := (a + b + c) * (0.7 + 0.3 * sin(_music_phase * 0.02))
		_music_playback.push_frame(Vector2(sample, sample * 0.9))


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
