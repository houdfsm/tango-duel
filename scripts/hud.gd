class_name Hud extends Control
## Everything on screen during a fight, drawn in one pass.

const W := Color(0.95, 0.97, 1.0)
const BLUE := Color("46c3ff")
const RED := Color("ff5a4f")
const ORG := Color("ff9a3c")
const GRN := Color("6be58f")

var m: Node            # match
var p: Player
var fb: Font
var fs: Font
var hit_t := 0.0
var hit_col := W
var nums: Array = []
var dirs: Array = []
var feed: Array = []
var big := ""
var sub := ""
var big_col := W
var big_t := 0.0
var says: Array = []
var toast := ""
var toast_t := 0.0
var red := 0.0
var blue := 0.0
var _hp := 100.0
var _sh := 50.0
var _slot_t := 0.0
var _wname_t := 0.0
var _glass: ColorRect
var _lens: ShaderMaterial
var _beat := 0.0
var _range := 0.0
var map: MiniMap
var _paid := 0
var _paid_t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fb = Game.font_bold
	fs = Game.font_semi
	_lens = ShaderMaterial.new()
	_lens.shader = load("res://scripts/scope.gdshader")
	_glass = _layer(_lens)
	_glass.visible = false
	var v := ShaderMaterial.new()
	v.shader = load("res://scripts/vignette.gdshader")
	_layer(v)
	map = MiniMap.new()
	map.m = m
	map.p = p
	add_child(map)
	if m.purses.has(p):
		m.purses[p].paid.connect(func(n: int) -> void:
			_paid = n if _paid_t <= 0.0 else _paid + n
			_paid_t = 3.0)
	p.dealt.connect(func(a: float, head: bool, killed: bool, pos: Vector3, on_shield: bool) -> void:
		hit_t = 0.22 if not killed else 0.5
		hit_col = RED if killed else (ORG if head else W)
		Sfx.play("headshot" if head else "hit", -5.0 if head else -9.0)
		if nums.size() and nums[-1].t < 0.12 and nums[-1].pos.distance_to(pos) < 1.0:
			nums[-1].a += a
		else:
			nums.append({a = a, pos = pos + Vector3(randf_range(-0.15, 0.15), 0.25, 0), t = 0.0, c = ORG if head else (BLUE if on_shield else W)}))
	p.hurt.connect(func(a: float, src: Vector3, broke: bool) -> void:
		if a > 0.0: red = minf(1.0, red + 0.35 + a * 0.01)
		else: blue = 0.5
		if broke: blue = 0.9
		dirs.append({src = src, t = 1.0}))
	p.switched.connect(func(_i: int) -> void:
		_slot_t = 2.2)
	p.item_event.connect(func(k: String, ph: String) -> void:
		if ph == "got":
			toast = {drink = "+1 SHIELD POTION", medkit = "+1 MEDKIT", barrier = "+1 SHIELD WALL", grenade = "+1 GRENADE", ammo = "AMMO REFILLED", health = "+40 HEALTH"}[k]
			toast_t = 1.6)

func _layer(m: ShaderMaterial) -> ColorRect:
	var r := ColorRect.new()
	r.material = m
	r.show_behind_parent = true
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	return r

## Draws the scope once behind the loading screen.
func rehearse(on: bool) -> void:
	set_process(not on)
	_glass.visible = on

func announce(a: String, b: String, c: Color, t: float) -> void:
	big = a
	sub = b
	big_col = c
	big_t = t

## Short messages under the crosshair: jokes, streaks, level-ups.
func say(line: String, c: Color) -> void:
	says.push_front({s = line, t = 2.4, c = c})
	if says.size() > 3:
		says.pop_back()

func kill(line: String, c: Color) -> void:
	feed.push_front({s = line, t = 6.0, c = c})

