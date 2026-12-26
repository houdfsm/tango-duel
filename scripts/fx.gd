extends Node
## Pooled visual effects: nothing is allocated while shooting.

var root: Node3D
var cam_shake := 0.0
var _pools := {}
var _idx := {}
var _tracers: Array = []
var _decals: Array[Decal] = []
var _di := 0
var _max_decals := 48
var _flash: Array[OmniLight3D] = []
var _fi := 0
var _cases: Array = []         # empty cartridges in the air
var _ci := 0
var _flares: Array[MeshInstance3D] = []
var _fl_i := 0
var _flare_tex: Texture2D
var _domes: Array[MeshInstance3D] = []      # the blast of a paralyze grenade
var _do_i := 0
var _dot: Texture2D
var _hole: Texture2D
var _scorch: Texture2D

func _ready() -> void:
	_dot = _radial([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)], [0.0, 0.45, 1.0])
	_hole = _radial([Color(0.01, 0.01, 0.01, 1), Color(0.03, 0.03, 0.03, 0.95), Color(0.2, 0.19, 0.18, 0.5), Color(0.2, 0.19, 0.18, 0)], [0.0, 0.3, 0.45, 1.0])
	_scorch = _radial([Color(0.01, 0.01, 0.01, 0.92), Color(0.02, 0.02, 0.02, 0.6), Color(0.03, 0.03, 0.03, 0)], [0.0, 0.5, 1.0])

func _radial(cols: Array, offs: Array) -> Texture2D:
	var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	var g := Gradient.new()
	g.colors = PackedColorArray(cols)
	g.offsets = PackedFloat32Array(offs)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, g.sample(minf(1.0, Vector2(x - 31.5, y - 31.5).length() / 31.5)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func clear() -> void:
	root = null
	_pools.clear()
	_idx.clear()
	_tracers.clear()
	_decals.clear()
	_flash.clear()
	_cases.clear()
	_flares.clear()
	_domes.clear()
	cam_shake = 0.0

func setup(r: Node3D) -> void:
	clear()
	root = Node3D.new()
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	r.add_child(root)
	_pool("spark", 10, 14, 0.35, 0.035, Color(1, 0.65, 0.25), 6.0, 7.0, -14.0, 40.0, true)
	_pool("dust", 10, 10, 0.7, 0.28, Color(0.55, 0.52, 0.48, 0.35), 0.0, 1.6, 0.5, 35.0, false)
	_pool("blue", 6, 16, 0.4, 0.03, Color(0.3, 0.8, 1.0), 2.5, 5.0, -4.0, 180.0, true)
	_pool("muzzle", 6, 6, 0.05, 0.1, Color(1, 0.72, 0.35), 3.0, 5.0, 0.0, 22.0, false)
	_pool("fire", 4, 34, 0.55, 1.5, Color(1, 0.45, 0.12), 5.0, 7.5, 1.5, 180.0, false)
	_pool("smoke", 4, 22, 2.0, 2.4, Color(0.11, 0.1, 0.1, 0.6), 0.0, 3.2, 1.2, 180.0, false)
	_pool("debris", 6, 30, 0.9, 0.07, Color(1, 0.55, 0.2), 5.0, 13.0, -16.0, 180.0, true)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.albedo_color = Color(3.0, 2.0, 0.9, 0.85)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var tb := BoxMesh.new()
	tb.size = Vector3(0.018, 0.018, 1.0)
	tb.material = tm
	for i in 24:
		var t := MeshInstance3D.new()
		t.mesh = tb
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.visible = false
		root.add_child(t)
		_tracers.append({n = t, life = 0.0})
	for i in 96:
		var d := Decal.new()
		d.visible = false
		d.distance_fade_enabled = true
		d.distance_fade_begin = 22.0
		d.distance_fade_length = 6.0
		root.add_child(d)
		_decals.append(d)
	for i in 14:
		var c := MeshInstance3D.new()
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visible = false
		root.add_child(c)
		_cases.append({n = c, life = 0.0, v = Vector3.ZERO, spin = Vector3.ZERO})
	if _flare_tex == null: _flare_tex = _star()
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.albedo_texture = _flare_tex
	fm.albedo_color = Color(3.2, 2.2, 1.2)
	var fq := QuadMesh.new()
	fq.material = fm
	for i in 6:
		var f := MeshInstance3D.new()
		f.mesh = fq
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.visible = false
		root.add_child(f)
		_flares.append(f)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 40
	ball.rings = 20
	for i in 3:
		var d := MeshInstance3D.new()
		d.mesh = ball
		d.material_override = shock(3.2)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.visible = false
		root.add_child(d)
		_domes.append(d)
	for i in 4:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.visible = false
		root.add_child(l)
		_flash.append(l)

func _pool(id: String, count: int, amount: int, life: float, size: float, col: Color, energy: float, speed: float, grav: float, spread: float, streak: bool) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, -1)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.25
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, grav, 0)
	pm.damping_min = speed * 0.6
	pm.damping_max = speed * 1.2
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	var c := Curve.new()
	if streak:
		c.add_point(Vector2(0, 1))
		c.add_point(Vector2(1, 0.1))
	else:
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _dot
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(col.r * maxf(energy, 1.0), col.g * maxf(energy, 1.0), col.b * maxf(energy, 1.0), col.a)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	if energy > 0.0:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	qm.material = mat
	var arr := []
	for i in count:
		var p := GPUParticles3D.new()
		p.amount = amount
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		p.fixed_fps = 0
		p.process_material = pm
		p.draw_pass_1 = qm
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3.ONE * -5, Vector3.ONE * 10)
		root.add_child(p)
		arr.append(p)
	_pools[id] = arr
	_idx[id] = 0

