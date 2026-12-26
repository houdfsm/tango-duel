class_name Fighter extends Node3D
## A human soldier: motion-captured legs, an upper body that aims, hands on the gun, dances, ragdoll death.

const LOOKS := ["soldier", "swat"]
const SCALE := 0.96
## animation, name on screen, liveliest moment to start from (seconds), speed
const DANCES := [["dance_wild", "GO WILD", 16.0, 1.2], ["dance_groove", "GROOVE", 9.0, 1.7], ["dance_silly", "SILLY", 7.5, 1.25], ["dance_smooth", "SMOOTH", 5.5, 1.2], ["dance_cool", "COOL MOVES", 21.0, 1.35], ["cheer", "CHEER", 0.0, 1.2], ["clap", "SLOW CLAP", 0.0, 1.0], ["wave", "WAVE", 0.0, 1.0]]

var actor: Actor
var look := "soldier"
var sk: Skeleton3D
var rig: Rig
var anim: AnimationPlayer
var gun_holder: Node3D
var wpn := {}
var wpn_i := -1
var medkit: MeshInstance3D
var emote := ""
var silly := false
var ghost := false            # only casts a shadow (your own body in first person)
var on_screen := true
var head_off := Vector3.ZERO  # head centre relative to the actor, kept by pose()
var _head_t := -9.0
var first_person := false     # the player's own body
var _aim := 1.0               # 1 = holds the gun, 0 = the animation has the whole body
var _leg := 0.0
var _speed := 0.0
var _kick := 0.0
var _swing := -1.0
var _swing_side := -1.0
var _strong := false
var _streak: MeshInstance3D
var _crouch := 0.0
var _air := 0.0
var _limp: PhysicalBoneSimulator3D
var _limp_on := false
var _resting := false
var _mod: AimPose
var _mesh: MeshInstance3D
var _low := 0.0
var _dance_rate := 1.0
var _disco: OmniLight3D
var _head_c := Vector3.ZERO
var _b := {}
var _overlay: ShaderMaterial

static var _moves: AnimationLibrary

static func release() -> void:
	_moves = null

static func make(which: String) -> Node3D:
	var n: Node3D = (load("res://assets/fighters/%s.scn" % which) as PackedScene).instantiate()
	for m: MeshInstance3D in n.get_node("Skel").get_children():
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, Mats.skin("res://assets/fighters/%s_%s" % [which, m.mesh.surface_get_name(s)], 1.0, (Color(0.88, 0.96, 1.0) if m.mesh.surface_get_name(s) == "head" else Color(0.95, 0.98, 0.96)) if which == "soldier" else Color(1.25, 1.27, 1.32)))
	return n

func _init(a: Actor, which := "soldier") -> void:
	actor = a
	a.body = self
	look = which
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var body := make(which)
	add_child(body)
	sk = body.get_node("Skel")
	sk.get_node("Arms").free()
	_mesh = sk.get_node("Body")
	_mesh.extra_cull_margin = 0.6
	rig = Rig.new(sk)
	for n: String in ["", "Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head", "L Foot", "R Foot", "L Calf", "R Calf"]:
		_b[n] = rig.bone(n)
	_head_c = rig.rest[_b["Head"]].basis.orthonormalized().inverse() * Vector3(0, 0.1, 0.02)
	if _moves == null:
		_moves = load("res://assets/fighters/moves.res")
	anim = AnimationPlayer.new()
	body.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", _moves)
	anim.playback_default_blend_time = 0.18
	_mod = AimPose.new()
	_mod.fighter = self
	sk.add_child(_mod)
	gun_holder = Node3D.new()
	sk.add_child(gun_holder)
	_streak = Motion.streak()
	sk.add_child(_streak)
	medkit = Weapons.gear("gear_medkit")
	medkit.visible = false
	sk.add_child(medkit)
	var vis := VisibleOnScreenNotifier3D.new()
	vis.aabb = AABB(Vector3(-1.2, 0, -1.2), Vector3(2.4, 2.4, 2.4))
	vis.screen_entered.connect(func() -> void: on_screen = true)
	vis.screen_exited.connect(func() -> void: on_screen = false)
	add_child(vis)
	actor.fired.connect(func(w: Dictionary) -> void:
		if w.kind == "melee":
			_swing = 0.0
			_strong = actor.heavy
			_swing_side = -_swing_side
		else:
			_kick = minf(1.0, _kick + 0.3 + w.kick * 0.14)
			_eject(w))
	actor.switched.connect(func(i: int) -> void: hold(i))

