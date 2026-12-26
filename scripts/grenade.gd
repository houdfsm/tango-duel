class_name Grenade extends RigidBody3D

var thrower: Actor
var fuse := 2.1
var _blink: MeshInstance3D

func _ready() -> void:
	add_to_group("frag")
	collision_layer = 8
	collision_mask = 1
	mass = 0.5
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.38
	pm.friction = 0.7
	physics_material_override = pm
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.07
	c.shape = s
	add_child(c)
	add_child(Weapons.gear("frag_body"))
	var b := MeshKit.new()
	b.ball(Mats.glow(Color(1, 0.1, 0.05), 6.0), Vector3.ONE * 0.008, MeshKit.at(0, 0.058, 0), 8, 6)
	_blink = b.node()
	add_child(_blink)
	body_entered.connect(func(_b: Node) -> void:
		if linear_velocity.length() > 1.5:
			Sfx.play_at("bounce", global_position, -6.0))

func _physics_process(delta: float) -> void:
	fuse -= delta
	_blink.visible = fmod(fuse, 0.3 if fuse > 0.8 else 0.12) > 0.06
	if fuse <= 0.0:
		if is_instance_valid(thrower) and not thrower.remote:
			Projectile.explode(global_position + Vector3.UP * 0.1, thrower, 90.0, 6.5, "GRENADE")
		queue_free()
