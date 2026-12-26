class_name Player extends Actor
## First-person controller, camera and view model.

signal sight_changed
var rig: Node3D
var cam: Camera3D
var vm: Node3D
var wpn := {}
var _view_cache := {}
var arms: Node3D
var arm_rig: Rig
var look := "swat"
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
var breath := 1.0             # air left for a steady shot
var steady := 0.0
var lens := Vector2.ZERO      # how far your eye is off the middle of the scope
var _drift := Vector2.ZERO
var control := true
var shopping := false         # the weapon screen is open
var on_target := false        # the crosshair is on an enemy
var in_sight := {}            # visible enemies, for the health bars
var orbit := Vector2(0.0, -0.12)
var last_dance := 0
var _slow := 1.0
var _look_i := 0
var _dead_t := 0.0
var mates: Array[Actor] = []  # other people in an online game
var watching: Actor           # who the camera follows while you are out
var _watch_yaw := 0.0
var _speed := 0.0

func _ready() -> void:
	is_player = true
	optics = Game.cfg.optics.duplicate()
	cur = maxi(0, Weapons.index_of(Game.cfg.fav))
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
	arms = Fighter.make(look)
	arms.get_node("Skel/Body").free()
	arms.transform = Transform3D(Basis(Vector3.UP, PI - 0.55), Vector3(0.05, -1.6, 0.0))
	vm.add_child(arms)
	arm_rig = Rig.new(arms.get_node("Skel"))
	_view_mesh(arms)
	for kind in ["drink", "medkit"]:
		var b := Props.bottle(kind)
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

## Fits the next sight on the weapon in your hands.
func next_sight() -> void:
	var f: Array = Weapons.FITS[weapon().id]
	if f.size() < 2 or reload_t > 0.0 or busy():
		return
	optics[weapon().id] = f[(f.find(sight_i(cur)) + 1) % f.size()]
	Game.cfg.optics = optics.duplicate()
	Game.save_cfg()
	equip_t = 0.3
	_show(cur)
	body.hold(cur)
	Sfx.play("bolt", -10.0, 1.3)
	sight_changed.emit()

func _view_mesh(n: Node) -> void:
	for c in [n] + n.find_children("*", "MeshInstance3D", true, false):
		if c is MeshInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.layers = 2
			c.lod_bias = 8.0

func _show(i: int) -> void:
	if wpn.has("node"):
		wpn.node.visible = false
	if not _view_cache.has(i) or _view_cache[i].optic != sight_i(i):
		if _view_cache.has(i):
			_view_cache[i].node.queue_free()
		var w := Weapons.build(i, sight_i(i))
		vm.add_child(w.node)
		_view_mesh(w.node)
		_view_cache[i] = w
	wpn = _view_cache[i]
	wpn.node.visible = true
	_swing = 0.0

func spawn(at: Transform3D) -> void:
	super.spawn(at)
	_dead_t = 0.0
	watching = null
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
	if w.id == "m700" and ammo[cur].mag > 0:
		get_tree().create_timer(0.45, false).timeout.connect(func() -> void: Sfx.play("bolt", -8.0))
	if w.id == "shotgun":
		get_tree().create_timer(0.28, false).timeout.connect(func() -> void: Sfx.play("bolt", -8.0, 0.85))

func landed(v: float) -> void:
	_dip = clampf(v * 0.012, 0.0, 0.16)

func muzzle() -> Vector3:
	if scoped:
		return eye() + aim() * 0.8 + Vector3.DOWN * 0.08
	return wpn.node.global_transform * (wpn.muzzle as Vector3)

# --- aim assist ------------------------------------------------------------------
## Closest enemy to the crosshair: {foe, at, gap (metres beside the body), ang (radians)}
func _nearest() -> Dictionary:
	var from := eye()
	var d := aim()
	var best := {}
	for f: Actor in foes:
		if f.dead:
			continue
		var lo := f.global_position + Vector3.UP * 0.4 * f.size
		var q := Geometry3D.get_closest_points_between_segments(from, from + d * 160.0, lo, f.head_pos())
		var dist := from.distance_to(q[1])
		if dist < 0.5 or (q[1] - from).dot(d) < 0.0:
			continue
		var gap := maxf(0.0, q[0].distance_to(q[1]) - 0.24 * f.size)
		var ang := atan2(gap, dist)
		if (best.is_empty() or ang < best.ang) and not ray(from, q[1], L_WORLD):
			best = {foe = f, at = q[1], gap = gap, ang = ang}
	return best

