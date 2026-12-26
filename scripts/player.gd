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
var look := "swat"          # the skin you wear
var _med: Node3D
var _shell: Node3D
var _fill: OmniLight3D
var _sway := Vector2.ZERO
var _bob := 0.0
var _kick := Vector3.ZERO
var _kickv := Vector3.ZERO
var heft := Heft.new()        # the weight of the weapon
var _was_v := Vector3.ZERO
var _was_look := Vector2.ZERO
var _was_ads := false
var _was_step := 0.0
var _was_mag := 0.0
var _was_bolt := 0.0
var _was_up := 0.0
var _slip := 0.0              # how far the swing of the arms is off the sound of the boots
var _carry := 0.0             # 1 = running with the weapon across the body
var _pant := 0.0              # out of breath
var _lungs := 0.0
var _dipv := 0.0
var _pull := 0.0              # how far the trigger is pulled
var _swing := -1.0            # seconds since the last blade attack began
var _swing_side := -1.0
var _streak: MeshInstance3D
var _aiming := false          # the scope is up without holding the button
var _lift := 0.0              # smooths the view while stepping onto something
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
var in_sight := {}            # visible enemies, for the map
var orbit := Vector2(0.0, -0.12)
var last_dance := 0
var wheel := false            # the emotes are on the screen, in a circle
var wheel_at := Vector2.ZERO  # where you point in it, 1 = the rim
var pick := -1                # the emote you point at
var _held := -1.0             # how long the emote button has been down
var _mute := false            # the click that chose an emote does not fire the weapon
var _plant := 0.0             # time to let go of the movement keys after choosing one
var _close := 0.0             # 1 = the camera is near enough to see a jaw line
var _look_i := 0
var _dead_t := 0.0
var mates: Array[Actor] = []  # other people in an online game
var watching: Actor           # who the camera follows while you are out
var stick := 0.0              # aim assist: 1 = the crosshair is on somebody
var _near: Actor              # who that is, and where they were a moment ago
var _near_at := Vector2.ZERO
var _wall_to := 0.0
var _wall := 0.0              # the weapon is pulled back because something is right in front of you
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
	_med = Weapons.gear("gear_medkit")
	_shell = Weapons.gear("shell_shot")
	_streak = Motion.streak()
	_streak.layers = 2
	vm.add_child(_streak)
	for q: Node3D in [_med, _shell]:
		_view_mesh(q)
		q.visible = false
		vm.add_child(q)
	# a soft light that only reaches the weapon in your hands: dark guns keep their shape in dark places
	_fill = OmniLight3D.new()
	_fill.light_cull_mask = 2
	_fill.position = Vector3(-0.42, 0.42, 0.2)
	_fill.omni_range = 3.0
	_fill.light_energy = 0.7
	_fill.light_color = Color(1.0, 0.97, 0.92)
	_fill.light_specular = 1.2
	cam.add_child(_fill)
	super._ready()
	fired.connect(_on_fired)
	switched.connect(func(i: int) -> void: _show(i))
	item_event.connect(func(k: String, p: String) -> void:
		if p == "done" and k in ["grenade", "stun", "barrier"]:
			_throw = 1.0
			heft.push(Vector3(0.05, -0.06, 0.08))
			heft.spin(Vector3(-0.3, -0.5, -0.4)))
	dealt.connect(func(_a: float, _h: bool, _k: bool, _p: Vector3, _s: bool) -> void:
		if weapon().kind == "melee" and _swing >= 0.0:      # the blade meets something
			heft.push(Vector3(-0.12 * _swing_side, 0.05, 0.22))
			heft.spin(Vector3(0.6, -0.8 * _swing_side, 0.5 * _swing_side)))
	hurt.connect(func(a: float, _s: Vector3, _b: bool) -> void:
		Fx.cam_shake = maxf(Fx.cam_shake, 0.25)
		heft.push(Vector3(randf_range(-0.10, 0.10), -0.08, 0.06))
		heft.spin(Vector3(randf_range(-0.5, 0.2), randf_range(-0.7, 0.7), randf_range(-0.8, 0.8)))
		Game.rumble(0.3, 0.6, 0.18)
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
	_swing = -1.0
	_was_mag = 0.0
	_was_bolt = 0.0
	heft.take(Weapons.LIST[i].id)

func spawn(at: Transform3D) -> void:
	super.spawn(at)
	_dead_t = 0.0
	watching = null
	_roll = 0.0
	_lift = 0.0
	_aiming = false
	ads_f = 0.0
	_dip = 0.0
	_dipv = 0.0
	heft.calm()
	vm.visible = true

## How a shot feels: metres back, radians up, radians sideways.
const FEEL := {ak47 = [0.030, 0.030, 0.022], m4a1 = [0.023, 0.020, 0.013], mp5 = [0.018, 0.017, 0.010], mac10 = [0.020, 0.028, 0.022], shotgun = [0.075, 0.15, 0.03],
	m700 = [0.075, 0.12, 0.03], m14 = [0.045, 0.07, 0.02], rpg7 = [0.08, 0.10, 0.04], m1911 = [0.030, 0.13, 0.03], deagle = [0.055, 0.30, 0.05]}

func _on_fired(w: Dictionary) -> void:
	if w.kind == "melee":
		_swing = 0.0
		_swing_side = -_swing_side
		Game.rumble(0.1, 0.3 if heavy else 0.1, 0.12)
		return
	var f: Array = FEEL[w.id]
	var k := 0.5 if ads else 1.0
	_kickv += Vector3(randf_range(-1.0, 1.0) * f[2], f[1] * randf_range(0.85, 1.15), f[0]) * 41.0 * k
	# the snap goes through the hands first, then the arms take the rest: long bursts push the weapon back and up
	heft.push(Vector3(randf_range(-1.0, 1.0) * f[2], 0.6 * f[0], 3.4 * f[0]) * k)
	heft.spin(Vector3(f[1] * 7.0, randf_range(-1.0, 1.0) * f[2] * 8.0, randf_range(-1.0, 1.0) * f[2] * 10.0) * k)
	Fx.cam_shake = maxf(Fx.cam_shake, w.kick * 0.035)
	Game.rumble(minf(0.6, w.kick * 0.2), minf(1.0, w.kick * 0.25), 0.09)
	if scoped: return
	if w.id == "m700":
		_later(0.62, func() -> void: _casing("shell_rifle"))
		_later(0.42, func() -> void: Sfx.play("bolt", -8.0))
	elif w.id == "shotgun":
		_later(0.34, func() -> void: _casing("shell_shot"))
		_later(0.26, func() -> void: Sfx.play("bolt", -8.0, 0.85))
	elif w.kind == "gun":
		_casing("shell_rifle" if w.id in ["ak47", "m4a1", "m14"] else "shell_pistol")

func _later(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(f)

## The empty cartridge jumps out to the right.
func _casing(kind: String) -> void:
	if dead or not vm.visible or not wpn.has("port"):
		return
	var x: Transform3D = wpn.node.global_transform
	Fx.casing(kind, x * (wpn.port as Vector3), x.basis, velocity)

func stepped(h: float) -> void:
	_lift = minf(_lift + h, 0.6)

func landed(v: float) -> void:
	_dipv += clampf(v * 0.33, 0.0, 4.2)

func muzzle() -> Vector3:
	if scoped:
		return eye() + aim() * 0.8 + Vector3.DOWN * 0.08
	return wpn.node.global_transform * (wpn.muzzle as Vector3)

func _scan() -> void:
	_look_i += 1
	if _look_i % 8 != 0:
		return
	for f: Actor in foes:
		in_sight[f] = not f.dead and not ray(eye(), f.eye(), L_WORLD)

func _unhandled_input(e: InputEvent) -> void:
	if not control or dead or shopping:
		return
	if e is InputEventMouseMotion and Game.grabbed():
		if _held >= 0.0:
			wheel_at = (wheel_at + e.relative * 0.009).limit_length(1.0)
			return
		_turn(e.relative * 0.0022 * Game.cfg.sens * (cam.fov / Game.vfov()) * lerpf(1.0, 0.80, stick))
		_sway = (_sway + Vector2(e.relative.x, e.relative.y) * 0.00022).limit_length(0.05)
	elif e.is_action_pressed("prev"):
		_cycle(-1)
	elif e.is_action_pressed("next"):
		_cycle(1)

## A slight aim assist, the same for everybody and only over somebody you can really see: your view turns a
## little slower there, and a controller follows them a quarter of the way. Finding them, leading and pulling the
## trigger is still up to you.
func _assist(delta: float) -> void:
	var best := 0.0
	var who: Actor = null
	if Game.cfg.assist and control and not dead and not shopping and dancing < 0 and weapon().kind != "melee":
		var from := eye()
		var d := aim()
		for f: Actor in foes:
			if f.dead or not in_sight.get(f, false):
				continue
			var q := body_point(f, from, d)
			var far := from.distance_to(q)
			if far > 45.0 or far < 1.0:
				continue
			var off := rad_to_deg(d.angle_to(q - from) - atan(0.3 * f.size / far))
			var k := 1.0 - smoothstep(0.25, 1.8, off * Game.vfov() / cam.fov)
			if k > best:
				best = k
				who = f
	stick = move_toward(stick, best, delta * 9.0)
	if who:
		var v := who.get_global_transform_interpolated().origin + Vector3.UP * who.size - (get_global_transform_interpolated().origin + Vector3.UP * eye_h())
		var now := Vector2(atan2(-v.x, -v.z), atan2(v.y, Vector2(v.x, v.z).length()))
		if who == _near and Game.pad and (wish.length() > 0.1 or Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.12) != Vector2.ZERO):
			yaw = wrapf(yaw + clampf(angle_difference(_near_at.x, now.x) * 0.25 * best, -0.015, 0.015), -PI, PI)
			pitch = clampf(pitch + clampf((now.y - _near_at.y) * 0.25 * best, -0.015, 0.015), -1.5, 1.5)
		_near_at = now
	_near = who

## The part of somebody's body that is closest to a line of sight. Never the head: that one you have to hit yourself.
static func body_point(f: Actor, from: Vector3, d: Vector3) -> Vector3:
	var low := f.global_position + Vector3.UP * 0.3 * f.size
	var top := f.global_position + Vector3.UP * lerpf(1.35, 0.95, f.crouch_f) * f.size
	return Geometry3D.get_closest_points_between_segments(from, from + d * 160.0, low, top)[1]

## The other half of the assist: a bullet that would fly past somebody by a hand's breadth still hits the body.
func bend(from: Vector3, d: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var least := 1e9
	if Game.cfg.assist and control:
		for f: Actor in foes:
			if f.dead:
				continue
			var q := body_point(f, from, d)
			var far := from.distance_to(q)
			var miss := (q - from).cross(d).length() - 0.29 * f.size
			if far > 1.0 and far < 60.0 and miss < minf(0.18, 0.05 + far * 0.003) and miss < least and not ray(from, q, L_WORLD):
				least = miss
				best = (q - from).normalized()
	return best

## Turns the view by exactly this much.
func _turn(by: Vector2) -> void:
	if dancing >= 0:
		orbit = Vector2(orbit.x - by.x, clampf(orbit.y - by.y, -1.0, 0.35))
		return
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y * (-1.0 if Game.cfg.invert else 1.0), -1.5, 1.5)
	recoil_debt = maxf(0.0, recoil_debt - maxf(0.0, by.y))

func _pad_look(delta: float) -> void:
	var st := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.12)
	if st == Vector2.ZERO or not control or dead or shopping or _held >= 0.0 or not Game.grabbed():
		return
	_turn(st * st.length() * Vector2(4.2, 2.8) * float(Game.cfg.pad_sens) * (cam.fov / Game.vfov()) * delta * lerpf(1.0, 0.68, stick))
	_sway = (_sway + st * 0.003).limit_length(0.05)