func _process(delta: float) -> void:
	hit_t = maxf(0.0, hit_t - delta)
	big_t = maxf(0.0, big_t - delta)
	toast_t = maxf(0.0, toast_t - delta)
	_paid_t = maxf(0.0, _paid_t - delta)
	_slot_t = maxf(0.0, _slot_t - delta)
	red = maxf(0.0, red - delta * 1.4)
	blue = maxf(0.0, blue - delta * 2.0)
	_hp = lerpf(_hp, p.hp, minf(1.0, delta * 10.0))
	_sh = lerpf(_sh, p.shield, minf(1.0, delta * 10.0))
	for n in nums: n.t += delta
	nums = nums.filter(func(n: Dictionary) -> bool: return n.t < 0.9)
	for n in dirs: n.t -= delta * 0.9
	dirs = dirs.filter(func(n: Dictionary) -> bool: return n.t > 0.0)
	for n in feed: n.t -= delta
	for n in says: n.t -= delta
	says = says.filter(func(n: Dictionary) -> bool: return n.t > 0.0)
	feed = feed.filter(func(n: Dictionary) -> bool: return n.t > 0.0)
	_glass.visible = p.scoped
	if p.scoped:
		_lens.set_shader_parameter("aspect", size.x / size.y)
		_lens.set_shader_parameter("power", 8.0 if p.sight().id == "scope8" else 4.0)
		_lens.set_shader_parameter("eye", p.lens)
		_lens.set_shader_parameter("open", smoothstep(0.86, 1.0, p.ads_f))
		_lens.set_shader_parameter("px", 2.6 / get_viewport_rect().size.y / maxf(0.5, get_viewport().get_screen_transform().get_scale().y))
		var h := p.ray(p.eye(), p.eye() + p.aim() * 200.0, Actor.L_WORLD | 4)
		_range = p.eye().distance_to(h.position) if h else 0.0
	# your own heart gets loud when you are nearly out
	var hurt := clampf((45.0 - p.hp) / 45.0, 0.0, 1.0) if not p.dead and m.live else 0.0
	_beat -= delta
	if hurt > 0.0 and _beat <= 0.0:
		_beat = lerpf(1.05, 0.55, hurt)
		Sfx.play("heart", lerpf(-12.0, -2.0, hurt))
	queue_redraw()

func txt(f: Font, pos: Vector2, s: String, size: int, c: Color, al := 0, shadow := true) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if al == 1: pos.x -= w * 0.5
	elif al == 2: pos.x -= w
	if shadow:
		draw_string(f, pos + Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.65 * c.a))
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func _skew(r: Rect2, c: Color, k := 8.0) -> void:
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x + k, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), c)

func _edge(c: Color) -> void:
	var s := size
	var d := s.y * 0.32
	var z := Color(c, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x - d, d), Vector2(d, d)]), PackedColorArray([c, c, z, z]))
	draw_polygon(PackedVector2Array([Vector2(0, s.y), s, Vector2(s.x - d, s.y - d), Vector2(d, s.y - d)]), PackedColorArray([c, c, z, z]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(0, s.y), Vector2(d, s.y - d), Vector2(d, d)]), PackedColorArray([c, c, z, z]))
	draw_polygon(PackedVector2Array([Vector2(s.x, 0), s, Vector2(s.x - d, s.y - d), Vector2(s.x - d, d)]), PackedColorArray([c, c, z, z]))

