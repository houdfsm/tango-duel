class_name Arena extends Node3D
## Builds one of the maps: geometry, colliders, occluders, lights, sky, spawns, navigation.
## With `twin` on, every piece is also placed rotated 180 degrees, so both sides are equal.

const MAPS := [
	{name = "RUST HARBOR", sub = "Container yard at sunset", col = Color("ff8a3c")},
	{name = "SUNSTONE RUINS", sub = "Desert temple at noon", col = Color("ffd36b")},
	{name = "NEON DISTRICT", sub = "Rain-soaked back streets", col = Color("ff4fd8")},
	{name = "FROSTLINE BUNKER", sub = "Snowbound outpost", col = Color("8fd8ff")},
	{name = "BLACKGATE PRISON", sub = "Ruined cell block at dusk", col = Color("9fb0a0")},
]
const H := 36.0               # half the width of a map
const CELL := 18.0            # pieces this close together are drawn as one

var id := 0
var twin := false
var env: Environment
var sun: DirectionalLight3D
var spawns: Array[Transform3D] = []
var items: Array = []
var pickups: Array = []
var nav: NavigationRegion3D
var spots := PackedVector3Array()
var follow: Node3D            # weather that follows the camera
var _geo: Node3D
var _mesh_cache := {}
var _prop_cache := {}
var mesh_total := 0
var _merge := {}              # [cell, shadows] -> {material -> SurfaceTool}
var _flicker: Array = []
var _sweep: Array = []

func _init(i: int) -> void:
	id = i

func _ready() -> void:
	_geo = Node3D.new()
	_geo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_geo)
	match id:
		0: _harbor()
		1: _ruins()
		2: _neon()
		3: _frost()
		4: _prison()
	for it: Array in items:
		var p := Pickup.new()
		p.kind = it[0]
		p.position = it[1]
		add_child(p)
		pickups.append(p)
	_merge_all()
	_bake()
	mesh_total = _geo.find_children("*", "MeshInstance3D", true, false).size()
	Game.apply_graphics(env, sun)

# --- building blocks ---------------------------------------------------------

func _place(n: Node3D, pos: Vector3, ry: float) -> void:
	n.position = pos
	n.rotation.y = ry
	_geo.add_child(n)

## Adds the look of a piece to the merged map. Nothing is drawn one by one: neighbours share a mesh per material.
func _draw_piece(m: Mesh, xf: Transform3D, shadows := true) -> void:
	var at := xf * m.get_aabb().get_center()
	var key := [Vector2i(floori(at.x / CELL), floori(at.z / CELL)), shadows]
	if not _merge.has(key):
		_merge[key] = {}
	var g: Dictionary = _merge[key]
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		if not g.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			g[mat] = st
		(g[mat] as SurfaceTool).append_from(m, i, xf)

func _merge_all() -> void:
	for key: Array in _merge:
		var out := ArrayMesh.new()
		for mat: Material in _merge[key]:
			var st: SurfaceTool = _merge[key][mat]
			st.set_material(mat)
			st.commit(out)
		var n := MeshInstance3D.new()
		n.mesh = out
		if not key[1]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_geo.add_child(n)
	_merge.clear()

func _each(pos: Vector3, ry: float) -> Array:
	return [[pos, ry], [Vector3(-pos.x, pos.y, -pos.z), ry + PI]] if twin else [[pos, ry]]

func box(mat: Material, x: float, y: float, z: float, sx: float, sy: float, sz: float, ry := 0.0, solid := true, occ := true) -> void:
	var size := Vector3(sx, sy, sz)
	var key := [mat, size]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = MeshKit.new().box(mat, size, Transform3D.IDENTITY, minf(0.03, minf(sx, minf(sy, sz)) * 0.1)).mesh()
	for e in _each(Vector3(x, y + sy * 0.5, z), ry):
		var n := Node3D.new()
		_place(n, e[0], e[1])
		_draw_piece(_mesh_cache[key], n.transform)
		if solid:
			_solid(n, size)
		if occ and solid and sy >= 2.2 and maxf(sx, sz) >= 3.0:
			_occlude(n, size - Vector3.ONE * 0.12)

func _solid(n: Node3D, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_to_group("navsrc")
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	n.add_child(b)

func _occlude(n: Node3D, size: Vector3, at := Vector3.ZERO) -> void:
	var o := OccluderInstance3D.new()
	var s := BoxOccluder3D.new()
	s.size = size.max(Vector3.ONE * 0.04)
	o.occluder = s
	o.position = at
	n.add_child(o)

## Slope rising towards its local -Z.
func ramp(mat: Material, x: float, y: float, z: float, wide: float, rise: float, run: float, ry := 0.0) -> void:
	var len := sqrt(rise * rise + run * run)
	var a := atan2(rise, run)
	var size := Vector3(wide, 0.18, len)
	var k := MeshKit.new().box(mat, size, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, rise * 0.5 - 0.09 * cos(a), 0)), 0.02)
	var st := Mats.flat(Color(0.12, 0.12, 0.13), 0.7, 0.5, 0.2)
	for s in [-1, 1]:
		k.box(st, Vector3(0.07, 0.24, len), Transform3D(Basis(Vector3.RIGHT, a), Vector3(s * wide * 0.5, rise * 0.5 - 0.06, 0)), 0.01)
	var m := k.mesh()
	for e in _each(Vector3(x, y, z), ry):
		var n := Node3D.new()
		_place(n, e[0], e[1])
		_draw_piece(m, n.transform)
		var h := Node3D.new()
		h.transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, rise * 0.5 - 0.09 * cos(a), 0))
		n.add_child(h)
		_solid(h, size)

func kit(k: MeshKit, x: float, y: float, z: float, ry := 0.0, colliders := [], shadows := true) -> void:
	var m := k.mesh()
	for e in _each(Vector3(x, y, z), ry):
		var n := Node3D.new()
		_place(n, e[0], e[1])
		_draw_piece(m, n.transform, shadows)
		for c: Array in colliders:
			var h := Node3D.new()
			h.position = c[0]
			n.add_child(h)
			_solid(h, c[1])
			var q: Vector3 = c[1]
			if q.y >= 2.2 and maxf(q.x, q.z) >= 3.0:
				_occlude(h, q - Vector3.ONE * 0.12)

## glTF prop. col: "box", "hull" or "".
func prop(name: String, x: float, y: float, z: float, ry := 0.0, sc := 1.0, col := "box", far := 55.0, rx := 0.0) -> void:
	if not _prop_cache.has(name):
		_prop_cache[name] = load("res://assets/models/%s/%s.gltf" % [name, name])
	for e in _each(Vector3(x, y, z), ry):
		var n: Node3D = (_prop_cache[name] as PackedScene).instantiate()
		var holder := Node3D.new()
		_place(holder, e[0], e[1])
		holder.add_child(n)
		n.scale = Vector3.ONE * sc
		n.rotation.x = rx
		var ab := AABB()
		var first := true
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var rel := Transform3D.IDENTITY
			var c: Node = m
			while c != holder:
				rel = (c as Node3D).transform * rel
				c = c.get_parent()
			var b := rel * m.get_aabb()
			ab = b if first else ab.merge(b)
			first = false
			if far > 0.0:
				m.visibility_range_end = far
				m.visibility_range_end_margin = 4.0
			m.add_to_group("prop_mesh")
			m.set_meta("small", b.size.length() < 1.6)
			if col == "hull":
				var key := "hull_%s_%s_%s" % [name, m.name, sc]
				if not _prop_cache.has(key):
					var hull := ConvexPolygonShape3D.new()
					hull.points = _hull(m.mesh, rel)
					_prop_cache[key] = hull
				var sb := StaticBody3D.new()
				sb.collision_layer = 1
				sb.add_to_group("navsrc")
				var cs := CollisionShape3D.new()
				cs.shape = _prop_cache[key]
				sb.add_child(cs)
				holder.add_child(sb)
		if col == "box":
			var h := Node3D.new()
			h.position = ab.get_center()
			holder.add_child(h)
			_solid(h, ab.size)

## The outermost points of a mesh in 42 directions: a good enough boulder, found in a moment.
static func _hull(m: Mesh, rel: Transform3D) -> PackedVector3Array:
	var all: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var step := maxi(1, all.size() / 900)
	var few := PackedVector3Array()
	for i in range(0, all.size(), step):
		few.append(rel * all[i])
	var out := PackedVector3Array()
	for i in 42:
		var y := 1.0 - 2.0 * (i + 0.5) / 42.0
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var best := few[0]
		var bd := -1e9
		for p in few:
			var q := p.dot(d)
			if q > bd:
				bd = q
				best = p
		if best not in out:
			out.append(best)
	return out

func lamp(x: float, y: float, z: float, c: Color, e: float, r: float, shadow := false, flicker := false) -> void:
	for q in _each(Vector3(x, y, z), 0.0):
		var l := OmniLight3D.new()
		if flicker:
			_flicker.append([l, e, randf() * 9.0])
		l.light_color = c
		l.light_energy = e
		l.omni_range = r
		l.omni_attenuation = 1.3
		if shadow:
			l.add_to_group("shadow_lamp")
			l.shadow_opacity = 0.55
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		l.add_to_group("lamp")
		l.distance_fade_length = 10.0
		_place(l, q[0], 0.0)

func item(kind: String, x: float, y: float, z: float) -> void:
	for e in _each(Vector3(x, y, z), 0.0):
		items.append([kind, e[0]])

func spawn_at(x: float, z: float, face: float) -> void:
	spawns.append(Transform3D(Basis(Vector3.UP, face), Vector3(x, 0.05, z)))
	spawns.append(Transform3D(Basis(Vector3.UP, face + PI), Vector3(-x, 0.05, -z)))

