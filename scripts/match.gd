extends Node3D
## One full 12-round duel.

var ROUND_TIME := float(Game.args.get("rt", "120"))
var arena: Arena
var player: Player
var bot: Actor
var robot: Robot
var brain: Brain
var brain2: Brain          # only for --auto self-play tests
var robot2: Robot
var hud: Hud
var ui: CanvasLayer
var score := [0, 0]
var history: Array = []
var round_i := 0
var time_left := 120.0
var live := false
var over := false
var show_stats := false
var gpu_ms := 0.0
var _pause: Control
var _dyn_t := 0.0
var _frames: PackedFloat32Array = []
var _shot_t := 0.0
var _shot_n := 0
var _run := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	arena = Arena.new(Game.cfg.map)
	add_child(arena)
	Fx.setup(self)
	Sfx.music(true, -20.0)
	Sfx.ambience("amb_city" if Game.cfg.map in [0, 2] else "amb_wind", -16.0)
	player = Player.new()
	add_child(player)
	bot = Actor.new()
	bot.display = Game.diff().name + " BOT"
	add_child(bot)
	player.foe = bot
	bot.foe = player
	robot = Robot.new(bot, Color(1.0, 0.3, 0.1))
	add_child(robot)
	for p: Pickup in arena.pickups:
		p.fighters = [player, bot]
	brain = _brain(bot, player, Game.diff())
	if Game.args.has("auto"):
		player.control = false
		brain2 = _brain(player, bot, Game.DIFFS[int(Game.args.get("diff2", Game.cfg.diff))])
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	hud.m = self
	hud.p = player
	ui.add_child(hud)
	player.died.connect(_on_died)
	bot.died.connect(_on_died)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Game.settings_changed.connect(_on_settings)
	if not Game.args.has("auto"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Build every weapon now so the first switch never stutters.
	for i in Weapons.LIST.size():
		player._show(i)
		robot.hold(i)
	player._show(player.cur)
	Engine.time_scale = float(Game.args.get("speed", "1"))
	# The navigation map syncs in the background; wait until paths resolve.
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
			continue
		arena.find_spots()
		if arena.spots.size() > 10:
			break
	for b in [brain, brain2]:
		if b:
			b.map_rid = get_world_3d().navigation_map
			b.spots = arena.spots
	if Game.args.has("auto"):
		print("SPOTS ", arena.spots.size(), " MESHES ", arena.mesh_total, " POLYS ", arena.nav.navigation_mesh.get_polygon_count())
	_play()

func _brain(a: Actor, f: Actor, d: Dictionary) -> Brain:
	var b := Brain.new()
	b.pickups = arena.pickups
	add_child(b)
	b.setup(a, f, d)
	return b

## Test hook: --diag reports growth and invalid transforms during self-play.
var _diag_t := 0.0
var _nan_seen := false
func _diag(delta: float) -> void:
	for a: Actor in [player, bot]:
		if not _nan_seen and not (is_finite(a.yaw) and is_finite(a.pitch) and a.velocity.is_finite()):
			_nan_seen = true
			print("NAN ", a.display, " weapon=", a.weapon().name, " last_pos=", (brain if a == bot else brain2).last_pos, " lost_t=", (brain if a == bot else brain2).lost_t)
	_diag_t -= delta
	if _diag_t > 0.0:
		return
	_diag_t = 8.0
	print("DIAG r%d nodes=%d objs=%d active=%d pairs=%d phys=%.1fms proc=%.1fms" % [round_i, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	for n in find_children("*", "PhysicsBody3D", true, false):
		var q: Vector3 = n.global_position
		if not q.is_finite() or q.length() > 80.0 or (n is RigidBody3D and not n.linear_velocity.is_finite()):
			print("DIAG BAD ", n.get_script(), " ", n.get_class(), " ", q, " ", n.get_child_count())

func _wait(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout

func _play() -> void:
	while round_i < int(Game.args.get("rounds", str(Game.ROUNDS))):
		round_i += 1
		_begin_round()
		var last := round_i == Game.ROUNDS
		for n in [3, 2, 1]:
			hud.announce(str(n), "FINAL ROUND" if last else "ROUND %d OF %d" % [round_i, Game.ROUNDS], Hud.W, 1.0)
			Sfx.play("beep", -6.0)
			await _wait(0.85)
		hud.announce("FIGHT!", "", Hud.ORG, 0.8)
		Sfx.play("go", -4.0)
		live = true
		player.frozen = false
		bot.frozen = false
		while live:
			await get_tree().physics_frame
		await _wait(3.2)
	_finish()

func _begin_round() -> void:
	time_left = ROUND_TIME
	var flip := round_i % 2
	for b in get_tree().get_nodes_in_group("barrier"):
		b.queue_free()
	for c in Fx.root.get_children():
		if c is Projectile or c is Grenade:
			c.queue_free()
	var pool := arena.spawns
	player.spawn(pool[flip])
	bot.spawn(pool[1 - flip])
	player.frozen = true
	bot.frozen = true
	robot.revive()
	for p: Pickup in arena.pickups:
		p.reset()
	brain.new_round()
	if brain2:
		brain2.new_round()

func _physics_process(delta: float) -> void:
	if Game.args.has("diag"):
		_diag(delta)
	if Game.args.has("look"):
		_look()
	if live:
		time_left -= delta
		if time_left <= 0.0:
			var a := player.hp + player.shield
			var b := bot.hp + bot.shield
			_end_round(0 if a > b else (1 if b > a else 2), "TIME UP")

func _on_died(v: Actor, killer: Actor, w: String, head: bool) -> void:
	if v == bot:
		robot.shatter((bot.global_position - player.global_position).normalized())
		Sfx.play_at("explosion", bot.global_position, -4.0, 1.5)
	var self_k := killer == null or killer == v
	var tag := "  (HEADSHOT)" if head else ""
	if self_k:
		hud.kill("%s  X  %s" % [v.display, w], Hud.RED if v == player else Hud.BLUE)
	else:
		hud.kill("%s   [%s]   %s%s" % [killer.display, w, v.display, tag], Hud.BLUE if killer == player else Hud.RED)
	if live:
		_end_round(1 if v == player else 0, w)

func _end_round(winner: int, how: String) -> void:
	if not live:
		return
	live = false
	history.append(winner)
	if winner < 2:
		score[winner] += 1
	if Game.args.has("auto"):
		print("ROUND %d winner=%s by=%s t=%.1f hp=%d/%d fps=%d" % [round_i, ["P", "B", "draw"][winner], how, ROUND_TIME - time_left, player.hp, bot.hp, Engine.get_frames_per_second()])
	else:
		Engine.time_scale = 0.35
		create_tween().set_ignore_time_scale(true).tween_property(Engine, "time_scale", 1.0, 0.9).set_delay(0.35)
	hud.announce(["ROUND WON", "ROUND LOST", "ROUND DRAWN"][winner], "%d  -  %d" % score, [Hud.BLUE, Hud.RED, Hud.W][winner], 2.8)
	Sfx.play(["win", "lose", "beep"][winner], -8.0)
	await _wait(1.0)
	if not live:
		player.frozen = true
		bot.frozen = true

func _finish() -> void:
	over = true
	if Game.args.has("auto"):
		print("MATCH ", score, " player ", player.stats, " bot ", bot.stats)
		if Game.args.has("quit"):
			Game.quit()
			return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.visible = false
	var win: bool = score[0] > score[1]
	var draw: bool = score[0] == score[1]
	Sfx.play("win" if win else "lose", -4.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(UI.dim())
	var p := UI.panel(40)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var add := func(t: String, sz: int, c: Color, b := true) -> void:
		var l := UI.label(t, sz, c, b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	add.call("DRAW" if draw else ("VICTORY" if win else "DEFEAT"), 84, Hud.W if draw else (Hud.BLUE if win else Hud.RED))
	add.call("%d  -  %d" % score, 54, Hud.W)
	add.call("%s   /   %s bot   /   %d rounds" % [Arena.MAPS[Game.cfg.map].name, Game.diff().name.capitalize(), history.size()], 19, Color(1, 1, 1, 0.6), false)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 40)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var a: Dictionary = player.stats
	var b: Dictionary = bot.stats
	var acc := func(q: Dictionary) -> String: return "%d%%" % roundi(100.0 * q.hits / maxi(1, q.shots))
	for r: Array in [["", "YOU", "BOT"], ["Kills", a.kills, b.kills], ["Damage", roundi(a.dmg), roundi(b.dmg)], ["Accuracy", acc.call(a), acc.call(b)], ["Headshots", a.heads, b.heads]]:
		for i in 3:
			var l := UI.label(str(r[i]), 22, [Color(0.75, 0.8, 0.86), Hud.BLUE, Hud.RED][i], i > 0)
			l.custom_minimum_size.x = 110
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
			g.add_child(l)
	v.add_child(g)
	v.add_child(HSeparator.new())
	add.call(Game.CREDIT, 24, UI.ACC)
	v.add_child(UI.button("REMATCH", func() -> void: Game.go("res://scenes/match.tscn", "REMATCH"), true))
	v.add_child(UI.button("MAIN MENU", func() -> void: Game.go("res://scenes/menu.tscn")))
	root.add_child(UI.centered(p))
	ui.add_child(root)

func _on_settings() -> void:
	Game.apply_graphics(arena.env, arena.sun)

func _input(e: InputEvent) -> void:
	if over:
		return
	if e.is_action_pressed("ui_cancel") and _pause == null:
		_open_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("stats"):
		show_stats = not show_stats

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and hud and not over and _pause == null and not Game.args.has("auto") and not Game.args.has("shot"):
		_open_pause()

func _open_pause() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause = Control.new()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(UI.dim())
	var p := UI.panel(34)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(340, 0)
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label("PAUSED", 48, UI.ACC))
	v.add_child(UI.button("RESUME", _resume, true))
	v.add_child(UI.button("SETTINGS", func() -> void:
		var s := UI.settings(func() -> void: pass)
		_pause.add_child(s)))
	v.add_child(UI.button("RESTART MATCH", func() -> void: Game.go("res://scenes/match.tscn", "RESTARTING")))
	v.add_child(UI.button("QUIT TO MENU", func() -> void: Game.go("res://scenes/menu.tscn")))
	var c := UI.label(Game.CREDIT, 17, Color(1, 1, 1, 0.5))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	_pause.add_child(UI.centered(p))
	ui.add_child(_pause)

func _resume() -> void:
	_pause.queue_free()
	_pause = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	gpu_ms = lerpf(gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1)
	_dynamic_res(delta)
	if Game.args.has("shot"):
		_capture(delta)
	if Game.args.has("look") and player.control:
		player.control = false
		brain.set_physics_process(false)

## Lowers the 3D resolution when the GPU cannot hold 60 FPS, raises it again when it can.
func _dynamic_res(delta: float) -> void:
	if not Game.cfg.dynres:
		return
	_dyn_t += delta
	if _dyn_t < 1.5 or gpu_ms <= 0.01:
		return
	_dyn_t = 0.0
	var vp := get_viewport()
	var s := vp.scaling_3d_scale
	var top := Game.base_scale()
	if gpu_ms > 15.5 and s > 0.5:
		vp.scaling_3d_scale = maxf(0.5, s - 0.08)
	elif gpu_ms < 11.0 and s < top:
		vp.scaling_3d_scale = minf(top, s + 0.05)

## Test hook: --look freezes both fighters face to face and cycles the arsenal.
func _look() -> void:
	bot.global_position = player.global_position + Basis(Vector3.UP, player.yaw) * Vector3(-0.9, 0, -3.0)
	bot.yaw = player.yaw + PI - 0.35
	var n := int(_run + 0.45)
	if n < 10:
		player.select(n)
		bot.select(n)
		player.ads = false
	else:
		player.select([0, 4, 7, 3, 9][mini(n - 10, 4)])
		player.ads = n < 14
		if n >= 14 and not player.busy(): 
			player.shield = 20
			player.use("drink")

## Test hook: --shot=<folder> saves frames and a frame-time report.
func _capture(delta: float) -> void:
	_run += delta / Engine.time_scale
	_shot_t += delta / Engine.time_scale
	if _run > 4.0:
		_frames.append(delta / Engine.time_scale)
	if _shot_t > float(Game.args.get("every", "3")):
		_shot_t = 0.0
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [Game.args.shot, Game.args.get("tag", "s"), _shot_n], 0.85)
		_shot_n += 1
	if _run > float(Game.args.get("secs", "20")):
		_frames.sort()
		var n := _frames.size()
		var sum := 0.0
		for f in _frames: sum += f
		print("BENCH map=%d q=%d avg_fps=%.1f p99_ms=%.1f gpu_ms=%.1f scale=%.2f objs=%d draws=%d tris=%dk" % [Game.cfg.map, Game.level(), n / sum, _frames[int(n * 0.99)] * 1000.0, gpu_ms, get_viewport().scaling_3d_scale,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		Game.quit()
