class_name Fighter extends Node3D
## A human soldier: motion-captured legs, an upper body that aims, hands on the gun, dances, ragdoll death.

const LOOKS := ["soldier", "swat"]
## The two teams to choose from: id, name, one line about them.
const MOGGERS := [["marlo", "MARLO", "Streams every kill. The chat goes wild."], ["elchico", "EL CHICO", "Cheekbones that cut glass. And bullets."], ["clavicle", "CLAVICLE", "Black tie, fresh fade, shoulders like a door."], ["mewtiful", "MEWTIFUL", "Tongue up, chin out, crown on. Does not talk, he mews."]]
const BRAINROT := [["triplet", "TRIPLE T", "Knocks three times. The third one is with the bat."], ["cappuccina", "CAPPUCCINA", "Dances on tiptoe and serves it hot."], ["tralalero", "TRALALERO", "Three legs, three sneakers, too many teeth."], ["chimpanzini", "CHIMPANZINI", "Half ape, half banana, fully armed."]]
const TEAMS := ["MOGGERS", "BRAINROT"]
const TEAM_COL := [Color("ffc94d"), Color("ff6fb0")]
const SCALE := 0.96
## The hollow of the right shoulder on the resting body: here the stock of a rifle sits. CHEST: how far some people stick out there.
const POCKET := Vector3(-0.072, 1.452, 0.084)
const CHEST := {soldier = 0.115, swat = 0.115, triplet = 0.142, cappuccina = 0.042, chimpanzini = 0.135}
## Whose head reaches further forward than a human one: there the zone for head shots does too.
const SNOUT := {tralalero = 0.075}
## animation, name on screen, liveliest moment to start from (seconds), speed
const DANCES := [["dance_wild", "GO WILD", 16.0, 1.2], ["dance_groove", "GROOVE", 9.0, 1.7], ["dance_silly", "SILLY", 7.5, 1.25], ["dance_smooth", "SMOOTH", 5.5, 1.2], ["dance_cool", "COOL MOVES", 21.0, 1.35], ["cheer", "CHEER", 0.0, 1.2], ["clap", "SLOW CLAP", 0.0, 1.0], ["wave", "WAVE", 0.0, 1.0], ["mewing", "MEWING", 0.0, 1.0]]
const MEW := 8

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
var _mew := 0.0               # 1 = the hand is at the jaw
var _mew_t := 0.0
var _disco: OmniLight3D
var _head_c := Vector3.ZERO
var _b := {}
var _overlay: ShaderMaterial
var _glow := 0.0
var _shock: ShaderMaterial    # lightning while paralyzed
var _shocked := false
var _spark_t := 0.0
var _lean := Vector3.ZERO     # the body leans into the way it speeds up, and back when it brakes
var _was := Vector3.ZERO
var _foot := {L = 0.0, R = 0.0}      # how far each foot goes up or down to stand on the ground
var _foot_n := {L = Vector3.UP, R = Vector3.UP}
var _near_wall := 0.0
var _stance := 0.0            # 1 = side on behind a rifle, 0 = facing the target
var _loose: Loose             # a tail, a peel, a third leg
var heft := Heft.new()        # the weight of the weapon
var _was_v := Vector3.ZERO
var _was_look := Vector2.ZERO

static var _moves: AnimationLibrary

static func release() -> void:
	_moves = null

## Everybody of both teams: id -> [team, name, line]
static func cast() -> Dictionary:
	var d := {}
	for t in 2:
		for e: Array in [MOGGERS, BRAINROT][t]: d[e[0]] = [t, e[1], e[2]]
	return d

static func team_of(id: String) -> int:
	return cast().get(id, [0])[0]

static func name_of(id: String) -> String:
	return cast().get(id, [0, id.to_upper()])[1]

## A skin that exists, whatever a settings file or another player says.
static func known(id: Variant) -> String:
	return id if id is String and cast().has(id) else MOGGERS[0][0]