func _cycle(d: int) -> void:
	if wheel:
		wheel_at = Vector2.UP.rotated(TAU * (maxi(pick, 0) + d) / Fighter.DANCES.size())
		return
	var s := slots()
	if s.size() > 1:
		select(s[posmod(maxi(0, s.find(cur)) + d, s.size())])

func select(i: int) -> void:
	var was := cur
	super.select(i)
	if cur != was: _aiming = false

func dance(i: int) -> void:
	if dancing < 0:
		orbit = Vector2(0.0, -0.12)
		_close = 0.0
	super.dance(i)
	if dancing >= 0:
		last_dance = i

const HOLD := 0.17

## Hold the emote button, push the mouse or the right stick towards an emote and let go. A short press does the last
## one again, or stops it. Left click takes an emote as well, right click closes the circle.
func _wheel(delta: float) -> void:
	_plant = maxf(0.0, _plant - delta)
	if _mute and not Input.is_action_pressed("fire") and not Input.is_action_pressed("ads"): _mute = false
	if Input.is_action_just_pressed("dance"):
		_held = 0.0
		wheel_at = Vector2.ZERO
		pick = -1
	if _held < 0.0:
		return
	_held += delta
	var st := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.3)
	if st.length() > 0.55: wheel_at = st.limit_length(1.0)
	if not wheel and (_held > HOLD or wheel_at.length() > 0.55):
		wheel = true
		Sfx.play("ui_hover", -8.0)
	if wheel and wheel_at.length() > 0.35:
		var n := Fighter.DANCES.size()
		var i := posmod(roundi(atan2(wheel_at.x, -wheel_at.y) / TAU * n), n)
		if i != pick:
			pick = i
			Sfx.play("ui_hover", -12.0)
	var click := wheel and Input.is_action_just_pressed("fire")
	if wheel and Input.is_action_just_pressed("ads"):
		_shut()
		_mute = true
	elif click or not Input.is_action_pressed("dance"):
		var was := wheel
		_shut()
		_mute = click
		if not was:
			if dancing >= 0: stop_dance()
			else: dance(last_dance)
		elif pick >= 0:
			_plant = 0.4
			Sfx.play("ui_click", -8.0)
			dance(pick)