func sky(hdr: String, rot: float, energy: float, ambient: float, sun_dir: Vector3, sun_col: Color, sun_e: float, fog_col: Color, fog_d: float, exposure := 1.0) -> void:
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = load("res://assets/skies/%s.hdr" % hdr)
	pm.energy_multiplier = energy
	var s := Sky.new()
	s.sky_material = pm
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.sky_rotation = Vector3(0, rot, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.ambient_light_color = fog_col.lightened(0.55)      # keeps rooms readable without lighting them up
	env.ambient_light_sky_contribution = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = exposure
	env.tonemap_white = 6.0
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = fog_col
	env.fog_density = fog_d
	env.fog_sky_affect = 0.1
	env.fog_sun_scatter = 0.15
	env.volumetric_fog_density = fog_d * 0.45
	env.volumetric_fog_ambient_inject = 1.0
	env.volumetric_fog_albedo = fog_col.lightened(0.4)
	env.volumetric_fog_length = 50.0
	env.ssao_intensity = 1.8
	env.ssao_radius = 0.9
	env.ssr_max_steps = 40 if Game.strong() else 20
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12          # hard and washed out, like war footage
	env.adjustment_saturation = 0.78
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = sun_col
	sun.light_energy = sun_e
	sun.light_angular_distance = 0.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.shadow_blur = 1.0
	sun.basis = Basis.looking_at(sun_dir.normalized(), Vector3.UP)
	add_child(sun)

func neon(text: String, x: float, y: float, z: float, ry: float, c: Color, size := 0.9, light := true) -> void:
	var tm := TextMesh.new()
	tm.text = text
	tm.font = Game.font_bold
	tm.font_size = 64
	tm.pixel_size = size / 64.0
	tm.depth = 0.06
	tm.curve_step = 3.0
	tm.material = Mats.glow(c, 5.0)
	for e in _each(Vector3(x, y, z), ry):
		var n := MeshInstance3D.new()
		n.mesh = tm
		n.visibility_range_end = 70.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_place(n, e[0], e[1])
	if light:
		var f := Basis(Vector3.UP, ry) * Vector3(0, 0, 1.2)
		lamp(x + f.x, y - 0.4, z + f.z, c, 2.6, 9.0)

func ground(mat: Material) -> void:
	var t := twin
	twin = false
	for gx in 6:
		for gz in 6:
			box(mat, -50 + gx * 20.0, -1.0, -50 + gz * 20.0, 20, 1, 20, 0, true, false)
	twin = t

func particles(amount: int, life: float, vel: Vector3, size: Vector2, col: Color, area: Vector3, spread: float) -> void:
	var p := GPUParticles3D.new()
	p.add_to_group("weather")
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = area
	pm.direction = vel.normalized()
	pm.spread = spread
	pm.initial_velocity_min = vel.length() * 0.85
	pm.initial_velocity_max = vel.length() * 1.15
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.albedo_texture = Fx._dot
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if size.y > size.x * 3.0 else BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40)
	add_child(p)
	follow = p

func _process(_d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for f: Array in _flicker:
		var k: float = t * 11.0 + f[2]
		f[0].light_energy = f[1] * (0.82 + 0.12 * sin(k) + 0.1 * sin(k * 2.3 + 1.0))
	for q: Array in _sweep:
		(q[0] as Node3D).rotation.y = q[1] + sin(t * 0.35 + q[1]) * 0.8
	if follow:
		var c := get_viewport().get_camera_3d()
		if c:
			follow.global_position = c.global_position + Vector3.UP * 6.0

func _bake() -> void:
	nav = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 42.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = "navsrc"
	nm.filter_baking_aabb = AABB(Vector3(-H, -0.6, -H), Vector3(H * 2, 7.0, H * 2))
	nav.navigation_mesh = nm
	add_child(nav)
	nav.bake_navigation_mesh(false)

## Patrol points: samples of the walkable area reachable from a spawn.
func find_spots() -> void:
	var rid := get_world_3d().navigation_map
	spots.clear()
	for i in 220:
		var p := NavigationServer3D.map_get_closest_point(rid, Vector3(randf_range(-H + 2, H - 2), randf_range(0.0, 3.0), randf_range(-H + 2, H - 2)))
		var path := NavigationServer3D.map_get_path(rid, spawns[0].origin, p, true)
		if path.size() > 1 and path[-1].distance_to(p) < 0.6:
			spots.append(p)

# --- shared set pieces ---------------------------------------------------------

func container(x: float, y: float, z: float, ry: float, tint: Color, open := false) -> void:
	var side := Mats.tex("container_side", 2.4, tint, 0.9)
	var fr := Mats.flat(tint.darkened(0.45), 0.5, 0.55, 0.3)
	var st := Mats.flat(Color(0.45, 0.45, 0.46), 0.9, 0.4, 0.1)
	var L := 6.06
	var W := 2.44
	var T := 2.59
	var key := ["cont", tint, open]
	if not _mesh_cache.has(key):
		var k := MeshKit.new()
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				k.box(fr, Vector3(0.16, T, 0.16), MeshKit.at(sx * (L * 0.5 - 0.08), T * 0.5, sz * (W * 0.5 - 0.08)), 0.015)
			for yy in [0.08, T - 0.08]:
				k.box(fr, Vector3(L, 0.16, 0.14), MeshKit.at(0, yy, sx * (W * 0.5 - 0.07)), 0.015)
				k.box(fr, Vector3(0.14, 0.16, W), MeshKit.at(sx * (L * 0.5 - 0.07), yy, 0), 0.015)
		if open:
			for s in [-1, 1]:
				k.box(side, Vector3(L - 0.2, T - 0.2, 0.06), MeshKit.at(0, T * 0.5, s * (W * 0.5 - 0.07)), 0.0)
			k.box(side, Vector3(L - 0.2, 0.06, W - 0.2), MeshKit.at(0, T - 0.07, 0), 0.0)
			k.box(Mats.tex("wood_planks_grey", 1.5), Vector3(L, 0.05, W - 0.16), MeshKit.at(0, 0.025, 0), 0.0)
		else:
			k.box(side, Vector3(L - 0.08, T - 0.08, W - 0.08), MeshKit.at(0, T * 0.5, 0), 0.0)
			for s in [-0.75, -0.3, 0.3, 0.75]:
				k.lathe(st, [Vector2(0.02, -1.2), Vector2(0.02, 1.2)], MeshKit.at(L * 0.5 + 0.015, T * 0.5, s, PI / 2), 10)
				k.box(st, Vector3(0.05, 0.05, 0.26), MeshKit.at(L * 0.5 + 0.03, 1.05, s), 0.01)
			k.box(fr, Vector3(0.03, T - 0.3, 0.03), MeshKit.at(L * 0.5 - 0.02, T * 0.5, 0), 0.0)
		_mesh_cache[key] = k.mesh()
	for e in _each(Vector3(x, y, z), ry):
		var n := Node3D.new()
		_place(n, e[0], e[1])
		_draw_piece(_mesh_cache[key], n.transform)
		var parts := [[Vector3(0, T * 0.5, 0), Vector3(L, T, W)]]
		if open:
			parts = [[Vector3(0, T * 0.5, W * 0.5 - 0.07), Vector3(L, T, 0.14)], [Vector3(0, T * 0.5, -W * 0.5 + 0.07), Vector3(L, T, 0.14)], [Vector3(0, T - 0.07, 0), Vector3(L, 0.14, W)]]
		for p: Array in parts:
			var h := Node3D.new()
			h.position = p[0]
			n.add_child(h)
			_solid(h, p[1])
			_occlude(h, (p[1] as Vector3) - Vector3(0.1, 0.1, 0.04))

func building(mat: Material, x: float, z: float, sx: float, sy: float, sz: float, lit: Color, seed_i: int, face: Vector3) -> void:
	box(mat, x, 0, z, sx, sy, sz)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var k := MeshKit.new()
	var fr := Mats.flat(Color(0.08, 0.08, 0.09), 0.4, 0.5, 0.2)
	var dark := Mats.flat(Color(0.02, 0.025, 0.035), 0.3, 0.08)
	var on := Mats.glow(lit, 1.5)
	var side := face.cross(Vector3.UP)
	var w := absf(side.x) * sx + absf(side.z) * sz
	var dep := (absf(face.x) * sx + absf(face.z) * sz) * 0.5
	var ry := atan2(face.x, face.z)
	var n := int(w / 2.6)
	for r in int((sy - 3.6) / 2.9):
		for c in n:
			var p := side * ((c - (n - 1) * 0.5) * 2.6) + face * dep + Vector3.UP * (4.4 + r * 2.9)
			k.box(fr, Vector3(1.4, 1.75, 0.12), MeshKit.at(p.x, p.y, p.z, 0, ry), 0.02)
			var q := p + face * 0.05
			k.box(on if rng.randf() < 0.33 else dark, Vector3(1.2, 1.55, 0.06), MeshKit.at(q.x, q.y, q.z, 0, ry), 0.0)
			k.box(fr, Vector3(0.05, 1.55, 0.09), MeshKit.at(q.x, q.y, q.z, 0, ry), 0.0)
			k.box(fr, Vector3(1.6, 0.08, 0.24), MeshKit.at(q.x, q.y - 0.9, q.z, 0, ry), 0.01)
	k.box(fr, Vector3(w + 0.3, 0.35, 0.4), MeshKit.at(face.x * dep, sy - 0.1, face.z * dep, 0, ry), 0.05)
	k.box(fr, Vector3(w + 0.1, 0.2, 0.2), MeshKit.at(face.x * dep, 3.3, face.z * dep, 0, ry), 0.03)
	kit(k, x, 0, z, 0.0, [], false)

## A wall along its local X with holes in it: [centre, width, bottom, top]. A hole that starts at 0 is a door.
func wall(mat: Material, x: float, z: float, len: float, h: float, ry := 0.0, holes := [], th := 0.4, y := 0.0) -> void:
	var k := MeshKit.new()
	k.world_uv = true
	var cols := []
	var seg := func(x0: float, x1: float, y0: float, y1: float) -> void:
		if x1 - x0 < 0.02 or y1 - y0 < 0.02:
			return
		var c := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0)
		var q := Vector3(x1 - x0, y1 - y0, th)
		k.box(mat, q, Transform3D(Basis.IDENTITY, c), 0.0)
		cols.append([c, q])
	var fr := Mats.flat(Color(0.1, 0.1, 0.1), 0.5, 0.6, 0.3)
	var cur := -len * 0.5
	var sorted := holes.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for o: Array in sorted:
		var a: float = o[0] - o[1] * 0.5
		var b: float = o[0] + o[1] * 0.5
		seg.call(cur, a, 0.0, h)
		seg.call(a, b, 0.0, o[2])
		seg.call(a, b, o[3], h)
		for sx: float in [a + 0.04, b - 0.04]:
			k.box(fr, Vector3(0.08, o[3] - o[2], th + 0.06), MeshKit.at(sx, (o[2] + o[3]) * 0.5, 0), 0.0)
		k.box(fr, Vector3(o[1], 0.08, th + 0.06), MeshKit.at(o[0], o[3] - 0.04, 0), 0.0)
		if o[2] > 0.0:
			k.box(fr, Vector3(o[1] + 0.1, 0.07, th + 0.16), MeshKit.at(o[0], o[2] + 0.02, 0), 0.0)
		cur = b
	seg.call(cur, len * 0.5, 0.0, h)
	kit(k, x, y, z, ry, cols)

const DOOR := 2.35
const LOW := 1.05
const TOP := 2.1