## Near misses bend onto the body; a crosshair already on the enemy is left alone.
func shot_dir(w: Dictionary) -> Vector3:
	var k: int = Game.cfg.assist
	if k == 0 or w.kind != "gun":
		return aim()
	var n := _nearest()
	var lim := deg_to_rad([0.0, 1.3, 2.6][k]) * (0.6 if ads and sight().has("full") else 1.0)
	if not n.is_empty():
		lim *= lerpf(2.2, 1.0, clampf(eye().distance_to(n.at) / 10.0, 0.0, 1.0))   # close fights move fast
	if n.is_empty() or n.gap <= 0.0 or n.ang > lim or n.gap > [0.0, 0.5, 0.95][k]:
		return aim()
	return (n.at - eye()).normalized()

## Slows the mouse over an enemy and follows them gently while you shoot or aim.
func _assist(delta: float) -> void:
	var n := _nearest()
	on_target = not n.is_empty() and n.gap <= 0.02
	var k: int = Game.cfg.assist
	_slow = 1.0
	if k == 0 or n.is_empty() or dancing >= 0:
		return
	if n.gap < 0.35 and n.ang < 0.035:
		_slow = [1.0, 0.7, 0.55][k]
	var firing := control and Input.is_action_pressed("fire")
	if (firing or ads) and weapon().kind == "gun" and n.ang < deg_to_rad([0.0, 4.0, 7.0][k]) and n.gap < [0.0, 1.0, 1.8][k]:
		var v: Vector3 = n.at - eye()
		var f := minf(1.0, delta * [0.0, 3.2, 7.0][k])
		yaw = wrapf(yaw + angle_difference(yaw, atan2(-v.x, -v.z)) * f, -PI, PI)
		pitch += (atan2(v.y, Vector2(v.x, v.z).length()) - pitch) * f * 0.4

func _scan() -> void:
	_look_i += 1
	if _look_i % 8 != 0:
		return
	for f: Actor in foes:
		in_sight[f] = not f.dead and not ray(eye(), f.eye(), L_WORLD)

func _unhandled_input(e: InputEvent) -> void:
	if not control or dead or shopping:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = 0.0022 * Game.cfg.sens * (cam.fov / Game.vfov())
		if dancing >= 0:
			orbit = Vector2(orbit.x - e.relative.x * s, clampf(orbit.y - e.relative.y * s, -1.0, 0.35))
			return
		s *= _slow
		yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Game.cfg.invert else 1.0), -1.5, 1.5)
		recoil_debt = maxf(0.0, recoil_debt - maxf(0.0, e.relative.y * s))
		_sway = (_sway + Vector2(e.relative.x, e.relative.y) * 0.00022).limit_length(0.05)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)

func _cycle(d: int) -> void:
	var n := Weapons.LIST.size()
	var i := cur
	for k in n:
		i = wrapi(i + d, 0, n)
		if can_use(i):
			select(i)
			return

func dance(i: int) -> void:
	if dancing < 0:
		orbit = Vector2(0.0, -0.12)
	super.dance(i)
	if dancing >= 0:
		last_dance = i

func _physics_process(delta: float) -> void:
	_scan()
	if not dead:
		_assist(delta)
	if shopping:
		wish = Vector3.ZERO
		for k in ["want_sprint", "want_crouch", "want_jump", "ads"]: set(k, false)
	elif control and not dead:
		if Input.is_action_just_pressed("dance"):
			if dancing >= 0: stop_dance()
			else: dance(last_dance)
		var v := Input.get_vector("left", "right", "fwd", "back")
		wish = Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
		want_sprint = Input.is_action_pressed("sprint")
		want_crouch = Input.is_action_pressed("crouch")
		want_jump = Input.is_action_pressed("jump")
		ads = Input.is_action_pressed("ads") and reload_t <= 0.0 and equip_t <= 0.0 and not busy() and weapon().kind != "melee" and not frozen
		if dancing >= 0 and (v != Vector2.ZERO or want_jump or ads):
			stop_dance()
		if Input.is_action_pressed("fire"):
			try_fire(Input.is_action_just_pressed("fire"))
		if Input.is_action_just_pressed("slide"): want_slide = true
		if Input.is_action_just_pressed("scope"): next_sight()
		if Input.is_action_just_pressed("reload"): start_reload()
		if Input.is_action_just_pressed("drink"): use("drink")
		if Input.is_action_just_pressed("medkit"): use("medkit")
		if Input.is_action_just_pressed("barrier"): place_barrier()
		if Input.is_action_just_pressed("grenade"): throw_grenade()
		if Input.is_action_just_pressed("last"): select(prev)
		for i in 10:
			if Input.is_action_just_pressed("w%d" % (i + 1)):
				if dancing >= 0:
					if i < Fighter.DANCES.size(): dance(i)
				else:
					select(i)
	super._physics_process(delta)