func _draw() -> void:
	var s := size
	var c := s * 0.5
	var low := clampf((35.0 - p.hp) / 35.0, 0.0, 1.0) * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	if maxf(red, low) > 0.01 and not p.dead:
		_edge(Color(0.75, 0.03, 0.02, maxf(red * 0.55, low * 0.5)))
	if blue > 0.01:
		_edge(Color(0.1, 0.5, 1.0, blue * 0.35))
	if p.scoped:
		_scope(c, s)
	elif not p.dead and p.dancing < 0:
		_cross(c)
	_friends()
	_enemies()
	if p.dead and p.watching:
		txt(fb, Vector2(c.x, s.y - 60), "WATCHING " + p.watching.display, 26, Color(p.watching.tint, 0.95), 1)
	if hit_t > 0.0:
		var a := minf(1.0, hit_t * 6.0)
		var r0 := 7.0 + hit_t * 12.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * r0, c + d * (r0 + 8.0), Color(0, 0, 0, a * 0.6), 4.5, true)
			draw_line(c + d * r0, c + d * (r0 + 8.0), Color(hit_col, a), 2.4, true)
	for d in dirs:
		var v: Vector3 = d.src - p.global_position
		var an := angle_difference(p.yaw, atan2(-v.x, -v.z))
		draw_arc(c, 118.0, -PI / 2 - an - 0.24, -PI / 2 - an + 0.24, 14, Color(1, 0.22, 0.15, d.t * 0.85), 7.0, true)
	for n in nums:
		if not p.cam.is_position_behind(n.pos):
			var q := p.cam.unproject_position(n.pos) + Vector2(16, -n.t * 46.0)
			txt(fb, q, str(roundi(n.a)), 25 if n.c != ORG else 32, Color(n.c, clampf(2.6 - n.t * 3.0, 0, 1)))
	_top(s)
	if p.dancing >= 0:
		_vitals(s)
		_dances(s)
	elif not p.dead:
		_vitals(s)
		_ammo(s)
		_items(s)
		if p.busy():
			var tt: float = Actor.USE_TIME[p.use_kind]
			var f := 1.0 - p.use_t / tt
			var col := BLUE if p.use_kind == "drink" else GRN
			draw_arc(c + Vector2(0, 74), 24, 0, TAU, 40, Color(0, 0, 0, 0.5), 7.0, true)
			draw_arc(c + Vector2(0, 74), 24, -PI / 2, -PI / 2 + TAU * f, 40, col, 5.0, true)
			txt(fs, c + Vector2(0, 124), "DRINKING SHIELD" if p.use_kind == "drink" else "PATCHING UP", 18, col, 1)
		elif p.reload_t > 0.0:
			var f := 1.0 - p.reload_t / float(p.weapon().reload)
			draw_rect(Rect2(c + Vector2(-46, 46), Vector2(92, 5)), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(c + Vector2(-46, 46), Vector2(92 * f, 5)), ORG)
			txt(fs, c + Vector2(0, 70), "RELOADING", 16, W, 1)
	var y := 86.0
	for f in feed:
		txt(fs, Vector2(s.x - 26, y), f.s, 20, Color(f.c, minf(1.0, f.t)), 2)
		y += 25
	if toast_t > 0.0:
		txt(fb, c + Vector2(0, 160), toast, 22, Color(GRN, minf(1.0, toast_t * 3.0)), 1)
	y = c.y + 196
	for n in says:
		txt(fb, Vector2(c.x, y), n.s, 24, Color(n.c, minf(1.0, n.t * 2.0)), 1)
		y += 28
	if big_t > 0.0:
		var a := minf(1.0, big_t * 4.0)
		draw_rect(Rect2(0, c.y - 172, s.x, 104 if sub == "" else 126), Color(0, 0, 0, 0.36 * a))
		txt(fb, Vector2(c.x, c.y - 96), big, 74, Color(big_col, a), 1)
		if sub != "":
			txt(fs, Vector2(c.x, c.y - 62), sub, 25, Color(W, a), 1)