func _shut() -> void:
	wheel = false
	_held = -1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: _shut()

func _physics_process(delta: float) -> void:
	_scan()
	if shopping or dead or not control: _shut()
	if shopping:
		wish = Vector3.ZERO
		for k in ["want_walk", "want_crouch", "want_jump", "ads"]: set(k, false)
	elif control and not dead:
		_wheel(delta)
		var hands := not wheel and not _mute
		var v := Input.get_vector("left", "right", "fwd", "back") if _plant <= 0.0 else Vector2.ZERO
		wish = Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
		want_walk = Input.is_action_pressed("walk") and not scoped
		want_crouch = Input.is_action_pressed("crouch")
		want_jump = Input.is_action_pressed("jump") or Input.is_action_just_pressed("jump")
		if hands and Input.is_action_just_pressed("ads"): _aiming = not _aiming
		if not Game.cfg.aim_toggle or weapon().kind == "melee": _aiming = hands and Input.is_action_pressed("ads")
		ads = _aiming and reload_t <= 0.0 and equip_t <= 0.0 and not busy() and weapon().kind != "melee" and not stuck()
		if dancing >= 0 and (v != Vector2.ZERO or want_jump or ads):
			stop_dance()
		if not hands:
			pass
		elif weapon().kind == "melee" and Input.is_action_pressed("ads"):
			try_fire(true, true)
		elif Input.is_action_pressed("fire") or Input.is_action_just_pressed("fire"):
			try_fire(Input.is_action_just_pressed("fire"))
		if Input.is_action_just_pressed("slide"): want_slide = true
		if Input.is_action_just_pressed("scope"): next_sight()
		if Input.is_action_just_pressed("reload"): start_reload()
		if Input.is_action_just_pressed("medkit"): use("medkit")
		if Input.is_action_just_pressed("barrier"): place_barrier()
		if Input.is_action_just_pressed("grenade"): throw_grenade()
		if Input.is_action_just_pressed("stun"): throw_grenade(Vector3.ZERO, "stun")
		if Input.is_action_just_pressed("last"): select(prev)
		for i in 10:
			if Input.is_action_just_pressed("w%d" % (i + 1)):
				if dancing >= 0 or wheel:
					if i < Fighter.DANCES.size():
						if wheel: _plant = 0.4
						_shut()
						dance(i)
				elif i < slots().size():
					select(slots()[i])
	super._physics_process(delta)