func _process(delta: float) -> void:
	var o := get_global_transform_interpolated().origin
	if dead or dancing >= 0:
		vm.visible = false
		scoped = false
		ads_f = 0.0
		cam.fov = lerpf(cam.fov, Game.vfov(), delta * 6.0)
		var look: Vector3
		var at: Vector3
		if dead:
			# step back and watch yourself fall, then turn to whoever did it
			_dead_t += delta
			look = o + Vector3.UP * 0.7
			at = look + Basis.from_euler(Vector3(-0.35, yaw, 0)) * Vector3(0, 0, 2.8)
			if foe and not foe.dead and _dead_t > 1.4:
				look = look.lerp(foe.global_position + Vector3.UP * foe.size, smoothstep(1.4, 2.2, _dead_t))
			if _dead_t > 2.8 and not mates.is_empty():
				if watching == null or not is_instance_valid(watching) or watching.dead:
					watching = null
					for f in mates:
						if not f.dead and (watching == null or f.team == team and watching.team != team):
							watching = f
							_watch_yaw = f.yaw
				if watching:
					_watch_yaw = lerp_angle(_watch_yaw, watching.yaw, minf(1.0, delta * 4.0))
					look = watching.get_global_transform_interpolated().origin + Vector3.UP * 1.45 * watching.size
					at = look + Basis.from_euler(Vector3(-0.22, _watch_yaw, 0)) * Vector3(0.5, 0, 3.0)
		else:
			look = o + Vector3.UP * 1.05
			at = look + Basis.from_euler(Vector3(orbit.y, yaw + PI + orbit.x, 0)) * Vector3(0, 0, 3.0)
		var h := ray(look if not dead or watching else o + Vector3.UP * 0.7, at, L_WORLD)
		if h:
			at = (h.position as Vector3) + (h.normal as Vector3) * 0.2
		rig.global_position = at
		if at.distance_squared_to(look) > 0.01:
			rig.basis = Fx.facing((look - at).normalized())
		return
	var w := weapon()
	_dip = lerpf(_dip, 0.0, delta * 9.0)
	var hv := Vector3(velocity.x, 0, velocity.z)
	_speed = lerpf(_speed, hv.length() if is_on_floor() and slide_t <= 0.0 else 0.0, minf(1.0, delta * 10.0))
	_bob += delta * (2.2 + _speed * 1.35)
	var amt := clampf(_speed / 7.0, 0.0, 1.0) * (1.0 - ads_f * 0.85)
	rig.global_position = o + Vector3.UP * (eye_h() - _dip + sin(_bob * 2.0) * 0.022 * amt)
	var side := hv.dot(Basis(Vector3.UP, yaw) * Vector3.RIGHT)
	_tilt = lerpf(_tilt, -side * 0.0022 + (0.085 if slide_t > 0.0 else 0.0), delta * 9.0)
	var sh := Fx.cam_shake * Fx.cam_shake
	var t := Time.get_ticks_msec() * 0.001
	rig.basis = Basis.from_euler(Vector3(clampf(pitch + sin(t * 41.0) * sh * 0.05, -1.55, 1.55), yaw + sin(t * 37.0 + 2.0) * sh * 0.05, _tilt + sin(t * 33.0) * sh * 0.04))
	# aim down sights
	var full := sight().has("full")
	ads_f = move_toward(ads_f, 1.0 if ads else 0.0, delta * (5.0 if full else 7.5))
	var af := smoothstep(0.0, 1.0, ads_f)
	scoped = full and ads_f > 0.86
	vm.visible = not scoped
	_breathe(delta, t)
	var fv: float = Game.vfov() + (5.0 if _speed > 6.4 else 0.0) + slide_f * 9.0
	var zoomed: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(Game.vfov()) * 0.5) * zoom()))
	cam.fov = lerpf(cam.fov, lerpf(fv, zoomed, (1.0 if scoped else af * 0.6) if full else af), minf(1.0, delta * 22.0))
	_view_model(delta, w, af, amt, t)

