class_name Grenade extends RigidBody3D

var thrower: Actor
var fuse := 2.1
var _blink: MeshInstance3D

func _ready() -> void:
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
	var k := MeshKit.new()
	var g := Mats.flat(Color(0.16, 0.2, 0.12), 0.3, 0.5, 0.3)
	k.ball(g, Vector3(0.055, 0.068, 0.055), Transform3D.IDENTITY, 16, 10)
	for i in 5:
		k.lathe(g, [Vector2(0.054, -0.004), Vector2(0.0595, 0), Vector2(0.054, 0.004)], MeshKit.at(0, -0.04 + i * 0.02, 0, PI / 2), 14)
	k.box(Mats.flat(Color(0.5, 0.5, 0.5), 1.0, 0.3), Vector3(0.026, 0.04, 0.026), MeshKit.at(0, 0.08, 0))
	k.box(Mats.flat(Color(0.5, 0.5, 0.5), 1.0, 0.3), Vector3(0.014, 0.09, 0.006), MeshKit.at(0.04, 0.05, 0, 0, 0, 0.35))
	add_child(k.node())
	var b := MeshKit.new()
	b.ball(Mats.glow(Color(1, 0.1, 0.05), 9.0), Vector3.ONE * 0.016, MeshKit.at(0, 0.105, 0), 8, 6)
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
			Projectile.explode(global_position + Vector3.UP * 0.1, thrower, 105.0, 6.0, "GRENADE")
		queue_free()