func _process(delta: float) -> void:
	_assist(delta)
	_pad_look(delta)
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
				if watching and watching.team == team and not shopping and Game.grabbed() and Input.is_action_just_pressed("fire"):
					var l := mates.filter(func(f: Actor) -> bool: return not f.dead and f.team == team)
					watching = l[(l.find(watching) + 1) % l.size()]
					_watch_yaw = watching.yaw
				if watching:
					_watch_yaw = lerp_angle(_watch_yaw, watching.yaw, minf(1.0, delta * 4.0))
					look = watching.get_global_transform_interpolated().origin + Vector3.UP * 1.45 * watching.size
					at = look + Basis.from_euler(Vector3(-0.22, _watch_yaw, 0)) * Vector3(0.5, 0, 3.0)
		else:
			_close = move_toward(_close, 1.0 if dancing == Fighter.MEW else 0.0, delta * 1.8)
			var near := smoothstep(0.0, 1.0, _close)
			look = o + Vector3.UP * lerpf(1.05, 1.46, near) * size
			at = look + Basis.from_euler(Vector3(orbit.y, yaw + PI + orbit.x, 0)) * Vector3(0, 0, lerpf(3.0, 1.75, near) * size)
			cam.fov = lerpf(cam.fov, 47.0, near * minf(1.0, delta * 14.0))
		var h := ray(look if not dead or watching else o + Vector3.UP * 0.7, at, L_WORLD)
		if h:
			at = (h.position as Vector3) + (h.normal as Vector3) * 0.2
		rig.global_position = at
		if at.distance_squared_to(look) > 0.01:
			rig.basis = Fx.facing((look - at).normalized())
		return
	var w := weapon()
	var knees := Heft.spring(Vector3(_dip, 0, 0), Vector3(_dipv, 0, 0), 14.0, 0.72, delta)
	_dip = knees[0].x
	_dipv = knees[1].x
	var hv := Vector3(velocity.x, 0, velocity.z)
	_speed = lerpf(_speed, hv.length() if is_on_floor() and slide_t <= 0.0 else 0.0, minf(1.0, delta * 10.0))
	_lift = move_toward(_lift, 0.0, delta * (1.2 + _lift * 9.0))
	var amt := clampf(_speed / 6.4, 0.0, 1.0) * (1.0 - ads_f * 0.85)
	_stride(delta, amt)
	rig.global_position = o + Vector3.UP * (eye_h() - _dip - _lift - cos(_bob * 2.0 - 0.7) * 0.019 * amt)
	var side := hv.dot(Basis(Vector3.UP, yaw) * Vector3.RIGHT)
	_tilt = lerpf(_tilt, -side * 0.0022 + (0.085 if slide_t > 0.0 else 0.0), delta * 9.0)
	if stun_t > 0.0: Fx.cam_shake = maxf(Fx.cam_shake, 0.16 + 0.1 * smoothstep(5.0, 6.0, stun_t))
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
	var fv: float = Game.vfov() + clampf(_speed - 4.0, 0.0, 4.0) + slide_f * 9.0
	var zoomed: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(Game.vfov()) * 0.5) * zoom()))
	cam.fov = lerpf(cam.fov, lerpf(fv, zoomed, (1.0 if scoped else af * 0.6) if full else af), minf(1.0, delta * 22.0))
	if Engine.get_process_frames() % 3 == 0:
		var h := ray(eye(), eye() + aim() * 0.95, L_WORLD)
		_wall_to = clampf(1.0 - (eye().distance_to(h.position) - 0.3) / 0.6, 0.0, 1.0) if h and w.kind != "melee" else 0.0
	_wall = lerpf(_wall, _wall_to, minf(1.0, delta * 12.0))
	_view_model(delta, w, af, amt, t)