## A building you can walk into. Sides hold the holes of the n, s, e and w walls. `roof` may be null for a ruin.
func house(mat: Material, roof: Material, floor_mat: Material, x: float, z: float, w: float, d: float, h: float, sides: Dictionary, light := Color.BLACK, e := 1.8) -> void:
	wall(mat, x, z - d * 0.5 + 0.2, w, h, 0.0, sides.get("n", []))
	wall(mat, x, z + d * 0.5 - 0.2, w, h, 0.0, sides.get("s", []))
	wall(mat, x + w * 0.5 - 0.2, z, d - 0.8, h, PI / 2, sides.get("e", []))
	wall(mat, x - w * 0.5 + 0.2, z, d - 0.8, h, PI / 2, sides.get("w", []))
	box(floor_mat, x, -0.96, z, w - 0.1, 1.0, d - 0.1, 0, true, false)
	if roof:
		box(roof, x, h, z, w + 0.5, 0.3, d + 0.5)
		box(roof, x, h + 0.3, z - d * 0.5, w + 0.5, 0.35, 0.3, 0, false)
		box(roof, x, h + 0.3, z + d * 0.5, w + 0.5, 0.35, 0.3, 0, false)
	if light != Color.BLACK:
		for i in maxi(1, roundi(w / 8.0)):
			var lx := x + (i - (maxi(1, roundi(w / 8.0)) - 1) * 0.5) * 7.0
			bulb(lx, h - 0.35, z, light)
			lamp(lx, h - 0.8, z, light, e, 8.5)

## A hanging work lamp (the light itself is separate).
func bulb(x: float, y: float, z: float, c: Color) -> void:
	var k := MeshKit.new().box(Mats.flat(Color(0.08, 0.08, 0.08), 0.6, 0.5), Vector3(0.03, 0.35, 0.03), MeshKit.at(0, 0.18, 0), 0.0)
	k.lathe(Mats.flat(Color(0.12, 0.15, 0.13), 0.5, 0.5), [Vector2(0.05, 0), Vector2(0.2, 0.12), Vector2(0.18, 0.12), Vector2(0.0, 0.03)], MeshKit.at(0, 0.04, 0, PI / 2), 12)
	k.ball(Mats.glow(c, 5.0), Vector3.ONE * 0.06, MeshKit.at(0, -0.06, 0), 8, 6)
	kit(k, x, y, z, 0.0, [], false)

## What is left of a wall after the shelling: a jagged top.
func ruin(mat: Material, x: float, z: float, len: float, h: float, ry: float, sd: int, th := 0.5) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var k := MeshKit.new()
	k.world_uv = true
	var cols := []
	var n := maxi(2, roundi(len / 0.95))
	var st := len / n
	var now := h
	var from := 0
	for i in n + 1:
		var nxt := clampf(now + rng.randf_range(-0.8, 0.7), h * 0.35, h) if i % 2 == 1 else now
		if i == n or not is_equal_approx(nxt, now):
			var a := -len * 0.5 + from * st
			var b := -len * 0.5 + i * st
			var c := Vector3((a + b) * 0.5, now * 0.5, 0)
			if b > a:
				k.box(mat, Vector3(b - a, now, th), Transform3D(Basis.IDENTITY, c), 0.0)
				cols.append([c, Vector3(b - a, now, th)])
			from = i
			now = nxt
	kit(k, x, 0, z, ry, cols)
	rubble(mat, x, z, len * 0.4, sd)

## Broken pieces on the ground; you can walk over them.
func rubble(mat: Material, x: float, z: float, r: float, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7 + 1
	var k := MeshKit.new()
	for i in int(6 + r * 4.0):
		var a := rng.randf() * TAU
		var q := sqrt(rng.randf()) * r
		var s := rng.randf_range(0.1, 0.34)
		k.box(mat, Vector3(s * rng.randf_range(0.8, 1.7), s * 0.6, s), Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.7, rng.randf() * TAU, rng.randf() * 0.7)), Vector3(cos(a) * q, s * 0.15, sin(a) * q)), 0.02)
	kit(k, x, 0, z, 0.0, [], false)

## Waist-high sandbags to crouch behind.
func sandbags(x: float, z: float, len: float, ry := 0.0) -> void:
	var m := Mats.tex("sand_01", 1.6, Color(0.5, 0.48, 0.42))
	var key := ["bags", snappedf(len, 0.1)]
	if not _mesh_cache.has(key):
		var k := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var n := int(len / 0.62)
		for row in 5:
			for i in n - (row % 2):
				var off := (i - (n - 1 - (row % 2)) * 0.5) * 0.62
				k.box(m, Vector3(rng.randf_range(0.6, 0.68), 0.27, rng.randf_range(0.42, 0.5)), MeshKit.at(off + rng.randf_range(-0.03, 0.03), 0.11 + row * 0.2, rng.randf_range(-0.035, 0.035), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.06, 0.06)), 0.1)
		_mesh_cache[key] = k.mesh()
	for e in _each(Vector3(x, 0, z), ry):
		var n := Node3D.new()
		_place(n, e[0], e[1])
		_draw_piece(_mesh_cache[key], n.transform)
		var h := Node3D.new()
		h.position.y = 0.53
		n.add_child(h)
		_solid(h, Vector3(len, 1.06, 0.42))

## Barbed wire on posts, on top of a wall. Only for show.
func wire(x: float, y: float, z: float, len: float, ry := 0.0) -> void:
	var m := Mats.flat(Color(0.2, 0.19, 0.18), 0.8, 0.5)
	var k := MeshKit.new()
	for i in int(len / 3.0) + 1:
		k.box(m, Vector3(0.05, 0.8, 0.05), MeshKit.at(-len * 0.5 + i * 3.0, 0.38, 0.1, 0.35), 0.0)
	for r in 3:
		k.box(m, Vector3(len, 0.018, 0.018), MeshKit.at(0, 0.22 + r * 0.24, 0.12 + r * 0.09), 0.0)
	for i in int(len / 0.45):
		var a := i * 1.9
		k.box(m, Vector3(0.012, 0.62, 0.012), MeshKit.at(-len * 0.5 + i * 0.45, 0.45, 0.2, sin(a), 0.0, cos(a) * 0.9), 0.0)
	kit(k, x, y, z, ry, [], false)

## A steel frame with bars, as wide as `w`.
func bars(x: float, y: float, z: float, w: float, h: float, ry := 0.0) -> void:
	var m := Mats.flat(Color(0.13, 0.13, 0.13), 0.8, 0.45, 0.2)
	var k := MeshKit.new()
	for yy: float in [0.03, h * 0.5, h - 0.03]:
		k.box(m, Vector3(w, 0.05, 0.05), MeshKit.at(0, yy, 0), 0.0)
	var n := int(w / 0.14)
	for i in n + 1:
		k.box(m, Vector3(0.025, h, 0.025), MeshKit.at(-w * 0.5 + i * w / n, h * 0.5, 0, 0, PI / 4), 0.0)
	kit(k, x, y, z, ry, [], false)

## Fire in an old barrel: the only warm light around.
func fire(x: float, z: float) -> void:
	prop("barrel_03", x, 0, z, x, 1.05)
	lamp(x, 1.5, z, Color(1.0, 0.5, 0.18), 3.2, 9.0, false, true)
	for e in _each(Vector3(x, 0.95, z), 0.0):
		_puffs(e[0], 14, 0.7, 0.42, Color(1.0, 0.42, 0.12), 3.2, 1.3, 0.13, 40.0)

## Smoke rising far behind the walls.
func smoke(x: float, z: float) -> void:
	_puffs(Vector3(x, 2.0, z), 16, 11.0, 13.0, Color(0.09, 0.09, 0.09, 0.42), 0.0, 3.4, 1.6, 0.0)

func _puffs(at: Vector3, amount: int, life: float, size: float, col: Color, glow: float, up: float, wide: float, far: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.fixed_fps = 30
	p.position = at
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = wide
	pm.direction = Vector3(0.15, 1, 0.05)
	pm.spread = 9.0
	pm.initial_velocity_min = up * 0.7
	pm.initial_velocity_max = up
	pm.gravity = Vector3.ZERO
	pm.angle_max = 360.0
	pm.scale_min = 0.7
	var c := Curve.new()
	c.add_point(Vector2(0, 0.9 if glow > 0.0 else 0.35))
	c.add_point(Vector2(1, 0.15 if glow > 0.0 else 1.0))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Fx._dot
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_color = Color(col.r * maxf(1.0, glow), col.g * maxf(1.0, glow), col.b * maxf(1.0, glow), col.a)
	if glow > 0.0:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-size, -size, -size), Vector3(size * 2 + up * life * 0.3, size * 2 + up * life, size * 2))
	if far > 0.0:
		p.visibility_range_end = far
	_geo.add_child(p)

## Watchtower with a searchlight that sweeps over the yard. Stands outside the walls.
func tower(x: float, z: float, look: float) -> void:
	var m := Mats.tex("rusty_metal_02", 2.0, Color(0.5, 0.5, 0.48))
	var c := Mats.tex("concrete_wall_006", 3.0, Color(0.5, 0.52, 0.5))
	var k := MeshKit.new()
	k.box(c, Vector3(2.6, 9.0, 2.6), MeshKit.at(0, 4.5, 0), 0.05)
	k.box(c, Vector3(4.2, 0.3, 4.2), MeshKit.at(0, 9.1, 0), 0.03)
	k.box(m, Vector3(4.6, 0.2, 4.6), MeshKit.at(0, 12.2, 0), 0.03)
	for sx in [-1, 1]:
		k.box(m, Vector3(0.12, 1.1, 4.1), MeshKit.at(sx * 2.0, 9.75, 0), 0.0)
		k.box(m, Vector3(4.1, 1.1, 0.12), MeshKit.at(0, 9.75, sx * 2.0), 0.0)
		for sz in [-1, 1]:
			k.box(m, Vector3(0.14, 3.0, 0.14), MeshKit.at(sx * 1.95, 10.7, sz * 1.95), 0.0)
	kit(k, x, 0, z)
	var white := Color(0.85, 0.93, 1.0)
	for e in _each(Vector3(x, 10.7, z), look):
		var head := Node3D.new()
		_place(head, e[0], e[1])
		_sweep.append([head, e[1]])
		var s := SpotLight3D.new()
		s.light_color = white
		s.light_energy = 14.0
		s.spot_range = 60.0
		s.spot_angle = 11.0
		s.spot_attenuation = 0.6
		s.rotation.x = -0.36
		head.add_child(s)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.25
		cm.bottom_radius = 5.0
		cm.height = 26.0
		cm.cap_top = false
		cm.cap_bottom = false
		cm.radial_segments = 20
		var bm := ShaderMaterial.new()
		bm.shader = load("res://scripts/beam.gdshader")
		cm.material = bm
		beam.mesh = cm
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.36), Basis(Vector3.RIGHT, -0.36) * Vector3(0, 0, -13.2))
		head.add_child(beam)
		var eye := MeshInstance3D.new()
		eye.mesh = MeshKit.new().ball(Mats.glow(white, 9.0), Vector3(0.28, 0.28, 0.12), Transform3D.IDENTITY, 12, 8).mesh()
		eye.position.z = -0.3
		head.add_child(eye)