## Your friends' names, always visible so you can find each other.
func _friends() -> void:
	var cm := get_viewport().get_camera_3d()
	for f: Actor in p.mates:
		if f.dead or f.team != p.team or cm == null:
			continue
		var at := f.global_position + Vector3.UP * (1.95 + (f.big_head - 1.0) * 0.22) * f.size
		if cm.is_position_behind(at):
			continue
		var q := cm.unproject_position(at)
		txt(fb, Vector2(q.x, q.y - 8), f.display, 15, Color(f.tint, 0.95), 1)
		draw_rect(Rect2(q.x - 23, q.y - 5, 46, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(q.x - 22, q.y - 4, 44 * clampf(f.hp / f.max_hp, 0.0, 1.0), 3), GRN)

## Health bar and name over every enemy you can see.
func _enemies() -> void:
	if p.dead:
		return
	for f: Actor in p.foes:
		if f.dead or not p.in_sight.get(f, false):
			continue
		var at := f.global_position + Vector3.UP * (1.84 + (f.big_head - 1.0) * 0.22) * f.size
		var cm := get_viewport().get_camera_3d()
		if cm == null or cm.is_position_behind(at):
			continue
		var q := cm.unproject_position(at)
		var w := 64.0
		draw_rect(Rect2(q.x - w * 0.5 - 1, q.y - 9, w + 2, 8), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(q.x - w * 0.5, q.y - 8, w * clampf(f.hp / f.max_hp, 0.0, 1.0), 6), RED)
		if f.shield > 0.0:
			draw_rect(Rect2(q.x - w * 0.5, q.y - 13, w * minf(1.0, f.shield / 100.0), 3), BLUE)
		txt(fs, Vector2(q.x, q.y - 17), "DANCING WITH YOU" if f.dancing >= 0 and p.dancing >= 0 else f.display, 13, Color(W, 0.85), 1)

## The list of moves while you dance.
func _dances(s: Vector2) -> void:
	var y := s.y - 300.0
	txt(fb, Vector2(s.x - 40, y - 10), "DANCE", 30, Color("c77dff"), 2)
	for i in Fighter.DANCES.size():
		var on := i == p.dancing
		y += 26
		if on:
			_skew(Rect2(s.x - 220, y - 18, 190, 24), Color(0.78, 0.49, 1.0, 0.3), 5.0)
		txt(fs, Vector2(s.x - 66, y), Fighter.DANCES[i][1], 18, W if on else Color(0.7, 0.74, 0.8), 2)
		txt(fb, Vector2(s.x - 38, y), str(i + 1), 18, ORG, 2)
	txt(fs, Vector2(s.x - 40, y + 30), "MOVE OR SHOOT TO STOP", 14, Color(W, 0.6), 2)

func _cross(c: Vector2) -> void:
	var w := p.weapon()
	var W := RED if p.on_target else Color(0.95, 0.97, 1.0)
	var a := 1.0 - (p.ads_f if w.kind != "melee" else 0.0)
	if w.has("scope") or p.busy():
		draw_circle(c, 2.0, Color(W, 0.6 * a))
		return
	if a < 0.05:
		if p.sight().id == "holo":
			draw_arc(c, 21.0, 0, TAU, 48, Color(1.0, 0.15, 0.08, 0.22), 6.0, true)
			draw_arc(c, 21.0, 0, TAU, 48, Color(1.0, 0.25, 0.16, 0.9), 1.5, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * 21.0, c + d * 27.0, Color(1.0, 0.2, 0.12, 0.85), 2.0)
		draw_circle(c, 6.0, Color(1.0, 0.12, 0.06, 0.16))
		draw_circle(c, 3.6, Color(1.0, 0.12, 0.06, 0.35))
		draw_circle(c, 1.9, Color(1.0, 0.35, 0.25))
		return
	var px := tan(deg_to_rad(p.spread_deg())) / tan(deg_to_rad(p.cam.fov) * 0.5) * size.y * 0.5
	if w.kind == "melee":
		draw_arc(c, 9, 0, TAU, 24, Color(W, 0.8), 1.6, true)
		draw_circle(c, 1.6, W)
		return
	var gap := maxf(4.0, px)
	if w.pel > 1:
		draw_arc(c, gap, 0, TAU, 48, Color(0, 0, 0, 0.4 * a), 3.5, true)
		draw_arc(c, gap, 0, TAU, 48, Color(W, 0.9 * a), 1.7, true)
		draw_circle(c, 1.7, Color(W, a))
		return
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * gap, c + d * (gap + 9), Color(0, 0, 0, 0.5 * a), 4.0)
		draw_line(c + d * gap, c + d * (gap + 9), Color(W, a), 2.0)
	draw_circle(c, 1.5, Color(W, a))

