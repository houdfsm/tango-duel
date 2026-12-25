class_name Player extends Actor
## First-person controller, camera and view model.

signal landed_hit
var rig: Node3D
var cam: Camera3D
var vm: Node3D
var wpn := {}
var _view_cache := {}
var _arm_l: MeshInstance3D
var _arm_r: MeshInstance3D
var _bottle := {}
var _sway := Vector2.ZERO
var _bob := 0.0
var _kick := Vector3.ZERO
var _kickv := Vector3.ZERO
var _swing := 0.0
var _swing_side := 1.0
var _dip := 0.0
var ads_f := 0.0
var _throw := 0.0
var _roll := 0.0
var _tilt := 0.0
var scoped := false
var control := true
var _dead_t := 0.0
var _speed := 0.0

func _ready() -> void:
	is_player = true
	display = "YOU"
	rig = Node3D.new()
	rig.top_level = true
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(rig)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 260.0
	cam.fov = Game.vfov()
	rig.add_child(cam)
	vm = Node3D.new()
	cam.add_child(vm)
	var gl := Mats.flat(Color(0.05, 0.055, 0.065), 0.3, 0.55, 0.4)
	var pl := Mats.flat(Color(0.33, 0.35, 0.38), 0.75, 0.4, 0.25)
	var ac := Mats.flat(Color(0.08, 0.42, 0.62), 0.35, 0.4, 0.2)
	for s in ["L", "R"]:
		var k := MeshKit.new()
		Robot.hand(k, gl, pl, Transform3D.IDENTITY, -1.0 if s == "L" else 1.0)
		k.lathe(pl, [Vector2(0.03, 0.03), Vector2(0.042, 0.06), Vector2(0.05, 0.16), Vector2(0.056, 0.42)], Transform3D.IDENTITY, 18)
		k.box(ac, Vector3(0.055, 0.03, 0.16), MeshKit.at(0, 0.04, 0.15, -0.05), 0.012)
		k.box(Mats.glow(Color(0.15, 0.75, 1.0), 3.0), Vector3(0.01, 0.004, 0.09), MeshKit.at(0, 0.0565, 0.15, -0.05), 0.0)
		var n := k.node()
		_view_mesh(n)
		vm.add_child(n)
		if s == "L": _arm_l = n
		else: _arm_r = n
	for kind in ["drink", "medkit"]:
		var b := Robot.make_bottle(kind)
		_view_mesh(b)
		b.visible = false
		vm.add_child(b)
		_bottle[kind] = b
	super._ready()
	fired.connect(_on_fired)
	switched.connect(func(i: int) -> void: _show(i))
	item_event.connect(func(k: String, p: String) -> void:
		if k == "grenade" and p == "done" or k == "barrier" and p == "done":
			_throw = 1.0)
	hurt.connect(func(a: float, _s: Vector3, _b: bool) -> void:
		Fx.cam_shake = maxf(Fx.cam_shake, 0.25)
		if a > 0.0:
			Sfx.play("hurt", -7.0))
	_show(cur)

func _view_mesh(n: Node) -> void:
	for c in [n] + n.find_children("*", "MeshInstance3D", true, false):
		if c is MeshInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.layers = 2
			c.lod_bias = 8.0

func _show(i: int) -> void:
	if wpn.has("node"):
		wpn.node.visible = false
	if not _view_cache.has(i):
		var w := Weapons.build(i)
		vm.add_child(w.node)
		_view_mesh(w.node)
		if w.mag:
			w.mag_rest = w.mag.position
		_view_cache[i] = w
	wpn = _view_cache[i]
	wpn.node.visible = true
	_swing = 0.0

func spawn(at: Transform3D) -> void:
	super.spawn(at)
	_dead_t = 0.0
	_roll = 0.0
	ads_f = 0.0
	vm.visible = true