func _ready() -> void:
	anim.play("idle")
	anim.seek(randf() * 8.0)

## Thin glow around the edge so an enemy never melts into the background.
func outline(c: Color, strength: float) -> void:
	if strength <= 0.0:
		_mesh.material_overlay = null
		return
	if _overlay == null:
		_overlay = ShaderMaterial.new()
		_overlay.shader = load("res://scripts/rim.gdshader")
	_overlay.set_shader_parameter("tint", c)
	_overlay.set_shader_parameter("strength", strength)
	_mesh.material_overlay = _overlay

func set_ghost(on: bool) -> void:
	ghost = on
	visible = not on or Game.level() >= 3
	anim.active = visible
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func head_fresh() -> bool:
	return visible and not _limp_on and Time.get_ticks_msec() * 0.001 - _head_t < 0.15

func hold(i: int) -> void:
	var o := actor.sight_i(i)
	if i == wpn_i and wpn.get("optic", -1) == o:
		return
	if wpn.has("node"):
		wpn.node.queue_free()
	wpn = Weapons.build(i, o)
	wpn_i = i
	gun_holder.add_child(wpn.node)
	if ghost:
		set_ghost(true)

## Empty cartridges, only for fighters close enough to notice.
func _eject(w: Dictionary) -> void:
	var cm := get_viewport().get_camera_3d()
	if first_person or not on_screen or not wpn.has("port") or cm == null or cm.global_position.distance_squared_to(global_position) > 200.0:
		return
	var x: Transform3D = wpn.node.global_transform
	Fx.casing("shell_shot" if w.id == "shotgun" else ("shell_rifle" if w.id in ["ak47", "m4a1", "m14", "m700"] else "shell_pistol"), x * (wpn.port as Vector3), x.basis, actor.velocity)

func muzzle() -> Vector3:
	return wpn.node.global_transform * (wpn.muzzle as Vector3) if wpn.has("node") else actor.eye()

# --- dances --------------------------------------------------------------------
func dance(id: String) -> void:
	if _resting:
		_resting = false
		anim.active = true
		_mod.active = true
	if ghost:
		set_ghost(false)
	emote = id
	anim.play(id, 0.25)
	for d: Array in DANCES:
		if d[0] == id:
			_dance_rate = d[3]
			anim.seek(d[2])
	if _disco == null:
		_disco = OmniLight3D.new()
		_disco.omni_range = 6.0
		_disco.position = Vector3(0.6, 2.3, 1.5)
		add_child(_disco)
	_disco.visible = true

func stop_emote() -> void:
	emote = ""
	if _disco:
		_disco.visible = false
	if first_person and not actor.dead and not ghost:
		set_ghost(true)

# --- ragdoll ---------------------------------------------------------------------
const LIMP := [["Pelvis", "Spine1", 0.15, 9.0], ["Spine1", "Neck", 0.16, 14.0], ["Head", "", 0.11, 5.0],
	["L UpperArm", "L Forearm", 0.055, 2.5], ["L Forearm", "L Finger2", 0.045, 2.0], ["R UpperArm", "R Forearm", 0.055, 2.5], ["R Forearm", "R Finger2", 0.045, 2.0],
	["L Thigh", "L Calf", 0.08, 7.0], ["L Calf", "L Foot", 0.06, 4.0], ["R Thigh", "R Calf", 0.08, 7.0], ["R Calf", "R Foot", 0.06, 4.0]]