func edge_walls() -> void:
	# Invisible limits behind the scenery.
	for s in [-1, 1]:
		for ax in 2:
			var b := StaticBody3D.new()
			b.collision_layer = 1
			var c := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1, 30, H * 2 + 8) if ax == 0 else Vector3(H * 2 + 8, 30, 1)
			c.shape = sh
			b.add_child(c)
			b.position = Vector3(s * (H + 0.5), 15, 0) if ax == 0 else Vector3(0, 15, s * (H + 0.5))
			_geo.add_child(b)

# --- maps ------------------------------------------------------------------------

func _harbor() -> void:
	sky("qwantani_sunset_puresky", 0.6, 0.55, 0.8, Vector3(-0.72, -0.36, -0.55), Color(1.0, 0.6, 0.34), 1.7, Color(0.3, 0.24, 0.22), 0.009, 0.72)
	ground(Mats.tex("asphalt_02", 5.0, Color(0.6, 0.59, 0.57)))
	edge_walls()
	var R := Color(0.45, 0.14, 0.1)
	var B := Color(0.11, 0.22, 0.34)
	var O := Color(0.58, 0.32, 0.12)
	var G := Color(0.14, 0.28, 0.2)
	var W := Color(0.52, 0.51, 0.48)
	var Cb := Mats.tex("concrete_block_wall", 2.2, Color(1.0, 0.98, 0.94))
	var Br := Mats.tex("brick_wall_10", 2.2, Color(0.72, 0.62, 0.58))
	var Fl := Mats.tex("concrete_floor_worn_001", 3.0, Color(0.6, 0.6, 0.58))
	var Rf := Mats.tex("corrugated_iron_02", 2.2, Color(0.6, 0.58, 0.55))
	var pal := [R, B, O, G, W, B, R, G, O]
	twin = true
	for i in 12:
		container(-33.7 + i * 6.12, 0, -H - 1.24, 0, pal[i % 9])
		container(-33.3 + i * 6.12, 2.6, -H - 1.24, 0, pal[(i + 3) % 9])
		container(-H - 1.24, 0, -33.7 + i * 6.12, PI / 2, pal[(i + 5) % 9])
		if i % 3 != 1:
			container(-H - 1.24, 2.6, -33.3 + i * 6.12, PI / 2, pal[(i + 7) % 9])
	twin = false
	# Centre block with a sniper roof
	container(0, 0, 1.23, 0, O)
	container(0, 0, -1.23, 0, B)
	twin = true
	ramp(Mats.tex("metal_plate", 1.6, Color(0.55, 0.54, 0.52)), 5.75, 0, 1.2, 1.8, 2.6, 5.4, PI / 2)
	box(Mats.tex("concrete_wall_006", 3.0, Color(0.7, 0.7, 0.68)), 1.4, 2.6, -2.2, 1.9, 0.95, 0.3)
	container(-12.5, 0, -7.0, PI / 2, G)
	container(-9.0, 0, 6.6, 0.0, W, true)
	container(9.5, 0, -12.8, 0.0, R)
	container(8.9, 2.6, -12.8, 0.0, G)
	container(-3.0, 0, -13.5, PI / 2, B, true)
	container(-18.5, 0, 14.5, 0.35, O)
	container(17.8, 0, -3.2, PI / 2 + 0.12, W)
	for p in [[-6.5, -5.0, 0.2], [13.2, -7.5, 1.4], [-14.5, 2.2, 0.0], [3.5, -8.6, 1.57], [-3.5, 17.5, 0.1], [-25.0, -24.0, 0.8], [3.0, -24.5, 0.1], [-22.0, 21.0, 1.2]]:
		prop("concrete_road_barrier_02", p[0], 0, p[1], p[2], 1.0, "box")
	for p in [[-5.9, -9.2, 0.3, "Barrel_01"], [-6.6, -9.5, 2.0, "barrel_03"], [14.5, -11.0, 0.6, "barrel_03"], [15.1, -11.5, 0.0, "Barrel_01"], [-15.0, -11.3, 0.9, "Barrel_01"]]:
		prop(p[3], p[0], 0, p[1], p[2], 1.15)
	prop("wooden_crate_02", -8.0, 0, -13.0, 0.3, 1.9)
	prop("wooden_crate_02", -8.1, 0.88, -13.0, 0.5, 1.7)
	prop("old_military_crate", 12.0, 0, 3.4, 1.4, 1.6)
	prop("covered_car", -18.0, 0, -3.5, 0.2, 1.05)
	prop("covered_car", 30.5, 0, -21.0, 1.2, 1.05)
	prop("portable_generator", 6.6, 0, -15.6, 0.4, 1.3)
	prop("old_tyre", -12.0, 0, 11.6, 0.4, 1.1, "", 35)
	prop("trashbag", -15.6, 0, -7.6, 0.7, 1.2, "", 35)
	# Warehouse: two halls you can cut through
	house(Cb, Rf, Fl, -8.0, -29.5, 18.0, 10.0, 4.2, {s = [[-5.5, 3.2, 0.0, 3.0], [1.5, 2.0, LOW, TOP], [6.0, 1.8, 0.0, DOOR]], n = [[5.0, 1.8, 0.0, DOOR], [-4.0, 2.4, LOW, TOP]], e = [[0.0, 1.8, 0.0, DOOR]], w = [[1.5, 1.8, 0.0, DOOR]]}, Color(1.0, 0.72, 0.42))
	wall(Cb, -7.0, -29.5, 9.2, 4.2, PI / 2, [[2.6, 1.8, 0.0, DOOR]])
	prop("wooden_crate_02", -14.6, 0.04, -32.4, 0.2, 1.9)
	prop("wooden_crate_02", -13.0, 0.04, -32.8, 1.2, 1.7)
	prop("old_military_crate", -10.6, 0.04, -28.0, 0.5, 1.6)
	prop("wooden_military_crate", -3.0, 0.04, -31.6, 0.1, 1.8)
	prop("wooden_crate_02", -2.0, 0.04, -27.0, 0.7, 1.8)
	# Container maze
	container(12.5, 0, -26.5, 0, O, true)
	container(12.0, 0, -31.8, 0, G)
	container(19.3, 0, -29.3, PI / 2, B, true)
	container(19.3, 2.6, -29.3, PI / 2, R)
	container(25.5, 0, -32.6, 0.06, W, true)
	container(26.0, 0, -27.2, -0.1, R)
	# Customs office
	house(Br, Rf, Fl, -29.5, -8.5, 9.0, 13.0, 3.3, {e = [[-3.8, 1.8, 0.0, DOOR], [0.6, 2.2, LOW, TOP], [4.0, 1.8, 0.0, DOOR]], w = [[-2.0, 2.0, LOW, TOP]], n = [[0.0, 1.8, 0.0, DOOR]], s = [[-1.5, 1.8, 0.0, DOOR]]}, Color(0.75, 0.85, 1.0), 1.4)
	wall(Br, -29.5, -8.0, 8.2, 3.3, 0.0, [[2.4, 1.7, 0.0, DOOR]], 0.3)
	prop("old_military_crate", -32.2, 0.04, -13.0, 1.5, 1.6)
	prop("utility_box_01", -32.6, 0.04, -4.0, PI / 2, 1.3)
	container(-28.6, 0, 5.4, PI / 2, G, true)
	container(-33.0, 0, 9.5, PI / 2, O)
	container(-28.0, 0, 15.5, 0.1, B)
	sandbags(-23.0, 1.0, 4.4, PI / 2 + 0.1)
	sandbags(2.6, -20.0, 4.4, 0.06)
	sandbags(-20.0, -19.0, 3.8, -0.7)
	sandbags(-31.0, 21.0, 3.8, 0.1)
	fire(-17.6, -22.2)
	fire(21.5, -21.6)
	# Gantry crane over the yard
	var y := Mats.tex("rusty_metal_02", 2.5, Color(0.72, 0.52, 0.22))
	box(y, 21.5, 0, 9.0, 0.7, 12, 0.7)
	box(y, 21.5, 0, 15.0, 0.7, 12, 0.7)
	twin = false
	for z in [9.0, 15.0, -9.0, -15.0]:
		box(y, 0, 12, z, 47, 0.9, 0.6, 0, false)
	for i in 12:
		box(y, -22 + i * 4.0, 12.2, 12, 0.3, 0.3, 6, 0, false)
	box(Mats.flat(Color(0.1, 0.1, 0.11), 0.6, 0.5, 0.2), 6, 10.8, 12, 2.2, 1.3, 2.0, 0, false)
	box(Mats.flat(Color(0.1, 0.1, 0.11), 0.6, 0.5), 6, 6.6, 12, 0.07, 4.4, 0.07, 0, false)
	container(6, 4.0, 12, 0.5, R)
	smoke(-70, -60)
	smoke(85, 30)
	twin = true
	kit(MeshKit.new().box(Mats.flat(Color(0.15, 0.15, 0.16), 0.7, 0.4), Vector3(0.14, 6.5, 0.14), MeshKit.at(0, 3.25, 0)).box(Mats.glow(Color(1, 0.85, 0.6), 5.0), Vector3(0.6, 0.12, 0.3), MeshKit.at(0, 6.45, 0.3)), -22.5, 0, -14.5, 0.8)
	lamp(-21.6, 6.0, -13.7, Color(1, 0.76, 0.48), 3.0, 13.0)
	lamp(-9.0, 2.2, 6.6, Color(1, 0.75, 0.45), 1.4, 5.0)
	lamp(-3.0, 2.2, -13.5, Color(0.5, 0.8, 1.0), 1.3, 5.0)
	lamp(19.3, 2.2, -29.3, Color(1.0, 0.3, 0.2), 1.3, 5.0)
	spawn_at(-21.5, -26.5, PI + PI / 4)
	item("drink", -9.0, 0.05, 6.6)
	item("medkit", 17.0, 0, -19.0)
	item("ammo", -15.8, 0, 7.0)
	item("barrier", -3.0, 0.05, -13.5)
	item("grenade", 12.4, 0, -9.6)
	item("medkit", -4.0, 0.05, -29.5)
	item("ammo", 25.5, 0.05, -32.6)
	item("drink", -31.0, 0.05, -11.0)
	twin = false
	item("drink", 0, 2.6, 0)
	particles(240, 7.0, Vector3(0.7, -0.5, 0.4), Vector2(0.028, 0.028), Color(0.6, 0.57, 0.53, 0.7), Vector3(14, 6, 14), 30.0)

