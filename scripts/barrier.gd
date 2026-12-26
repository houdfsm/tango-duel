class_name Barrier extends StaticBody3D
## Folding steel wall with a window of armoured glass.

const HP := 420.0
var hp := HP
var life := 45.0
var wid := -1                  # number shared by every player online
var _vis: Node3D
var _hot: OmniLight3D

func _ready() -> void:
	add_to_group("barrier")
	collision_layer = Actor.L_WORLD | 16
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i: int in [-1, 0, 1]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(0.84, 1.62, 0.12)
		c.shape = s
		c.transform = Transform3D(Basis(Vector3.UP, i * -0.16), Vector3(i * 0.835, 0.81, absf(i) * 0.065))
		add_child(c)
	_vis = Weapons.gear("gear_wall")
	add_child(_vis)

## Unfolds with a clank.
func pop() -> void:
	Sfx.play_at("deploy", global_position, 2.0, 0.8)
	_vis.scale = Vector3(0.25, 0.5, 1.0)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_vis, "scale", Vector3.ONE, 0.26)
	for x: float in [-0.8, 0.0, 0.8]:
		Fx.burst("dust", global_transform * Vector3(x, 0.1, 0))

func absorb(d: float, told := false) -> void:
	if Net.game and not told:
		Net.tell("absorb", [wid, d])
	hp -= d
	Sfx.play_at("impact%d" % (randi() % 4), global_position + Vector3.UP, -4.0, 1.25)
	# it leans back the more it has taken
	_vis.rotation.x = -0.12 * (1.0 - clampf(hp / HP, 0.0, 1.0))
	if hp <= 0.0:
		_die()

func _process(delta: float) -> void:
	life -= delta
	if life < 2.0:
		_vis.position.y = -1.7 * (1.0 - life / 2.0)      # folds into the ground at the end
	if life <= 0.0:
		_die()

func _die() -> void:
	if is_queued_for_deletion():
		return
	if hp <= 0.0:
		Sfx.play_at("shield_break", global_position, 0.0, 0.7)
		for x: float in [-0.8, 0.0, 0.8]:
			Fx.burst("debris", global_transform * Vector3(x, 1.0, 0))
			Fx.burst("dust", global_transform * Vector3(x, 0.6, 0))
	queue_free()
