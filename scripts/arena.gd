class_name Arena extends Node3D
## Builds one of the maps: geometry, colliders, occluders, lights, sky, spawns, navigation.
## With `twin` on, every piece is also placed rotated 180 degrees, so both sides are equal.

const MAPS := [
	{name = "RUST HARBOR", sub = "Container yard at sunset", col = Color("ff8a3c")},
	{name = "SUNSTONE RUINS", sub = "Desert temple at noon", col = Color("ffd36b")},
	{name = "NEON DISTRICT", sub = "Rain-soaked back streets", col = Color("ff4fd8")},
	{name = "FROSTLINE BUNKER", sub = "Snowbound outpost", col = Color("8fd8ff")},
]
const H := 24.0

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
	for it: Array in items:
		var p := Pickup.new()
		p.kind = it[0]
		p.position = it[1]
		add_child(p)
		pickups.append(p)
	_bake()
	mesh_total = _geo.find_children("*", "MeshInstance3D", true, false).size()
	Game.apply_graphics(env, sun)

# --- building blocks ---------------------------------------------------------

func _place(n: Node3D, pos: Vector3, ry: float) -> void:
	n.position = pos
	n.rotation.y = ry
	_geo.add_child(n)

func _each(pos: Vector3, ry: float) -> Array:
	return [[pos, ry], [Vector3(-pos.x, pos.y, -pos.z), ry + PI]] if twin else [[pos, ry]]

func box(mat: Material, x: float, y: float, z: float, sx: float, sy: float, sz: float, ry := 0.0, solid := true, occ := true) -> void:
	var size := Vector3(sx, sy, sz)
	var key := [mat, size]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = MeshKit.new().box(mat, size, Transform3D.IDENTITY, minf(0.03, minf(sx, minf(sy, sz)) * 0.1)).mesh()
	for e in _each(Vector3(x, y + sy * 0.5, z), ry):
		var n := MeshInstance3D.new()
		n.mesh = _mesh_cache[key]
		_place(n, e[0], e[1])
		if solid:
			_solid(n, size)
		if occ and solid and sy >= 1.8 and maxf(sx, sz) >= 2.0:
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
		var n := MeshInstance3D.new()
		n.mesh = m
		_place(n, e[0], e[1])
		var h := Node3D.new()
		h.transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, rise * 0.5 - 0.09 * cos(a), 0))
		n.add_child(h)
		_solid(h, size)

func kit(k: MeshKit, x: float, y: float, z: float, ry := 0.0, colliders := [], shadows := true) -> void:
	var m := k.mesh()
	for e in _each(Vector3(x, y, z), ry):
		var n := MeshInstance3D.new()
		n.mesh = m
		if not shadows:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_place(n, e[0], e[1])
		for c: Array in colliders:
			var h := Node3D.new()
			h.position = c[0]
			n.add_child(h)
			_solid(h, c[1])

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
			if col == "hull":
				var key := "hull_%s_%s_%s" % [name, m.name, sc]
				if not _prop_cache.has(key):
					var pts := PackedVector3Array()
					var hull := m.mesh.create_convex_shape(true, true)
					for p in hull.points:
						pts.append(rel * p)
					hull.points = pts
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

func lamp(x: float, y: float, z: float, c: Color, e: float, r: float, shadow := false) -> void:
	for q in _each(Vector3(x, y, z), 0.0):
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = e
		l.omni_range = r
		l.omni_attenuation = 1.3
		l.shadow_enabled = shadow and Game.level() >= 3
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40.0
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
	env.volumetric_fog_density = fog_d * 1.6
	env.volumetric_fog_albedo = fog_col.lightened(0.4)
	env.volumetric_fog_length = 50.0
	env.ssao_intensity = 1.8
	env.ssao_radius = 0.9
	env.ssr_max_steps = 40
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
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
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_place(n, e[0], e[1])
	if light:
		var f := Basis(Vector3.UP, ry) * Vector3(0, 0, 1.2)
		lamp(x + f.x, y - 0.4, z + f.z, c, 2.6, 9.0)

func ground(mat: Material) -> void:
	var t := twin
	twin = false
	for gx in 4:
		for gz in 4:
			box(mat, -30 + gx * 20.0, -1.0, -30 + gz * 20.0, 20, 1, 20, 0, true, false)
	twin = t

