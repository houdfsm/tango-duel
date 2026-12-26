extends Node
## Draws the pictures of weapons and fighters and the five mini maps into assets/ui. Run it again after changing one of them:
## godot --path . res://tools/bake_ui.tscn -- --nosave   (--only=NAME,NAME for single pictures, --guns to leave out the maps, --faces for the fighters alone)
const N := 576                # pixels across a map
const S := 2                  # samples per pixel in each direction

func _ready() -> void:
	for e: Array in Fighter.MOGGERS + Fighter.BRAINROT:
		await _portrait("skin_" + e[0], e[0], Vector2i(300, 340))
		await _portrait("face_" + e[0], e[0], Vector2i(96, 96))
		await _emotes(e[0])
	if Game.args.has("faces"):
		print("BAKED")
		Game.quit()
		return
	for i in Weapons.LIST.size():
		await _pic(Weapons.LIST[i].id, Weapons.build(i).node, Vector2i(384, 160), Vector3(1, 0, 0))
	await _pic("gear_plate", Weapons.gear("gear_plate"), Vector2i(128, 128), Vector3(-0.35, 0.12, 1.0), true)
	await _pic("gear_medkit", Weapons.gear("gear_medkit"), Vector2i(128, 128), Vector3(-0.35, 0.25, 1.0), true)
	await _pic("gear_wall", Weapons.gear("gear_wall"), Vector2i(128, 128), Vector3(0.45, 0.25, 1.0), true)
	await _pic("gear_frag", Weapons.gear("frag_body"), Vector2i(128, 128), Vector3(1.0, 0.1, 0.35), true)
	await _pic("gear_stun", Weapons.gear("gear_stun"), Vector2i(128, 128), Vector3(1.0, 0.1, 0.7), true)
	if not Game.args.has("guns"):
		for i in Arena.MAPS.size():
			await _map(i)
	print("BAKED")
	Game.quit()

func _skip(name: String) -> bool:
	return Game.args.has("only") and name not in str(Game.args.only).split(",")

## `from`: the side the camera stands on. `icon`: bright and almost without colour, to read well on the screen.
func _pic(name: String, g: Node3D, size: Vector2i, from: Vector3, icon := false) -> void:
	if _skip(name): return
	var v := SubViewport.new()
	v.size = size * 2
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Armory.stage(v)
	for l in v.find_children("*", "DirectionalLight3D", true, false): l.light_energy *= 1.7
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.basis = Basis.looking_at(-from.normalized(), Vector3.UP)
	c.position = from.normalized() * 4.0
	var hold := Node3D.new()
	hold.add_child(g)
	var b := Armory.bounds(hold)
	g.position -= b.get_center()
	v.add_child(hold)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for i in 8:
		var q := c.basis.inverse() * (b.get_endpoint(i) - b.get_center())
		lo = lo.min(Vector2(q.x, q.y))
		hi = hi.max(Vector2(q.x, q.y))
	c.size = maxf(hi.y - lo.y, (hi.x - lo.x) * float(size.y) / size.x) * 1.05
	v.add_child(c)
	c.make_current()
	for k in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	if icon:
		im.adjust_bcs(1.0, 1.0, 0.25)
		for y in size.y:
			for x in size.x:
				var q := im.get_pixel(x, y)
				var l := clampf(0.30 + pow(q.get_luminance(), 0.62) * 1.05, 0.0, 1.0)
				im.set_pixel(x, y, Color(l, l, l, q.a))
	im.save_png("res://assets/ui/%s.png" % name)
	v.queue_free()

## How wide the face picture is (metres) and how far its middle is above the head bone, for heads that are not human.
const HEADS := {triplet = [0.62, 0.1], cappuccina = [0.5, 0.05], tralalero = [0.66, 0.02], chimpanzini = [0.52, 0.03]}