func _on_fired(w: Dictionary) -> void:
	if w.kind == "melee":
		_swing = 1.0
		_swing_side = -_swing_side
	else:
		var k: float = 0.25 + w.kick * 0.22
		_kickv += Vector3(randf_range(-0.12, 0.12) * k, 0.35 * k, 1.5 * k) * (0.45 if ads else 1.0)
		Fx.cam_shake = maxf(Fx.cam_shake, w.kick * 0.035)
	if w.id == "sniper" and ammo[cur].mag > 0:
		get_tree().create_timer(0.45, false).timeout.connect(func() -> void: Sfx.play("bolt", -8.0))
	if w.id == "shotgun":
		get_tree().create_timer(0.28, false).timeout.connect(func() -> void: Sfx.play("bolt", -8.0, 0.85))

func landed(v: float) -> void:
	_dip = clampf(v * 0.012, 0.0, 0.16)

func muzzle() -> Vector3:
	if scoped:
		return eye() + aim() * 0.8 + Vector3.DOWN * 0.08
	return wpn.node.global_transform * (wpn.muzzle as Vector3)

func _unhandled_input(e: InputEvent) -> void:
	if not control or dead:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = 0.0022 * Game.cfg.sens * (cam.fov / Game.vfov())
		yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Game.cfg.invert else 1.0), -1.5, 1.5)
		recoil_debt = maxf(0.0, recoil_debt - maxf(0.0, e.relative.y * s))
		_sway = (_sway + Vector2(e.relative.x, e.relative.y) * 0.00022).limit_length(0.05)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(wrapi(cur - 1, 0, Weapons.LIST.size()))
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(wrapi(cur + 1, 0, Weapons.LIST.size()))

func _physics_process(delta: float) -> void:
	if control and not dead:
		var v := Input.get_vector("left", "right", "fwd", "back")
		wish = Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
		want_sprint = Input.is_action_pressed("sprint")
		want_crouch = Input.is_action_pressed("crouch")
		want_jump = Input.is_action_pressed("jump")
		ads = Input.is_action_pressed("ads") and reload_t <= 0.0 and equip_t <= 0.0 and not busy() and weapon().kind != "melee" and not frozen
		if Input.is_action_pressed("fire"):
			try_fire(Input.is_action_just_pressed("fire"))
		if Input.is_action_just_pressed("reload"): start_reload()
		if Input.is_action_just_pressed("drink"): use("drink")
		if Input.is_action_just_pressed("medkit"): use("medkit")
		if Input.is_action_just_pressed("barrier"): place_barrier()
		if Input.is_action_just_pressed("grenade"): throw_grenade()
		if Input.is_action_just_pressed("last"): select(prev)
		for i in 10:
			if Input.is_action_just_pressed("w%d" % (i + 1)):
				select(i)
	super._physics_process(delta)