## One step is half a round of _bob, in time with the boots you hear. Every step, turn, start and stop reaches the weapon.
func _stride(delta: float, amt: float) -> void:
	_bob += delta * (_speed / 2.35 * PI if _speed > 0.5 else 2.2)
	if step_acc < _was_step - 0.6 and _speed > 1.0:
		_slip = roundf(_bob / PI) * PI - _bob
		heft.push(Vector3(0.05 * cos(_bob), -0.17, 0.0) * amt)
		heft.spin(Vector3(-0.62, 0.12 * cos(_bob), 0.42 * cos(_bob)) * amt)
	_was_step = step_acc
	var fix := _slip * minf(1.0, delta * 9.0)
	_bob += fix
	_slip -= fix
	heft.turned(clampf(pitch - _was_look.y, -0.3, 0.3), clampf(angle_difference(_was_look.x, yaw), -0.3, 0.3))
	_was_look = Vector2(yaw, pitch)
	heft.hurried((Basis(Vector3.UP, -yaw) * (velocity - _was_v)).limit_length(9.0))
	_was_v = velocity
	if ads != _was_ads:
		heft.push(Vector3(-0.05, -0.08, 0.06) if ads else Vector3(0.05, -0.05, 0.0))
		heft.spin(Vector3(0.3, 0.0, 0.6) if ads else Vector3(-0.35, 0.0, -0.5))
		_was_ads = ads
	heft.step(delta)
	_pant = move_toward(_pant, 1.0 if _speed > 4.0 else 0.0, delta * (0.22 if _speed > 4.0 else 0.15))
	_lungs += delta * lerpf(1.5, 3.4, _pant)

## Nobody holds a long rifle perfectly still. Hold the silent-walk key to stop breathing for a moment.
func _breathe(delta: float, t: float) -> void:
	var hold := scoped and control and Input.is_action_pressed("walk") and breath > 0.0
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
	var want := Vector2(_sway.x, -_sway.y) * 4.2 + Vector2(_kick.x * 1.6, -_kick.y * 1.4) + now * 5.0
	lens = lens.lerp(want.limit_length(0.5), minf(1.0, delta * 9.0))