func particles(amount: int, life: float, vel: Vector3, size: Vector2, col: Color, area: Vector3, spread: float) -> void:
	var p := GPUParticles3D.new()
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
	for i in 90:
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
		var n := MeshInstance3D.new()
		n.mesh = _mesh_cache[key]
		_place(n, e[0], e[1])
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

func edge_walls() -> void:
	# Invisible limits behind the scenery.
	for s in [-1, 1]:
		for ax in 2:
			var b := StaticBody3D.new()
			b.collision_layer = 1
			var c := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1, 30, 60) if ax == 0 else Vector3(60, 30, 1)
			c.shape = sh
			b.add_child(c)
			b.position = Vector3(s * (H + 0.5), 15, 0) if ax == 0 else Vector3(0, 15, s * (H + 0.5))
			_geo.add_child(b)

# --- maps ------------------------------------------------------------------------

func _harbor() -> void:
	sky("qwantani_sunset_puresky", 0.6, 1.0, 1.0, Vector3(-0.72, -0.42, -0.55), Color(1.0, 0.66, 0.38), 2.8, Color(0.6, 0.42, 0.33), 0.004, 0.86)
	ground(Mats.tex("asphalt_02", 5.0, Color(0.85, 0.83, 0.8)))
	edge_walls()
	var R := Color(0.62, 0.16, 0.1)
	var B := Color(0.1, 0.27, 0.48)
	var O := Color(0.85, 0.42, 0.1)
	var G := Color(0.14, 0.38, 0.26)
	var W := Color(0.75, 0.74, 0.7)
	var pal := [R, B, O, G, W, B, R, G, O]
	twin = true
	for i in 8:
		container(-21.4 + i * 6.12, 0, -H - 1.24, 0, pal[i])
		container(-21.0 + i * 6.12, 2.6, -H - 1.24, 0, pal[(i + 3) % 9])
		container(-H - 1.24, 0, -21.4 + i * 6.12, PI / 2, pal[(i + 5) % 9])
		if i % 3 != 1:
			container(-H - 1.24, 2.6, -21.0 + i * 6.12, PI / 2, pal[(i + 7) % 9])
	twin = false
	# Centre block with a sniper roof
	container(0, 0, 1.23, 0, O)
	container(0, 0, -1.23, 0, B)
	twin = true
	ramp(Mats.tex("metal_plate", 1.6, Color(0.75, 0.73, 0.7)), 5.75, 0, 1.2, 1.8, 2.6, 5.4, PI / 2)
	box(Mats.tex("concrete_wall_006", 3.0), 1.4, 2.6, -2.2, 1.9, 0.95, 0.3)
	container(-12.5, 0, -7.0, PI / 2, G)
	container(-9.0, 0, 6.6, 0.0, W, true)
	container(9.5, 0, -12.8, 0.0, R)
	container(8.9, 2.6, -12.8, 0.0, G)
	container(-3.0, 0, -13.5, PI / 2, B, true)
	container(-18.5, 0, 14.5, 0.35, O)
	container(17.8, 0, -3.2, PI / 2 + 0.12, W)
	for p in [[-6.5, -5.0, 0.2], [13.2, -7.5, 1.4], [-14.5, 2.2, 0.0], [3.5, -8.6, 1.57], [-3.5, 17.5, 0.1]]:
		prop("concrete_road_barrier_02", p[0], 0, p[1], p[2], 1.0, "box")
	for p in [[-5.9, -9.2, 0.3, "Barrel_01"], [-6.6, -9.5, 2.0, "barrel_03"], [-6.1, -10.0, 1.0, "Barrel_01"], [14.5, -11.0, 0.6, "barrel_03"], [15.1, -11.5, 0.0, "Barrel_01"], [-15.0, -11.3, 0.9, "Barrel_01"]]:
		prop(p[3], p[0], 0, p[1], p[2], 1.15)
	prop("wooden_crate_02", -8.0, 0, -13.0, 0.3, 1.9)
	prop("wooden_crate_02", -8.1, 0.88, -13.0, 0.5, 1.7)
	prop("old_military_crate", 12.0, 0, 3.4, 1.4, 1.6)
	prop("wooden_military_crate", 12.0, 0.48, 3.4, 1.6, 1.5)
	prop("covered_car", -18.0, 0, -3.5, 0.2, 1.05)
	prop("portable_generator", 6.6, 0, -15.6, 0.4, 1.3)
	prop("old_tyre", -12.0, 0, 11.6, 0.4, 1.1, "", 35)
	prop("old_tyre", -12.1, 0.18, 11.6, 1.4, 1.1, "", 35)
	prop("small_lpg_tank", 7.6, 0, -15.3, 0.0, 1.2, "box", 40)
	prop("trashbag", -15.6, 0, -7.6, 0.7, 1.2, "", 35)
	# Gantry crane over the yard
	var y := Mats.tex("rusty_metal_02", 2.5, Color(1.0, 0.72, 0.25))
	box(y, 21.5, 0, 9.0, 0.7, 12, 0.7)
	box(y, 21.5, 0, 15.0, 0.7, 12, 0.7)
	twin = false
	for z in [9.0, 15.0]:
		box(y, 0, 12, z, 47, 0.9, 0.6, 0, false)
	for z in [-9.0, -15.0]:
		box(y, 0, 12, z, 47, 0.9, 0.6, 0, false)
	for i in 12:
		box(y, -22 + i * 4.0, 12.2, 12, 0.3, 0.3, 6, 0, false)
	box(Mats.flat(Color(0.1, 0.1, 0.11), 0.6, 0.5, 0.2), 6, 10.8, 12, 2.2, 1.3, 2.0, 0, false)
	box(Mats.flat(Color(0.1, 0.1, 0.11), 0.6, 0.5), 6, 6.6, 12, 0.07, 4.4, 0.07, 0, false)
	container(6, 4.0, 12, 0.5, R)
	twin = true
	kit(MeshKit.new().box(Mats.flat(Color(0.15, 0.15, 0.16), 0.7, 0.4), Vector3(0.14, 6.5, 0.14), MeshKit.at(0, 3.25, 0)).box(Mats.glow(Color(1, 0.85, 0.6), 7.0), Vector3(0.6, 0.12, 0.3), MeshKit.at(0, 6.45, 0.3)), -22.5, 0, -14.5, 0.8)
	lamp(-21.6, 6.0, -13.7, Color(1, 0.8, 0.55), 3.5, 13.0)
	lamp(-9.0, 2.2, 6.6, Color(1, 0.75, 0.45), 1.6, 5.0)
	lamp(-3.0, 2.2, -13.5, Color(0.5, 0.8, 1.0), 1.6, 5.0)
	spawn_at(-19.5, -19.5, PI + PI / 4)
	item("drink", -9.0, 0.05, 6.6)
	item("medkit", 17.0, 0, -19.0)
	item("ammo", -15.8, 0, 7.0)
	item("barrier", -3.0, 0.05, -13.5)
	item("grenade", 12.4, 0, -9.6)
	twin = false
	item("drink", 0, 2.6, 0)