## The skins of one team, without the ones in `taken`.
static func unused(team: int, taken := []) -> Array:
	return [MOGGERS, BRAINROT][team].map(func(e: Array) -> String: return e[0]).filter(func(id: String) -> bool: return not id in taken)

## The same in random order.
static func some(team: int, taken := []) -> Array:
	var l := unused(team, taken)
	l.shuffle()
	return l

static func make(which: String) -> Node3D:
	var n: Node3D = (load("res://assets/fighters/%s.scn" % which) as PackedScene).instantiate()
	for m: MeshInstance3D in n.get_node("Skel").get_children():
		for s in m.mesh.get_surface_count():
			var part: String = m.mesh.surface_get_name(s)
			var tint := Color.WHITE
			if which == "soldier": tint = Color(0.88, 0.96, 1.0) if part == "head" else Color(0.95, 0.98, 0.96)
			elif which == "swat": tint = Color(1.25, 1.27, 1.32)
			m.set_surface_override_material(s, Mats.skin("res://assets/fighters/%s_%s" % [which, part], 1.0, tint))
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
	_head_c = rig.rest[_b["Head"]].basis.orthonormalized().inverse() * Vector3(0, 0.1, 0.02 + SNOUT.get(which, 0.0))
	_loose = Loose.of(rig)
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
			heft.push(Vector3(randf_range(-0.03, 0.03), 0.02, 0.10 + 0.05 * w.kick))
			heft.spin(Vector3(0.35 + 0.22 * w.kick, randf_range(-0.3, 0.3), randf_range(-0.35, 0.35)))
			_eject(w))
	actor.switched.connect(func(i: int) -> void: hold(i))

func _ready() -> void:
	anim.play("idle")
	anim.seek(randf() * 8.0)

## Thin glow around the edge so an enemy never melts into the background.
func outline(c: Color, strength: float) -> void:
	_glow = strength
	if _overlay == null:
		_overlay = ShaderMaterial.new()
		_overlay.shader = load("res://scripts/rim.gdshader")
	_overlay.set_shader_parameter("tint", c)
	_overlay.set_shader_parameter("strength", strength)
	_cover()

func _cover() -> void:
	_mesh.material_overlay = _shock if _shocked else (_overlay if _glow > 0.0 else null)

## Lightning crawls over a paralyzed body.
func _electric(delta: float) -> void:
	var on := actor.stun_t > 0.0 and not actor.dead
	if on != _shocked:
		_shocked = on
		if _shock == null: _shock = Fx.shock(5.0)
		_cover()
	if not on:
		return
	_spark_t -= delta
	if _spark_t <= 0.0:
		_spark_t = randf_range(0.25, 0.6)
		var at := global_position + Vector3(randf_range(-0.25, 0.25), randf_range(0.5, 1.5), randf_range(-0.25, 0.25)) * actor.size
		if not first_person: Fx.burst("blue", at)
		Sfx.play_at("shock", at, -2.0)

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
	heft.take(Weapons.LIST[i].id)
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
	_mew_t = 0.0
	anim.play(clip(id), 0.25)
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

## Something to show off with. Moggers like to mew.
static func show_off(a: Actor) -> int:
	var look_: String = a.body.look if a.body else ""
	return MEW if randf() < (0.4 if MOGGERS.any(func(e: Array) -> bool: return e[0] == look_) else 0.12) else randi() % 6

## The animation behind an emote. Mewing is a calm stance; the hands and the head come from scripts/mew.gd.
static func clip(id: String) -> String:
	return "idle" if id == "mewing" else id

func lights_off() -> void:
	if _disco: _disco.visible = false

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

