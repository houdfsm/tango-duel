class_name MiniMap extends Control
## The map in the corner, turning with you, and the big one on M.
## Enemies show while you can see them, just after they fired, and while their boots make noise.
## Whoever walks silently stays off it.

const PX := 168.0
const VIEW := 46.0            # metres across the small map
var m: Node
var p: Player
var big := false
var _tex: Texture2D
var _fb: Font

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fb = Game.font_bold
	_tex = load("res://assets/ui/map%d.png" % Game.cfg.map)
	_fit()

func toggle() -> void:
	big = not big
	_fit()

func _fit() -> void:
	var s := get_viewport_rect().size
	size = Vector2.ONE * (s.y * 0.8 if big else PX)
	position = (s - size) * 0.5 if big else Vector2(26, 46)

func _process(_d: float) -> void:
	if big: _fit()
	queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	var me: Actor = p.watching if p.dead and p.watching and is_instance_valid(p.watching) else p
	var at := me.global_position
	var yaw := me.yaw
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04, 0.88 if big else 0.6))
	var k := size.x / (Arena.H * 2.0 + 3.0) if big else PX / VIEW
	var mid := size * 0.5
	var turn := 0.0 if big else yaw
	var o := Vector2.ZERO if big else Vector2(at.x, at.z)
	draw_set_transform_matrix(Transform2D(turn, mid) * Transform2D(0.0, -o * k))
	draw_texture_rect(_tex, Rect2(Vector2.ONE * -Arena.H * k, Vector2.ONE * Arena.H * 2.0 * k), false, Color(1.3, 1.3, 1.3, 0.95))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var to := func(v: Vector3) -> Vector2: return mid + ((Vector2(v.x, v.z) - o) * k).rotated(turn)
	var dot := 1.7 if big else 1.0
	for q: Pickup in m.arena.pickups:
		if q.ready_now:
			var c: Color = Pickup.COLORS[q.kind]
			draw_rect(Rect2((to.call(q.global_position) as Vector2) - Vector2.ONE * 2.0 * dot, Vector2.ONE * 4.0 * dot), Color(c, 0.85))
	var now := Time.get_ticks_msec() / 1000.0
	for f: Actor in p.foes:
		if f.dead or p.dead:
			continue
		var loud := f.noise()
		if loud > 0.0:       # steps: a ring that runs outwards
			var u := fposmod(now * 1.6, 1.0)
			draw_arc(to.call(f.global_position), (5.0 + u * 9.0) * dot, 0, TAU, 24, Color(Hud.RED, (1.0 - u) * 0.7 * loud), 1.4, true)
		var a := 1.0 if p.in_sight.get(f, false) else maxf(clampf(2.2 - (now - f.last_shot), 0.0, 1.0), f.noise())
		if a > 0.0:
			_mark(to.call(f.global_position), f.yaw, turn, Color(Hud.RED, a), 4.5 * dot)
	for f: Actor in p.mates:
		if not f.dead and f.team == p.team and f != me:
			_mark(to.call(f.global_position), f.yaw, turn, f.tint, 4.5 * dot)
			if big: draw_string(_fb, (to.call(f.global_position) as Vector2) + Vector2(10, 5), f.display, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, f.tint)
	if big or cam:
		_mark(to.call(at), yaw, turn, Color.WHITE, 6.0 * dot)
	if not big:
		var n := mid + Vector2(0, -1).rotated(turn) * 200.0
		n = n.clamp(Vector2(10, 14), size - Vector2(10, 6))
		draw_string(_fb, n + Vector2(-4, 3), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.65))
	else:
		draw_string(_fb, Vector2(14, 26), Arena.MAPS[Game.cfg.map].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.ACC)
		var x := 14.0
		for e: Array in [["medkit", "MEDKIT"], ["health", "HEALTH"], ["ammo", "AMMO"], ["barrier", "WALL"], ["grenade", "GRENADE"], ["stun", "PARALYZER"]]:
			draw_rect(Rect2(x, size.y - 20, 8, 8), Pickup.COLORS[e[0]])
			draw_string(_fb, Vector2(x + 12, size.y - 11), e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))
			x += 26 + _fb.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(Vector2.ONE * 0.5, size - Vector2.ONE), Color(1, 1, 1, 0.16), false, 1.0)
	for q: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		var d := Vector2(1.0 if q.x == 0.0 else -1.0, 1.0 if q.y == 0.0 else -1.0)
		draw_line(q + d, q + d + Vector2(d.x * 12.0, 0), Color(1, 1, 1, 0.8), 2.0)
		draw_line(q + d, q + d + Vector2(0, d.y * 12.0), Color(1, 1, 1, 0.8), 2.0)

## An arrow head: where somebody is and which way they look.
func _mark(at: Vector2, yaw: float, turn: float, c: Color, r: float) -> void:
	var a := turn - yaw
	var pts := PackedVector2Array()
	for q: Vector2 in [Vector2(0, -1.5), Vector2(0.95, 0.95), Vector2(0, 0.45), Vector2(-0.95, 0.95)]:
		pts.append(at + (q * r).rotated(a))
	draw_circle(at, r * 1.15, Color(0, 0, 0, 0.4 * c.a))
	draw_colored_polygon(pts, c)