func _ruins() -> void:
	sky("qwantani_sunset_puresky", 2.4, 0.5, 0.85, Vector3(0.62, -0.42, -0.45), Color(1.0, 0.72, 0.45), 1.6, Color(0.36, 0.28, 0.2), 0.013, 0.7)
	ground(Mats.tex("sand_01", 5.0, Color(0.62, 0.52, 0.4)))
	edge_walls()
	var S := Mats.tex("sandstone_blocks_05", 2.4, Color(0.7, 0.64, 0.56))
	var L := Mats.tex("large_sandstone_blocks_01", 3.0, Color(0.76, 0.67, 0.56))
	var P := Mats.tex("concrete_pavement_02", 2.6, Color(0.7, 0.62, 0.52))
	var K := Mats.tex("rock_face_03", 7.0, Color(0.74, 0.65, 0.55))
	# Cliffs around the arena
	twin = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 13:
		var h := rng.randf_range(7.5, 13.0)
		box(K, -37 + i * 6.2, -0.5, -H - 2.6 - rng.randf() * 0.8, 7.4, h, 5.5, rng.randf_range(-0.16, 0.16))
		h = rng.randf_range(7.5, 13.0)
		box(K, -H - 2.6 - rng.randf() * 0.8, -0.5, -37 + i * 6.2, 5.5, h, 7.4, rng.randf_range(-0.16, 0.16))
	for i in 5:
		prop("namaqualand_boulder_03", -30 + i * 14.0, -0.6, -H + 0.2, i * 1.3, rng.randf_range(1.3, 1.9), "hull", 0)
	twin = false
	# Temple: raised floor, ramps on two sides, colonnade and broken roof
	box(P, 0, 0, 0, 11, 1.1, 11, 0, true, false)
	box(L, 0, 1.1, 0, 2.6, 1.5, 2.6)
	twin = true
	ramp(P, 0, 0, 7.1, 3.6, 1.1, 3.2)
	ramp(P, 6.9, 0, 3.2, 2.2, 1.1, 2.8, PI / 2)
	var col := MeshKit.new()
	col.box(L, Vector3(1.05, 0.3, 1.05), MeshKit.at(0, 0.15, 0), 0.05)
	col.lathe(S, [Vector2(0.46, -0.3), Vector2(0.4, -0.45), Vector2(0.4, -1.3), Vector2(0.385, -1.32), Vector2(0.4, -1.34), Vector2(0.375, -2.3), Vector2(0.36, -2.32), Vector2(0.375, -2.34), Vector2(0.35, -3.4), Vector2(0.48, -3.6)], MeshKit.at(0, 0, 0, PI / 2), 18)
	col.box(L, Vector3(1.05, 0.28, 1.05), MeshKit.at(0, 3.74, 0), 0.05)
	for p in [[-4.7, -4.7], [-1.9, -4.7], [1.9, -4.7], [4.7, -4.7], [-4.7, -1.6]]:
		kit(col, p[0], 1.1, p[1], 0, [[Vector3(0, 1.9, 0), Vector3(0.85, 3.8, 0.85)]])
	box(L, 0, 4.98, -4.7, 10.6, 0.7, 1.2)
	box(S, -4.7, 4.98, -1.9, 1.2, 0.7, 4.4)
	# Broken walls and arches
	wall(S, -13.0, -6.0, 7.8, 3.9, 0.0, [[0.0, 2.6, 0.0, 2.75]], 0.9)
	wall(S, 10.0, -13.5, 7.8, 3.9, PI / 2, [[0.0, 2.6, 0.0, 2.75]], 0.9)
	ruin(S, -19.3, -6.0, 5.2, 2.9, 0.0, 3, 0.8)
	box(S, -9.4, 0, -9.6, 0.9, 1.35, 5.2)
	box(S, 10.0, 0, -18.8, 0.9, 2.9, 3.0)
	box(S, 14.8, 0, -8.2, 5.6, 1.25, 0.9)
	ruin(S, -12.6, 5.6, 7.2, 3.4, PI / 2, 8, 0.9)
	box(L, -8.5, 0, 12.8, 5.0, 1.3, 1.0, 0.25)
	box(L, 3.2, 0, -12.0, 1.6, 2.6, 1.6, 0.4)
	box(L, -3.6, 0, -15.6, 3.4, 1.2, 1.1, -0.2)
	ruin(S, -18.6, 9.6, 5.0, 2.8, 0.12, 12, 0.8)
	# Lookout reached by a ramp
	box(L, 19.0, 0, -15.6, 6.0, 1.9, 5.0)
	ramp(P, 13.6, 0, -15.6, 2.4, 1.9, 4.9, -PI / 2)
	box(S, 19.0, 1.9, -13.3, 6.0, 0.9, 0.4)
	prop("namaqualand_boulder_03", 17.5, -0.3, 2.8, 0.8, 1.1, "hull", 0)
	prop("namaqualand_boulder_05", -6.2, -0.1, -19.0, 0.3, 2.2, "hull", 0)
	prop("namaqualand_boulder_05", 20.5, -0.1, 7.6, 2.0, 2.4, "hull", 0)
	prop("dead_quiver_trunk", -15.8, 0, -12.6, 0.0, 1.7, "box", 0)
	prop("wooden_crate_02", -16.4, 0, 3.0, 0.4, 1.7)
	prop("wooden_military_crate", 14.6, 0, -5.8, 0.2, 1.7)
	prop("wooden_crate_02", 6.6, 0, -9.0, 1.1, 1.8)
	# The tomb: a dark hall with pillars
	house(L, L, P, -7.0, -29.5, 17.0, 10.0, 3.8, {s = [[0.0, 2.8, 0.0, 2.8], [-6.0, 1.4, LOW, TOP], [6.0, 1.4, LOW, TOP]], n = [[-5.0, 1.8, 0.0, DOOR]], e = [[1.5, 1.8, 0.0, DOOR]], w = [[0.0, 1.8, 0.0, DOOR]]}, Color(1.0, 0.55, 0.24), 1.7)
	for p in [[-11.0, -31.3], [-11.0, -27.6], [-3.0, -31.3], [-3.0, -27.6]]:
		box(S, p[0], 0.04, p[1], 0.8, 3.76, 0.8)
	box(L, -7.0, 0.04, -31.6, 2.6, 0.95, 1.2)
	# Market square under fire
	ruin(S, 13.0, -29.0, 9.0, 3.2, PI / 2, 21, 0.6)
	ruin(S, 18.2, -25.0, 4.6, 2.6, 0.0, 22, 0.6)
	ruin(S, 23.5, -30.5, 8.0, 3.3, PI / 2, 23, 0.6)
	ruin(S, 18.5, -32.8, 5.0, 2.2, 0.1, 24, 0.6)
	box(L, 28.6, 0, -25.4, 3.6, 1.2, 1.0, 0.5)
	prop("wooden_crate_02", 15.0, 0, -31.4, 0.3, 1.9)
	prop("old_military_crate", 20.8, 0, -27.0, 1.0, 1.6)
	# House on the west side
	house(S, null, P, -29.5, -8.0, 9.5, 12.0, 3.3, {e = [[-3.0, 1.8, 0.0, DOOR], [2.5, 2.2, LOW, TOP]], w = [[2.0, 1.6, LOW, TOP]], n = [[1.0, 1.8, 0.0, DOOR]], s = [[-1.0, 1.8, 0.0, DOOR]]})
	wall(S, -29.5, -7.0, 8.7, 3.3, 0.0, [[-2.6, 1.8, 0.0, DOOR]])
	box(L, -31.8, 3.3, -11.0, 5.0, 0.35, 6.0)
	ruin(L, -29.0, 6.6, 9.0, 3.0, 0.2, 31, 0.8)
	ruin(L, -24.6, 13.0, 7.0, 2.6, PI / 2 + 0.2, 32, 0.8)
	ruin(L, -31.0, 16.4, 5.0, 2.2, -0.3, 33, 0.8)
	prop("namaqualand_boulder_05", -31.5, -0.1, 22.0, 1.0, 2.6, "hull", 0)
	prop("dead_quiver_trunk", -23.5, 0, 20.5, 1.2, 1.9, "box", 0)
	sandbags(-20.5, -20.5, 3.8, -0.8)
	sandbags(4.6, -21.2, 4.4, 0.1)
	sandbags(-22.6, 0.6, 4.4, PI / 2)
	fire(-16.4, -22.6)
	fire(26.5, -20.0)
	for s in [-3.8, 3.8]:
		var f := MeshKit.new().lathe(Mats.flat(Color(0.1, 0.08, 0.07), 0.6, 0.6, 0.4), [Vector2(0.1, 0), Vector2(0.1, -0.6), Vector2(0.38, -0.8), Vector2(0.42, -0.95), Vector2(0.36, -0.95), Vector2(0.0, -0.86)], MeshKit.at(0, 0, 0, PI / 2), 18)
		f.ball(Mats.glow(Color(1, 0.45, 0.1), 6.0), Vector3(0.24, 0.3, 0.24), MeshKit.at(0, 1.05, 0), 12, 8)
		kit(f, s, 1.1, -2.6)
	lamp(-3.8, 2.5, -2.6, Color(1, 0.55, 0.2), 2.6, 8.0, false, true)
	spawn_at(-22.5, -26.5, PI + PI / 4)
	item("drink", -15.8, 0, 6.6)
	item("medkit", 20.0, 1.9, -16.4)
	item("ammo", 5.0, 0, -15.4)
	item("barrier", -13.0, 0, -6.0)
	item("grenade", 15.2, 0, -10.6)
	item("medkit", -7.0, 0.05, -28.6)
	item("drink", 18.4, 0, -29.0)
	item("ammo", -31.0, 0.05, -10.0)
	twin = false
	item("drink", 0, 1.1, 2.6)
	smoke(75, -65)
	smoke(-90, 10)
	particles(420, 3.2, Vector3(3.4, -0.3, 1.2), Vector2(0.035, 0.035), Color(0.72, 0.58, 0.42, 0.55), Vector3(15, 6, 15), 14.0)