func _process(delta: float) -> void:
	var o := get_global_transform_interpolated().origin
	if dead:
		_dead_t += delta
		var f := ease(clampf(_dead_t / 0.6, 0.0, 1.0), 2.0)
		vm.visible = false
		scoped = false
		rig.global_position = o + Vector3.UP * lerpf(eye_h(), 0.3, f)
		_roll = lerpf(0.0, 0.5, f)
		if foe and not foe.dead and _dead_t > 0.5:
			var d := foe.global_position + Vector3.UP - rig.global_position
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z), delta * 4.0)
			pitch = lerp_angle(pitch, atan2(d.y, Vector2(d.x, d.z).length()), delta * 4.0)
		rig.basis = Basis.from_euler(Vector3(pitch, yaw, _roll))
		cam.fov = lerpf(cam.fov, Game.vfov(), delta * 6.0)
		return
	var w := weapon()
	_dip = lerpf(_dip, 0.0, delta * 9.0)
	var hv := Vector3(velocity.x, 0, velocity.z)
	_speed = lerpf(_speed, hv.length() if is_on_floor() and slide_t <= 0.0 else 0.0, minf(1.0, delta * 10.0))
	_bob += delta * (2.2 + _speed * 1.35)
	var amt := clampf(_speed / 7.0, 0.0, 1.0) * (1.0 - ads_f * 0.85)
	rig.global_position = o + Vector3.UP * (eye_h() - _dip + sin(_bob * 2.0) * 0.022 * amt)
	var side := hv.dot(Basis(Vector3.UP, yaw) * Vector3.RIGHT)
	_tilt = lerpf(_tilt, -side * 0.0022 + (0.05 if slide_t > 0.0 else 0.0), delta * 9.0)
	var sh := Fx.cam_shake * Fx.cam_shake
	var t := Time.get_ticks_msec() * 0.001
	rig.basis = Basis.from_euler(Vector3(clampf(pitch + sin(t * 41.0) * sh * 0.05, -1.55, 1.55), yaw + sin(t * 37.0 + 2.0) * sh * 0.05, _tilt + sin(t * 33.0) * sh * 0.04))
	# aim down sights
	ads_f = move_toward(ads_f, 1.0 if ads else 0.0, delta * (5.0 if w.has("scope") else 7.5))
	var af := smoothstep(0.0, 1.0, ads_f)
	scoped = w.has("scope") and ads_f > 0.86
	vm.visible = not scoped
	var fv: float = Game.vfov() + (5.0 if _speed > 6.4 else 0.0)
	var zoomed: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(Game.vfov()) * 0.5) * w.zoom))
	cam.fov = lerpf(cam.fov, lerpf(fv, zoomed, (1.0 if scoped else af * 0.6) if w.has("scope") else af), minf(1.0, delta * 22.0))
	_view_model(delta, w, af, amt, t)

