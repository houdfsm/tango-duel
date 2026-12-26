class_name Hud extends Control
## Everything on screen during a fight, drawn in one pass.

const W := Color(0.95, 0.97, 1.0)
const BLUE := Color("46c3ff")
const RED := Color("ff5a4f")
const ORG := Color("ff9a3c")
const GRN := Color("6be58f")
const CYAN := Color("00f4ff")
const CROSSHAIRS := ["CROSS", "PLUS", "RED DOT"]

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
var _sh := 0.0
var _hp_lag := 100.0          # the piece of the bar you just lost
var _warn := 0.0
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
			toast = {medkit = "+1 MEDKIT", barrier = "+1 WALL", grenade = "+1 GRENADE", stun = "+1 PARALYZER", ammo = "AMMO REFILLED", health = "+40 HEALTH"}[k]
			toast_t = 1.6)
	p.caught.connect(func(v: Actor) -> void:
		hit_t = 0.4
		hit_col = BLUE
		say("%s IS PARALYZED" % v.display, BLUE))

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
	_hp_lag = maxf(p.hp, move_toward(_hp_lag, p.hp, delta * (22.0 if red < 0.2 else 0.0)))
	_warn += delta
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
	_danger(c)
	_shocked(c)
	if p.dead and p.watching:
		txt(fb, Vector2(c.x, s.y - 60), "WATCHING " + p.watching.display, 26, Color(p.watching.tint, 0.95), 1)
		if m.watch_hint() != "": txt(fs, Vector2(c.x, s.y - 38), m.watch_hint(), 15, Color(W, 0.7), 1)
	if hit_t > 0.0:
		var a := minf(1.0, hit_t * 6.0)
		var r0 := 5.0 + hit_t * 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * r0, c + d * (r0 + 6.0), Color(0, 0, 0, a * 0.5), 3.2, true)
			draw_line(c + d * r0, c + d * (r0 + 6.0), Color(hit_col, a), 1.8, true)
	for d in dirs:
		var v: Vector3 = d.src - p.global_position
		var an := angle_difference(p.yaw, atan2(-v.x, -v.z))
		draw_arc(c, 118.0, -PI / 2 - an - 0.24, -PI / 2 - an + 0.24, 14, Color(1, 0.22, 0.15, d.t * 0.8), 4.0, true)
	for n in nums:
		if not p.cam.is_position_behind(n.pos):
			var q := p.cam.unproject_position(n.pos) + Vector2(16, -n.t * 46.0)
			txt(fb, q, str(roundi(n.a)), 20 if n.c != ORG else 25, Color(n.c, clampf(2.6 - n.t * 3.0, 0, 1)))
	_top(s)
	_shop_hint(s, c)
	if p.dancing >= 0:
		_vitals(s)
		_dances(s)
	elif not p.dead:
		_vitals(s)
		_ammo(s)
		_items(s)
		_status(c)
	var y := 86.0
	for f in feed:
		var fw := fs.get_string_size(f.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_fade(Rect2(s.x - 36 - fw - 60, y - 17, fw + 70, 23), Color(0.02, 0.03, 0.04, 0.6 * minf(1.0, f.t)), false)
		txt(fs, Vector2(s.x - 36, y), f.s, 17, Color(f.c.lightened(0.25), minf(1.0, f.t)), 2, false)
		y += 26
	if toast_t > 0.0:
		txt(fb, c + Vector2(0, 160), toast, 22, Color(GRN, minf(1.0, toast_t * 3.0)), 1)
	y = c.y + 196
	for n in says:
		txt(fb, Vector2(c.x, y), n.s, 24, Color(n.c, minf(1.0, n.t * 2.0)), 1)
		y += 28
	if big_t > 0.0:
		var a := minf(1.0, big_t * 4.0)
		var bh := 104.0 if sub == "" else 126.0
		_fade(Rect2(0, c.y - 172, c.x, bh), Color(0, 0, 0, 0.55 * a), false)
		_fade(Rect2(c.x, c.y - 172, c.x, bh), Color(0, 0, 0, 0.55 * a), true)
		txt(fb, Vector2(c.x, c.y - 96), big, 74, Color(big_col, a), 1)
		if sub != "":
			txt(fs, Vector2(c.x, c.y - 62), sub, 25, Color(W, a), 1)
	if Input.is_action_pressed("score"): _scores(c)

## The shop is only put away, not gone: this says how long it stays open and which key brings it back.
func _shop_hint(s: Vector2, c: Vector2) -> void:
	if m.shop_left <= 0.0 or p.dead or m.over or not m.purses.has(p):
		return
	var t := str(ceili(m.shop_left))
	if not m.buying:
		var at := Vector2(62, s.y - 104)
		txt(fb, at, Game.key_label("shop"), 16, ORG)
		txt(fs, at + Vector2(fb.get_string_size(Game.key_label("shop"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 8, 0), "SHOP   %s s" % t, 16, Color(W, 0.85))
		return
	var y := c.y + 92.0
	_fade(Rect2(c.x - 300, y - 40, 300, 92), Color(0.01, 0.015, 0.02, 0.72), false)
	_fade(Rect2(c.x, y - 40, 300, 92), Color(0.01, 0.015, 0.02, 0.72), true)
	txt(fb, Vector2(c.x, y - 8), "BUYING TIME   " + t, 30, RED if m.shop_left <= 5.0 else W, 1)
	var line := "%s   OPEN THE SHOP" % Game.key_label("shop")
	if not m.is_ready: line += "          %s   READY" % Game.key_label("jump")
	txt(fb, Vector2(c.x, y + 18), line, 18, ORG, 1)
	if m.is_ready or m.ready_note != "":
		txt(fs, Vector2(c.x, y + 40), ("YOU ARE READY" if m.is_ready else "") + ("   " if m.is_ready and m.ready_note != "" else "") + m.ready_note, 16, GRN if m.is_ready else Color(W, 0.7), 1)

## Your friends' names at any distance, also through the scope, with how far away they are.
func _friends() -> void:
	var cm := get_viewport().get_camera_3d()
	for f: Actor in p.mates:
		if f.dead or f.team != p.team or cm == null:
			continue
		var at := f.get_global_transform_interpolated().origin + Vector3.UP * (2.05 + (f.big_head - 1.0) * 0.22) * f.size
		if cm.is_position_behind(at):
			continue
		var q := cm.unproject_position(at)
		if not Rect2(Vector2.ZERO, size).grow(40.0).has_point(q):
			continue
		var far := cm.global_position.distance_to(at)
		var a := 0.95 if far > 6.0 else 0.6
		draw_colored_polygon(PackedVector2Array([q + Vector2(-5, -8), q + Vector2(5, -8), q + Vector2(0, -1)]), Color(f.tint, a))
		txt(fb, Vector2(q.x, q.y - 13), f.display, 14, Color(f.tint.lightened(0.3), a), 1)
		if far > 15.0:
			txt(fs, Vector2(q.x, q.y - 28), "%d m" % roundi(far), 11, Color(W, 0.6), 1)

## A live grenade close by: where it lies, so you can run the other way.
func _danger(c: Vector2) -> void:
	if p.dead: return
	for g: Node3D in get_tree().get_nodes_in_group("frag"):
		var v := g.global_position - p.global_position
		if v.length() > 7.5: continue
		var an := angle_difference(p.yaw, atan2(-v.x, -v.z))
		var q := c + Vector2.from_angle(-PI / 2 - an) * 92.0
		var hot := 0.6 + 0.4 * sin(_warn * 22.0)
		draw_circle(q, 15.0, Color(0.05, 0.01, 0.01, 0.6))
		draw_arc(q, 15.0, 0, TAU, 28, Color(1.0, 0.3, 0.15, hot), 2.0, true)
		_pic("gear_stun" if g.kind == "stun" else "gear_frag", Rect2(q - Vector2(10, 10), Vector2(20, 20)), Color(1.0, 0.85, 0.75, 1.0))

## You are paralyzed: how much longer, and what you can still do.
func _shocked(c: Vector2) -> void:
	if p.stun_t <= 0.0 or p.dead:
		return
	_edge(Color(0.15, 0.6, 1.0, 0.34 + 0.12 * sin(_warn * 37.0) * sin(_warn * 11.0)))
	# in one row, so it leaves room for the messages below
	var at := c + Vector2(-84, 104)
	_ring(at, p.stun_t / Actor.STUN, BLUE)
	txt(fb, at + Vector2(0, 8), str(ceili(p.stun_t)), 24, W, 1)
	txt(fb, at + Vector2(34, 2), "PARALYZED", 26, BLUE)
	txt(fs, at + Vector2(35, 20), "YOU CAN ONLY LOOK AROUND", 14, Color(W, 0.8))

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

## The crosshairs to choose from in the settings, which draw them with this as well.
static func crosshair(on: CanvasItem, c: Vector2, kind: int, a := 1.0) -> void:
	if kind == 2:
		on.draw_circle(c, 3.3, Color(0, 0, 0, 0.3 * a), true, -1.0, true)
		on.draw_circle(c, 2.4, Color(1.0, 0.08, 0.06, a), true, -1.0, true)
		return
	var bars: Array = [Rect2(-5, -1.5, 10, 3), Rect2(-1.5, -5, 3, 10)]
	if kind == 0:
		bars = [Rect2(3.6, -1.6, 7.2, 3.2), Rect2(-10.8, -1.6, 7.2, 3.2), Rect2(-1.6, 3.6, 3.2, 7.2), Rect2(-1.6, -10.8, 3.2, 7.2)]
	for q: Rect2 in bars: on.draw_rect(Rect2(q.position + c, q.size).grow(0.7), Color(0, 0, 0, 0.28 * a))
	for q: Rect2 in bars: on.draw_rect(Rect2(q.position + c, q.size), Color(CYAN if kind == 0 else Color.WHITE, a))

## Your crosshair, or the sight of the weapon while you aim. A shotgun also shows how far its pellets spread.
func _cross(c: Vector2) -> void:
	var w := p.weapon()
	var a := 1.0 - (p.ads_f if w.kind != "melee" else 0.0)
	if a < 0.05:
		if p.busy() or p.reload_t > 0.0 or w.has("scope") or p.sight().id == "iron":
			return
		if p.sight().id == "holo":
			draw_arc(c, 17.0, 0, TAU, 48, Color(1.0, 0.15, 0.08, 0.2), 4.5, true)
			draw_arc(c, 17.0, 0, TAU, 48, Color(1.0, 0.25, 0.16, 0.9), 1.3, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * 17.0, c + d * 22.0, Color(1.0, 0.2, 0.12, 0.85), 1.6)
		draw_circle(c, 4.6, Color(1.0, 0.12, 0.06, 0.16))
		draw_circle(c, 2.8, Color(1.0, 0.12, 0.06, 0.35))
		draw_circle(c, 1.5, Color(1.0, 0.35, 0.25))
		return
	if p.busy() or p.reload_t > 0.0 or p.stun_t > 0.0: a *= 0.45
	if w.pel > 1:
		var wide := maxf(14.0, tan(deg_to_rad(p.spread_deg())) / tan(deg_to_rad(p.cam.fov) * 0.5) * size.y * 0.5 * 0.85)
		for i in 4:
			var m0 := PI / 4 + i * PI / 2
			draw_arc(c, wide, m0 - 0.42, m0 + 0.42, 10, Color(0, 0, 0, 0.35 * a), 3.0, true)
			draw_arc(c, wide, m0 - 0.42, m0 + 0.42, 10, Color(W, 0.7 * a), 1.3, true)
	crosshair(self, c, int(Game.cfg.cross), a)

## Under the crosshair: the reload, the medkit, and a word when the bullets run out.
func _status(c: Vector2) -> void:
	var w := p.weapon()
	var at := c + Vector2(0, 58)
	if p.busy():
		var f: float = 1.0 - p.use_t / Actor.USE_TIME[p.use_kind]
		_ring(at, f, GRN)
		_pic("gear_medkit", Rect2(at - Vector2(13, 13), Vector2(26, 26)), W)
		txt(fb, at + Vector2(0, 42), "HEALING", 15, GRN, 1)
		return
	if w.kind == "melee" or p.stuck():
		return
	var a: Dictionary = p.ammo[p.cur]
	if p.reload_t > 0.0:
		var f := 1.0 - p.reload_t / float(w.reload)
		_ring(at, f, W)
		_magazine(at, f)
		txt(fb, at + Vector2(0, 42), "RELOADING", 15, W, 1)
		return
	var blink := 0.65 + 0.35 * sin(_warn * 9.0)
	var key := Game.key_label("reload")
	if a.mag <= 0 and a.res <= 0:
		txt(fb, at, "NO AMMO", 20, Color(RED, blink), 1)
		txt(fs, at + Vector2(0, 18), "SWITCH WEAPON", 14, Color(W, 0.8), 1)
	elif a.mag <= ceili(w.mag * 0.25) and w.mag > 1:
		txt(fb, at, "LOW AMMO", 18, Color(ORG, blink), 1)
		if a.res > 0: txt(fs, at + Vector2(0, 18), "%s   RELOAD" % key, 14, Color(W, 0.8), 1)
	elif a.mag <= 0:
		txt(fb, at, "RELOAD", 18, Color(ORG, blink), 1)

func _ring(at: Vector2, f: float, c: Color) -> void:
	draw_circle(at, 25.0, Color(0.02, 0.03, 0.04, 0.45))
	draw_arc(at, 22.0, 0, TAU, 48, Color(1, 1, 1, 0.16), 3.0, true)
	draw_arc(at, 22.0, -PI / 2, -PI / 2 + TAU * clampf(f, 0.001, 1.0), 48, c, 3.0, true)

## A small magazine that drops out, comes back and fills up with the reload.
func _magazine(at: Vector2, f: float) -> void:
	var out := smoothstep(0.08, 0.3, f) * (1.0 - smoothstep(0.36, 0.58, f))
	var o := at + Vector2(0, 14.0 * out)
	var al := 1.0 - out * 0.75
	var body := PackedVector2Array([Vector2(-5, -10), Vector2(5, -10), Vector2(5.5, 0), Vector2(8, 10), Vector2(-2, 11), Vector2(-4.5, 0)])
	var pts := PackedVector2Array()
	for q in body: pts.append(o + q)
	draw_colored_polygon(pts, Color(W, 0.22 * al))
	pts.append(pts[0])
	draw_polyline(pts, Color(W, 0.95 * al), 1.4, true)
	var n := 5 if f < 0.2 else int(clampf((f - 0.4) / 0.4, 0.0, 1.0) * 5.0)
	for i in n:
		draw_line(o + Vector2(-2.4 + i * 0.35, 7.0 - i * 3.4), o + Vector2(3.6 - (4 - i) * 0.1, 6.6 - i * 3.4), Color(ORG, al), 1.6)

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
		txt(fs, Vector2(c.x, y + 4), "HOLD %s TO STEADY" % Game.key_label("walk"), 14, Color(W, 0.55), 1)

func _top(s: Vector2) -> void:
	var x := s.x * 0.5
	var surv: bool = m.mode == Modes.SURVIVAL
	_fade(Rect2(x - 210, 12, 210, 46), Color(0.02, 0.03, 0.045, 0.72), false)
	_fade(Rect2(x, 12, 210, 46), Color(0.02, 0.03, 0.045, 0.72), true)
	draw_rect(Rect2(x - 112, 56, 56, 2), BLUE)
	draw_rect(Rect2(x + 56, 56, 56, 2), RED)
	if surv:
		txt(fb, Vector2(x, 40), str(m.points), 27, W, 1)
		txt(fs, Vector2(x, 54), "POINTS", 11, Color(W, 0.6), 1)
		txt(fb, Vector2(x - 84, 48), str(m.wave), 31, W, 1)
		txt(fs, Vector2(x - 122, 45), "WAVE", 15, BLUE, 2)
		txt(fb, Vector2(x + 84, 48), str(m.alive() + m.to_spawn.size() if m.live else 0), 31, W, 1)
		txt(fs, Vector2(x + 122, 45), "LEFT", 15, RED)
	else:
		txt(fb, Vector2(x - 84, 48), str(m.score[0]), 31, W, 1)
		txt(fb, Vector2(x + 84, 48), str(m.score[1]), 31, W, 1)
		if m.mode == Modes.SQUAD:
			_faces(x)
		else:
			txt(fs, Vector2(x - 122, 45), m.labels()[0], 15, BLUE, 2)
			txt(fs, Vector2(x + 122, 45), m.labels()[1], 15, RED)
		var t := maxi(0, ceili(m.time_left))
		txt(fb, Vector2(x, 40), "%d:%02d" % [t / 60, t % 60], 25, RED if t <= 15 and m.live else W, 1)
		var gg: bool = m.mode == Modes.GUN_GAME
		var n: int = Modes.LADDER.size() if gg else m.rounds()
		txt(fs, Vector2(x, 54), "FIRST TO 10" if gg else ("FIRST TO %d" % Modes.FIRST_TO if m.mode == Modes.SQUAD else "ROUND %d / %d" % [m.round_i, n]), 11, Color(W, 0.6), 1)
		for i in n:
			var col := Color(1, 1, 1, 0.18)
			if gg:
				# upper half: you, lower half: the bot
				draw_rect(Rect2(x - 9 * n + i * 18, 65, 15, 2.5), BLUE if i < m.score[0] else col)
				draw_rect(Rect2(x - 9 * n + i * 18, 70, 15, 2.5), RED if i < m.score[1] else col)
				continue
			if i < m.history.size():
				col = BLUE if m.history[i] == 0 else (RED if m.history[i] == 1 else Color(0.8, 0.8, 0.8, 0.7))
			elif i == m.round_i - 1:
				col = Color(1, 1, 1, 0.75)
			draw_rect(Rect2(x - 9 * n + i * 18, 65, 15, 3), col)
		if gg and m.score[0] < 9:
			txt(fs, Vector2(x, 92), "NEXT: " + Weapons.LIST[Weapons.index_of(Modes.LADDER[m.score[0] + 1])].name, 16, Color(W, 0.75), 1)
		elif m.rule.has("name"):
			txt(fb, Vector2(x, 92), m.rule.name, 20, Color("c77dff"), 1)
	txt(fs, Vector2(26, 34), m.subtitle(), 17, Color(W, 0.6))
	var by := 68.0 + MiniMap.PX
	for r: Array in m.board():
		_fade(Rect2(24, by - 17, 196, 23), Color(0.02, 0.03, 0.05, 0.7), true)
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

## 4 vs 4: everybody's face beside the score, so you always know who is left. Your own team also shows its health.
func _faces(x: float) -> void:
	for side in 2:
		var c := RED if side else BLUE
		var i := 0
		for a: Actor in m.squad(1 - p.team if side else p.team):
			var q := Rect2(x + 124 + i * 41 if side else x - 160 - i * 41, 14, 37, 37)
			draw_rect(q, Color(0.02, 0.03, 0.045, 0.72))
			_pic("face_" + a.get_meta("look"), q, Color(1, 1, 1, 1.0) if not a.dead else Color(0.6, 0.6, 0.65, 0.35))
			if a.dead:
				draw_line(q.position + Vector2(8, 8), q.end - Vector2(8, 8), Color(RED, 0.9), 2.5, true)
				draw_line(q.position + Vector2(29, 8), q.position + Vector2(8, 29), Color(RED, 0.9), 2.5, true)
			else:
				draw_rect(Rect2(q.position.x, q.end.y - 3, q.size.x * (1.0 if side else clampf(a.hp / a.max_hp, 0.0, 1.0)), 3), c)
			if a == p: draw_rect(q, Color(1, 1, 1, 0.85), false, 1.5)
			i += 1
		txt(fs, Vector2(x + 124 if side else x - 123, 66), m.labels()[side], 14, c, 0 if side else 2)

## The scoreboard, as long as its key is held.
func _scores(c: Vector2) -> void:
	var rows: Array = m.table()
	var squad: bool = m.mode == Modes.SQUAD
	var h := 58.0 + rows.size() * 34.0 + (72.0 if squad else 0.0)
	var o := c - Vector2(310, h * 0.5)
	draw_rect(Rect2(o, Vector2(620, h)), Color(0.02, 0.03, 0.045, 0.9))
	draw_rect(Rect2(o, Vector2(620, h)), Color(1, 1, 1, 0.12), false, 1.0)
	txt(fb, o + Vector2(20, 33), m.subtitle(), 20, ORG)
	for k in 3:
		txt(fs, o + Vector2(400 + k * 90, 32), ["KILLS", "DEATHS", "DAMAGE"][k], 14, Color(W, 0.6), 1)
	var y := o.y + 46.0
	var team := -1
	for r: Array in rows:
		var a: Actor = r[0]
		if squad and a.team != team:
			team = a.team
			var mine := team == p.team
			var col := BLUE if mine else RED
			draw_rect(Rect2(o.x + 10, y + 4, 600, 28), Color(col, 0.16))
			txt(fb, Vector2(o.x + 22, y + 25), Fighter.TEAMS[team], 19, col)
			txt(fb, Vector2(o.x + 598, y + 26), str(m.score[0 if mine else 1]), 22, col, 2)
			y += 36.0
		var al := 1.0 if not a.dead else 0.45
		if a == p: draw_rect(Rect2(o.x + 10, y, 600, 32), Color(1, 1, 1, 0.09))
		if a.has_meta("look") and Fighter.cast().has(a.get_meta("look")):
			_pic("face_" + a.get_meta("look"), Rect2(o.x + 20, y, 31, 31), Color(1, 1, 1, al))
		else:
			draw_rect(Rect2(o.x + 33, y + 8, 5, 16), Color(r[1], al))
		txt(fb, Vector2(o.x + 62, y + 23), r[2], 19, Color(W if a == p else (r[1] as Color).lightened(0.35), al))
		for k in 3:
			txt(fb, Vector2(o.x + 400 + k * 90, y + 23), str(r[3 + k]), 19, Color(W, al), 1)
		y += 34.0

## A panel that melts into the picture on one side. `right`: solid on the left, gone on the right.
func _fade(q: Rect2, c: Color, right := true) -> void:
	var z := Color(c, 0.0)
	var a := c if right else z
	var b := z if right else c
	draw_polygon(PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]), PackedColorArray([a, b, b, a]))

static var _pics := {}
static func release() -> void:
	_pics.clear()

func _pic(n: String, q: Rect2, c: Color) -> void:
	c.a = clampf(c.a, 0.0, 1.0)
	if not _pics.has(n):
		_pics[n] = load("res://assets/ui/%s.png" % n)
	var t: Texture2D = _pics[n]
	var k := minf(q.size.x / t.get_width(), q.size.y / t.get_height())
	var z := t.get_size() * k
	draw_texture_rect(t, Rect2(q.position + (q.size - z) * 0.5, z), false, c)

## Bottom left: four armour plates over one clean health bar, each with its number at the end.
func _vitals(s: Vector2) -> void:
	var b := Vector2(62, s.y - 44)
	var wide := 220.0
	_fade(Rect2(0, b.y - 50, 400, 94), Color(0.01, 0.015, 0.02, 0.66))
	draw_rect(Rect2(26, b.y - 32, 2, 46), Color(W, 0.55))
	var hurt := p.hp <= 30.0
	var hc := RED if hurt else (Color("ffd08a") if p.hp <= 55.0 else W)
	var sc := Color("6fbfff") if p.shield > 0.5 else Color(1, 1, 1, 0.3)
	_pic("gear_plate", Rect2(34, b.y - 32, 20, 20), Color(sc, 1.0 if p.shield > 0.5 else 0.45))
	var x0 := Vector2(44, b.y + 3)
	draw_rect(Rect2(x0.x - 7, x0.y - 2.5, 14, 5), hc)
	draw_rect(Rect2(x0.x - 2.5, x0.y - 7, 5, 14), hc)
	for i in 4:        # plates of 25
		var w := (wide - 12.0) / 4.0
		var x := b.x + i * (w + 4.0)
		var f := clampf((_sh - i * 25.0) / 25.0, 0.0, 1.0)
		draw_rect(Rect2(x, b.y - 26, w, 8), Color(1, 1, 1, 0.12))
		if f > 0.01:
			draw_rect(Rect2(x, b.y - 26, w * f, 8), Color("58b2ff"))
			draw_rect(Rect2(x, b.y - 26, w * f, 2), Color(1, 1, 1, 0.5))
	draw_rect(Rect2(b.x, b.y - 5, wide, 16), Color(1, 1, 1, 0.12))
	var k := wide / p.max_hp
	var now := clampf(_hp, 0.0, p.max_hp) * k
	draw_rect(Rect2(b.x, b.y - 5, clampf(_hp_lag, 0.0, p.max_hp) * k, 16), Color(0.8, 0.12, 0.08, 0.85))
	draw_rect(Rect2(b.x, b.y - 5, now, 16), hc)
	draw_rect(Rect2(b.x, b.y + 7, now, 4), Color(0, 0, 0, 0.16))
	for i in range(1, 4):
		draw_rect(Rect2(b.x + wide * i * 0.25 - 0.5, b.y - 5, 1, 16), Color(0, 0, 0, 0.35))
	txt(fb, Vector2(b.x + wide + 12, b.y + 12), str(ceili(p.hp)), 27, hc)
	txt(fb, Vector2(b.x + wide + 12, b.y - 16), str(ceili(p.shield)), 16, sc)
	if m.purses.has(p):
		var t := Purse.money_text(m.purses[p].money)
		txt(fb, b + Vector2(0, -36), t, 18, Color("9fdcae"))
		if _paid_t > 0.0:
			txt(fb, b + Vector2(12 + fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, -36), "+%s" % Purse.money_text(_paid), 16, Color(ORG, minf(1.0, _paid_t)))

## Bottom right: the weapon, its rounds, and how many are left.
func _ammo(s: Vector2) -> void:
	var w := p.weapon()
	var a: Dictionary = p.ammo[p.cur]
	var r := Vector2(s.x - 38, s.y - 40)
	_fade(Rect2(s.x - 540, r.y - 58, 540, 92), Color(0.01, 0.015, 0.02, 0.62), false)
	draw_rect(Rect2(r.x + 10, r.y - 39, 2, 50), Color(W, 0.55))
	var name_y := r.y - 28.0
	if w.kind != "melee":
		var few: bool = a.mag <= ceili(w.mag * 0.25)
		var endless: bool = p.inf_ammo or w.has("endless")
		var rs := "" if endless else str(a.res)
		var rw := 24.0 if endless else fs.get_string_size(rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		if endless: _forever(r + Vector2(-11, -8), Color(W, 0.75))
		else: txt(fs, r, rs, 22, Color(RED if a.res <= 0 else W, 0.75), 2)
		draw_line(r + Vector2(-rw - 9, -20), r + Vector2(-rw - 15, 2), Color(W, 0.4), 1.5, true)
		txt(fb, r - Vector2(rw + 23, -1), str(a.mag), 44, RED if a.mag <= 0 else (ORG if few else W), 2)
		# one tick for every round in the magazine
		var n: int = w.mag
		var step := minf(5.0, 170.0 / n)
		var fill: float = a.mag
		if p.reload_t > 0.0:
			fill = lerpf(a.mag, n, clampf((1.0 - p.reload_t / float(w.reload) - 0.36) / 0.45, 0.0, 1.0))
		for i in n:
			draw_rect(Rect2(r.x - (n - i) * step, r.y + 8, step * 0.55, 7), Color(ORG if few and p.reload_t <= 0.0 else W, 0.9) if i < fill else Color(1, 1, 1, 0.16))
	else:
		txt(fs, r + Vector2(0, -8), "%s  QUICK" % Game.key_label("fire"), 14, Color(W, 0.75), 2)
		txt(fs, r + Vector2(0, 10), "%s  HEAVY" % Game.key_label("ads"), 14, Color(ORG, 0.9), 2)
	var line: String = w.name
	if Weapons.FITS[w.id].size() > 1: line += "   /   " + p.sight().name
	txt(fs, Vector2(r.x, name_y - 14), line, 14, Color(W, 0.7), 2)
	if _slot_t > 0.0:
		var al := minf(1.0, _slot_t * 2.0)
		var list := p.slots()
		for k in list.size():
			var i: int = list[k]
			var on := i == p.cur
			var y := r.y - 76.0 - (list.size() - 1 - k) * 25.0
			var q: Dictionary = Weapons.LIST[i]
			var empty: bool = q.kind != "melee" and p.ammo[i].mag + p.ammo[i].res <= 0
			if on: _fade(Rect2(s.x - 250, y - 17, 212, 23), Color(ORG, 0.32 * al), false)
			txt(fs, Vector2(s.x - 62, y), q.name, 15, Color(W if on else Color(0.72, 0.76, 0.82), al * (0.35 if empty else 1.0)), 2)
			if k < 10: txt(fb, Vector2(s.x - 42, y), str((k + 1) % 10), 15, Color(ORG, al), 2)

func _forever(at: Vector2, c: Color) -> void:
	for x: float in [-5.0, 5.0]: draw_arc(at + Vector2(x, 0), 5.0, 0, TAU, 20, c, 1.8, true)

## Medkit, walls and both kinds of grenades sit beside the weapon.
func _items(s: Vector2) -> void:
	var x := s.x - 446.0
	var y := s.y - 82.0
	for it: Array in [["medkit", "gear_medkit"], ["barrier", "gear_wall"], ["grenade", "gear_frag"], ["stun", "gear_stun"]]:
		var n: int = p.items[it[0]]
		var al := 1.0 if n > 0 else 0.3
		_pic(it[1], Rect2(x, y, 42, 36), Color(1, 1, 1, al))
		txt(fb, Vector2(x + 47, y + 34), str(n), 17, Color(W, al), 1)
		txt(fs, Vector2(x + 21, y + 53), Game.key_label(it[0]), 12, Color(W, 0.6 * al), 1)
		x += 62
