class_name Robot extends Node3D
## Combat android: code-built armour, analytic two-bone IK for arms and legs, breaks apart on death.

const UA := 0.29
const FA := 0.29
const TH := 0.43
const SH := 0.43

var actor: Actor
var parts := {}
var wpn := {}
var wpn_i := -1
var phase := 0.0
var kick := 0.0
var swing := 0.0
var bottle: MeshInstance3D
var on_screen := true
var _lean := Vector2.ZERO
var _debris: Array[RigidBody3D] = []
var _speed := 0.0
var _drop := 0.0

func _init(a: Actor, col: Color) -> void:
	actor = a
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	var ar := Mats.flat(Color(0.33, 0.35, 0.38), 0.75, 0.4, 0.25)
	var dk := Mats.flat(Color(0.05, 0.055, 0.065), 0.5, 0.5, 0.3)
	var st := Mats.flat(Color(0.5, 0.51, 0.53), 1.0, 0.25, 0.05)
	var ac := Mats.flat(col.darkened(0.15), 0.35, 0.4, 0.2)
	var gl := Mats.glow(col.lightened(0.1), 6.0)
	var at := func(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> Transform3D: return MeshKit.at(x, y, z, rx, ry, rz)
	var k := MeshKit.new()
	# pelvis
	k.box(dk, Vector3(0.27, 0.13, 0.19), at.call(0, 0, 0), 0.035).box(ar, Vector3(0.12, 0.15, 0.215), at.call(0, -0.02, 0), 0.025)
	for s in [-1, 1]:
		k.box(ar, Vector3(0.05, 0.14, 0.17), at.call(0.15 * s, -0.02, 0, 0, 0, 0.18 * s), 0.018)
		k.box(dk, Vector3(0.07, 0.08, 0.05), at.call(0.08 * s, 0.03, -0.11), 0.012)
	_add("pelvis", k)
	# chest
	k = MeshKit.new()
	k.ball(dk, Vector3(0.15, 0.16, 0.115), at.call(0, 0.07, 0.0), 18, 10)
	k.box(ar, Vector3(0.13, 0.12, 0.05), at.call(0, 0.09, -0.1, 0.1), 0.02)
	for i in 3:
		k.box(st, Vector3(0.27 - i * 0.012, 0.02, 0.2), at.call(0, 0.03 + i * 0.038, 0), 0.007)
	k.box(ar, Vector3(0.36, 0.22, 0.23), at.call(0, 0.28, 0.0), 0.06)
	k.box(ac, Vector3(0.15, 0.16, 0.06), at.call(0.088, 0.29, -0.108, -0.12, -0.12), 0.024)
	k.box(ac, Vector3(0.15, 0.16, 0.06), at.call(-0.088, 0.29, -0.108, -0.12, 0.12), 0.024)
	k.box(gl, Vector3(0.018, 0.1, 0.012), at.call(0, 0.28, -0.128), 0.002)
	k.box(dk, Vector3(0.24, 0.26, 0.1), at.call(0, 0.28, 0.145), 0.03)
	for s in [-1, 1]:
		k.lathe(st, [Vector2(0, -0.1), Vector2(0.03, -0.1), Vector2(0.034, -0.08), Vector2(0.034, 0.09), Vector2(0.024, 0.1), Vector2(0, 0.1)], at.call(0.065 * s, 0.28, 0.205, PI / 2), 14)
		k.box(gl, Vector3(0.012, 0.09, 0.004), at.call(0.065 * s, 0.28, 0.24), 0.0)
	k.lathe(dk, [Vector2(0.055, -0.06), Vector2(0.05, 0.06)], at.call(0, 0.42, 0, PI / 2), 14)
	k.box(ar, Vector3(0.2, 0.04, 0.16), at.call(0, 0.395, 0.01), 0.016)
	_add("chest", k)
	# head
	k = MeshKit.new()
	k.ball(ar, Vector3(0.1, 0.125, 0.12), at.call(0, 0.03, 0.005), 22, 14)
	k.box(ar, Vector3(0.13, 0.09, 0.1), at.call(0, -0.055, -0.045, 0.2), 0.028)
	k.box(Mats.flat(Color(0.01, 0.01, 0.015), 0.2, 0.08), Vector3(0.168, 0.062, 0.07), at.call(0, 0.03, -0.085), 0.02)
	k.box(gl, Vector3(0.13, 0.014, 0.01), at.call(0, 0.032, -0.119), 0.003)
	k.box(ac, Vector3(0.045, 0.03, 0.2), at.call(0, 0.142, 0.01, 0.05), 0.012)
	for s in [-1, 1]:
		k.lathe(dk, [Vector2(0, -0.016), Vector2(0.034, -0.016), Vector2(0.038, 0), Vector2(0.03, 0.02), Vector2(0, 0.02)], at.call(0.1 * s, 0.01, 0.01, 0, PI / 2 * s), 14)
		k.box(st, Vector3(0.012, 0.03, 0.05), at.call(0.04 * s, -0.07, -0.098, 0.2), 0.004)
	k.box(st, Vector3(0.005, 0.12, 0.005), at.call(0.108, 0.1, 0.03), 0.0)
	_add("head", k)
	for s in ["L", "R"]:
		var sg := -1.0 if s == "L" else 1.0
		k = MeshKit.new()
		k.ball(ac, Vector3(0.088, 0.088, 0.088), at.call(0.018 * sg, 0.012, 0), 18, 10).box(ar, Vector3(0.1, 0.05, 0.14), at.call(0.03 * sg, 0.06, 0, 0, 0, -0.35 * sg), 0.02)
		k.cyl(dk, 0.04, -UA, -0.02, Vector3.ZERO, 14).box(ar, Vector3(0.088, 0.092, 0.13), at.call(0, 0, -0.17), 0.026)
		k.cyl(st, 0.0425, -0.115, -0.1, Vector3.ZERO, 14)
		_add("ua" + s, k)
		k = MeshKit.new()
		k.ball(dk, Vector3.ONE * 0.048, Transform3D.IDENTITY, 14, 8).lathe(st, [Vector2(0, -0.05), Vector2(0.026, -0.05), Vector2(0.026, 0.05), Vector2(0, 0.05)], at.call(0, 0, 0, 0, PI / 2), 12)
		k.lathe(ar, [Vector2(0.038, -0.255), Vector2(0.05, -0.2), Vector2(0.054, -0.1), Vector2(0.04, -0.03)], Transform3D.IDENTITY, 16)
		k.box(ac, Vector3(0.05, 0.03, 0.14), at.call(0, 0.044, -0.15), 0.012)
		hand(k, dk, st, Transform3D(Basis.IDENTITY, Vector3(0, 0, -FA)), sg)
		_add("fa" + s, k)
		k = MeshKit.new()
		k.ball(dk, Vector3.ONE * 0.078, Transform3D.IDENTITY, 16, 10).lathe(ar, [Vector2(0.055, -0.38), Vector2(0.07, -0.31), Vector2(0.086, -0.12), Vector2(0.07, -0.03)], Transform3D.IDENTITY, 16)
		k.box(ac, Vector3(0.1, 0.04, 0.2), at.call(0, 0.066, -0.19), 0.016)
		if s == "R":
			k.box(dk, Vector3(0.05, 0.09, 0.15), at.call(0.1, 0, -0.17), 0.012)
		_add("th" + s, k)
		k = MeshKit.new()
		k.ball(dk, Vector3.ONE * 0.06, Transform3D.IDENTITY, 14, 8).box(ar, Vector3(0.1, 0.05, 0.12), at.call(0, 0.05, -0.01), 0.02)
		k.lathe(ar, [Vector2(0.04, -0.4), Vector2(0.048, -0.32), Vector2(0.066, -0.14), Vector2(0.05, -0.04)], Transform3D.IDENTITY, 16)
		k.box(ac, Vector3(0.066, 0.03, 0.22), at.call(0, 0.056, -0.19, 0.06), 0.012).box(gl, Vector3(0.012, 0.006, 0.12), at.call(0, 0.073, -0.18, 0.06), 0.0)
		_add("sh" + s, k)
		k = MeshKit.new()
		k.ball(dk, Vector3.ONE * 0.05, Transform3D.IDENTITY, 12, 8).box(ar, Vector3(0.1, 0.07, 0.17), at.call(0, -0.03, -0.04), 0.025)
		k.box(ac, Vector3(0.096, 0.05, 0.08), at.call(0, -0.045, -0.14), 0.02).box(dk, Vector3(0.108, 0.025, 0.27), at.call(0, -0.075, -0.045), 0.008).box(dk, Vector3(0.08, 0.05, 0.06), at.call(0, -0.05, 0.07), 0.015)
		_add("ft" + s, k)
	bottle = make_bottle("drink")
	bottle.visible = false
	add_child(bottle)
	var vis := VisibleOnScreenNotifier3D.new()
	vis.aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
	vis.screen_entered.connect(func() -> void: on_screen = true)
	vis.screen_exited.connect(func() -> void: on_screen = false)
	add_child(vis)
	actor.fired.connect(func(w: Dictionary) -> void:
		if w.kind == "melee":
			swing = 1.0
		else:
			kick = minf(1.0, kick + 0.25 + w.kick * 0.12))
	actor.switched.connect(func(i: int) -> void: hold(i))

static func hand(k: MeshKit, glove: Material, plate: Material, xf: Transform3D, sg: float) -> void:
	k.box(glove, Vector3(0.075, 0.034, 0.085), xf * MeshKit.at(0, 0, -0.01), 0.012)
	k.box(plate, Vector3(0.058, 0.01, 0.05), xf * MeshKit.at(0, 0.019, -0.008), 0.004)
	for f in 4:
		var x := -0.028 + f * 0.0187
		k.box(glove, Vector3(0.0165, 0.02, 0.042), xf * MeshKit.at(x, -0.006, -0.066, 0.55), 0.006)
		k.box(glove, Vector3(0.0155, 0.018, 0.034), xf * MeshKit.at(x, -0.036, -0.078, 1.75), 0.006)
	k.box(glove, Vector3(0.019, 0.02, 0.05), xf * MeshKit.at(-0.044 * sg, -0.014, -0.03, 0.4, -0.5 * -sg), 0.007)

static func make_bottle(kind: String) -> MeshInstance3D:
	var k := MeshKit.new()
	if kind == "drink":
		var liq := Mats.glow(Color(0.12, 0.6, 1.0), 2.6)
		k.lathe(liq, [Vector2(0, -0.055), Vector2(0.036, -0.055), Vector2(0.041, -0.045), Vector2(0.041, 0.03), Vector2(0, 0.03)], MeshKit.at(0, 0, 0, -PI / 2), 18)
		k.lathe(Mats.glass(Color(0.7, 0.9, 1.0), 0.25), [Vector2(0, -0.062), Vector2(0.042, -0.062), Vector2(0.047, -0.05), Vector2(0.047, 0.04), Vector2(0.02, 0.075), Vector2(0.018, 0.1)], MeshKit.at(0, 0, 0, -PI / 2), 20)
		k.lathe(Mats.flat(Color(0.75, 0.77, 0.8), 1.0, 0.25), [Vector2(0.02, 0.096), Vector2(0.024, 0.098), Vector2(0.024, 0.122), Vector2(0, 0.122)], MeshKit.at(0, 0, 0, -PI / 2), 16)
		k.lathe(Mats.flat(Color(0.1, 0.11, 0.14), 0.7, 0.35), [Vector2(0.0475, -0.02), Vector2(0.0495, -0.02), Vector2(0.0495, 0.004), Vector2(0.0475, 0.004)], MeshKit.at(0, 0, 0, -PI / 2), 20)
	else:
		var wh := Mats.flat(Color(0.85, 0.86, 0.86), 0.0, 0.45, 0.2)
		var rd := Mats.glow(Color(1.0, 0.12, 0.1), 1.6)
		k.box(wh, Vector3(0.15, 0.1, 0.055), Transform3D.IDENTITY, 0.014)
		k.box(rd, Vector3(0.016, 0.056, 0.004), MeshKit.at(0, 0, 0.0285), 0.0).box(rd, Vector3(0.056, 0.016, 0.004), MeshKit.at(0, 0, 0.0285), 0.0)
		k.box(Mats.flat(Color(0.1, 0.1, 0.12), 0.5, 0.4), Vector3(0.06, 0.018, 0.018), MeshKit.at(0, 0.058, 0), 0.005)
	return k.node()

func _add(id: String, k: MeshKit) -> void:
	var n := k.node()
	n.name = id
	parts[id] = n
	add_child(n)

func hold(i: int) -> void:
	if i == wpn_i:
		return
	if wpn.has("node"):
		wpn.node.queue_free()
	wpn = Weapons.build(i)
	wpn_i = i
	add_child(wpn.node)

func muzzle() -> Vector3:
	return wpn.node.global_transform * (wpn.muzzle as Vector3) if wpn.has("node") else actor.eye()

func revive() -> void:
	visible = true
	for d in _debris:
		if is_instance_valid(d):
			d.queue_free()
	_debris.clear()

func shatter(dir: Vector3) -> void:
	visible = false
	for id: String in parts:
		var src: MeshInstance3D = parts[id]
		_piece(src.mesh, src.global_transform, dir)
	Fx.burst("debris", global_position + Vector3.UP * 1.2)
	Fx.burst("smoke", global_position + Vector3.UP * 1.0)
	Fx.flash(global_position + Vector3.UP, Color(1, 0.7, 0.4), 6.0, 8.0, 0.25)

func _piece(m: Mesh, xf: Transform3D, dir: Vector3) -> void:
	var r := RigidBody3D.new()
	r.collision_layer = 8
	r.collision_mask = 1
	r.mass = 3.0
	var ab := m.get_aabb()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (ab.size * 0.85).max(Vector3.ONE * 0.04)
	c.shape = s
	c.position = ab.get_center()
	r.add_child(c)
	var n := MeshInstance3D.new()
	n.mesh = m
	r.add_child(n)
	Fx.root.add_child(r)
	r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	r.global_transform = xf.orthonormalized()
	r.reset_physics_interpolation()
	r.linear_velocity = dir * randf_range(1.5, 4.5) + Vector3(randf_range(-1.8, 1.8), randf_range(1.0, 4.0), randf_range(-1.8, 1.8)) + actor.velocity * 0.6
	r.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	_debris.append(r)

func _limb(a: Vector3, c: Vector3, pole: Vector3, l1: float, l2: float, up: String, lo: String) -> void:
	var v := c - a
	var d := clampf(v.length(), 0.08, l1 + l2 - 0.004)
	var dir := v.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var mid := a + dir * l1 * ca + perp * l1 * sqrt(1.0 - ca * ca)
	parts[up].transform = Transform3D(Basis.looking_at(mid - a, perp), a)
	parts[lo].transform = Transform3D(Basis.looking_at(a + dir * d - mid, perp), mid)

func _process(delta: float) -> void:
	if actor.dead or not visible:
		return
	global_transform = Transform3D(Basis(Vector3.UP, actor.yaw), actor.get_global_transform_interpolated().origin)
	kick = move_toward(kick, 0.0, delta * 7.0)
	swing = move_toward(swing, 0.0, delta * 3.2)
	# Off-screen: skip the whole pose solve, only the position matters.
	if not on_screen and not is_equal_approx(phase, 0.0):
		return
	var lv := Basis(Vector3.UP, -actor.yaw) * Vector3(actor.velocity.x, 0, actor.velocity.z)
	_speed = lerpf(_speed, lv.length(), minf(1.0, delta * 12.0))
	var cr := actor.crouch_f
	var air := not actor.is_on_floor()
	phase += delta * (3.4 + _speed * 1.25) * (1.0 if _speed > 0.3 else 0.0)
	_lean = _lean.lerp(Vector2(lv.x, lv.z) * 0.022, minf(1.0, delta * 8.0))
	_drop = lerpf(_drop, 0.0, delta * 6.0)
	var t := Time.get_ticks_msec() * 0.001
	var run := clampf(_speed / 5.0, 0.0, 1.3)
	var bob := sin(phase * 2.0) * 0.025 * run + sin(t * 1.7) * 0.004
	var hip := Vector3(0, lerpf(0.95, 0.54, cr) - run * 0.035 + bob, cr * 0.06)
	var hb := Basis.from_euler(Vector3(_lean.y * 0.6, sin(phase) * 0.09 * run, -_lean.x * 0.6))
	parts.pelvis.transform = Transform3D(hb, hip)
	var tw := Basis.from_euler(Vector3(_lean.y * 1.3 + actor.pitch * 0.35 - cr * 0.3 - 0.06, -0.22 - sin(phase) * 0.05 * run, -_lean.x))
	var ch := hip + hb * Vector3(0, 0.035, 0)
	parts.chest.transform = Transform3D(tw, ch)
	var neck := ch + tw * Vector3(0, 0.45, -0.015)
	parts.head.transform = Transform3D(Basis.from_euler(Vector3(actor.pitch * 0.85, sin(t * 0.7) * 0.02, -_lean.x * 0.4)), neck + Vector3(0, 0.09, 0))
	# legs
	var dir := lv.normalized() if _speed > 0.3 else Vector3.ZERO
	for i in 2:
		var s := "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var ph := phase + (PI if i == 0 else 0.0)
		var h := hip + hb * Vector3(0.095 * sg, -0.05, 0)
		var f := Vector3(0.13 * sg + cr * 0.04 * sg, 0.09, 0.02 - sg * (0.1 + cr * 0.14))
		var toe := 0.0
		if air:
			f = Vector3(0.12 * sg, 0.3 + 0.1 * sg, -0.12 * sg + 0.05)
			toe = -0.5
		elif run > 0.05:
			var stride := 0.17 + 0.17 * run
			f = Vector3(0.1 * sg, 0.09, 0.0) + dir * sin(ph) * stride
			f.y += maxf(0.0, cos(ph)) * (0.08 + 0.12 * run)
			toe = -maxf(0.0, -sin(ph)) * 0.5 * run
		_limb(h, f, Vector3(0.12 * sg, 0, -1), TH, SH, "th" + s, "sh" + s)
		var lo: Transform3D = parts["sh" + s].transform
		parts["ft" + s].transform = Transform3D(Basis.from_euler(Vector3(toe, -0.12 * sg, 0)), lo * Vector3(0, 0, -SH))
	# weapon and arms
	if not wpn.has("node"):
		return
	var w := actor.weapon()
	var side: bool = w.id in ["pistol", "revolver"]
	var off := Vector3(0.03, -0.02, -0.47) if side else Vector3(0.13, -0.1, -0.31)
	if w.id == "rocket":
		off = Vector3(0.17, -0.06, -0.24)
	var gb := Basis.from_euler(Vector3(actor.pitch, 0, 0))
	var rx := kick * 0.12
	var ry := 0.0
	var rz := 0.0
	off.z += kick * 0.05
	var use := actor.use_t > 0.0
	if use:
		off += Vector3(0.05, -0.28, 0.08)
		rx -= 0.7
	if actor.equip_t > 0.0:
		off.y -= actor.equip_t * 0.6
		rx -= actor.equip_t * 1.6
	if actor.want_sprint and _speed > 6.0 and not actor.ads and actor.last_shot < t - 0.35:
		off += Vector3(-0.06, -0.08, 0.05)
		ry = 0.55
		rx -= 0.25
	var rl := 0.0
	if actor.reload_t > 0.0:
		rl = sin(clampf(1.0 - actor.reload_t / maxf(0.1, w.reload), 0.0, 1.0) * PI)
		rx += rl * 0.35
		rz = -rl * 0.4
	if w.kind == "melee":
		off = Vector3(0.2, -0.16, -0.32)
		var q := sin(swing * PI)
		rx = 0.9 - q * 1.5
		ry = 0.35 + (swing - 0.5) * 2.2 * q
		off += Vector3(-0.2 * q, 0.1 * q, -0.15 * q)
	var pivot := ch + tw * Vector3(0, 0.42, 0)
	pivot.x = 0.0
	var wt := Transform3D(gb * Basis.from_euler(Vector3(rx, ry, rz)), pivot + gb * off)
	wpn.node.transform = wt
	var shR := ch + tw * Vector3(0.225, 0.345, 0)
	var shL := ch + tw * Vector3(-0.225, 0.345, 0)
	_limb(shR, wt * Vector3(0.0, -0.03, 0.04), Vector3(0.55, -1, 0.2), UA, FA, "uaR", "faR")
	var lt: Vector3 = wt * ((wpn.left as Vector3) + Vector3(-0.02, -0.03, 0.05))
	if rl > 0.0:
		lt = lt.lerp(wt * Vector3(-0.05, -0.2, -0.05), minf(1.0, rl * 1.4))
	bottle.visible = use
	if use:
		lt = neck + Vector3(-0.03, 0.02, -0.2) + Vector3(0, sin(t * 9.0) * 0.012, 0)
		bottle.transform = Transform3D(Basis.from_euler(Vector3(1.1, 0, 0)), lt + Vector3(0.03, 0.03, -0.03))
	elif w.kind == "melee":
		lt = wt * Vector3(-0.02, -0.02, 0.14)
	_limb(shL, lt, Vector3(-0.7, -1, 0.1), UA, FA, "uaL", "faL")