## A fighter from the chest up with a rifle in hand, or only the face.
func _portrait(name: String, id: String, size: Vector2i) -> void:
	if _skip(name): return
	var v := SubViewport.new()
	v.size = size * 2
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Armory.stage(v)
	for l in v.find_children("*", "DirectionalLight3D", true, false):
		l.basis = Basis(Vector3.UP, PI) * l.basis
		l.light_energy *= 0.6 * float(DIM.get(id, 1.0))
	var a := Actor.new()
	v.add_child(a)
	a.set_physics_process(false)
	var f := Fighter.new(a, id)
	v.add_child(f)
	f.hold(Weapons.index_of("m4a1"))
	a.cur = Weapons.index_of("m4a1")
	var c := Camera3D.new()
	c.fov = 14.0
	v.add_child(c)
	c.make_current()
	for k in 40: await get_tree().process_frame
	var h: Array = HEADS.get(id, [0.4, 0.02])
	var face := name.begins_with("face")
	var at := Vector3(0, a.global_position.y + f.head_off.y + float(h[1]), 0) if face else Vector3(0.02, 1.36, 0)
	var tall: float = h[0] if face else 1.06
	c.position = at + Vector3(-0.42, 0.06, -1.0).normalized() * tall * 0.5 / tan(deg_to_rad(c.fov * 0.5))
	c.look_at(at)
	var im: Image
	for k in 40:        # the graphics card may still be busy preparing the skin: wait until there is somebody to see
		await get_tree().create_timer(0.15).timeout
		await RenderingServer.frame_post_draw
		im = v.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		if im.get_used_rect().get_area() > size.x * size.y: break
	im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	im.save_png("res://assets/ui/%s.png" % name)
	v.queue_free()

## When each emote looks most like itself (seconds after it began), for the emote wheel.
const DIM := {cappuccina = 0.68}          # white porcelain and white lace need less light
const BEST := {dance_wild = 0.75, dance_groove = 0.75, dance_silly = 2.5, dance_smooth = 1.75, dance_cool = 0.75, cheer = 1.3, clap = 1.5, wave = 1.25, mewing = 3.4}

## All emotes of one fighter in one picture, three in a row (see scripts/wheel.gd).
func _emotes(id: String) -> void:
	var name := "emotes_" + id
	if _skip(name): return
	var v := SubViewport.new()
	v.size = Vector2i(Wheel.CELL, Wheel.CELL) * 3
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	Armory.stage(v)
	for l in v.find_children("*", "DirectionalLight3D", true, false):
		l.basis = Basis(Vector3.UP, PI) * l.basis
		l.light_energy *= 0.75 * float(DIM.get(id, 1.0))
	var a := Actor.new()
	v.add_child(a)
	a.set_physics_process(false)
	var f := Fighter.new(a, id)
	v.add_child(f)
	var c := Camera3D.new()
	c.fov = 12.0
	v.add_child(c)
	c.make_current()
	await get_tree().create_timer(1.5).timeout
	var all := Image.create(Wheel.CELL * 3, Wheel.CELL * ceili(Fighter.DANCES.size() / 3.0), false, Image.FORMAT_RGBA8)
	for i in Fighter.DANCES.size():
		var e: String = Fighter.DANCES[i][0]
		f.dance(e)
		f.lights_off()
		await get_tree().create_timer(BEST[e]).timeout
		await RenderingServer.frame_post_draw
		# the dances wander about: the camera looks at the hips
		var hip := (f.global_transform * f.sk.get_bone_global_pose(f.sk.find_bone("Bip01 Pelvis"))).origin
		var near := e == "mewing"
		var at := Vector3(hip.x, a.global_position.y + (1.42 if near else 1.24), hip.z)
		var tall := 1.05 if near else 1.8
		c.position = at + Vector3(-0.28, 0.10, -1.0).normalized() * tall * 0.5 / tan(deg_to_rad(c.fov * 0.5))
		c.look_at(at)
		for k in 2: await RenderingServer.frame_post_draw
		var im := v.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(Wheel.CELL, Wheel.CELL, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(im, Rect2i(0, 0, Wheel.CELL, Wheel.CELL), Vector2i(i % 3, i / 3) * Wheel.CELL)
	all.save_png("res://assets/ui/%s.png" % name)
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