func _build_limp() -> void:
	_limp = PhysicalBoneSimulator3D.new()
	sk.add_child(_limp)
	for e: Array in LIMP:
		var b := rig.bone(e[0])
		var tip: Vector3 = rig.rest[rig.bone(e[1])].origin if e[1] != "" else rig.rest[b].origin + Vector3(0, 0.2, 0.02)
		var loc := rig.rest[b].affine_inverse() * tip
		var pb := PhysicalBone3D.new()
		pb.bone_name = sk.get_bone_name(b)
		pb.collision_layer = 8
		pb.collision_mask = 1
		pb.mass = e[3]
		pb.friction = 0.9
		pb.linear_damp = 0.15
		pb.angular_damp = 1.5
		pb.body_offset = Transform3D(Basis.IDENTITY, loc * 0.5)
		pb.joint_offset = Transform3D(Basis.IDENTITY, -loc * 0.5)
		if e[0] != "Pelvis":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set("joint_constraints/swing_span", 55.0 if "Arm" in e[0] or "arm" in e[0] else 38.0)
			pb.set("joint_constraints/twist_span", 20.0)
		var c := CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = e[2]
		s.height = maxf(loc.length() + float(e[2]) * 0.8, float(e[2]) * 2.05)
		c.shape = s
		c.basis = Basis(Quaternion(Vector3.UP, loc.normalized()))
		pb.add_child(c)
		_limp.add_child(pb)

func die(push: Vector3) -> void:
	_resting = false
	emote = ""
	if _disco:
		_disco.visible = false
	medkit.visible = false
	if ghost:
		set_ghost(false)
		global_transform = Transform3D(Basis(Vector3.UP, actor.yaw + PI).scaled(Vector3.ONE * SCALE * actor.size), actor.global_position)
	if _limp == null:
		_build_limp()
	anim.pause()
	_limp_on = true
	_mod.active = false
	_limp.physical_bones_start_simulation()
	for pb in _limp.get_children():
		if pb is PhysicalBone3D:
			pb.linear_velocity = actor.velocity * 0.6 + push * randf_range(1.6, 2.6)
			pb.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	_drop_gun(push)

func _drop_gun(push: Vector3) -> void:
	if not wpn.has("node"):
		return
	var r := RigidBody3D.new()
	r.collision_layer = 8
	r.collision_mask = 1
	r.continuous_cd = true
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	var len: float = absf((wpn.muzzle as Vector3).z) + 0.2
	s.size = Vector3(0.05, 0.12, len)
	c.shape = s
	c.position = Vector3(0, 0.05, -len * 0.5 + 0.15)
	r.add_child(c)
	var g: Node3D = wpn.node.duplicate()
	g.transform = Transform3D.IDENTITY
	r.add_child(g)
	var at: Transform3D = wpn.node.global_transform.orthonormalized()
	Fx.root.add_child(r)
	r.global_transform = at
	r.linear_velocity = push * 1.5 + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1))
	r.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	wpn.node.visible = false
	r.create_tween().tween_callback(r.queue_free).set_delay(12.0)

func revive() -> void:
	if _limp_on:
		_limp.physical_bones_stop_simulation()
		_limp_on = false
	_mod.active = true
	_resting = false
	sk.reset_bone_poses()
	emote = ""
	_aim = 1.0
	_crouch = 0.0
	set_ghost(first_person)
	if wpn.has("node"):
		wpn.node.visible = true
	anim.play("idle", 0.0)