## `push`: where the shot came from and how hard it was. The part that was hit flies, the rest is dragged along.
func die(push: Vector3, head := false, blast := false) -> void:
	_resting = false
	_shocked = false
	_cover()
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
	var hit := "Head" if head else ("Spine1" if randf() < 0.7 else "Pelvis")
	var side := push.cross(Vector3.UP).normalized() * randf_range(-1.0, 1.0)
	var i := 0
	for pb in _limp.get_children():
		if pb is PhysicalBone3D:
			var n: String = LIMP[i][0]
			i += 1
			var k := 1.0
			if not blast:
				if n == hit: k = 1.9
				elif n == "Spine1" or n == "Pelvis": k = 0.85
				elif "Thigh" in n or "Calf" in n: k = 0.3
				else: k = 0.7
			pb.linear_velocity = actor.velocity * 0.9 + push * k * randf_range(0.85, 1.15) + (Vector3.UP * push.length() * 0.35 if blast else Vector3.ZERO)
			pb.angular_velocity = Vector3.UP.cross(push) * 0.5 * k + side * 1.5 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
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
	r.linear_velocity = actor.velocity * 0.6 + push * 0.5 + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1))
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
	_electric(delta)
	_ground(delta, cm)
	var v := Vector3(actor.velocity.x, 0, actor.velocity.z)
	var lv := Basis(Vector3.UP, -actor.yaw) * v
	_speed = lerpf(_speed, lv.length(), minf(1.0, delta * 12.0))
	_air = move_toward(_air, 0.0 if actor.on_ground() else 1.0, delta * 6.0)
	_kick = move_toward(_kick, 0.0, delta * 6.0)
	heft.turned(clampf(actor.pitch - _was_look.y, -0.3, 0.3), clampf(angle_difference(_was_look.x, actor.yaw), -0.3, 0.3))
	_was_look = Vector2(actor.yaw, actor.pitch)
	heft.hurried((Basis(Vector3.UP, -actor.yaw) * (actor.velocity - _was_v)).limit_length(9.0))
	_was_v = actor.velocity
	heft.step(delta)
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
			want -= 0.12 * _stance
		else:
			want = -0.34 * _stance
		if actor.slide_f > 0.3:
			id = "idle"
			want = 0.0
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
		if emote == "mewing":       # no disco: one cold light that breathes with the beat
			_disco.light_color = Color(0.82, 0.80, 1.0)
			_disco.light_energy = 0.5 + 0.7 * exp(-fposmod(_mew_t, Mew.BEAT) / Mew.BEAT * 3.0)
		if anim.current_animation != clip(emote):
			anim.play(clip(emote), 0.25)
	_mew_t += delta
	_mew = move_toward(_mew, 1.0 if emote == "mewing" else 0.0, delta * 3.4)
	_leg = lerp_angle(_leg, want, minf(1.0, delta * 10.0))
	var s := SCALE * actor.size
	global_transform = Transform3D(Basis(Vector3.UP, actor.yaw + _leg + PI).scaled(Vector3.ONE * s), actor.get_global_transform_interpolated().origin)

## Close fighters put their feet on kerbs, slopes and rubble, and keep the weapon out of the wall.
func _ground(delta: float, cm: Camera3D) -> void:
	var acc := (Vector3(actor.velocity.x, 0, actor.velocity.z) - _was) / maxf(delta, 0.004)
	_was = Vector3(actor.velocity.x, 0, actor.velocity.z)
	_lean = _lean.lerp(acc.limit_length(40.0) * 0.0042, minf(1.0, delta * 7.0))
	if cm == null or cm.global_position.distance_squared_to(global_position) > 324.0 or emote != "" and _aim <= 0.01:
		_foot = {L = 0.0, R = 0.0}
		_near_wall = 0.0
		return
	if Engine.get_process_frames() % 2 == 0:
		return
	var up := Vector3.UP
	for d: String in ["L", "R"]:
		var h := 0.0
		var n := up
		if actor.on_ground() and actor.slide_f < 0.1:
			var p := (global_transform * sk.get_bone_global_pose(_b[d + " Foot"])).origin
			var g := actor.ray(Vector3(p.x, actor.global_position.y + 0.55, p.z), Vector3(p.x, actor.global_position.y - 0.45, p.z), Actor.L_WORLD)
			if g and (g.normal as Vector3).y > 0.6:
				h = clampf((g.position as Vector3).y - actor.global_position.y, -0.32, 0.42)
				n = g.normal
		var k := minf(1.0, delta * 26.0)
		_foot[d] = lerpf(_foot[d], h, k)
		_foot_n[d] = (_foot_n[d] as Vector3).lerp(n, k).normalized()
	var a := actor.eye() - up * 0.15
	var w := actor.ray(a, a + actor.aim() * 1.0, Actor.L_WORLD)
	_near_wall = lerpf(_near_wall, clampf(1.0 - (a.distance_to(w.position) - 0.35) / 0.6, 0.0, 1.0) if w else 0.0, minf(1.0, delta * 20.0))