## Where each weapon rests: position, and a slight turn (up, left, roll) so you see its side.
const REST := {
	ak47 = [Vector3(0.115, -0.175, -0.33), Vector3(0.0, 0.05, -0.05)], m4a1 = [Vector3(0.115, -0.18, -0.32), Vector3(0.0, 0.05, -0.05)], mp5 = [Vector3(0.11, -0.195, -0.33), Vector3(0.0, 0.05, -0.05)],
	mac10 = [Vector3(0.12, -0.15, -0.38), Vector3(0.0, 0.05, -0.05)], shotgun = [Vector3(0.12, -0.14, -0.30), Vector3(0.0, 0.05, -0.05)], m700 = [Vector3(0.12, -0.155, -0.29), Vector3(0.0, 0.05, -0.05)],
	m14 = [Vector3(0.12, -0.155, -0.29), Vector3(0.0, 0.05, -0.05)], rpg7 = [Vector3(0.15, -0.17, -0.30), Vector3(0.0, 0.03, -0.03)], m1911 = [Vector3(0.10, -0.155, -0.42), Vector3(0.02, 0.05, -0.03)], deagle = [Vector3(0.10, -0.165, -0.42), Vector3(0.02, 0.05, -0.03)]}

func _view_model(delta: float, w: Dictionary, af: float, amt: float, t: float) -> void:
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	var dk := minf(delta, 0.02)
	for i in 2:            # two small steps keep the spring calm at low frame rates
		_kickv += (-_kick * 420.0 - _kickv * 25.0) * dk * 0.5
		_kick += _kickv * dk * 0.5
	_throw = move_toward(_throw, 0.0, delta * 2.6)
	var still := 1.0 - af * 0.88
	var bob := Vector3(cos(_bob) * 0.015, 0.008 - absf(cos(_bob - 0.45)) * 0.016, 0) * amt
	var air := sin(_lungs) * lerpf(1.0, 2.2, _pant) * (1.0 - amt * 0.6)
	var drift := (heft.at + Vector3(heft.turn.y * -0.16 + sin(_lungs * 0.47) * 0.0020, heft.turn.x * 0.12 + air * 0.0030 + clampf(velocity.y, -6, 6) * -0.003, 0.0)) * still
	drift.y -= _dip * 0.3
	var lag := (heft.turn + Vector3(air * 0.0045, sin(_lungs * 0.39 + 1.0) * 0.0050, sin(_lungs * 0.61) * 0.0050 - heft.turn.y * 0.55)) * still
	lag.z += cos(_bob) * 0.016 * amt
	var up := equip_t / EQUIP
	var hide := Vector3(0.02, -0.34, 0.06) * up * up
	if _was_up >= 0.3 and up < 0.3:      # it arrives with a swing
		heft.push(Vector3(0.0, 0.14, -0.05))
		heft.spin(Vector3(0.7, 0.0, 0.3))
	_was_up = up
	var using := busy()
	_roll = move_toward(_roll, 1.0 if using else 0.0, delta * 5.0)
	hide += Vector3(0.12, -0.30, 0.04) * smoothstep(0.0, 1.0, _roll)
	var wt: Transform3D
	var m := {}
	if w.kind == "melee":
		if _swing >= 0.0:
			_swing += delta
			Motion.trail(_streak.mesh, w, heavy, _swing_side, _swing)
			if _swing > 60.0 / float(w.hrpm if heavy else w.rpm): _swing = -1.0
		wt = Motion.blade(w, heavy, _swing_side, _swing)
		var calm := 1.0 if _swing < 0.0 else 0.25
		wt.origin += (bob * 1.5 + drift) * calm + hide
		wt.basis = Basis.from_euler(lag * Vector3(1.0, 1.0, 1.6) * calm + Vector3(-up * 0.7, 0.0, 0.0)) * wt.basis
	else:
		var sg: Vector3 = wpn.sight
		var aimp := Vector3(-sg.x, -sg.y - (0.014 if wpn.optic == 0 else 0.0), {"m1911": -0.4, "deagle": -0.42, "mac10": -0.36, "rpg7": -0.3}.get(w.id, -0.24))
		var p: Vector3 = (REST[w.id][0] as Vector3).lerp(aimp, af)
		var r: Vector3 = (REST[w.id][1] as Vector3) * (1.0 - af)
		p += bob + drift + hide + Vector3(_kick.x * 0.2, 0.0, _kick.z)
		r += Vector3(_kick.y * (1.0 - af * 0.55) - up * 0.7, 0.0, _kick.x) + lag
		# running: a rifle hangs across the body and swings with the arms, a pistol looks up. The first shot brings it back at once
		var run := smoothstep(0.62, 0.95, _speed / (RUN * float(w.move))) * (1.0 - af) if not ads and is_on_floor() and slide_t <= 0.0 and reload_t <= 0.0 and equip_t <= 0.0 and stun_t <= 0.0 and not using and last_shot < t - 0.7 else 0.0
		_carry = move_toward(_carry, run, delta * (3.0 if run > _carry else 13.0))
		var c := smoothstep(0.0, 1.0, _carry)
		var small: bool = w.id in ["m1911", "deagle", "mac10"]
		var arm := cos(_bob) * c           # the shoulders turn with every step
		p += (Vector3(-0.010, -0.030, 0.050) if small else Vector3(0.012, -0.034, 0.035)) * c + Vector3(0.017, absf(arm) * -0.010, 0.012) * arm
		r += (Vector3(0.36, 0.10, 0.06) if small else Vector3(-0.13, 0.40, 0.20)) * c + (Vector3(0.0, 0.055, -0.045) if small else Vector3(0.020, 0.075, -0.050)) * arm
		p += Vector3(0.0, -0.03 * (1.0 - af), 0.16) * _wall
		r += Vector3(0.42, 0.12, 0.0) * _wall * (1.0 - af)
		if stun_t > 0.0:
			p += Vector3(sin(t * 71.0), sin(t * 83.0 + 1.0), 0.0) * 0.0035
			r += Vector3(-0.32 + sin(t * 63.0) * 0.012, 0.1, sin(t * 57.0) * 0.02) * smoothstep(0.0, 0.3, minf(stun_t, STUN - stun_t + 0.05))
		if slide_f > 0.0:
			r += Vector3(0.0, 0.0, -0.22) * slide_f * still
			p += Vector3(-0.015, 0.02, 0.0) * slide_f * still
		# where the moving parts are
		var since: float = 60.0 / w.rpm - fire_cd if fire_cd > 0.0 else 9.0
		var bk := 0.0
		if w.id == "m700":
			bk = Motion.span(since, 0.52, 0.66) * (1.0 - Motion.span(since, 0.80, 0.95))
			r += Vector3(0.05, 0.0, -0.12) * Motion.span(since, 0.34, 0.5) * (1.0 - Motion.span(since, 0.95, 1.15))
		elif w.id != "shotgun":
			bk = clampf(1.0 - since / 0.08, 0.0, 1.0)
			if w.id in ["m1911", "deagle"] and ammo[cur].mag == 0: bk = 1.0
		var pump := Vector3(0, 0, 0.09 * Motion.bump(since, 0.42, 0.15)) if wpn.has("pump") else Vector3.ZERO
		if reload_t > 0.0:
			wpn.dry = ammo[cur].mag == 0
			m = Motion.refill(w.id, wpn, 1.0 - reload_t / float(w.reload))
			p += m.pos
			r += m.rot
			bk = m.bolt
			pump = m.mag
			# the weapon feels what the free hand does: the magazine clicks in, the bolt snaps forward
			var out := pump.length()
			if _was_mag > 0.04 and out <= 0.04:
				heft.push(Vector3(0.0, 0.17, -0.02))
				heft.spin(Vector3(0.8, 0.0, -0.4))
			if _was_bolt > 0.5 and bk <= 0.5:
				heft.push(Vector3(0.0, 0.0, -0.17))
				heft.spin(Vector3(-0.6, 0.0, 0.35))
			_was_mag = out
			_was_bolt = bk
		if wpn.mag:
			wpn.mag.position = (wpn.mag_rest as Vector3) + pump
			wpn.mag.visible = m.get("seen", w.id != "rpg7" or ammo[cur].mag > 0)
		if wpn.bolt:
			wpn.bolt.position = (wpn.bolt_rest as Vector3) + Vector3(0, 0, bk * float(wpn.get("travel", 0.035)))
		m.rack = bk if w.id == "m700" else 0.0
		if w.id == "m700" and reload_t <= 0.0: m.reach = Motion.span(since, 0.36, 0.52) * (1.0 - Motion.span(since, 0.95, 1.12))
		_pull = move_toward(_pull, 1.0 if since < 0.07 and reload_t <= 0.0 else 0.0, delta * 16.0)
		m.pump = pump
		wt = Transform3D(Basis.from_euler(r), p)
	wpn.node.transform = wt
	_hands(w, wt, m, using, t)

