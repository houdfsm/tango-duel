class_name Pickup extends Node3D

const COLORS := {drink = Color(0.15, 0.65, 1.0), medkit = Color(1.0, 0.25, 0.25), health = Color(0.3, 1.0, 0.45), ammo = Color(1.0, 0.7, 0.2), barrier = Color(0.5, 0.45, 1.0), grenade = Color(0.7, 1.0, 0.25)}
var kind := "drink"
var ready_now := true
var fighters: Array = []
var idx := -1                  # online: its number, and the host decides who was first
var _asked := 0.0
var _vis: Node3D
var _respawn := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var col: Color = COLORS[kind]
	var ring := MeshKit.new()
	ring.lathe(Mats.glow(col, 3.0), [Vector2(0.36, -0.012), Vector2(0.4, -0.012), Vector2(0.4, 0.012), Vector2(0.36, 0.012)], MeshKit.at(0, 0.02, 0, PI / 2), 32)
	var rn := ring.node()
	rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rn)
	_vis = Node3D.new()
	_vis.position.y = 0.6
	add_child(_vis)
	match kind:
		"drink":
			var b := Props.bottle("drink")
			b.scale = Vector3.ONE * 1.8
			_vis.add_child(b)
		"medkit", "health":
			var b := Props.bottle("medkit")
			b.scale = Vector3.ONE * 1.8
			_vis.add_child(b)
		"ammo":
			var p: Node3D = load("res://assets/models/ammo_box/ammo_box.gltf").instantiate()
			p.scale = Vector3.ONE * 1.7
			p.position.y = -0.15
			_vis.add_child(p)
		"barrier":
			var k := MeshKit.new()
			k.box(Mats.flat(Color(0.1, 0.11, 0.13), 0.8, 0.35), Vector3(0.36, 0.1, 0.12), Transform3D.IDENTITY, 0.02)
			k.box(Mats.glow(col, 4.0), Vector3(0.3, 0.02, 0.125), Transform3D.IDENTITY, 0.0)
			k.box(Mats.glass(col, 0.35, 1.0), Vector3(0.3, 0.26, 0.015), MeshKit.at(0, 0.18, 0), 0.0)
			_vis.add_child(k.node())
		"grenade":
			var k := MeshKit.new()
			for x in [-0.07, 0.07]:
				k.ball(Mats.flat(Color(0.16, 0.2, 0.12), 0.3, 0.5), Vector3(0.075, 0.09, 0.075), MeshKit.at(x, 0, 0), 14, 10)
				k.box(Mats.flat(Color(0.5, 0.5, 0.5), 1.0, 0.3), Vector3(0.035, 0.06, 0.035), MeshKit.at(x, 0.1, 0))
			_vis.add_child(k.node())
	for g in _vis.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = 45.0

func reset() -> void:
	ready_now = true
	visible = true

func _process(delta: float) -> void:
	if ready_now:
		_vis.rotation.y += delta * 1.6
		_vis.position.y = 0.62 + sin(Time.get_ticks_msec() * 0.002 + position.x) * 0.06

func _physics_process(delta: float) -> void:
	if not ready_now:
		_respawn -= delta
		if _respawn <= 0.0:
			reset()
		return
	_asked -= delta
	for a: Actor in fighters:
		if a.dead or a.frozen or a.global_position.distance_squared_to(global_position) >= 1.3:
			continue
		if idx >= 0:
			if _asked <= 0.0 and a.wants(kind):
				_asked = 0.5
				Net.game.ask_pickup(idx, a)
		elif a.give(kind):
			gone()
			return

func gone() -> void:
	ready_now = false
	visible = false
	_respawn = 25.0
	Fx.burst("blue", global_position + Vector3.UP * 0.5)