func _ruins() -> void:
	sky("kloofendal_43d_clear_puresky", 2.2, 1.0, 1.0, Vector3(0.5, -0.95, -0.38), Color(1.0, 0.92, 0.78), 2.3, Color(0.8, 0.7, 0.56), 0.0026, 0.66)
	ground(Mats.tex("sand_01", 5.0, Color(0.95, 0.78, 0.58)))
	edge_walls()
	var S := Mats.tex("sandstone_blocks_05", 2.4, Color(1.0, 0.93, 0.82))
	var L := Mats.tex("large_sandstone_blocks_01", 3.0, Color(1.1, 0.98, 0.82))
	var P := Mats.tex("concrete_pavement_02", 2.6, Color(1.05, 0.92, 0.76))
	var K := Mats.tex("rock_face_03", 7.0, Color(1.15, 1.0, 0.85))
	# Cliffs around the arena
	twin = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var h := rng.randf_range(7.5, 13.0)
		box(K, -25 + i * 6.2, -0.5, -H - 2.6 - rng.randf() * 0.8, 7.4, h, 5.5, rng.randf_range(-0.16, 0.16))
		h = rng.randf_range(7.5, 13.0)
		box(K, -H - 2.6 - rng.randf() * 0.8, -0.5, -25 + i * 6.2, 5.5, h, 7.4, rng.randf_range(-0.16, 0.16))
	for i in 6:
		prop("namaqualand_boulder_03", -21 + i * 8.0, -0.6, -H + 0.2, i * 1.3, rng.randf_range(1.3, 1.9), "hull", 0)
	twin = false
	# Temple: raised floor, ramps on two sides, colonnade and broken roof
	box(P, 0, 0, 0, 11, 1.1, 11, 0, true, false)
	box(L, 0, 1.1, 0, 2.6, 1.5, 2.6)
	twin = true
	ramp(P, 0, 0, 7.1, 3.6, 1.1, 3.2)
	ramp(P, 6.9, 0, 3.2, 2.2, 1.1, 2.8, PI / 2)
	var col := MeshKit.new()
	col.box(L, Vector3(1.05, 0.3, 1.05), MeshKit.at(0, 0.15, 0), 0.05)
	col.lathe(S, [Vector2(0.46, -0.3), Vector2(0.4, -0.45), Vector2(0.4, -1.3), Vector2(0.385, -1.32), Vector2(0.4, -1.34), Vector2(0.375, -2.3), Vector2(0.36, -2.32), Vector2(0.375, -2.34), Vector2(0.35, -3.4), Vector2(0.48, -3.6)].map(func(v: Vector2) -> Vector2: return v), MeshKit.at(0, 0, 0, PI / 2), 24)
	col.box(L, Vector3(1.05, 0.28, 1.05), MeshKit.at(0, 3.74, 0), 0.05)
	for p in [[-4.7, -4.7], [-1.9, -4.7], [1.9, -4.7], [4.7, -4.7], [-4.7, -1.6]]:
		kit(col, p[0], 1.1, p[1], 0, [[Vector3(0, 1.9, 0), Vector3(0.85, 3.8, 0.85)]])
	box(L, 0, 4.98, -4.7, 10.6, 0.7, 1.2)
	box(S, -4.7, 4.98, -1.9, 1.2, 0.7, 4.4)
	# Broken walls and arches
	for a in [[-13.0, -6.0, 0.0], [10.0, -13.5, PI / 2]]:
		var bs := Basis(Vector3.UP, a[2])
		for s in [[-2.6, 2.6], [2.6, 2.6]]:
			var o := bs * Vector3(s[0], 0, 0)
			box(S, a[0] + o.x, 0, a[1] + o.z, s[1], 3.9, 0.9, a[2])
		box(L, a[0], 2.75, a[1], 2.7, 1.15, 0.95, a[2])
	box(S, -17.8, 0, -6.0, 5.2, 2.3, 0.9)
	box(S, -9.4, 0, -9.6, 0.9, 1.35, 5.2)
	box(S, 10.0, 0, -18.8, 0.9, 2.9, 3.8)
	box(S, 14.8, 0, -8.2, 5.6, 1.25, 0.9)
	box(S, -12.6, 0, 5.6, 0.9, 3.1, 7.2)
	box(L, -8.5, 0, 12.8, 5.0, 1.3, 1.0, 0.25)
	box(L, 3.2, 0, -12.0, 1.6, 2.6, 1.6, 0.4)
	box(L, -3.6, 0, -15.6, 3.4, 1.2, 1.1, -0.2)
	box(S, -18.6, 0, 8.8, 4.0, 2.4, 0.9, 0.12)
	# Lookout reached by a ramp
	box(L, 19.0, 0, -15.6, 6.0, 1.9, 5.0, 0, true, true)
	ramp(P, 13.6, 0, -15.6, 2.4, 1.9, 4.9, -PI / 2)
	box(S, 19.0, 1.9, -13.3, 6.0, 0.9, 0.4)
	prop("namaqualand_boulder_03", 17.5, -0.3, 2.8, 0.8, 1.1, "hull", 0)
	prop("namaqualand_boulder_05", -6.2, -0.1, -19.0, 0.3, 2.2, "hull", 0)
	prop("namaqualand_boulder_05", 20.5, -0.1, 7.6, 2.0, 2.4, "hull", 0)
	prop("dead_quiver_trunk", -15.8, 0, -12.6, 0.0, 1.7, "box", 0)
	prop("dead_quiver_trunk", 7.6, 0, 19.0, 1.2, 1.9, "box", 0)
	prop("wooden_crate_02", -16.4, 0, 3.0, 0.4, 1.7)
	prop("wooden_military_crate", 14.6, 0, -5.8, 0.2, 1.7)
	prop("wooden_crate_02", 6.6, 0, -9.0, 1.1, 1.8)
	for s in [-3.8, 3.8]:
		var f := MeshKit.new().lathe(Mats.flat(Color(0.1, 0.08, 0.07), 0.6, 0.6, 0.4), [Vector2(0.1, 0), Vector2(0.1, -0.6), Vector2(0.38, -0.8), Vector2(0.42, -0.95), Vector2(0.36, -0.95), Vector2(0.0, -0.86)], MeshKit.at(0, 0, 0, PI / 2), 18)
		f.ball(Mats.glow(Color(1, 0.45, 0.1), 6.0), Vector3(0.24, 0.3, 0.24), MeshKit.at(0, 1.05, 0), 12, 8)
		kit(f, s, 1.1, -2.6)
	lamp(-3.8, 2.5, -2.6, Color(1, 0.55, 0.2), 2.4, 7.0)
	spawn_at(-19.5, -19.5, PI + PI / 4)
	item("drink", -15.8, 0, 6.6)
	item("medkit", 20.0, 1.9, -16.4)
	item("ammo", 5.0, 0, -15.4)
	item("barrier", -13.0, 0, -6.0)
	item("grenade", 15.2, 0, -10.6)
	twin = false
	item("drink", 0, 2.6, 0)