func _neon() -> void:
	sky("qwantani_night_puresky", 0.0, 0.16, 4.2, Vector3(0.4, -0.8, 0.5), Color(0.45, 0.58, 1.0), 0.45, Color(0.035, 0.04, 0.085), 0.016, 1.0)
	env.glow_intensity = 0.8
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.46, 0.66)
	env.ambient_light_energy = 1.5
	ground(Mats.tex("asphalt_02", 4.0, Color(0.32, 0.34, 0.39), 0.34))
	edge_walls()
	var Bk := Mats.tex("brick_wall_10", 2.2, Color(0.85, 0.77, 0.77))
	var Fb := Mats.tex("factory_brick", 2.4, Color(0.7, 0.64, 0.66))
	var Cn := Mats.tex("concrete_wall_006", 3.2, Color(0.68, 0.71, 0.78))
	var Cb := Mats.tex("concrete_block_wall", 2.2, Color(1.4, 1.4, 1.55))
	var Pv := Mats.tex("patterned_paving", 2.4, Color(0.55, 0.57, 0.64), 0.5)
	var Mt := Mats.tex("metal_plate", 1.6, Color(0.56, 0.56, 0.64))
	var warm := Color(1.0, 0.66, 0.34)
	var pink := Color(1.0, 0.15, 0.5)
	var cyan := Color(0.1, 0.75, 1.0)
	twin = true
	for i in 6:
		var hs := [15.0, 19.0, 13.0, 17.0, 14.0, 20.0]
		building([Bk, Fb, Cn, Bk, Fb, Cn][i], -30.7 + i * 12.3, -H - 4.0, 12.2, hs[i], 8.0, warm if i % 2 else Color(0.5, 0.75, 1.0), 11 + i, Vector3(0, 0, 1))
		building([Fb, Cn, Bk, Fb, Bk, Cn][i], -H - 4.0, -30.7 + i * 12.3, 8.0, hs[5 - i], 12.2, warm if i % 2 == 0 else Color(0.8, 0.5, 1.0), 31 + i, Vector3(1, 0, 0))
	twin = false
	# Central arcade: a building you can run through
	box(Pv, 0, -0.98, 0, 14, 1.0, 10, 0, true, false)
	twin = true
	box(Fb, -5.2, 0, -3.9, 3.6, 3.2, 0.5)
	box(Fb, 2.4, 0, -3.9, 5.4, 3.2, 0.5)
	box(Fb, -6.8, 0, -2.6, 0.5, 3.2, 2.4)
	box(Cn, -1.6, 0, 0.0, 0.6, 3.2, 0.6)
	twin = false
	box(Cn, 0, 3.2, 0, 14.6, 0.4, 9.0)
	twin = true
	box(Cb, 0, 3.6, -4.35, 14.6, 0.9, 0.25)
	ramp(Mt, 10.55, 0, -2.6, 2.2, 3.6, 6.6, PI / 2)
	neon("ARCADE", 0, 4.2, -4.6, PI, pink, 1.5)
	neon("TANGO", -7.2, 2.0, 1.6, -PI / 2, cyan, 0.8)
	lamp(-3.6, 2.7, 0, Color(1.0, 0.35, 0.6), 2.0, 7.0)
	var arc := MeshKit.new()
	arc.box(Mats.flat(Color(0.06, 0.06, 0.09), 0.3, 0.4, 0.3), Vector3(0.8, 1.9, 0.75), MeshKit.at(0, 0.95, 0), 0.05)
	arc.box(Mats.glow(cyan, 2.0), Vector3(0.6, 0.45, 0.04), MeshKit.at(0, 1.35, 0.37, -0.2), 0.0)
	arc.box(Mats.glow(pink, 2.4), Vector3(0.7, 0.16, 0.04), MeshKit.at(0, 1.77, 0.37), 0.0)
	for x in [-4.6, -3.6, 3.2, 4.2]:
		kit(arc, x, 0.02, -3.2, 0, [[Vector3(0, 0.95, 0), Vector3(0.8, 1.9, 0.75)]])
	# Alley blocks
	building(Bk, -14.6, -10.5, 6.5, 8.6, 5.0, warm, 71, Vector3(0, 0, -1))
	box(Cb, 11.5, 0, -11.8, 0.4, 2.7, 6.4)
	box(Cb, 8.2, 0, -15.0, 6.8, 2.7, 0.4)
	box(Cb, -9.6, 0, 9.5, 5.0, 1.25, 0.4)
	box(Cn, -17.0, 0, 3.4, 3.4, 3.0, 3.4)
	box(Cn, -2.5, 0, -11.0, 3.0, 1.2, 1.1)
	neon("NOODLES", -14.6, 3.0, -7.85, 0, Color(1, 0.35, 0.1), 0.95)
	neon("HOTEL", -14.6, 5.9, -13.35, PI, cyan, 1.3)
	neon("BAR", 11.2, 1.9, -11.8, -PI / 2, pink, 0.9)
	neon("24H", -17.0, 2.2, 5.25, 0, Color(0.3, 1.0, 0.45), 0.9)
	neon("CREATED BY TANGO", 0, 8.5, -H + 0.25, 0, Color(1.0, 0.5, 0.12), 1.9)
	prop("covered_car", -7.6, 0, -19.2, PI / 2 + 0.1, 1.05)
	prop("covered_car", 25.0, 0, -5.2, 0.05, 1.05)
	prop("covered_car", -23.4, 0, 12.5, 0.1, 1.05)
	prop("metal_trash_can", -10.2, 0, -10.8, PI / 2, 1.15)
	prop("trashbag", -10.4, 0, -12.6, 0.3, 1.3, "", 35)
	prop("trashbag", -10.6, 0, -9.1, 1.9, 1.1, "", 35)
	prop("utility_box_02", 8.9, 0, -9.2, 0.4, 1.25)
	prop("utility_box_01", -13.0, 0, 13.4, 0.0, 1.3)
	prop("concrete_road_barrier_02", 14.8, 0, 2.5, 1.45)
	prop("concrete_road_barrier_02", -4.6, 0, 15.2, 0.1)
	prop("wooden_crate_02", 14.4, 0, -16.2, 0.4, 1.9)
	prop("exterior_aircon_unit", -14.6, 4.0, -7.7, PI, 1.0, "", 45)
	# Garage
	house(Cb, Cn, Pv, -8.0, -29.5, 17.0, 10.0, 3.9, {s = [[-4.5, 3.4, 0.0, 2.9], [4.5, 3.4, 0.0, 2.9]], n = [[0.0, 1.8, 0.0, DOOR]], e = [[0.0, 1.8, LOW, TOP], [-3.0, 1.7, 0.0, DOOR]], w = [[1.0, 1.8, 0.0, DOOR]]}, Color(0.7, 0.85, 1.0), 1.5)
	wall(Cb, -8.0, -31.0, 6.0, 3.9, PI / 2, [[-1.6, 1.8, 0.0, DOOR]])
	neon("GARAGE", -8.0, 3.35, -24.35, 0, Color(1.0, 0.42, 0.1), 0.9)
	prop("covered_car", -12.6, 0.04, -30.0, 0.05, 1.05)
	prop("wooden_crate_02", -2.4, 0.04, -31.8, 0.3, 1.9)
	prop("old_tyre", -4.8, 0.04, -28.0, 0.4, 1.1, "", 35)
	# Night club
	house(Fb, Cn, Pv, 19.5, -29.0, 14.0, 10.0, 3.6, {s = [[-4.5, 1.9, 0.0, DOOR], [3.0, 2.6, LOW, TOP]], n = [[4.0, 1.8, 0.0, DOOR]], e = [[0.0, 1.8, 0.0, DOOR]], w = [[1.0, 1.8, 0.0, DOOR]]}, Color(1.0, 0.18, 0.42), 2.4)
	wall(Fb, 19.0, -30.6, 5.8, 3.6, PI / 2, [[1.2, 1.8, 0.0, DOOR]])
	box(Cn, 23.0, 0.04, -28.0, 3.6, 1.1, 0.7)
	neon("CLUB 9", 15.0, 3.1, -23.85, 0, pink, 0.9)
	# Shops
	house(Bk, Cn, Pv, -29.5, -8.0, 9.5, 14.0, 3.5, {e = [[-4.4, 1.8, 0.0, DOOR], [0.0, 2.6, LOW, TOP], [4.4, 1.8, 0.0, DOOR]], w = [[0.0, 1.8, 0.0, DOOR]], n = [[1.5, 1.8, LOW, TOP]], s = [[0.0, 1.8, 0.0, DOOR]]}, Color(0.45, 0.8, 1.0), 1.5)
	wall(Bk, -29.5, -8.6, 8.7, 3.5, 0.0, [[-2.6, 1.8, 0.0, DOOR]])
	neon("PAWN SHOP", -24.6, 2.95, -8.0, PI / 2, Color(0.3, 1.0, 0.45), 0.8)
	box(Cn, -31.0, 0.04, -12.0, 0.7, 1.1, 3.4)
	wall(Cb, -28.0, 6.4, 9.0, 2.7, 0.0, [[2.0, 1.9, 0.0, DOOR]])
	wall(Cb, -25.6, 19.4, 8.0, 2.7, PI / 2, [[0.0, 2.0, 0.0, DOOR]])
	container(-31.4, 0, 13.4, PI / 2, Color(0.3, 0.32, 0.4), true)
	prop("wooden_crate_02", -29.0, 0, 21.5, 0.6, 1.9)
	sandbags(3.0, -21.6, 4.4, 0.05)
	sandbags(-20.4, -19.4, 3.8, -0.7)
	fire(-17.0, -21.6)
	fire(28.5, -20.6)
	for p in [[-21.6, -8.0, PI / 2], [6.6, -22.6, 0.0], [23.6, -14.5, -PI / 2], [-27.5, 24.0, 0.0]]:
		prop("street_lamp_01", p[0], 0, p[1], p[2], 1.25, "", 0)
		lamp(p[0], 4.6, p[1], Color(1.0, 0.74, 0.44), 5.0, 14.0, true)
	spawn_at(-22.0, -26.5, PI + PI / 4)
	item("drink", 9.6, 0, -13.0)
	item("medkit", -20.6, 0, 4.0)
	item("ammo", -9.6, 0, 11.4)
	item("barrier", -18.8, 0, -13.2)
	item("grenade", 15.6, 0, -11.0)
	item("medkit", 22.0, 0.05, -31.4)
	item("ammo", -4.0, 0.05, -30.0)
	item("drink", -31.6, 0.05, -5.0)
	twin = false
	item("drink", 0, 3.6, 0)
	item("ammo", 0, 0.05, 2.4)
	particles(1500, 0.9, Vector3(0.6, -14, 0.3), Vector2(0.008, 0.55), Color(0.5, 0.6, 0.85, 0.2), Vector3(13, 1, 13), 1.0)