## The glass itself is a shader; this adds the range and your breath.
func _scope(c: Vector2, s: Vector2) -> void:
	var r := s.y * 0.435
	if _range > 0.0:
		txt(fs, c + Vector2(r * 0.52, r * 0.44), "%d m" % roundi(_range), 17, Color(1.0, 0.35, 0.2, 0.85), 1, false)
	var y := c.y + r * 0.7
	if p.breath < 0.995:
		draw_rect(Rect2(c.x - 45, y, 90, 4), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(c.x - 45, y, 90 * maxf(0.0, p.breath), 4), W if p.breath > 0.0 else RED)
	else:
		txt(fs, Vector2(c.x, y + 4), "HOLD %s TO STEADY" % Game.key_label("sprint"), 14, Color(W, 0.55), 1)

func _top(s: Vector2) -> void:
	var x := s.x * 0.5
	var surv: bool = m.mode == Modes.SURVIVAL
	_skew(Rect2(x - 64, 14, 120, 50), Color(0.02, 0.03, 0.05, 0.78))
	_skew(Rect2(x - 176, 14, 104, 50), Color(BLUE.darkened(0.55), 0.82))
	_skew(Rect2(x + 64, 14, 104, 50), Color(RED.darkened(0.55), 0.82))
	if surv:
		txt(fb, Vector2(x, 50), str(m.points), 36, W, 1)
		txt(fs, Vector2(x, 62), "POINTS", 12, Color(W, 0.7), 1)
		txt(fb, Vector2(x - 86, 53), str(m.wave), 38, W, 2)
		txt(fs, Vector2(x - 160, 46), "WAVE", 19, BLUE)
		txt(fb, Vector2(x + 82, 53), str(m.alive() + m.to_spawn.size() if m.live else 0), 38, W)
		txt(fs, Vector2(x + 160, 46), "LEFT", 19, RED, 2)
	else:
		txt(fb, Vector2(x - 86, 53), str(m.score[0]), 42, W, 2)
		txt(fb, Vector2(x + 86, 53), str(m.score[1]), 42, W)
		txt(fs, Vector2(x - 160, 46), m.labels()[0], 21, BLUE)
		txt(fs, Vector2(x + 160, 46), m.labels()[1], 21 if m.labels()[1].length() < 5 else 14, RED, 2)
		var t := maxi(0, ceili(m.time_left))
		txt(fb, Vector2(x, 44), "%d:%02d" % [t / 60, t % 60], 32, RED if t <= 15 and m.live else W, 1)
		var gg: bool = m.mode == Modes.GUN_GAME
		var n: int = Modes.LADDER.size() if gg else m.rounds()
		txt(fs, Vector2(x, 60), "FIRST TO 10" if gg else "ROUND %d / %d" % [m.round_i, n], 14, Color(W, 0.75), 1)
		for i in n:
			var col := Color(1, 1, 1, 0.18)
			if gg:
				# upper half: you, lower half: the bot
				_skew(Rect2(x - 13 * n + i * 26, 72, 21, 4), BLUE if i < m.score[0] else col, 2.0)
				_skew(Rect2(x - 13 * n + i * 26, 78, 21, 4), RED if i < m.score[1] else col, 2.0)
				continue
			if i < m.history.size():
				col = BLUE if m.history[i] == 0 else (RED if m.history[i] == 1 else Color(0.8, 0.8, 0.8, 0.7))
			elif i == m.round_i - 1:
				col = Color(1, 1, 1, 0.75)
			_skew(Rect2(x - 13 * n + i * 26, 72, 21, 5), col, 2.0)
		if gg and m.score[0] < 9:
			txt(fs, Vector2(x, 104), "NEXT: " + Weapons.LIST[Weapons.index_of(Modes.LADDER[m.score[0] + 1])].name, 16, Color(W, 0.75), 1)
		elif m.rule.has("name"):
			txt(fb, Vector2(x, 104), m.rule.name, 20, Color("c77dff"), 1)
	txt(fs, Vector2(26, 34), m.subtitle(), 17, Color(W, 0.6))
	var by := 68.0 + MiniMap.PX
	for r: Array in m.board():
		_skew(Rect2(24, by - 17, 196, 23), Color(0.02, 0.03, 0.05, 0.6), 5.0)
		draw_rect(Rect2(28, by - 13, 4, 15), Color(r[2], 1.0 if r[3] else 0.3))
		txt(fb, Vector2(42, by), r[0], 17, Color(W, 1.0 if r[3] else 0.4))
		txt(fb, Vector2(212, by), str(r[1]), 17, Color(r[2], 1.0 if r[3] else 0.5), 2)
		by += 26
	if Game.cfg.fps:
		txt(fs, Vector2(s.x - 26, 34), "%d FPS" % Engine.get_frames_per_second(), 18, Color(GRN, 0.9), 2)
	if m.show_stats:
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var tr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var yy := by + 8.0
		for l in ["Map meshes: %d" % m.arena.mesh_total, "Drawn this frame (incl. shadows): %d" % ob, "Draw calls: %d" % dc, "Triangles: %dk" % (tr / 1000), "GPU: %.1f ms   Render scale: %d%%" % [m.gpu_ms, roundi(get_viewport().scaling_3d_scale * 100)], "Preset: %s" % Game.QUALITY_NAMES[Game.level()]]:
			txt(fs, Vector2(26, yy), l, 16, Color(W, 0.85))
			yy += 20