## Nobody holds a long rifle perfectly still. Hold SPRINT to stop breathing for a moment.
func _breathe(delta: float, t: float) -> void:
	var hold := scoped and control and Input.is_action_pressed("sprint") and breath > 0.0
	if hold and steady < 0.05:
		Sfx.play("breath", -12.0)
	breath = clampf(breath + delta * (-0.27 if hold else 0.35), 0.0 if hold else -0.3, 1.0)
	if breath <= 0.0 and hold: breath = -0.3
	steady = move_toward(steady, 1.0 if hold else 0.0, delta * 4.0)
	var amp := 0.0
	if scoped:
		amp = deg_to_rad(0.17 if zoom() < 0.2 else 0.24) * (1.0 + minf(_speed, 5.0) * 0.45) * (0.55 if crouch_f > 0.5 else 1.0) * (1.0 - steady * 0.93) * (1.5 if breath < 0.0 else 1.0)
	var now := Vector2(sin(t * 0.83) + 0.45 * sin(t * 1.9 + 1.0), 0.8 * sin(t * 1.27 + 0.6) + 0.35 * sin(t * 2.6)) * amp
	if control and not dead:
		yaw = wrapf(yaw + now.x - _drift.x, -PI, PI)
		pitch = clampf(pitch + now.y - _drift.y, -1.5, 1.5)
	_drift = now
	var want := Vector2(_sway.x, -_sway.y) * 4.2 + Vector2(_kick.x, -_kick.z) * 0.10 + now * 5.0
	lens = lens.lerp(want.limit_length(0.5), minf(1.0, delta * 9.0))

func _view_model(delta: float, w: Dictionary, af: float, amt: float, t: float) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	_kickv += (-_kick * 260.0 - _kickv * 24.0) * minf(delta, 0.03)
	_kick += _kickv * minf(delta, 0.03)
	_swing = move_toward(_swing, 0.0, delta * 3.0)
	_throw = move_toward(_throw, 0.0, delta * 2.6)
	var small: bool = w.id in ["m1911", "mac10"]
	var hip: Vector3 = {"m1911": Vector3(0.12, -0.17, -0.42), "mac10": Vector3(0.14, -0.19, -0.38), "rpg7": Vector3(0.16, -0.2, -0.3), "m700": Vector3(0.13, -0.19, -0.27),
		"shotgun": Vector3(0.13, -0.18, -0.27), "m14": Vector3(0.13, -0.19, -0.27)}.get(w.id, Vector3(0.13, -0.215, -0.28))
	var sg: Vector3 = wpn.sight
	var aimp := Vector3(-sg.x, -sg.y - (0.014 if wpn.optic == 0 else 0.0), {"m1911": -0.4, "mac10": -0.36, "rpg7": -0.3}.get(w.id, -0.24))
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
	if slide_f > 0.0:
		r += Vector3(0.0, 0.0, -0.22) * slide_f * still
		p += Vector3(-0.015, 0.02, 0.0) * slide_f * still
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
			if w.id == "rpg7": wpn.mag.position = (wpn.mag_rest as Vector3) + Vector3(-0.1, -0.35, -0.2) * out
			elif wpn.has("pump"): wpn.mag.position = (wpn.mag_rest as Vector3) + Vector3(0, 0, 0.09 * maxf(0.0, sin((u - 0.7) / 0.2 * PI)) if u > 0.7 and u < 0.9 else 0.0)
			else: wpn.mag.position = (wpn.mag_rest as Vector3) + Vector3(-0.02, -0.32, 0.03) * out
	elif wpn.mag:
		var tgt: Vector3 = wpn.mag_rest
		if wpn.has("pump") and fire_cd > 0.15 and fire_cd < 0.6:
			tgt += Vector3(0, 0, 0.09 * sin((fire_cd - 0.15) / 0.45 * PI))
		wpn.mag.position = (wpn.mag.position as Vector3).lerp(tgt, minf(1.0, delta * 30.0))
	if wpn.bolt:
		# slides and bolts snap back with every shot
		var bk := 0.0
		if w.id == "m700" and fire_cd > 0.3: bk = sin(clampf((fire_cd - 0.3) / 0.7, 0.0, 1.0) * PI) * 0.07
		elif w.id != "m700": bk = clampf(1.0 - (60.0 / w.rpm - fire_cd) / 0.07, 0.0, 1.0) * 0.035 if fire_cd > 0.0 else 0.0
		if w.id == "m1911" and ammo[cur].mag == 0: bk = 0.035
		wpn.bolt.position = Vector3(0, 0, bk)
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
	_hands(w, wt, rl, using, t)