func _frost() -> void:
	sky("kloofendal_overcast_puresky", 0.0, 0.42, 0.95, Vector3(-0.62, -0.5, 0.5), Color(0.86, 0.9, 1.0), 0.8, Color(0.27, 0.31, 0.37), 0.014, 0.72)
	env.ambient_light_energy *= 1.5
	ground(Mats.tex("snow_02", 5.0, Color(0.74, 0.78, 0.84)))
	edge_walls()
	var C := Mats.tex("concrete_wall_006", 3.4, Color(0.8, 0.85, 0.9))
	var Cb := Mats.tex("concrete_block_wall", 2.4, Color(1.2, 1.27, 1.34))
	var Fl := Mats.tex("concrete_floor_worn_001", 3.0, Color(0.62, 0.65, 0.68))
	var Sn := Mats.tex("snow_02", 3.0, Color(0.78, 0.82, 0.88))
	var K := Mats.tex("rock_face_03", 7.0, Color(0.46, 0.5, 0.57))
	var Bl := Mats.tex("blue_metal_plate", 2.4, Color(0.7, 0.72, 0.74))
	var Co := Mats.tex("corrugated_iron_02", 2.2, Color(0.7, 0.72, 0.74))
	var red := Mats.glow(Color(1, 0.1, 0.06), 6.0)
	twin = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 13:
		for side in 2:
			var h := rng.randf_range(6.5, 12.0)
			var o := H + 2.6 + rng.randf() * 0.9
			var a := rng.randf_range(-0.18, 0.18)
			var px := -37 + i * 6.2 if side == 0 else -o
			var pz := -o if side == 0 else -37 + i * 6.2
			box(K, px, -0.5, pz, 7.4 if side == 0 else 5.6, h, 5.6 if side == 0 else 7.4, a)
			box(Sn, px, h - 0.6, pz, 7.7 if side == 0 else 5.9, 0.6, 5.9 if side == 0 else 7.7, a, false)
	for i in 5:
		prop("namaqualand_boulder_03", -28 + i * 13.4, -0.5, -H + 0.3, i * 1.7, rng.randf_range(1.1, 1.7), "hull", 0)
	twin = false
	# Main bunker 16 x 11 with four ways in and a roof you can hold
	box(Fl, 0, -0.97, 0, 16, 1.0, 11, 0, true, false)
	box(C, 0, 3.1, 0, 16.6, 0.45, 11.6)
	twin = true
	wall(C, 0.05, -5.4, 16.1, 3.1, 0.0, [[-1.75, 2.0, 0.0, DOOR], [1.6, 2.8, 1.1, 2.2], [5.8, 3.0, 1.1, 2.2]], 0.6)
	box(C, -7.8, 0, -3.3, 0.6, 3.1, 3.8)
	box(C, -7.8, 2.45, 0, 0.6, 0.65, 3.0)
	box(C, -2.6, 0, -1.5, 0.4, 3.1, 3.4)
	box(Cb, 0, 3.55, -5.55, 16.6, 0.8, 0.4)
	box(Sn, -4.8, 3.55, -2.6, 5.0, 0.12, 4.6, 0, false)
	ramp(Mats.tex("metal_plate", 1.6, Color(0.55, 0.58, 0.62)), 11.6, 0, 3.3, 2.4, 3.55, 6.7, PI / 2)
	kit(MeshKit.new().box(red, Vector3(0.5, 0.1, 0.12), Transform3D.IDENTITY, 0.02), -5.5, 2.75, -5.75, 0, [], false)
	lamp(-5.5, 2.5, -6.4, Color(1, 0.18, 0.1), 2.4, 7.0, false, true)
	for x in [-5.2, 1.4]:
		kit(MeshKit.new().box(Mats.flat(Color(0.5, 0.5, 0.5), 0.5, 0.5), Vector3(1.5, 0.08, 0.26), Transform3D.IDENTITY, 0.02).box(Mats.glow(Color(0.8, 0.92, 1.0), 5.0), Vector3(1.35, 0.05, 0.14), MeshKit.at(0, -0.05, 0), 0.0), x, 3.03, -2.5, 0, [], false)
		lamp(x, 2.6, -2.5, Color(0.75, 0.88, 1.0), 1.5, 7.0)
	prop("old_military_crate", 4.6, 0.03, -1.0, 0.1, 1.5)
	prop("wooden_military_crate", 4.6, 0.48, -1.0, 0.3, 1.4)
	prop("power_box_01", -7.4, 1.2, -3.4, PI / 2, 1.3, "", 30)
	# Outposts and cover
	box(Co, -15.6, 0, -8.8, 0.3, 2.9, 6.0)
	box(Co, -13.2, 0, -11.7, 5.0, 2.9, 0.3)
	box(Bl, -13.2, 2.9, -9.0, 5.6, 0.2, 6.2)
	box(Sn, -13.2, 3.1, -9.0, 5.7, 0.16, 6.3, 0, false)
	box(Bl, -10.7, 0, -6.1, 0.25, 2.9, 0.25)
	container(12.8, 0, -12.6, 0.25, Color(0.2, 0.3, 0.38))
	box(Sn, 12.8, 2.58, -12.6, 6.1, 0.14, 2.5, 0.25, false)
	container(-19.0, 0, 6.6, PI / 2 - 0.1, Color(0.42, 0.24, 0.14), true)
	box(Sn, -19.0, 2.58, 6.6, 6.1, 0.14, 2.5, PI / 2 - 0.1, false)
	box(Cb, 2.0, 0, -12.2, 4.6, 1.25, 0.5, 0.1)
	box(Cb, -9.4, 0, 13.6, 0.5, 1.25, 4.6, 0.15)
	box(Cb, 17.4, 0, -4.4, 4.0, 1.25, 0.5, -0.2)
	for p in [[-5.6, -10.4, 0.1], [6.8, -17.2, 0.9], [-14.6, 1.2, 1.5], [21.8, -9.0, 0.5], [-24.0, 4.0, 0.2]]:
		prop("concrete_road_barrier_02", p[0], 0, p[1], p[2])
	prop("namaqualand_boulder_05", -3.2, -0.15, -18.2, 0.5, 2.3, "hull", 0)
	prop("namaqualand_boulder_03", 18.6, -0.4, 2.4, 1.9, 0.95, "hull", 0)
	prop("barrel_03", -14.6, 0, -10.8, 0.3, 1.15)
	prop("Barrel_01", -13.7, 0, -11.0, 1.3, 1.15)
	prop("portable_generator", -14.4, 0, -7.0, PI / 2, 1.3)
	prop("wooden_crate_02", 8.4, 0, -9.6, 0.4, 1.8)
	# Barracks
	house(C, C, Fl, -8.0, -29.5, 18.0, 9.5, 3.2, {s = [[-6.0, 1.8, 0.0, DOOR], [-1.5, 2.2, LOW, TOP], [2.0, 2.2, LOW, TOP], [6.0, 1.8, 0.0, DOOR]], n = [[0.0, 1.8, 0.0, DOOR]], e = [[0.0, 1.8, 0.0, DOOR]], w = [[0.0, 1.8, LOW, TOP]]}, Color(0.8, 0.9, 1.0), 1.4)
	wall(C, -8.0, -29.5, 8.7, 3.2, PI / 2, [[-2.4, 1.8, 0.0, DOOR]])
	box(Sn, -8.0, 3.5, -29.5, 18.2, 0.16, 9.7, 0, false)
	for x in [-15.4, -12.8, -4.6, -2.0]:
		bunk(x, -32.4)
	# Hangar with wide doors at both ends
	house(Co, Bl, Fl, 19.5, -28.5, 15.0, 11.0, 4.6, {s = [[0.0, 5.0, 0.0, 3.4]], n = [[-4.0, 1.8, 0.0, DOOR]], e = [[0.0, 2.0, 0.0, DOOR]], w = [[-1.0, 2.0, 0.0, DOOR]]}, Color(1.0, 0.8, 0.52), 1.8)
	box(Sn, 19.5, 4.9, -28.5, 15.4, 0.16, 11.4, 0, false)
	prop("covered_car", 22.8, 0.04, -29.6, 0.1, 1.05)
	prop("old_military_crate", 14.8, 0.04, -31.4, 0.2, 1.7)
	prop("wooden_crate_02", 15.0, 0.04, -26.0, 1.0, 1.9)
	# Radio hut and trench walls
	house(Cb, C, Fl, -29.5, -8.0, 9.0, 10.0, 3.1, {e = [[-2.6, 1.8, 0.0, DOOR], [2.2, 2.2, LOW, TOP]], w = [[0.0, 1.8, LOW, TOP]], n = [[1.0, 1.8, 0.0, DOOR]], s = [[-1.0, 1.8, 0.0, DOOR]]}, Color(1.0, 0.25, 0.16), 1.5)
	box(Sn, -29.5, 3.4, -8.0, 9.2, 0.16, 10.2, 0, false)
	prop("power_box_01", -33.4, 1.2, -9.4, PI / 2, 1.3, "", 30)
	prop("wooden_military_crate", -32.4, 0.04, -5.0, 0.3, 1.8)
	for q in [[-27.0, 5.6, 8.0, 0.1], [-30.0, 10.2, 7.0, -0.1], [-26.0, 15.0, 8.0, 0.15], [-31.0, 20.0, 6.0, 0.0]]:
		box(Cb, q[0], 0, q[1], q[2], 1.7, 0.5, q[3])
		box(Sn, q[0], 1.7, q[1], q[2] + 0.1, 0.1, 0.62, q[3], false)
	sandbags(-20.4, -20.0, 3.8, -0.7)
	sandbags(3.6, -22.4, 4.4, 0.05)
	sandbags(-22.0, -1.6, 4.4, PI / 2)
	fire(-17.6, -21.8)
	fire(27.6, -19.6)
	spawn_at(-22.5, -26.5, PI + PI / 4)
	item("drink", -13.0, 0, -8.6)
	item("medkit", -19.0, 0.05, 6.6)
	item("ammo", 6.4, 0.05, -3.8)
	item("grenade", 16.4, 0, -15.2)
	item("barrier", 2.0, 0, -14.0)
	item("medkit", -4.0, 0.05, -29.0)
	item("ammo", 19.0, 0.05, -30.4)
	item("drink", -30.0, 0.05, -10.6)
	twin = false
	item("drink", 0, 3.6, 0)
	smoke(-80, -55)
	particles(1300, 6.0, Vector3(1.6, -1.9, 0.8), Vector2(0.035, 0.035), Color(0.8, 0.84, 0.9, 0.75), Vector3(14, 6, 14), 18.0)

## Two iron beds, one above the other.
func bunk(x: float, z: float, ry := 0.0) -> void:
	var m := Mats.flat(Color(0.14, 0.15, 0.14), 0.7, 0.5, 0.2)
	var c := Mats.tex("sand_01", 1.2, Color(0.4, 0.42, 0.36))
	var k := MeshKit.new()
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			k.box(m, Vector3(0.06, 1.75, 0.06), MeshKit.at(sx * 0.46, 0.88, sz * 0.98), 0.0)
	for y: float in [0.42, 1.36]:
		k.box(m, Vector3(0.94, 0.06, 1.98), MeshKit.at(0, y, 0), 0.0)
		k.box(c, Vector3(0.84, 0.14, 1.86), MeshKit.at(0, y + 0.09, 0), 0.05)
		k.box(c, Vector3(0.6, 0.12, 0.34), MeshKit.at(0, y + 0.2, -0.7), 0.05)
	kit(k, x, 0.04, z, ry, [[Vector3(0, 0.84, 0), Vector3(0.98, 1.68, 2.02)]])

