extends Node
## Pooled 2D/3D sound playback.

var lib := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _music: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _dance: AudioStreamPlayer
var _music_db := -6.0
var _step_i := 0

const NAMES := ["ar", "smg", "shotgun", "sniper", "lmg", "pistol", "revolver", "plasma", "rocket", "explosion", "swing", "slash_hit", "mag_out", "mag_in", "bolt", "empty", "switch",
	"slide0", "slide1", "impact0", "impact1", "impact2", "impact3", "land", "hit", "headshot", "hurt", "shield_hit", "shield_break",
	"drink", "shield_up", "heal", "deploy", "pickup", "pin", "bounce", "beep", "go", "win", "lose", "ui_hover", "ui_click", "amb_wind", "amb_city", "music", "dance", "airhorn", "amb_war", "heart", "whiz", "breath"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for n: String in NAMES:
		lib[n] = load("res://assets/audio/%s.wav" % n)
	for n: String in ["stone", "sand", "snow"]:
		for i in 6:
			lib[n + str(i)] = load("res://assets/audio/%s%d.wav" % [n, i])
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 9.0
		p.max_distance = 90.0
		p.attenuation_filter_cutoff_hz = 7000.0
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p)
		_p3.append(p)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	_music = _looper("music", "Music")
	_amb = _looper("amb_wind", "SFX")
	_dance = _looper("dance", "SFX")
	Game.settings_changed.connect(volumes)
	volumes()

func _looper(n: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.finished.connect(p.play)
	p.stream = _loop(n)
	add_child(p)
	return p

func _loop(n: String) -> AudioStream:
	var s: AudioStreamWAV = lib[n]
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s

func stop_all() -> void:
	for p in _p2 + _p3 + [_music, _amb, _dance]:
		p.stop()
	if _music.finished.is_connected(_music.play):
		_dance.finished.disconnect(_dance.play)
		_music.finished.disconnect(_music.play)
		_amb.finished.disconnect(_amb.play)

func volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Game.cfg.master, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(Game.cfg.music, 0.0001)))

func music(on: bool, db := -6.0) -> void:
	_music_db = db
	_music.volume_db = db
	if on and not _music.playing:
		_music.play()
	elif not on:
		_music.stop()

## The dance track takes over from the score while anybody is dancing.
func dance(on: bool) -> void:
	if on == _dance.playing:
		return
	if on:
		_dance.volume_db = -11.0
		_dance.play()
		_music.volume_db = -60.0
	else:
		_dance.stop()
		_music.volume_db = _music_db

func ambience(n: String, db := -14.0) -> void:
	_amb.stop()
	if n != "":
		_amb.stream = _loop(n)
		_amb.volume_db = db
		_amb.play()

## Recorded footsteps that match the ground of each arena. Your own are quiet; other people's you can hear coming.
func step(pos: Vector3, own: bool, crouched: bool, running: bool) -> void:
	if Game.cfg.steps <= 0.01:
		return
	_step_i = (_step_i + 1 + randi() % 4) % 6      # never the same one twice in a row
	var n: String = ["stone", "sand", "stone", "snow", "stone"][Game.cfg.map] + str(_step_i)
	var db := (-12.0 if crouched else (0.0 if running else -3.0)) + linear_to_db(Game.cfg.steps * 2.0)
	if own:
		play(n, db - 14.0, randf_range(0.94, 1.04))
	else:
		play_at(n, pos, db - 5.0, randf_range(0.94, 1.04))

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = lib[n]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

func play_at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = lib[n]
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()