func _view_model(delta: float, w: Dictionary, af: float, amt: float, t: float) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	_kickv += (-_kick * 260.0 - _kickv * 24.0) * minf(delta, 0.03)
	_kick += _kickv * minf(delta, 0.03)
	_swing = move_toward(_swing, 0.0, delta * 3.0)
	_throw = move_toward(_throw, 0.0, delta * 2.6)
	var small: bool = w.id in ["pistol", "revolver"]
	var hip := Vector3(0.15, -0.16, -0.46) if small else Vector3(0.165, -0.2, -0.36)
	if w.id == "rocket": hip = Vector3(0.24, -0.27, -0.42)
	if w.id == "sniper": hip = Vector3(0.165, -0.18, -0.34)
	if w.id == "lmg": hip = Vector3(0.19, -0.24, -0.4)
	var sg: Vector3 = wpn.sight
	var aimp := Vector3(-sg.x, -sg.y, (-0.46 if small else -0.3) - sg.z)
	var p := hip.lerp(aimp, af)
	var still := 1.0 - af * 0.88
	p += Vector3(cos(_bob) * 0.012, -absf(sin(_bob)) * 0.012, 0) * amt
	p += Vector3(-_sway.x, _sway.y, 0) * still
	p.y += sin(t * 1.6) * 0.0022 * still - _dip * 0.35 + clampf(velocity.y, -6, 6) * -0.003 * still
	p += Vector3(_kick.x * 0.03, _kick.y * 0.03, _kick.z * 0.05)
	var r := Vector3(_kick.y * 0.12 + _kick.z * 0.05 * still - _sway.y * 1.5 * still, -_sway.x * 2.0 * still, -_sway.x * 1.4 * still)
	if _speed > 6.4 and not ads and fire_cd <= 0.0 and reload_t <= 0.0 and not busy():
		_roll = lerpf(_roll, 1.0, delta * 9.0)
	else:
		_roll = lerpf(_roll, 0.0, delta * 14.0)
	if w.kind != "melee":
		p += Vector3(-0.02, -0.035, 0.03) * _roll
		r += Vector3(-0.22, 0.5, 0.12) * _roll
	if equip_t > 0.0:
		var e := equip_t / 0.38
		p.y -= e * e * 0.3
		r.x -= e * 0.8
	var rl := 0.0
	if reload_t > 0.0:
		var u := 1.0 - reload_t / float(w.reload)
		rl = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
		r += Vector3(0.28, 0.12, -0.42) * rl
		p += Vector3(-0.03, 0.03, 0.02) * rl
		if wpn.mag:
			var out := smoothstep(0.15, 0.35, u) * (1.0 - smoothstep(0.55, 0.75, u))
			wpn.mag.position = (wpn.mag_rest as Vector3) + Vector3(-0.02, -0.32, 0.03) * out
	elif wpn.mag:
		var tgt: Vector3 = wpn.mag_rest
		if wpn.has("pump") and fire_cd > 0.15 and fire_cd < 0.6:
			tgt += Vector3(0, 0, 0.09 * sin((fire_cd - 0.15) / 0.45 * PI))
		wpn.mag.position = (wpn.mag.position as Vector3).lerp(tgt, minf(1.0, delta * 30.0))
	var using := busy()
	if using:
		p += Vector3(0.12, -0.24, 0.0)
		r += Vector3(-0.5, -0.3, 0)
	if w.kind == "melee":
		p = Vector3(0.24, -0.22, -0.34) + Vector3(cos(_bob) * 0.014, -absf(sin(_bob)) * 0.014, 0) * amt + Vector3(-_sway.x, _sway.y, 0)
		r = Vector3(1.0, 0.25, 0.25) + Vector3(-_sway.y, -_sway.x, 0)
		if equip_t > 0.0:
			p.y -= equip_t * 0.8
		if using:
			p.y -= 0.3
		if _swing > 0.0:
			var u := 1.0 - _swing
			var q := sin(minf(1.0, u * 1.25) * PI)
			var a := lerpf(1.0, -1.0, smoothstep(0.05, 0.5, u)) * _swing_side
			p = p.lerp(Vector3(0.12 * a, -0.1, -0.5), q)
			r = r.lerp(Vector3(0.1, a * 1.25, -0.7 * _swing_side - 0.6), q)
	var wt := Transform3D(Basis.from_euler(r), p)
	wpn.node.transform = wt
	# hands
	var rh := wt * Vector3(0.012, -0.018, 0.05)
	_arm(_arm_r, rh, Vector3(0.3, -0.42, 0.22), wt.basis, 1.25 if w.kind != "melee" else 0.4)
	var lh: Vector3 = wt * ((wpn.left as Vector3) + Vector3(-0.012, -0.035, 0.055))
	if rl > 0.0 and wpn.mag:
		lh = lh.lerp(wt * (Vector3(-0.02, -0.12, -0.05) + (wpn.mag.position as Vector3) - (wpn.mag_rest as Vector3)), rl)
	elif rl > 0.0:
		lh = lh.lerp(wt * Vector3(-0.02, -0.16, 0.02), rl)
	if w.kind == "melee":
		lh = wt * Vector3(0.0, -0.02, 0.16)
	if _throw > 0.0:
		lh = lh.lerp(Vector3(-0.2, 0.05, -0.55), sin(_throw * PI))
	for k in _bottle:
		_bottle[k].visible = using and use_kind == k
	if using:
		var u: float = 1.0 - use_t / USE_TIME[use_kind]
		var up := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.92, 1.0, u))
		var hold := Vector3(-0.1, -0.12, -0.34) if use_kind == "drink" else Vector3(-0.06, -0.16, -0.38)
		lh = Vector3(-0.3, -0.5, -0.2).lerp(hold + Vector3(0, sin(t * 15.0) * 0.004, 0), up)
		var tilt := (0.3 + smoothstep(0.15, 0.7, u) * 0.9) if use_kind == "drink" else 0.15
		_bottle[use_kind].transform = Transform3D(Basis.from_euler(Vector3(tilt, 0.15, 0.1)), lh + Vector3(0.035, 0.065, -0.03))
	_arm(_arm_l, lh, Vector3(-0.32, -0.45, 0.2), wt.basis, 0.35)

func _arm(n: MeshInstance3D, at: Vector3, shoulder: Vector3, wb: Basis, roll: float) -> void:
	var d := (at - shoulder).normalized()
	var up := wb.y.rotated(d, -roll if n == _arm_r else roll)
	n.transform = Transform3D(Basis.looking_at(d, up), at)