## The prison: a cell block in the middle, yards on both sides, watchtowers in the corners.
func _prison() -> void:
	sky("kloofendal_overcast_puresky", 1.0, 0.22, 1.0, Vector3(-0.5, -0.55, -0.6), Color(0.72, 0.82, 0.86), 0.7, Color(0.17, 0.2, 0.2), 0.016, 0.8)
	env.adjustment_saturation = 0.72
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.62, 0.6)
	env.ambient_light_energy = 2.6
	ground(Mats.tex("asphalt_02", 4.5, Color(0.5, 0.53, 0.52), 0.75))
	edge_walls()
	var C := Mats.tex("concrete_wall_006", 3.4, Color(0.82, 0.87, 0.83))
	var D := Mats.tex("concrete_wall_006", 3.0, Color(0.62, 0.68, 0.65))
	var Cb := Mats.tex("concrete_block_wall", 2.3, Color(1.5, 1.58, 1.5))
	var Fl := Mats.tex("concrete_floor_worn_001", 3.0, Color(0.5, 0.53, 0.5), 0.8)
	var Br := Mats.tex("brick_wall_10", 2.2, Color(0.78, 0.72, 0.68))
	var Mt := Mats.tex("metal_plate", 1.6, Color(0.42, 0.44, 0.43))
	var Rf := Mats.tex("corrugated_iron_02", 2.2, Color(0.5, 0.52, 0.5))
	var Ti := Mats.tex("patterned_paving", 1.3, Color(0.75, 0.84, 0.8), 0.45)
	var cold := Color(0.72, 0.9, 0.95)
	var dim := Color(1.0, 0.7, 0.38)
	# Perimeter: high wall, buttresses, wire
	twin = true
	box(C, 0, -0.2, -H - 0.6, H * 2 + 3, 7.2, 1.2)
	box(C, -H - 0.6, -0.2, 0, 1.2, 7.2, H * 2 + 1)
	box(D, 0, 7.0, -H - 0.6, H * 2 + 3, 0.3, 1.6, 0, false)
	box(D, -H - 0.6, 7.0, 0, 1.6, 0.3, H * 2 + 1, 0, false)
	for i in 9:
		box(D, -32 + i * 8.0, 0, -H + 0.2, 0.9, 6.4, 0.6, 0, false)
		box(D, -H + 0.2, 0, -32 + i * 8.0, 0.6, 6.4, 0.9, 0, false)
	wire(0, 7.3, -H - 0.6, H * 2)
	wire(-H - 0.6, 7.3, 0, H * 2, PI / 2)
	tower(-H - 3.0, -H - 3.0, -2.36)
	tower(H + 3.0, -H - 3.0, 2.36)
	# --- the cell block, 34 x 18
	twin = false
	box(Fl, 0, -0.96, 0, 34.0, 1.0, 18.2, 0, true, false)
	twin = true
	var outer := []
	for i in 8:
		var cx := -14.875 + i * 4.25
		if i in [1, 4, 6]:
			outer.append([cx, 1.9, 0.0, DOOR])
		else:
			outer.append([cx, 1.3, 1.75, 2.5])
			bars(cx, 1.75, -9.0, 1.3, 0.75)
	wall(C, 0, -9.0, 34.0, 3.4, 0.0, outer)
	var front := []
	for i in 8:
		front.append([-14.875 + i * 4.25, 1.8, 0.0, DOOR])
		bars(-14.875 + i * 4.25 + 1.75, 0.04, -2.72, 1.7, 2.3)      # the sliding doors stand open
	wall(D, 0, -3.0, 34.0, 3.4, 0.0, front, 0.35)
	for i in range(1, 8):
		wall(D, -17.0 + i * 4.25, -6.0, 5.6, 3.4, PI / 2, [[0.9, 1.7, 0.0, DOOR]] if i in [2, 3, 5, 7] else [], 0.3)
	for i in [0, 2, 3, 5, 7]:
		bunk(-14.875 + i * 4.25 - 1.45, -7.6)
	wall(C, -17.0, 0, 17.6, 3.4, PI / 2, [[0.0, 3.4, 0.0, 2.8]])
	# roof over the cells, open above the hall: hold it, or drop in
	box(C, 0, 3.4, -6.15, 34.8, 0.35, 6.6)
	wall(Cb, -10.0, -9.2, 12.0, 0.95, 0.0, [], 0.35, 3.75)
	wall(Cb, 8.0, -9.2, 11.0, 0.95, 0.0, [], 0.35, 3.75)
	box(Cb, -5.0, 3.75, -4.4, 3.0, 1.1, 0.4)
	box(Cb, 9.0, 3.75, -6.0, 0.4, 1.1, 2.6)
	ramp(Mt, -21.3, 0, -6.4, 2.6, 3.75, 7.4, -PI / 2)
	box(Mt, -9.0, 3.5, 0, 2.4, 0.25, 6.1)
	bars(-10.2, 3.75, 0, 6.0, 0.95, PI / 2)
	bars(-7.8, 3.75, 0, 6.0, 0.95, PI / 2)
	for x in [-15.0, -3.0]:
		box(D, x, 3.35, 0, 0.45, 0.4, 6.0, 0, false)
	for x in [-12.7, -4.2]:
		bulb(x, 3.0, 0, dim if x < -8 else cold)
		lamp(x, 2.6, 0, dim if x < -8 else cold, 2.2, 9.0, false, x < -8)
	lamp(-6.3, 2.6, -6.2, Color(1.0, 0.22, 0.12), 1.3, 5.5, false, true)
	lamp(10.6, 2.6, -6.2, cold, 1.2, 5.5)
	prop("concrete_road_barrier_02", -12.6, 0.04, 0.5, 1.3)
	prop("old_military_crate", -6.4, 0.04, -1.6, 0.3, 1.6)
	prop("wooden_crate_02", -0.9, 0.04, 1.2, 0.5, 1.9)
	sandbags(-15.0, -1.3, 2.5, 0.2)
	rubble(D, -8.4, 1.6, 1.6, 41)
	# --- washroom
	house(Cb, C, Ti, -10.0, -25.5, 15.0, 9.5, 3.4, {s = [[-5.0, 1.8, 0.0, DOOR], [0.5, 2.2, 1.75, 2.5], [5.0, 1.8, 0.0, DOOR]], n = [[-3.5, 1.8, 0.0, DOOR]], e = [[-1.0, 1.8, 0.0, DOOR]], w = [[0.0, 1.8, 1.75, 2.5]]}, cold, 1.7)
	for q in [[-13.0, -27.0], [-13.0, -24.0], [-7.6, -27.0], [-7.6, -24.0]]:
		wall(Ti, q[0], q[1], 3.0, 1.7, 0.0, [], 0.22)
	var pipe := MeshKit.new()
	for i in 6:
		pipe.box(Mats.flat(Color(0.4, 0.42, 0.42), 0.9, 0.3), Vector3(0.05, 1.0, 0.05), MeshKit.at(-5.5 + i * 2.2, 2.7, 0), 0.0)
	pipe.box(Mats.flat(Color(0.4, 0.42, 0.42), 0.9, 0.3), Vector3(12.0, 0.06, 0.06), MeshKit.at(0, 3.2, 0), 0.0)
	kit(pipe, -10.0, 0, -29.6, 0.0, [], false)
	# --- guard house, two rooms
	house(Br, Rf, Fl, 16.0, -26.0, 15.0, 10.0, 3.4, {s = [[-4.6, 1.8, 0.0, DOOR], [-0.6, 2.0, LOW, TOP], [4.4, 1.8, 0.0, DOOR]], n = [[3.5, 1.8, 0.0, DOOR], [-3.5, 2.0, LOW, TOP]], e = [[1.0, 2.0, LOW, TOP]], w = [[0.5, 1.8, 0.0, DOOR]]}, dim, 1.7)
	wall(Br, 16.4, -26.0, 9.2, 3.4, PI / 2, [[2.6, 1.8, 0.0, DOOR]], 0.3)
	bunk(10.0, -29.4)
	bunk(12.4, -29.4)
	box(Mt, 20.6, 0.04, -26.2, 2.4, 0.95, 1.1)
	prop("old_military_crate", 21.8, 0.04, -29.8, 0.1, 1.6)
	# --- vehicle shed on the west side
	house(C, Rf, Fl, -29.5, 6.0, 10.0, 13.0, 4.0, {e = [[-2.8, 3.6, 0.0, 3.0], [3.8, 1.8, 0.0, DOOR]], n = [[0.0, 1.8, 0.0, DOOR]], s = [[-1.5, 1.8, 0.0, DOOR]], w = []}, dim, 1.6)
	prop("covered_car", -31.2, 0.04, 8.0, 0.05, 1.05)
	prop("portable_generator", -26.0, 0.04, 11.2, 0.4, 1.3)
	prop("wooden_crate_02", -33.0, 0.04, 2.0, 0.4, 1.9)
	# --- shelled workshop
	ruin(Br, -28.5, -18.0, 9.0, 3.2, 0.0, 51)
	ruin(Br, -24.2, -13.6, 7.6, 3.0, PI / 2, 52)
	ruin(Br, -32.4, -12.0, 5.0, 2.6, PI / 2, 53)
	ruin(Br, -28.0, -8.4, 4.6, 2.2, 0.1, 54)
	# --- yard cover
	container(1.8, 0, -15.6, 0.1, Color(0.2, 0.25, 0.22))
	container(27.8, 0, -13.6, PI / 2 - 0.08, Color(0.36, 0.2, 0.15), true)
	container(1.0, 0, -31.8, 0.0, Color(0.3, 0.31, 0.3), true)
	for p in [[-17.4, -14.4, 0.2], [-7.4, -13.2, 1.4], [8.8, -13.4, 0.1], [20.4, -13.0, 1.3], [25.6, -5.0, 0.2], [-23.4, 18.0, 0.7], [28.8, -30.6, 0.5]]:
		prop("concrete_road_barrier_02", p[0], 0, p[1], p[2])
	sandbags(-12.6, -17.0, 4.4, 0.1)
	sandbags(14.6, -17.8, 4.4, -0.1)
	sandbags(22.4, -1.6, 4.4, PI / 2)
	sandbags(-21.4, -21.8, 3.8, -0.7)
	sandbags(-21.4, 13.0, 3.8, PI / 2)
	prop("wooden_crate_02", 5.4, 0, -21.4, 0.4, 1.9)
	prop("wooden_crate_02", 5.6, 0.88, -21.4, 0.7, 1.7)
	prop("wooden_military_crate", -1.6, 0, -21.6, 0.2, 1.9)
	prop("utility_box_02", 24.4, 0, -24.6, PI / 2, 1.3)
	prop("Barrel_01", -19.0, 0, -11.6, 0.4, 1.15)
	prop("old_tyre", 10.4, 0, -20.4, 0.4, 1.1, "", 35)
	fire(-4.6, -18.6)
	fire(24.6, -19.2)
	fire(-23.0, -4.0)
	spawn_at(-25.0, -27.0, PI + PI / 4)
	item("medkit", -14.875 + 4.25 * 3, 0.05, -5.0)
	item("ammo", -10.0, 0.05, -25.5)
	item("drink", 20.0, 0.05, -23.8)
	item("grenade", -28.4, 0, -13.4)
	item("barrier", 1.0, 0.05, -31.8)
	item("drink", -28.0, 0.05, 5.0)
	item("medkit", 27.8, 0.05, -13.6)
	item("ammo", 6.0, 3.75, -7.0)
	twin = false
	item("drink", 0, 0.05, 0)
	smoke(-75, -50)
	smoke(60, -80)
	smoke(95, 40)
	particles(420, 8.0, Vector3(0.6, -0.8, 0.4), Vector2(0.03, 0.03), Color(0.6, 0.62, 0.62, 0.75), Vector3(14, 6, 14), 26.0)