## First-person arms: the arms of the fighter you play, every finger on the weapon as in scripts/grips.gd.
func _hands(w: Dictionary, wt: Transform3D, m: Dictionary, using: bool, t: float) -> void:
	var id: String = w.id
	var blade: bool = w.kind == "melee"
	var own := Grips.of(arm_rig, id, "R")
	# aiming: tuck the right arm away so it never covers the target
	arms.position = Vector3(0.05, -1.6, 0.0).lerp(Vector3(0.14, -1.72, 0.06), smoothstep(0.0, 1.0, ads_f)) + heft.at * 0.4 + Vector3(0.0, sin(_lungs) * 0.002 * (1.0 + _pant), 0.0)
	# recoil goes on into the elbows
	var give := Vector3(minf(0.5, absf(_kick.z) * 7.0), _kick.z * 4.0, 0.0)
	var inv := arms.transform.affine_inverse()
	arm_rig.eye = inv
	arm_rig.low = deg_to_rad(cam.fov) * 0.5
	arm_rig.lead.L = 2.0
	arm_rig.lead.R = 0.8 if id in ["shotgun", "m700", "m14"] else 2.0          # around a stock the elbow stays down
	var g := inv * wt
	var cb := inv.basis
	if id == "katana": own = Grips.roll(own, wt.affine_inverse() * Vector3(0.30, -0.42, 0.02))
	var reach: float = m.get("reach", 0.0)
	if reach > 0.0:      # working the bolt of the rifle
		arm_rig.hold("R", g, own, cb * (Vector3(0.5, -1.0, 0.1) + give), Vector3(0.0, 0.0, float(wpn.travel) * float(m.rack)) * reach, Grips.of(arm_rig, id, "B"), reach)
	else:
		arm_rig.hold("R", g, own, cb * ((Vector3(0.8, -1.0, 0.2) if blade else Vector3(0.5, -1.0, 0.1)) + give), Vector3.ZERO, own, 0.0, 0.0 if blade else 0.1 * _pull)
	var elbow := cb * (Vector3(-0.5, -1.0, 0.1) + give * Vector3(-1.0, 1.0, 1.0))
	_med.visible = using
	_shell.visible = m.get("shell", false)
	if using:
		var u: float = 1.0 - use_t / USE_TIME[use_kind]
		var up := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.9, 1.0, u))
		var at := Vector3(-0.3, -0.5, -0.2).lerp(Vector3(-0.04, -0.13, -0.42) + Vector3(0, sin(t * 13.0) * 0.005, 0), up)
		_med.transform = Transform3D(Basis.from_euler(Vector3(-0.25 + 0.5 * (1.0 - up), 0.25, 0.08 + sin(t * 6.0) * 0.03)), at)
		arm_rig.hold("L", inv * _med.transform, Grips.of(arm_rig, "gear", "kit"), elbow)
	elif _throw > 0.0:
		var at := Vector3(-0.22, -0.2, -0.3).lerp(Vector3(-0.12, 0.02, -0.55), sin(_throw * PI))
		arm_rig.grab("L", inv * at, cb * Vector3(0.1, 0.6, -0.8), cb * Vector3(1, 0, 0), elbow)
		arm_rig.fingers("L", Grips.bare(arm_rig, "L", "guard"), Grips.bare(arm_rig, "L", "open"), smoothstep(0.95, 0.6, _throw))
	elif id == "knife":
		# the free hand stays up, ready to push somebody away
		var out := Motion.bump(_swing, 0.3, 0.3) if _swing >= 0.0 else 0.0
		var at := Vector3(-0.17, -0.25, -0.37) + Vector3(-0.05, -0.02, 0.08) * out + Vector3(0, sin(t * 1.6) * 0.003, 0) + Vector3(0, -0.3, 0) * (equip_t / EQUIP)
		arm_rig.grab("L", inv * at, cb * Vector3(0.35, 0.75, -0.6), cb * Vector3(0.75, 0.2, 0.6), elbow, 0.02, 0.07)
		arm_rig.fingers("L", Grips.bare(arm_rig, "L", "guard"))
	elif reload_t > 0.0 and not blade:
		var u := 1.0 - reload_t / float(w.reload)
		var way := Grips.way(arm_rig, id, wpn, m, u)
		var side := Grips.out(id, u)
		if side > 0.0:
			elbow = elbow.lerp(cb * (Grips.ELBOW[id] as Vector3), side)
			arm_rig.lead.L = lerpf(2.0, 0.25, side)
		arm_rig.hold("L", g, way[0], elbow, way[3], way[1], way[2])
		if m.shell: _shell.transform = wt * Transform3D(Grips.SHELL.basis, Grips.SHELL.origin + (m.hand as Vector3))
	else:
		var a := Grips.of(arm_rig, id, "L")
		if id == "katana": a = Grips.roll(a, wt.affine_inverse() * Vector3(-0.28, -0.42, -0.02))
		arm_rig.hold("L", g, a, elbow, m.pump if wpn.has("pump") else Vector3.ZERO)
