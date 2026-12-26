extends Node
## Draws the weapon pictures and the five mini maps into assets/ui. Run it again after changing a map or a weapon:
## godot --path . res://tools/bake_ui.tscn -- --nosave
const N := 576                # pixels across a map
const S := 2                  # samples per pixel in each direction

func _ready() -> void:
	for i in Weapons.LIST.size():
		await _gun(i)
	if not Game.args.has("guns"):
		for i in Arena.MAPS.size():
			await _map(i)
	print("BAKED")
	Game.quit()

func _gun(i: int) -> void:
	var v := SubViewport.new()
	v.size = Vector2i(768, 320)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Armory.stage(v)
	for l in v.find_children("*", "DirectionalLight3D", true, false): l.light_energy *= 1.7
	var g: Node3D = Weapons.build(i).node
	var b := Armory.bounds(g)
	g.position = -b.get_center()
	v.add_child(g)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = maxf(b.size.y, b.size.z * 320.0 / 768.0) * 1.05
	c.position = Vector3(3, 0, 0)
	c.rotation.y = PI / 2
	v.add_child(c)
	c.make_current()
	for k in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(384, 160, Image.INTERPOLATE_LANCZOS)
	im.save_png("res://assets/ui/%s.png" % Weapons.LIST[i].id)
	v.queue_free()

## A floor plan, felt out with boxes: walls light, low cover grey, roofed rooms darker than the open ground.
func _map(i: int) -> void:
	Game.cfg.map = i
	var a := Arena.new(i)
	add_child(a)
	for k in 4: await get_tree().physics_frame
	var sp := a.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	var step := Arena.H * 2.0 / (N * S)
	var feel := func(x: float, z: float, y0: float, y1: float) -> bool:
		box.size = Vector3(step, y1 - y0, step)
		q.transform = Transform3D(Basis.IDENTITY, Vector3(x, (y0 + y1) * 0.5, z))
		return not sp.intersect_shape(q, 1).is_empty()
	var im := Image.create(N * S, N * S, false, Image.FORMAT_RGBA8)
	for py in N * S:
		for px in N * S:
			var x := -Arena.H + (px + 0.5) * step
			var z := -Arena.H + (py + 0.5) * step
			var c := Color(0.27, 0.3, 0.32, 0.8)
			if feel.call(x, z, 1.55, 1.75) and feel.call(x, z, 0.5, 0.8): c = Color(0.86, 0.89, 0.92, 1.0)
			elif feel.call(x, z, 0.35, 1.5): c = Color(0.52, 0.56, 0.6, 1.0)
			elif feel.call(x, z, 1.8, 7.0): c = Color(0.13, 0.15, 0.17, 0.92)
			im.set_pixel(px, py, c)
	im.resize(N, N, Image.INTERPOLATE_BILINEAR)
	im.save_png("res://assets/ui/map%d.png" % i)
	a.queue_free()
	for k in 3: await get_tree().physics_frame