## First-person arms: the same soldier's sleeves and gloves, posed onto the weapon.
func _hands(w: Dictionary, wt: Transform3D, rl: float, using: bool, t: float) -> void:
	# aiming: tuck the right arm away so it never covers the target
	arms.position = Vector3(0.05, -1.6, 0.0).lerp(Vector3(0.14, -1.72, 0.06), smoothstep(0.0, 1.0, ads_f))
	var inv := arms.transform.affine_inverse()
	var g := inv * wt
	var gb := g.basis.orthonormalized()
	var cb := inv.basis
	var steep: float = wpn.steep
	arm_rig.grab("R", g.origin, gb * Vector3(0.0, -steep, -1.0), gb * Vector3(0.05, 1.0, -steep), cb * Vector3(0.9, -1.0, 0.1), wpn.get("thick", 0.026), 0.07)
	arm_rig.curl("R", 0.85, 0.4 if fire_cd <= 0.0 else 0.75, 0.55)
	var elbow := cb * Vector3(-0.5, -1.0, 0.1)
	for k in _bottle:
		_bottle[k].visible = using and use_kind == k
	if using:
		var u: float = 1.0 - use_t / USE_TIME[use_kind]
		var up := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.92, 1.0, u))
		var hold := Vector3(-0.05, -0.1, -0.36) if use_kind == "drink" else Vector3(-0.06, -0.14, -0.4)
		var at := Vector3(-0.3, -0.5, -0.2).lerp(hold + Vector3(0, sin(t * 15.0) * 0.004, 0), up)
		var tilt := (0.3 + smoothstep(0.15, 0.7, u) * 0.9) if use_kind == "drink" else 0.15
		_bottle[use_kind].transform = Transform3D(Basis.from_euler(Vector3(tilt, 0.15, 0.1)), at)
		arm_rig.grab("L", inv * at, cb * Vector3(0.8, 0.1, -0.6), cb * Vector3(0, 1, 0.1), elbow, 0.055)
		arm_rig.curl("L", 0.5)
	elif _throw > 0.0:
		var at := Vector3(-0.22, -0.2, -0.3).lerp(Vector3(-0.12, 0.02, -0.55), sin(_throw * PI))
		arm_rig.grab("L", inv * at, cb * Vector3(0.1, 0.6, -0.8), cb * Vector3(1, 0, 0), elbow)
		arm_rig.curl("L", 0.25)
	elif w.kind == "melee":
		arm_rig.grab("L", g * Vector3(0, 0, 0.1), gb * Vector3(0.0, -0.3, -1.0), gb * Vector3(0, 1, -0.3), elbow, 0.026, 0.07)
		arm_rig.curl("L", 0.9)
	elif w.id == "m1911":
		var a := (g * Vector3(-0.012, -0.018, -0.012)).lerp(g * Vector3(-0.03, -0.2, 0.03), rl)
		arm_rig.grab("L", a, gb * Vector3(0.55, -0.35, -0.75), gb * Vector3(0.0, 1.0, -0.3), elbow, 0.036, 0.07)
		arm_rig.curl("L", 0.75, -1.0, 0.3)
	else:
		var a: Vector3 = wpn.left
		var mv: Vector3 = wpn.mag.position - wpn.mag_rest if wpn.mag else Vector3.ZERO
		if wpn.has("pump"): a += mv
		a = a.lerp(wpn.mag_hold + mv, rl)
		arm_rig.grab("L", g * a, gb * Vector3(0.66, 0.12, -0.74), gb * Vector3(-0.74, 0.1, -0.66), elbow, 0.03, 0.075)
		arm_rig.curl("L", 0.62, -1.0, 0.35)