func _bar(at: Vector2, v: float, c: Color, w := 250.0, h := 16.0) -> void:
	_skew(Rect2(at, Vector2(w, h)), Color(0, 0, 0, 0.55), 6.0)
	if v > 0.5:
		_skew(Rect2(at + Vector2(1, 2), Vector2((w - 2) * minf(v, 100.0) / 100.0, h - 4)), c, 5.0)
	for i in [1, 2, 3]:
		draw_line(at + Vector2(w * i / 4.0 + 6, 0), at + Vector2(w * i / 4.0, h), Color(0, 0, 0, 0.5), 2.0)

func _vitals(s: Vector2) -> void:
	var b := Vector2(30, s.y - 84)
	_bar(b, _sh, BLUE)
	_bar(b + Vector2(-4, 24), _hp, GRN if p.hp > 35.0 else RED, 250, 24)
	if m.purses.has(p):
		var t := Purse.money_text(m.purses[p].money)
		txt(fb, b + Vector2(-2, -10), t, 24, GRN)
		if _paid_t > 0.0:
			txt(fb, b + Vector2(12 + fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, -10), "+%s" % Purse.money_text(_paid), 20, Color(ORG, minf(1.0, _paid_t)))
	txt(fb, b + Vector2(270, 14), str(ceili(p.shield)), 22, BLUE)
	txt(fb, b + Vector2(266, 46), str(ceili(p.hp)), 32, W)