static func facing(dir: Vector3) -> Basis:
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)

func burst(id: String, pos: Vector3, dir := Vector3.UP) -> void:
	if root == null:
		return
	var arr: Array = _pools[id]
	var p: GPUParticles3D = arr[_idx[id]]
	_idx[id] = (_idx[id] + 1) % arr.size()
	p.global_transform = Transform3D(facing(dir), pos)
	p.restart()

## The picture of a muzzle flash: a hot core with ragged tongues.
func _star() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := (Vector2(x, y) + Vector2(0.5, 0.5)) / n * 2.0 - Vector2.ONE
			var r := v.length()
			var a := v.angle()
			var ray := 0.26 + 0.5 * pow(absf(sin(a * 2.5 + 0.6)), 5.0) + 0.24 * pow(absf(sin(a * 4.0 + 2.0)), 7.0)
			var f := clampf(1.0 - r / ray, 0.0, 1.0)
			var core := clampf(1.0 - r / 0.3, 0.0, 1.0)
			var e := clampf(f * 0.75 + core * core * 1.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.55 + 0.45 * core, 0.25 + 0.75 * core * core, e))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func flare(pos: Vector3, dir: Vector3, wide: float) -> void:
	if root == null:
		return
	var f := _flares[_fl_i]
	_fl_i = (_fl_i + 1) % _flares.size()
	var cm := get_viewport().get_camera_3d()
	var look := (cm.global_position - pos).normalized() if cm else -dir
	f.global_transform = Transform3D(Basis(facing(-look)).rotated(look, randf() * TAU).scaled(Vector3.ONE * wide * randf_range(0.85, 1.2)), pos + dir * wide * 0.12)
	f.set_meta("t", 0.045)
	f.visible = true

## An empty cartridge: jumps out, tumbles, bounces once on the floor below and is gone.
func casing(kind: String, pos: Vector3, b: Basis, carry: Vector3) -> void:
	if root == null:
		return
	var c: Dictionary = _cases[_ci]
	_ci = (_ci + 1) % _cases.size()
	var proto: MeshInstance3D = _case_model(kind)
	c.n.mesh = proto.mesh
	for i in proto.mesh.get_surface_count():
		c.n.set_surface_override_material(i, proto.get_surface_override_material(i))
	c.n.global_transform = Transform3D(b.orthonormalized(), pos)
	c.v = b.orthonormalized() * Vector3(randf_range(1.6, 2.4), randf_range(1.3, 2.0), randf_range(-0.2, 0.7)) + carry * 0.8
	c.spin = Vector3(randf_range(-14, 14), randf_range(-22, 22), randf_range(-10, 10))
	c.life = 1.1
	c.floor = pos.y - 1.5
	c.n.visible = true

var _case_models := {}
func _case_model(kind: String) -> MeshInstance3D:
	if not _case_models.has(kind) or not is_instance_valid(_case_models[kind]):
		_case_models[kind] = Weapons.gear(kind)
		root.add_child(_case_models[kind])
		_case_models[kind].visible = false
	return _case_models[kind]

func flash(pos: Vector3, col: Color, energy: float, rng: float, t := 0.06) -> void:
	if root == null:
		return
	var l := _flash[_fi]
	_fi = (_fi + 1) % _flash.size()
	l.global_position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.visible = true
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, t)
	tw.tween_property(l, "visible", false, 0.0)

static func shock(fine: float) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/shock.gdshader")
	s.set_shader_parameter("fine", fine)
	return s