func _neon() -> void:
	sky("qwantani_night_puresky", 0.0, 0.22, 4.2, Vector3(0.4, -0.8, 0.5), Color(0.45, 0.58, 1.0), 0.6, Color(0.055, 0.06, 0.14), 0.012, 1.2)
	env.glow_intensity = 0.9
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.72)
	env.ambient_light_energy = 0.85
	ground(Mats.tex("asphalt_02", 4.0, Color(0.34, 0.36, 0.42), 0.34))
	edge_walls()
	var Bk := Mats.tex("brick_wall_10", 2.2, Color(0.95, 0.85, 0.85))
	var Fb := Mats.tex("factory_brick", 2.4, Color(0.75, 0.68, 0.7))
	var Cn := Mats.tex("concrete_wall_006", 3.2, Color(0.75, 0.78, 0.85))
	var Cb := Mats.tex("concrete_block_wall", 2.2, Color(1.6, 1.6, 1.8))
	var Pv := Mats.tex("patterned_paving", 2.4, Color(0.6, 0.62, 0.7), 0.5)
	var Mt := Mats.tex("metal_plate", 1.6, Color(0.62, 0.62, 0.72))
	var warm := Color(1.0, 0.72, 0.38)
	var pink := Color(1.0, 0.15, 0.65)
	var cyan := Color(0.1, 0.85, 1.0)
	twin = true
	for i in 4:
		var hs := [15.0, 19.0, 13.0, 17.0]
		building([Bk, Fb, Cn, Bk][i], -18.4 + i * 12.3, -H - 4.0, 12.2, hs[i], 8.0, warm if i % 2 else Color(0.5, 0.75, 1.0), 11 + i, Vector3(0, 0, 1))
		building([Fb, Cn, Bk, Fb][i], -H - 4.0, -18.4 + i * 12.3, 8.0, hs[3 - i], 12.2, warm if i % 2 == 0 else Color(0.8, 0.5, 1.0), 31 + i, Vector3(1, 0, 0))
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
	lamp(-3.6, 2.7, 0, Color(1.0, 0.35, 0.8), 2.2, 7.0)
	var arc := MeshKit.new()
	arc.box(Mats.flat(Color(0.06, 0.06, 0.09), 0.3, 0.4, 0.3), Vector3(0.8, 1.9, 0.75), MeshKit.at(0, 0.95, 0), 0.05)
	arc.box(Mats.glow(cyan, 2.4), Vector3(0.6, 0.45, 0.04), MeshKit.at(0, 1.35, 0.37, -0.2), 0.0)
	arc.box(Mats.glow(pink, 3.0), Vector3(0.7, 0.16, 0.04), MeshKit.at(0, 1.77, 0.37), 0.0)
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
	neon("CREATED BY TANGO", 0, 8.5, -H + 0.25, 0, Color(1.0, 0.5, 0.12), 1.7)
	prop("covered_car", -7.6, 0, -16.8, PI / 2 + 0.1, 1.05)
	prop("covered_car", 18.8, 0, -5.2, 0.05, 1.05)
	prop("metal_trash_can", -10.2, 0, -10.8, PI / 2, 1.15)
	prop("trashbag", -10.4, 0, -12.6, 0.3, 1.3, "", 35)
	prop("trashbag", -10.6, 0, -9.1, 1.9, 1.1, "", 35)
	prop("utility_box_02", 8.9, 0, -9.2, 0.4, 1.25)
	prop("utility_box_01", -13.0, 0, 13.4, 0.0, 1.3)
	prop("concrete_road_barrier_02", 14.8, 0, 2.5, 1.45)
	prop("concrete_road_barrier_02", -4.6, 0, 15.2, 0.1)
	prop("wooden_crate_02", 14.4, 0, -16.2, 0.4, 1.9)
	prop("exterior_aircon_unit", -14.6, 4.0, -7.7, PI, 1.0, "", 45)
	for p in [[-20.6, -8.0, PI / 2], [4.5, -20.8, 0.0], [20.8, -14.5, -PI / 2]]:
		prop("street_lamp_01", p[0], 0, p[1], p[2], 1.25, "", 0)
		lamp(p[0], 4.6, p[1], Color(1.0, 0.78, 0.5), 6.0, 15.0, true)
	spawn_at(-19.5, -19.5, PI + PI / 4)
	item("drink", 9.6, 0, -13.0)
	item("medkit", -20.6, 0, 4.0)
	item("ammo", -9.6, 0, 11.4)
	item("barrier", -18.8, 0, -13.2)
	item("grenade", 15.6, 0, -11.0)
	twin = false
	item("drink", 0, 3.6, 0)
	item("ammo", 0, 0.05, 2.4)
	particles([0, 350, 700, 1400, 2200][Game.level()], 0.9, Vector3(0.6, -14, 0.3), Vector2(0.008, 0.55), Color(0.6, 0.72, 1.0, 0.22), Vector3(13, 1, 13), 1.0)