# --- every frame -------------------------------------------------------------------
func _process(delta: float) -> void:
	if _limp_on or not visible:
		return
	# nobody can see this fighter: keep the body in place, skip the expensive posing
	var cm := get_viewport().get_camera_3d()
	var rest_now := not on_screen and emote == "" and not first_person and cm != null and cm.global_position.distance_squared_to(global_position) > 144.0
	if rest_now != _resting:
		_resting = rest_now
		anim.active = not rest_now
		_mod.active = not rest_now
	if rest_now:
		global_transform = Transform3D(Basis(Vector3.UP, actor.yaw + PI).scaled(Vector3.ONE * SCALE * actor.size), actor.global_position)
		return
	var v := Vector3(actor.velocity.x, 0, actor.velocity.z)
	var lv := Basis(Vector3.UP, -actor.yaw) * v
	_speed = lerpf(_speed, lv.length(), minf(1.0, delta * 12.0))
	_air = move_toward(_air, 0.0 if actor.on_ground() else 1.0, delta * 6.0)
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	if _swing >= 0.0:
		_swing += delta
		if _swing > 2.0: _swing = -1.0
	_crouch = lerpf(_crouch, actor.crouch_f, minf(1.0, delta * 14.0))
	_aim = move_toward(_aim, 0.0 if emote != "" else 1.0, delta * 5.0)
	var want := 0.0
	if emote == "":
		var rate := 1.0
		var id := "idle"
		if _speed > 0.45:
			# Legs turn towards the movement; walking backwards plays the steps in reverse.
			want = atan2(-lv.x, -lv.z)
			var back := absf(want) > 1.75
			if back:
				want = wrapf(want + PI, -PI, PI)
			var sp := _speed / SCALE
			if silly:
				id = "funny_run"
				rate = sp / 3.5
			elif sp > 4.2:
				id = "sprint"
				rate = sp / 5.84
			elif sp > 2.2:
				id = "run"
				rate = sp / 3.07
			else:
				id = "walk"
				rate = sp / 1.4
			if back:
				rate = -rate
		if actor.slide_f > 0.3:
			id = "idle"
		if _air > 0.5:
			rate *= 0.25
		if anim.current_animation != id:
			var phase := 0.0
			if id != "idle" and anim.current_animation in ["walk", "run", "sprint", "funny_run"]:
				phase = anim.current_animation_position / anim.current_animation_length
			anim.play(id)
			if id != "idle":
				anim.seek(phase * anim.current_animation_length)
		anim.speed_scale = rate
	else:
		anim.speed_scale = _dance_rate
		_disco.light_color = Color.from_hsv(fmod(Time.get_ticks_msec() * 0.0004, 1.0), 0.55, 1.0)
		_disco.light_energy = 2.0 + 1.2 * absf(sin(Time.get_ticks_msec() * 0.00607))   # on the beat, 116 bpm
		if anim.current_animation != emote:
			anim.play(emote, 0.25)
	_leg = lerp_angle(_leg, want, minf(1.0, delta * 10.0))
	var s := SCALE * actor.size
	global_transform = Transform3D(Basis(Vector3.UP, actor.yaw + _leg + PI).scaled(Vector3.ONE * s), actor.get_global_transform_interpolated().origin)

## A rotation of the aiming body, expressed for the model (which faces +Z).
func _turn(yaw: float, pitch: float, roll := 0.0) -> Basis:
	return Basis(Vector3.UP, yaw + PI) * Basis.from_euler(Vector3(pitch, 0, roll)) * Basis(Vector3.UP, PI)

func pose(delta: float) -> void:
	if _limp_on:
		return
	_pose(delta)
	var hd := sk.get_bone_global_pose(_b["Head"])
	head_off = global_transform * (hd.origin + hd.basis.orthonormalized() * _head_c * actor.big_head) - actor.get_global_transform_interpolated().origin
	_head_t = Time.get_ticks_msec() * 0.001