## A rotation of the aiming body, expressed for the model (which faces +Z).
func _turn(yaw: float, pitch: float, roll := 0.0) -> Basis:
	return Basis(Vector3.UP, yaw + PI) * Basis.from_euler(Vector3(pitch, 0, roll)) * Basis(Vector3.UP, PI)

func pose(delta: float) -> void:
	if _limp_on:
		return
	_pose(delta)
	if _loose:
		var cm := get_viewport().get_camera_3d()
		_loose.follow(delta, sk.global_transform, cm != null and cm.global_position.distance_squared_to(global_position) < Loose.NEAR)
	var hd := sk.get_bone_global_pose(_b["Head"])
	head_off = global_transform * (hd.origin + hd.basis.orthonormalized() * _head_c * actor.big_head) - actor.get_global_transform_interpolated().origin
	_head_t = Time.get_ticks_msec() * 0.001

func _pose(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	sk.set_bone_pose_scale(_b["Head"], Vector3.ONE * actor.big_head)
	gun_holder.visible = _aim > 0.5
	if _aim <= 0.01 or _mew > 0.0 and emote == "mewing":
		medkit.visible = false
		if _mew > 0.0: Mew.pose(self, _mew_t, smoothstep(0.0, 1.0, _mew))
		return
	var k := smoothstep(0.0, 1.0, _aim)
	# crouch: drop the hips but keep the feet where the animation put them
	var sl := smoothstep(0.0, 1.0, actor.slide_f)
	var sink := minf(0.0, minf(_foot.L, _foot.R)) / (SCALE * actor.size)      # the hips follow the lower foot
	var low := lerpf(_crouch * 0.42, 0.66, sl) - sink
	var tilt := (global_basis.orthonormalized().inverse() * _lean) * (1.0 - sl)
	if tilt.length() > 0.004:
		# lean from the feet up; the shoulders and the weapon stay on the target
		var q := Basis(Vector3.UP.cross(tilt).normalized(), minf(tilt.length(), 0.16))
		var hip := sk.get_bone_global_pose(_b[""])
		sk.set_bone_pose_position(_b[""], q * hip.origin)
		rig.face(_b[""], q * hip.basis)
	if low > 0.01 or _air > 0.01 or absf(_foot.L) > 0.01 or absf(_foot.R) > 0.01:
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
			f.origin.y += _air * (0.2 if d == "L" else 0.32) + _foot[d] / (SCALE * actor.size) * (1.0 - _air)
			if sl > 0.0:
				# sliding: one leg stretched out ahead, the other tucked under
				f.origin = f.origin.lerp(Vector3(0.1 * sg, 0.12 if d == "L" else 0.06, 0.86 if d == "L" else 0.3), sl)
			rig.reach("leg" + d, f.origin, Vector3(0.12 * sg, 0.1 + sl * 1.2, 1.0))
			var n: Vector3 = global_basis.orthonormalized().inverse() * (_foot_n[d] as Vector3)
			rig.face(_b[d + " Foot"], (Basis(Quaternion(Vector3.UP, n)) if n.y < 0.999 else Basis.IDENTITY) * f.basis)
	var w := actor.weapon()
	var pistol: bool = w.id in ["m1911", "deagle"]
	var small: bool = pistol or w.id == "mac10"
	var rifle: bool = wpn.has("butt")
	var pitch := clampf(actor.pitch, -1.2, 1.2)
	var yw := -_leg
	_stance = move_toward(_stance, 1.0 if rifle else (0.5 if w.kind == "melee" or w.id == "rpg7" else 0.0), _delta * 4.0)
	var blade := 0.0 if small else (-0.8 if w.id == "shotgun" else -0.62) if rifle else -0.42
	if w.kind == "melee": blade = -0.15 + (0.5 * Motion.bump(_swing, w.wait, 0.25) * _swing_side if _swing >= 0.0 and not _strong else 0.0)
	# spine: square up to the target while keeping a little of the run's sway
	for e: Array in [["Spine1", 0.55], ["Spine2", 1.0]]:
		var b: int = _b[e[0]]
		var goal := _turn((yw + blade - 0.05 * _kick) * e[1], pitch * 0.45 * e[1] - 0.1 - _crouch * 0.18 * e[1] + sl * 0.5 * e[1] + 0.045 * _kick * e[1]) * rig.rest[b].basis          # a shot pushes the right shoulder back
		var now := sk.get_bone_global_pose(b).basis
		rig.face(b, now.orthonormalized().slerp(goal.orthonormalized(), 0.86 * k))
	if actor.stun_t > 0.0: pitch = -0.35 + sin(t * 61.0) * 0.02
	var g := _turn(yw, 0.0) * Basis(Vector3.UP, PI)      # aim frame: -Z forward, +X right
	var gp := g * Basis(Vector3.RIGHT, pitch)
	# behind a rifle the shoulders come up and the cheek goes down to the stock
	var cheek: float = (0.3 if rifle else (0.1 if w.id == "rpg7" else 0.0)) * (1.0 - 0.6 * _low) * k
	if rifle or small:
		rig.shrug("L", g, 0.06 * k, ((0.42 if w.id == "shotgun" else 0.3) if rifle else 0.16) * k)
		rig.shrug("R", g, (0.16 if rifle else 0.06) * k, (0.1 if rifle else 0.16) * k)
	if cheek > 0.0:
		var nb: int = _b["Neck"]
		var ng := _turn(yw + blade * 0.3, pitch * 0.65 - 0.5 * cheek, -cheek * 0.5) * rig.rest[nb].basis
		rig.face(nb, sk.get_bone_global_pose(nb).basis.orthonormalized().slerp(ng.orthonormalized(), k))
	var hg := _turn(yw - cheek * 0.12, pitch * 0.85, -cheek + (sin(t * 77.0) * 0.03 if actor.stun_t > 0.0 else 0.0)) * rig.rest[_b["Head"]].basis
	rig.face(_b["Head"], sk.get_bone_global_pose(_b["Head"]).basis.orthonormalized().slerp(hg.orthonormalized(), k))
	if not wpn.has("node") or k < 0.35:
		return
	# the gun hangs from the shoulders and points where the fighter aims
	var neck := sk.get_bone_global_pose(_b["Neck"]).origin
	var off := Vector3(0.075, -0.045, -0.31)
	if small: off = Vector3(0.03, -0.02, -0.5 if pistol else -0.42)
	elif w.id == "rpg7": off = Vector3(0.145, -0.085, -0.24)      # the tube lies on the shoulder
	var rx := _kick * 0.1 + heft.turn.x
	var ry := heft.turn.y
	var rz := heft.turn.z - heft.turn.y * 0.5
	off += heft.at
	off.z += _kick * 0.045
	var relaxed := actor.frozen or (actor.last_shot < t - 2.5 and not actor.ads and not actor.alert)
	_low = move_toward(_low, 1.0 if relaxed else 0.0, _delta * 5.0)
	if w.kind != "melee":
		if not rifle: off += Vector3(-0.02, -0.16, 0.05) * _low
		rx -= 0.5 * _low
		ry += 0.35 * _low
	var use := actor.use_t > 0.0
	if use:
		off += Vector3(0.05, -0.22, 0.06)
		rx -= 0.75
	if _near_wall > 0.01 and w.kind != "melee":
		off += Vector3(0.0, -0.05, 0.17) * _near_wall
		rx += 0.35 * _near_wall
	if actor.stun_t > 0.0:      # cramped and shaking
		off += Vector3(sin(t * 71.0), sin(t * 83.0), sin(t * 59.0)) * 0.006 + Vector3(-0.02, -0.12, 0.08)
		rx += -0.6 + sin(t * 67.0) * 0.03
		ry += 0.3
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
	if rifle:
		# everything turns around the stock, and the stock stays in the shoulder
		var sp := sk.get_bone_global_pose(_b["Spine2"])
		var at := POCKET
		at.z = CHEST.get(look, POCKET.z)
		at = sp * (rig.rest[_b["Spine2"]].affine_inverse() * at)
		gt.origin = at + gp * (off - Vector3(0.075, -0.045, -0.31)) - gt.basis * (wpn.butt as Vector3)
	if w.kind == "melee":
		var q := Motion.blade(w, _strong, _swing_side, _swing)
		q.origin += Vector3(0.0, 0.10 - (0.35 if use else 0.0) - actor.equip_t * 0.6, -0.02)
		gt = Transform3D(gp * q.basis, neck + gp * q.origin)
		if _swing >= 0.0:
			_streak.transform = Transform3D(gp, neck + gp * Vector3(0.0, 0.10, -0.02))
			Motion.trail(_streak.mesh, w, _strong, _swing_side, _swing)
	gun_holder.transform = gt
	var pole := g * (Vector3(0.5, -1.0, 0.25) if rifle else Vector3(0.75, -1.0, 0.35))
	var own := Grips.of(rig, w.id, "R")
	var far: float = m.get("reach", 0.0)
	if far > 0.0: rig.hold("R", gt, own, pole, Vector3(0.0, 0.0, float(wpn.travel) * float(m.bolt)) * far, Grips.of(rig, w.id, "B"), far)
	else: rig.hold("R", gt, own, pole)
	var elbow := g * Vector3(-0.55, -1.0, 0.1)
	medkit.visible = use and actor.use_kind == "medkit"
	if use:
		var head := sk.get_bone_global_pose(_b["Head"]).origin
		var at := head + g * Vector3(-0.08, -0.4, -0.3)
		at.y += sin(t * 9.0) * 0.012
		medkit.transform = Transform3D(g * Basis.from_euler(Vector3(-0.3, 0.2, 0)), at)
		rig.hold("L", medkit.transform, Grips.of(rig, "gear", "kit"), elbow)
	elif w.id == "knife":
		rig.grab("L", neck + g * Vector3(-0.17, -0.12, -0.34), g * Vector3(0.35, 0.75, -0.6), g * Vector3(0.75, 0.2, 0.6), elbow, 0.02, 0.07)
		rig.fingers("L", Grips.bare(rig, "L", "guard"))
	elif not m.is_empty():
		var way := Grips.way(rig, w.id, wpn, m, clampf(1.0 - actor.reload_t / maxf(0.1, w.reload), 0.0, 1.0))
		rig.hold("L", gt, way[0], g * Vector3(-0.4, -1.0, 0.05), way[3], way[1], way[2])
	else:
		var a := Grips.of(rig, w.id, "L")
		var by := Vector3.ZERO
		if rifle:          # an arm that is too short takes the fore-end further back
			by.z = minf(1.15 * rig.short("L", gt * (a[0] as Vector3), 0.98 if w.id == "shotgun" else 0.9), maxf(0.0, (wpn.mag_hold as Vector3).z - 0.05 - (wpn.left as Vector3).z))
		rig.hold("L", gt, a, g * Vector3(-0.4, -1.0, 0.05), by)
