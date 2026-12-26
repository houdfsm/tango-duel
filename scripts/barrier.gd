class_name Barrier extends StaticBody3D
## Deployable shield wall.

const HP := 260.0
var hp := HP
var life := 16.0
var wid := -1                  # number shared by every player online
var _vis: Node3D
var _pane: MeshInstance3D
var _mat: StandardMaterial3D

func _ready() -> void:
	add_to_group("barrier")
	collision_layer = Actor.L_WORLD | 16
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.5, 1.75, 0.12)
	c.shape = s
	c.position.y = 0.875
	add_child(c)
	_vis = Node3D.new()
	add_child(_vis)
	var k := MeshKit.new()
	var fr := Mats.flat(Color(0.1, 0.11, 0.13), 0.8, 0.35, 0.15)
	var gl := Mats.glow(Color(0.15, 0.75, 1.0), 5.0)
	k.box(fr, Vector3(2.6, 0.13, 0.24), MeshKit.at(0, 0.065, 0), 0.03)
	k.box(gl, Vector3(2.3, 0.02, 0.05), MeshKit.at(0, 0.135, 0), 0.0)
	for x in [-1, 1]:
		k.box(fr, Vector3(0.12, 1.75, 0.14), MeshKit.at(1.24 * x, 0.875, 0), 0.03)
		k.box(gl, Vector3(0.02, 1.4, 0.15), MeshKit.at(1.24 * x, 0.95, 0), 0.0)
		k.box(fr, Vector3(0.1, 0.1, 0.7), MeshKit.at(1.1 * x, 0.05, 0), 0.02)
	_vis.add_child(k.node())
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(0.2, 0.65, 1.0, 0.28)
	_mat.emission_enabled = true
	_mat.emission = Color(0.15, 0.6, 1.0)
	_mat.emission_energy_multiplier = 0.7
	_mat.roughness = 0.1
	_mat.rim_enabled = true
	var b := BoxMesh.new()
	b.size = Vector3(2.36, 1.62, 0.03)
	b.material = _mat
	_pane = MeshInstance3D.new()
	_pane.mesh = b
	_pane.position.y = 0.94
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(_pane)

func pop() -> void:
	Sfx.play_at("deploy", global_position, 2.0)
	_vis.scale = Vector3(1, 0.05, 1)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_vis, "scale", Vector3.ONE, 0.28)

func absorb(d: float, told := false) -> void:
	if Net.game and not told:
		Net.tell("absorb", [wid, d])
	hp -= d
	_mat.emission_energy_multiplier = 3.5
	Sfx.play_at("shield_hit", global_position + Vector3.UP, -8.0)
	if hp <= 0.0:
		_die()

func _process(delta: float) -> void:
	life -= delta
	var f := clampf(hp / HP, 0.0, 1.0)
	_mat.emission_energy_multiplier = lerpf(_mat.emission_energy_multiplier, 0.7, delta * 8.0)
	_mat.emission = Color(1.0, 0.25, 0.15).lerp(Color(0.15, 0.6, 1.0), f)
	if life < 2.0:
		_pane.visible = fmod(life, 0.24) > 0.1
	if life <= 0.0:
		_die()

func _die() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play_at("shield_break", global_position, 0.0)
	for x in [-0.8, 0.0, 0.8]:
		Fx.burst("blue", global_transform * Vector3(x, 1.0, 0))
	queue_free()