func _pose(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	sk.set_bone_pose_scale(_b["Head"], Vector3.ONE * actor.big_head)
	gun_holder.visible = _aim > 0.5
	if _aim <= 0.01:
		medkit.visible = false
		return
	var k := smoothstep(0.0, 1.0, _aim)
	# crouch: drop the hips but keep the feet where the animation put them
	var sl := smoothstep(0.0, 1.0, actor.slide_f)
	var low := lerpf(_crouch * 0.42, 0.66, sl)
	if low > 0.01 or _air > 0.01:
		var feet := {}
		for d: String in ["L", "R"]:
			feet[d] = sk.get_bone_global_pose(_b[d + " Foot"])
		var root: Vector3 = sk.get_bone_pose_position(_b[""])
		sk.set_bone_pose_position(_b[""], root + Vector3(0, -low, -_crouch * 0.05))
		for d: String in ["L", "R"]:
			var f: Transform3D = feet[d]
			var sg := 1.0 if d == "L" else -1.0
			f.origin.x += sg * _crouch * 0.05
			f.origin.z += _crouch * (0.16 if d == "L" else -0.2) * (1.0 - clampf(_speed, 0.0, 1.0))
			f.origin.y += _air * (0.2 if d == "L" else 0.32)
			if sl > 0.0:
				# sliding: one leg stretched out ahead, the other tucked under
				f.origin = f.origin.lerp(Vector3(0.1 * sg, 0.12 if d == "L" else 0.06, 0.86 if d == "L" else 0.3), sl)
			rig.reach("leg" + d, f.origin, Vector3(0.12 * sg, 0.1 + sl * 1.2, 1.0))
			rig.face(_b[d + " Foot"], f.basis)
	var w := actor.weapon()
	var pistol: bool = w.id in ["m1911", "deagle"]
	var small: bool = pistol or w.id == "mac10"
	var pitch := clampf(actor.pitch, -1.2, 1.2)
	var yw := -_leg
	var blade := 0.0 if small else -0.42
	if w.kind == "melee": blade = -0.15 + (0.5 * Motion.bump(_swing, w.wait, 0.25) * _swing_side if _swing >= 0.0 and not _strong else 0.0)
	# spine: square up to the target while keeping a little of the run's sway
	for e: Array in [["Spine1", 0.55], ["Spine2", 1.0]]:
		var b: int = _b[e[0]]
		var goal := _turn((yw + blade) * e[1], pitch * 0.45 * e[1] - 0.1 - _crouch * 0.18 * e[1] + sl * 0.5 * e[1]) * rig.rest[b].basis
		var now := sk.get_bone_global_pose(b).basis
		rig.face(b, now.orthonormalized().slerp(goal.orthonormalized(), 0.86 * k))
	var hg := _turn(yw, pitch * 0.85, 0.06 if not small else 0.0) * rig.rest[_b["Head"]].basis
	rig.face(_b["Head"], sk.get_bone_global_pose(_b["Head"]).basis.orthonormalized().slerp(hg.orthonormalized(), k))
	if not wpn.has("node") or k < 0.35:
		return
	# the gun hangs from the shoulders and points where the fighter aims
	var g := _turn(yw, 0.0) * Basis(Vector3.UP, PI)      # aim frame: -Z forward, +X right
	var gp := g * Basis(Vector3.RIGHT, pitch)
	var neck := sk.get_bone_global_pose(_b["Neck"]).origin
	var off := Vector3(0.075, -0.045, -0.31)
	if small: off = Vector3(0.03, -0.02, -0.5 if pistol else -0.42)
	elif w.id == "rpg7": off = Vector3(0.13, 0.03, -0.24)
	var rx := _kick * 0.1
	var ry := 0.0
	var rz := 0.0
	off.z += _kick * 0.045
	var relaxed := actor.frozen or (actor.last_shot < t - 2.5 and not actor.ads and not actor.alert)
	_low = move_toward(_low, 1.0 if relaxed else 0.0, _delta * 5.0)
	if w.kind != "melee":
		off += Vector3(-0.02, -0.16, 0.05) * _low
		rx -= 0.5 * _low
		ry += 0.35 * _low
	var use := actor.use_t > 0.0
	if use:
		off += Vector3(0.05, -0.22, 0.06)
		rx -= 0.75
	if actor.equip_t > 0.0:
		off.y -= actor.equip_t * 0.5
		rx -= actor.equip_t * 1.5
	var m := {}
	if actor.reload_t > 0.0 and w.kind != "melee":
		m = Motion.refill(w.id, wpn, clampf(1.0 - actor.reload_t / maxf(0.1, w.reload), 0.0, 1.0))
		off += (m.pos as Vector3) * 0.8
		rx += m.rot.x * 0.8
		ry += m.rot.y
		rz += m.rot.z * 0.8
	if wpn.get("mag"):
		wpn.mag.position = (wpn.mag_rest as Vector3) + (m.mag if not m.is_empty() else Vector3.ZERO)
		wpn.mag.visible = m.get("seen", true)
	if wpn.get("bolt"):
		var snap := clampf(_kick * 1.6 - 0.6, 0.0, 1.0) if w.id != "m700" else 0.0
		wpn.bolt.position = (wpn.bolt_rest as Vector3) + Vector3(0, 0, maxf(snap, m.get("bolt", 0.0)) * float(wpn.get("travel", 0.035)))
	var gt := Transform3D(gp * Basis.from_euler(Vector3(rx, ry, rz)), neck + gp * off)
	if w.kind == "melee":
		var q := Motion.blade(w, _strong, _swing_side, _swing)
		q.origin += Vector3(0.0, 0.10 - (0.35 if use else 0.0) - actor.equip_t * 0.6, -0.02)
		gt = Transform3D(gp * q.basis, neck + gp * q.origin)
		if _swing >= 0.0:
			_streak.transform = Transform3D(gp, neck + gp * Vector3(0.0, 0.10, -0.02))
			Motion.trail(_streak.mesh, w, _strong, _swing_side, _swing)
	gun_holder.transform = gt
	var gb := gt.basis
	var steep: float = wpn.get("steep", 0.3)
	if w.kind == "melee":
		rig.grab("R", gt.origin, gb * Vector3(-0.1, -0.9, -0.45), gb * Vector3(0.0, -0.25, -1.0), g * Vector3(0.75, -1.0, 0.35), 0.022, 0.07)
		rig.curl("R", 0.98, 0.92, 0.75)
	else:
		rig.grab("R", gt.origin, gb * Vector3(0.42 if pistol else 0.0, -steep, -0.9 if pistol else -1.0), gb * Vector3(0.05, 1.0, -steep), g * Vector3(0.75, -1.0, 0.35), wpn.get("thick", 0.026), 0.07)
		rig.curl("R", 0.85, 0.45, 0.55)
	var elbow := g * Vector3(-0.55, -1.0, 0.1)
	medkit.visible = use and actor.use_kind == "medkit"
	if use:
		var head := sk.get_bone_global_pose(_b["Head"]).origin
		var at := head + g * Vector3(-0.08, -0.4, -0.3)
		at.y += sin(t * 9.0) * 0.012
		rig.grab("L", at + g * Vector3(-0.07, 0, 0), g * Vector3(0.7, 0.2, -0.3), g * Vector3(0, 1, 0), elbow, 0.03)
		rig.curl("L", 0.5)
		medkit.transform = Transform3D(g * Basis.from_euler(Vector3(-0.3, 0.2, 0)), at)
	elif w.id == "knife":
		rig.grab("L", neck + g * Vector3(-0.17, -0.12, -0.34), g * Vector3(0.35, 0.75, -0.6), g * Vector3(0.75, 0.2, 0.6), elbow, 0.02, 0.07)
		rig.curl("L", 0.72, -1.0, 0.5)
	elif w.kind == "melee":
		rig.grab("L", gt * Vector3(0, 0, 0.115), gb * Vector3(0.1, -0.9, -0.45), gb * Vector3(0.0, -0.25, -1.0), elbow, 0.022, 0.07)
		rig.curl("L", 0.98, -1.0, 0.75)
	elif pistol:
		var a := Vector3(-0.012, -0.018, -0.012)
		if not m.is_empty(): a = m.hand
		rig.grab("L", gt * a, gb * Vector3(0.62, -0.02, -0.75), gb * Vector3(0.0, 1.0, -0.3), elbow, 0.036, 0.07)
		rig.curl("L", 0.75, -1.0, 0.3)
	else:
		var a: Vector3 = wpn.left if m.is_empty() else m.hand
		rig.grab("L", gt * a, gb * Vector3(0.66, 0.12, -0.74), gb * Vector3(-0.74, 0.1, -0.66), elbow, 0.03, 0.075)
		rig.curl("L", 0.62, -1.0, 0.35)
