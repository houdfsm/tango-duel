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
var _track := ""               # what the dancers hear now
var _mine: AudioStream         # your own song for the mewing emote
var _music_db := -6.0
var _step_i := 0
var _shot_i := 0

const GUNS := ["ak47", "m4a1", "mp5", "mac10", "shotgun", "m700", "m14", "m1911", "deagle"]
const NAMES := ["rpg7_0", "explosion0", "explosion1", "swing", "slash_hit", "mag_out", "mag_in", "bolt", "empty", "switch",
	"slide0", "slide1", "impact0", "impact1", "impact2", "impact3", "land", "hit", "headshot", "hurt", "shield_hit", "shield_break",
	"shield_up", "heal", "deploy", "pickup", "pin", "bounce", "beep", "go", "win", "lose", "ui_hover", "ui_click", "amb_wind", "amb_city", "music", "dance", "airhorn", "amb_war", "heart", "whiz", "breath", "zap", "shock", "mewing"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for n: String in NAMES:
		lib[n] = load("res://assets/audio/%s.wav" % n)
	for g: String in GUNS:                 # real recordings, see tools/make_guns.py
		for v: String in ["_0", "_1", "_2", "_m0", "_m1", "_m2", "_f0", "_f1"]:
			lib[g + v] = load("res://assets/audio/%s.wav" % (g + v))
	for n: String in ["stone", "sand", "snow"]:
		for i in 6:
			lib[n + str(i)] = load("res://assets/audio/%s%d.wav" % [n, i])
	for i in 40:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 9.0
		p.max_distance = 90.0
		p.attenuation_filter_cutoff_hz = 7000.0
		p.panning_strength = 1.6       # left is clearly left
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p)
		_p3.append(p)
	for i in 28:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	_music = _looper("music", "Music")
	_amb = _looper("amb_wind", "SFX")
	_dance = _looper("dance", "SFX")
	_mine = own("mewing")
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

## The music of the emotes takes over from the score while anybody close to you is dancing: "dance", "mewing", or "" for nobody.
## Mewing starts from the beginning with every new emote, because the hands move in time with it (see scripts/mew.gd).
func dance(n: String, own_one := false, far := 0.0) -> void:
	var key := n + ("!" if own_one else "")
	if key != _track:
		if n == "": _dance.stop()
		elif n == "mewing" or _dance.stream != lib[n] or not _dance.playing:
			_dance.stream = _mine if n == "mewing" and _mine else _loop(n)
			_dance.play()
		_track = key
		if n == "": _music.volume_db = _music_db
	if n != "":
		var k := smoothstep(8.0, 55.0, far)
		_dance.volume_db = (-14.0 if n == "mewing" else -11.0) - 26.0 * k
		_music.volume_db = lerpf(-60.0, _music_db, smoothstep(0.55, 1.0, k))

## A song of your own instead of the one in the game: put a file with this name (mp3, ogg or wav) next to the game.
## Nobody else hears it, and updates leave it alone.
static func own(n: String) -> AudioStream:
	for dir: String in [OS.get_executable_path().get_base_dir(), OS.get_user_data_dir()]:
		for e: String in ["mp3", "ogg", "wav"]:
			var f := dir.path_join(n + "." + e)
			if not FileAccess.file_exists(f): continue
			if e == "wav":
				var w := AudioStreamWAV.load_from_file(f)
				if w == null: continue
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_end = int(w.get_length() * w.mix_rate)
				return w
			var s: AudioStream = AudioStreamMP3.load_from_file(f) if e == "mp3" else AudioStreamOggVorbis.load_from_file(f)
			if s and s.get_length() > 0.0:
				s.loop = true
				return s
	return null

func ambience(n: String, db := -14.0) -> void:
	_amb.stop()
	if n != "":
		_amb.stream = _loop(n)
		_amb.volume_db = db
		_amb.play()

## Recorded footsteps that match the ground of each arena. Your own are quiet. Other people's carry far and
## come clearly from their side, so you can turn towards somebody you have not seen yet.
func step(pos: Vector3, own: bool, speed: float) -> void:
	if Game.cfg.steps <= 0.01:
		return
	_step_i = (_step_i + 1 + randi() % 4) % 6      # never the same one twice in a row
	var n: String = ["stone", "sand", "stone", "snow", "stone"][Game.cfg.map] + str(_step_i)
	var db := linear_to_db(Game.cfg.steps * 2.0) + clampf(speed - 6.0, -2.0, 2.0)
	if own:
		play(n, db - 15.0, randf_range(0.94, 1.04))
	else:
		play_at(n, pos + Vector3.UP * 0.2, db + 1.0, randf_range(0.94, 1.04), 7.0)

func blade(id: String, strong: bool, own: bool, pos: Vector3) -> void:
	var pitch := (0.72 if strong else 1.05) * (1.25 if id == "knife" else 1.0)
	if own: play("swing", -4.0 if strong else -7.0, pitch)
	else: play_at("swing", pos, 3.0, pitch, 9.0)

## A weapon goes off. Your own is loud and wide; from far away only the rumble and the echo arrive.
func shot(id: String, own: bool, pos := Vector3.ZERO) -> void:
	_shot_i = (_shot_i + 1 + randi() % 2) % 3
	if id not in GUNS:
		if own: play(id + "_0", -5.0)
		else: play_at(id + "_0", pos, 4.0, 1.0, 16.0)
	elif own:
		play("%s_%d" % [id, _shot_i], -4.0)
	else:
		var cam := get_viewport().get_camera_3d()
		var d := cam.global_position.distance_to(pos) if cam else 0.0
		if d > 34.0: play_at("%s_f%d" % [id, _shot_i % 2], pos, 6.0, 1.0, 20.0)
		else: play_at("%s_m%d" % [id, _shot_i], pos, 3.0, 1.0, 12.0)

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = lib[n]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

func play_at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, size := 9.0) -> void:
	var p := _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = lib[n]
	p.global_position = pos
	p.volume_db = db
	p.unit_size = size
	p.max_distance = 90.0 if size < 10.0 else 170.0
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.play()