func _ammo(s: Vector2) -> void:
	var w := p.weapon()
	var a: Dictionary = p.ammo[p.cur]
	var r := Vector2(s.x - 30, s.y - 38)
	if w.kind != "melee":
		var rs := "/ INF" if p.inf_ammo else "/ %d" % a.res
		var rw := fs.get_string_size(rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		txt(fs, r, rs, 26, Color(W, 0.7), 2)
		txt(fb, r - Vector2(rw + 10, 0), str(a.mag), 54, W if a.mag > w.mag * 0.25 else RED, 2)
	txt(fb, r - Vector2(0, 50), w.name, 22, (w.col as Color).lightened(0.35), 2)
	if Weapons.FITS[w.id].size() > 1:
		var sn: String = p.sight().name
		txt(fs, r - Vector2(0, 74), sn, 16, Color(W, 0.75), 2)
		txt(fb, r - Vector2(fs.get_string_size(sn, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 10, 74), Game.key_label("scope"), 16, ORG, 2)
	if _slot_t > 0.0:
		var al := minf(1.0, _slot_t * 2.0)
		for i in Weapons.LIST.size():
			var on := i == p.cur
			var y := s.y - 356.0 + i * 25.0
			var q: Dictionary = Weapons.LIST[i]
			if on and p.can_use(i):
				_skew(Rect2(s.x - 226, y - 18, 200, 24), Color(ORG, 0.28 * al), 5.0)
			if not p.can_use(i):
				continue
			var empty: bool = q.kind != "melee" and p.ammo[i].mag + p.ammo[i].res <= 0
			txt(fs, Vector2(s.x - 58, y), q.name, 17, Color(W if on else Color(0.7, 0.74, 0.8), al * (0.35 if empty else 1.0)), 2)
			txt(fb, Vector2(s.x - 30, y), str((i + 1) % 10), 17, Color(ORG, al), 2)

func _items(s: Vector2) -> void:
	txt(fs, Vector2(s.x * 0.5, s.y - 8), "%s  MAP     %s  DANCE     %s  SLIDE     %s  CHANGE SIGHT" % [Game.key_label("map"), Game.key_label("dance"), Game.key_label("slide"), Game.key_label("scope")], 13, Color(W, 0.55), 1)
	var x := s.x * 0.5 - 142
	var y := s.y - 74
	for it: Array in [["drink", "POTION", BLUE], ["medkit", "MEDKIT", RED], ["barrier", "WALL", Color("9a8cff")], ["grenade", "FRAG", Color("b4e34a")]]:
		var n: int = p.items[it[0]]
		var al := 1.0 if n > 0 else 0.35
		_skew(Rect2(x, y, 64, 52), Color(0.02, 0.03, 0.05, 0.62 * al), 6.0)
		_skew(Rect2(x, y + 49, 64, 3), Color(it[2], al), 1.0)
		_icon(it[0], Vector2(x + 24, y + 21), Color(it[2], al))
		txt(fb, Vector2(x + 58, y + 29), str(n), 24, Color(W, al), 2)
		txt(fs, Vector2(x + 34, y + 45), it[1], 12, Color(W, 0.65 * al), 1, false)
		txt(fb, Vector2(x + 36, y - 6), Game.key_label(it[0]), 16, Color(W, 0.85 * al), 1)
		x += 73

func _icon(k: String, c: Vector2, col: Color) -> void:
	match k:
		"drink":
			draw_rect(Rect2(c + Vector2(-3, -13), Vector2(6, 6)), Color(W, col.a))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -7), c + Vector2(3, -7), c + Vector2(8, 0), c + Vector2(8, 11), c + Vector2(-8, 11), c + Vector2(-8, 0)]), col)
		"medkit":
			draw_rect(Rect2(c + Vector2(-10, -8), Vector2(20, 18)), Color(W, col.a))
			draw_rect(Rect2(c + Vector2(-2, -5), Vector2(4, 12)), col)
			draw_rect(Rect2(c + Vector2(-6, -1), Vector2(12, 4)), col)
		"barrier":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -10), c + Vector2(0, -13), c + Vector2(9, -10), c + Vector2(9, 1), c + Vector2(0, 11), c + Vector2(-9, 1)]), col)
		"grenade":
			draw_circle(c + Vector2(0, 2), 9, col)
			draw_rect(Rect2(c + Vector2(-3, -12), Vector2(6, 6)), Color(W, col.a))
