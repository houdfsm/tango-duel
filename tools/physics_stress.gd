extends SceneTree
## Throws hundreds of robot parts and grenades around a map and reports any body that goes invalid.
## godot --headless --path . -s tools/physics_stress.gd -- --map=1
func _init() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	var fx: Node = root.get_node("Fx")
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	var arena: Node3D = load("res://scripts/arena.gd").new(game.cfg.map)
	holder.add_child(arena)
	fx.setup(holder)
	var a: CharacterBody3D = load("res://scripts/actor.gd").new()
	holder.add_child(a)
	var rb: Node3D = load("res://scripts/robot.gd").new(a, Color.RED)
	holder.add_child(rb)
	rb.hold(0)
	await physics_frame
	await process_frame
	var bodies: Array = []
	var bad := 0
	var made := 0
	for wave in 22:
		a.global_position = Vector3(randf_range(-21, 21), randf_range(0.1, 5.0), randf_range(-21, 21))
		a.reset_physics_interpolation()
		a.velocity = Vector3(randf_range(-9, 9), randf_range(-5, 7), randf_range(-9, 9))
		await process_frame
		rb.visible = true
		rb.shatter(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized())
		for i in 6:
			a.items.grenade = 5
			a.frozen = false
			a.yaw = randf() * TAU
			a.pitch = randf_range(-1, 0.6)
			a.throw_grenade()
		for n in fx.root.get_children():
			if n is RigidBody3D and not n.has_meta("s"):
				n.set_meta("s", n.global_position)
				bodies.append(n)
				made += 1
		for t in 60:
			await physics_frame
			for b in bodies:
				if is_instance_valid(b) and not b.has_meta("bad"):
					if b.global_position.is_finite() and b.linear_velocity.is_finite():
						b.set_meta("p", b.global_position)
						b.set_meta("v", b.linear_velocity)
						b.set_meta("w", b.angular_velocity)
					else:
						b.set_meta("bad", 1)
						bad += 1
						if bad < 5:
							print("BAD ", b.get_class(), " start=", b.get_meta("s"), " last=", b.get_meta("p"), " v=", b.get_meta("v"), " w=", b.get_meta("w"))
	print("STRESS map=%d bodies=%d bad=%d" % [game.cfg.map, made, bad])
	quit()
