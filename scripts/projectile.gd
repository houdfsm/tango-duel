class_name Projectile extends Node3D
## Rockets and plasma bolts: swept ray per physics tick, so fast shots never tunnel.

var owner_actor: Actor
var w: Dictionary
var vel: Vector3
var life := 4.0
var _start: Vector3
static var _meshes := {}

func launch(a: Actor, weapon: Dictionary, from: Vector3, dir: Vector3) -> void:
	owner_actor = a
	w = weapon
	vel = dir * float(w.speed)
	_start = from
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if not _meshes.has(w.kind):
		var k := MeshKit.new()
		if w.kind == "plasma":
			k.ball(Mats.glow(Color(0.15, 0.7, 1.0), 9.0), Vector3(0.05, 0.05, 0.22), Transform3D.IDENTITY, 10, 8)
		else:
			k.lathe(Mats.flat(Color(0.25, 0.3, 0.18), 0.2, 0.5), [Vector2(0, -0.3), Vector2(0.05, -0.18), Vector2(0.05, 0.15), Vector2(0.03, 0.2)], Transform3D.IDENTITY, 14)
			k.ball(Mats.glow(Color(1, 0.55, 0.15), 12.0), Vector3(0.06, 0.06, 0.24), MeshKit.at(0, 0, 0.32), 10, 8)
		_meshes[w.kind] = k.mesh()
	if w.kind == "rocket":
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.6, 0.25)
		l.omni_range = 6.0
		l.light_energy = 2.0
		add_child(l)
	var n := MeshInstance3D.new()
	n.mesh = _meshes[w.kind]
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _ready() -> void:
	global_transform = Transform3D(Fx.facing(vel.normalized()), _start)
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0 or not is_instance_valid(owner_actor):
		queue_free()
		return
	var a := global_position
	var b := a + vel * delta
	var h := owner_actor.ray(a, b)
	if not h:
		global_position = b
		if w.kind == "rocket" and Engine.get_physics_frames() % 3 == 0:
			Fx.burst("dust", a, -vel.normalized())
		return
	if owner_actor.remote:
		pass            # its owner decides what it hit; the explosion arrives as a message
	elif w.kind == "rocket":
		explode(h.position + h.normal * 0.15, owner_actor, w.dmg, 5.2, w.name)
	elif h.collider.has_meta("actor"):
		var hd: bool = h.collider.get_meta("head")
		owner_actor.stats.hits += 1
		owner_actor._land(h.collider.get_meta("actor"), w.dmg * (w.head if hd else 1.0), hd, h.position)
	else:
		if h.collider.has_method("absorb"):
			h.collider.absorb(w.dmg)
		Fx.burst("blue", h.position, h.normal)
		Sfx.play_at("shield_hit", h.position, -10.0)
	queue_free()

const ZAP_R := 5.5

## A paralyze grenade goes off. Every computer decides for the fighters that belong to it, so nobody is
## caught somewhere they never were on their own screen. `told`: somebody else threw it.
static func zap(pos: Vector3, by: Actor, told := false) -> void:
	Fx.zap(pos)
	if not told: by._tell("zap", [by.aid, pos])
	for v: Actor in [by] + by.foes:
		if v == null or v.dead:
			continue
		var c := v.global_position + Vector3.UP * 0.9 * v.size
		if c.distance_to(pos) > ZAP_R or by.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos, c, Actor.L_WORLD)):
			continue
		if v != by and not told and v.stun_t <= 0.0 and v.stun_safe <= 0.0: by.caught.emit(v)
		v.paralyze()

static func explode(pos: Vector3, by: Actor, dmg: float, radius: float, wname: String) -> void:
	Fx.boom(pos)
	by._tell("boom", [by.aid, pos])
	for b in by.get_tree().get_nodes_in_group("barrier"):
		if b.global_position.distance_to(pos) < radius:
			b.absorb(dmg)
	for v: Actor in [by] + by.foes:
		if v == null or v.dead:
			continue
		var c := v.global_position + Vector3.UP * 0.9 * v.size
		var d := c.distance_to(pos)
		if d > radius or by.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos, c, Actor.L_WORLD)):
			continue
		var f := 1.0 - pow(d / radius, 1.5) * 0.85
		var push := (c - pos).normalized() * 9.0 * f + Vector3.UP * 3.0 * f
		var on := v.shield > 0.0
		var am := dmg * f * (0.45 if v == by else by.dmg_mult)
		v.take(am, by, wname, false, pos, push)
		if v != by:
			by.stats.dmg += am
			by.stats.hits += 1
			by.dealt.emit(am, false, v.dead, c, on)