func _frost() -> void:
	sky("kloofendal_overcast_puresky", 0.0, 0.8, 1.0, Vector3(-0.62, -0.5, 0.5), Color(1.0, 0.93, 0.85), 1.9, Color(0.55, 0.63, 0.75), 0.008, 0.78)
	ground(Mats.tex("snow_02", 5.0, Color(1.2, 1.24, 1.32)))
	edge_walls()
	var C := Mats.tex("concrete_wall_006", 3.4, Color(0.92, 0.97, 1.05))
	var Cb := Mats.tex("concrete_block_wall", 2.4, Color(1.9, 2.0, 2.15))
	var Fl := Mats.tex("concrete_floor_worn_001", 3.0, Color(0.9, 0.93, 1.0))
	var Sn := Mats.tex("snow_02", 3.0, Color(1.2, 1.24, 1.32))
	var K := Mats.tex("rock_face_03", 7.0, Color(0.62, 0.68, 0.8))
	var Bl := Mats.tex("blue_metal_plate", 2.4, Color(1.1, 1.1, 1.1))
	var Co := Mats.tex("corrugated_iron_02", 2.2)
	var red := Mats.glow(Color(1, 0.1, 0.06), 6.0)
	twin = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 9:
		for side in 2:
			var h := rng.randf_range(6.5, 12.0)
			var o := H + 2.6 + rng.randf() * 0.9
			var a := rng.randf_range(-0.18, 0.18)
			var px := -25 + i * 6.2 if side == 0 else -o
			var pz := -o if side == 0 else -25 + i * 6.2
			box(K, px, -0.5, pz, 7.4 if side == 0 else 5.6, h, 5.6 if side == 0 else 7.4, a)
			box(Sn, px, h - 0.6, pz, 7.7 if side == 0 else 5.9, 0.6, 5.9 if side == 0 else 7.7, a, false)
	for i in 5:
		prop("namaqualand_boulder_03", -20 + i * 9.4, -0.5, -H + 0.3, i * 1.7, rng.randf_range(1.1, 1.7), "hull", 0)
	twin = false
	# Main bunker 16 x 11 with four ways in and a roof you can hold
	box(Fl, 0, -0.97, 0, 16, 1.0, 11, 0, true, false)
	box(C, 0, 3.1, 0, 16.6, 0.45, 11.6)
	twin = true
	box(C, -5.5, 0, -5.4, 5.0, 3.1, 0.6)
	box(C, 3.6, 0, -5.4, 9.0, 1.1, 0.6)
	box(C, 3.6, 2.2, -5.4, 9.0, 0.9, 0.6)
	box(C, 3.6, 1.1, -5.4, 0.7, 1.1, 0.6)
	box(C, 7.9, 1.1, -5.4, 0.5, 1.1, 0.6)
	box(C, -0.7, 1.1, -5.4, 0.5, 1.1, 0.6)
	box(C, -7.8, 0, -3.3, 0.6, 3.1, 3.8)
	box(C, -7.8, 2.45, 0, 0.6, 0.65, 3.0)
	box(C, -2.6, 0, -1.9, 0.4, 3.1, 4.2)
	box(Cb, 0, 3.55, -5.55, 16.6, 0.8, 0.4)
	box(Sn, -4.8, 3.55, -2.6, 5.0, 0.12, 4.6, 0, false)
	ramp(Mats.tex("metal_plate", 1.6, Color(0.75, 0.78, 0.84)), 11.6, 0, 3.3, 2.4, 3.55, 6.7, PI / 2)
	kit(MeshKit.new().box(red, Vector3(0.5, 0.1, 0.12), Transform3D.IDENTITY, 0.02), -5.5, 2.75, -5.75, 0, [], false)
	lamp(-5.5, 2.5, -6.4, Color(1, 0.18, 0.1), 2.4, 6.0)
	for x in [-5.2, 1.4]:
		kit(MeshKit.new().box(Mats.flat(Color(0.5, 0.5, 0.5), 0.5, 0.5), Vector3(1.5, 0.08, 0.26), Transform3D.IDENTITY, 0.02).box(Mats.glow(Color(0.8, 0.92, 1.0), 7.0), Vector3(1.35, 0.05, 0.14), MeshKit.at(0, -0.05, 0), 0.0), x, 3.03, -2.5, 0, [], false)
		lamp(x, 2.6, -2.5, Color(0.75, 0.88, 1.0), 2.0, 7.0)
	prop("old_military_crate", 4.6, 0.03, -1.0, 0.1, 1.5)
	prop("wooden_military_crate", 4.6, 0.48, -1.0, 0.3, 1.4)
	prop("power_box_01", -7.4, 1.2, -3.4, PI / 2, 1.3, "", 30)
	# Outposts and cover
	box(Co, -15.6, 0, -8.8, 0.3, 2.9, 6.0)
	box(Co, -13.2, 0, -11.7, 5.0, 2.9, 0.3)
	box(Bl, -13.2, 2.9, -9.0, 5.6, 0.2, 6.2)
	box(Sn, -13.2, 3.1, -9.0, 5.7, 0.16, 6.3, 0, false)
	box(Bl, -10.7, 0, -6.1, 0.25, 2.9, 0.25)
	container(12.8, 0, -12.6, 0.25, Color(0.2, 0.36, 0.5))
	box(Sn, 12.8, 2.58, -12.6, 6.1, 0.14, 2.5, 0.25, false)
	container(-19.0, 0, 6.6, PI / 2 - 0.1, Color(0.62, 0.3, 0.14), true)
	box(Sn, -19.0, 2.58, 6.6, 6.1, 0.14, 2.5, PI / 2 - 0.1, false)
	box(Cb, 2.0, 0, -12.2, 4.6, 1.25, 0.5, 0.1)
	box(Cb, -9.4, 0, 13.6, 0.5, 1.25, 4.6, 0.15)
	box(Cb, 17.4, 0, -4.4, 4.0, 1.25, 0.5, -0.2)
	for p in [[-5.6, -10.4, 0.1], [6.8, -17.2, 0.9], [-14.6, 1.2, 1.5], [19.8, -9.0, 0.5]]:
		prop("concrete_road_barrier_02", p[0], 0, p[1], p[2])
	prop("namaqualand_boulder_05", -3.2, -0.15, -17.6, 0.5, 2.3, "hull", 0)
	prop("namaqualand_boulder_03", 18.6, -0.4, 2.4, 1.9, 0.95, "hull", 0)
	prop("barrel_03", -14.6, 0, -10.8, 0.3, 1.15)
	prop("Barrel_01", -13.7, 0, -11.0, 1.3, 1.15)
	prop("portable_generator", -14.4, 0, -7.0, PI / 2, 1.3)
	prop("wooden_crate_02", 8.4, 0, -9.6, 0.4, 1.8)
	spawn_at(-19.5, -19.5, PI + PI / 4)
	item("drink", -13.0, 0, -8.6)
	item("medkit", -19.0, 0.05, 6.6)
	item("ammo", 6.4, 0.05, -3.8)
	item("grenade", 16.4, 0, -15.2)
	item("barrier", 2.0, 0, -14.0)
	twin = false
	item("drink", 0, 3.6, 0)
	particles([0, 250, 550, 1100, 1800][Game.level()], 6.0, Vector3(0.9, -1.9, 0.5), Vector2(0.035, 0.035), Color(1, 1, 1, 0.8), Vector3(14, 6, 14), 18.0)