## A paralyze grenade goes off: a ball of lightning that is gone again in half a second.
func zap(pos: Vector3, loud := true) -> void:
	if root == null:
		return
	for d: Vector3 in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT]: burst("blue", pos + d * 0.3, d)
	flash(pos + Vector3.UP * 0.6, Color(0.35, 0.75, 1.0), 9.0, 13.0, 0.5)
	var b := _domes[_do_i]
	_do_i = (_do_i + 1) % _domes.size()
	b.global_position = pos
	b.scale = Vector3.ONE * 0.4
	b.visible = true
	var m: ShaderMaterial = b.material_override
	m.set_shader_parameter("power", 1.0)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3.ONE * Projectile.ZAP_R, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_method(func(k: float) -> void: m.set_shader_parameter("power", k), 1.0, 0.0, 0.55)
	tw.tween_property(b, "visible", false, 0.0)
	if not loud:
		return
	Sfx.play_at("zap", pos, 8.0, 1.0, 13.0)
	var c := get_viewport().get_camera_3d()
	if c:
		cam_shake = maxf(cam_shake, clampf(0.8 - c.global_position.distance_to(pos) / 16.0, 0.0, 0.7))

func tracer(from: Vector3, to: Vector3) -> void:
	var len := from.distance_to(to)
	if root == null or len < 1.5:
		return
	var cm := get_viewport().get_camera_3d()
	if cm and cm.global_position.distance_to(from) > 5.0:      # that one was close
		var near := Geometry3D.get_closest_point_to_segment(cm.global_position, from, to)
		if near.distance_to(cm.global_position) < 2.2 and near.distance_to(to) > 0.5:
			Sfx.play_at("whiz", near, 2.0)
	var best: Dictionary = _tracers[0]
	for t: Dictionary in _tracers:
		if t.life <= 0.0:
			best = t
			break
	best.from = from
	best.to = to
	best.len = len
	best.t = 0.0
	best.life = 1.0
	var seg := minf(5.0, len * 0.5)
	best.seg = seg
	var n: MeshInstance3D = best.n
	n.global_transform = Transform3D(facing((to - from) / len).scaled_local(Vector3(1, 1, seg)), from.lerp(to, seg * 0.5 / len))
	n.visible = true

func _process(delta: float) -> void:
	cam_shake = maxf(0.0, cam_shake - delta * maxf(1.2, cam_shake * 4.0))
	for f in _flares:
		if f.visible:
			var left: float = f.get_meta("t") - delta
			f.set_meta("t", left)
			if left <= 0.0: f.visible = false
	for c: Dictionary in _cases:
		if c.life > 0.0:
			c.life -= delta
			c.v.y -= 9.8 * delta
			var n: MeshInstance3D = c.n
			n.global_position += c.v * delta
			n.global_basis = (Basis.from_euler(c.spin * delta) * n.global_basis).orthonormalized()
			if n.global_position.y < c.floor and c.v.y < 0.0:
				c.v = Vector3(c.v.x * 0.4, -c.v.y * 0.3, c.v.z * 0.4)
				c.spin *= 0.5
			if c.life <= 0.0: n.visible = false
	for t: Dictionary in _tracers:
		if t.life > 0.0:
			t.t += delta * 260.0
			var c: float = t.t + t.seg * 0.5
			if c > t.len:
				t.life = 0.0
				t.n.visible = false
			else:
				t.n.global_position = (t.from as Vector3).lerp(t.to, c / t.len)

func impact(pos: Vector3, n: Vector3, decal := true) -> void:
	burst("spark", pos + n * 0.02, n)
	burst("dust", pos + n * 0.05, n)
	Sfx.play_at("impact%d" % (randi() % 4), pos, -10.0)
	if decal:
		mark(pos, n, _hole, randf_range(0.07, 0.11))

## How many bullet marks stay on the walls (0 = none).
func set_decals(n: int) -> void:
	_max_decals = n
	for i in range(n, _decals.size()):
		_decals[i].visible = false

func mark(pos: Vector3, n: Vector3, tex: Texture2D, size: float) -> void:
	if root == null or _max_decals == 0:
		return
	_di %= _max_decals
	var d := _decals[_di]
	_di = (_di + 1) % _max_decals
	d.texture_albedo = tex
	d.size = Vector3(size, 0.12 if size < 1.0 else 1.0, size)
	var up := n
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	d.global_transform = Transform3D(Basis(x, up, x.cross(up)).rotated(up, randf() * TAU), pos)
	d.visible = true

func boom(pos: Vector3) -> void:
	burst("fire", pos + Vector3.UP * 0.3)
	burst("smoke", pos + Vector3.UP * 0.6)
	burst("debris", pos + Vector3.UP * 0.2)
	flash(pos + Vector3.UP * 0.8, Color(1, 0.6, 0.25), 14.0, 14.0, 0.35)
	mark(pos, Vector3.UP, _scorch, 3.4)
	Sfx.play_at("explosion%d" % (randi() % 2), pos, 9.0, 1.0, 14.0)
	var c := get_viewport().get_camera_3d()
	if c:
		cam_shake = maxf(cam_shake, clampf(1.3 - c.global_position.distance_to(pos) / 22.0, 0.0, 1.0))
