class_name Mats extends RefCounted
## Shared, cached materials.

static var _cache := {}
static var _grain: ImageTexture

static func release() -> void:
	_cache.clear()
	_grain = null

static func tex(name: String, metres := 2.0, tint := Color.WHITE, rough := 1.0, metal := -1.0) -> ORMMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [name, metres, tint, rough, metal]
	if not _cache.has(key):
		var m := ORMMaterial3D.new()
		var p := "res://assets/textures/%s_" % name
		m.albedo_texture = load(p + "diff.jpg")
		m.albedo_color = tint
		m.orm_texture = load(p + "arm.jpg")
		m.normal_enabled = true
		m.normal_texture = load(p + "nor.jpg")
		m.uv1_scale = Vector3.ONE / metres
		m.ao_light_affect = 0.3
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = rough
		if metal >= 0.0:
			m.metallic = metal
		_cache[key] = m
	return _cache[key]

static func flat(c: Color, metallic := 0.0, rough := 0.5, grain := 0.0) -> StandardMaterial3D:
	var key := "f%s|%s|%s|%s" % [c, metallic, rough, grain]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metallic
		m.roughness = rough
		if grain > 0.0:
			if _grain == null:
				var n := FastNoiseLite.new()
				n.frequency = 0.12
				var img := n.get_seamless_image(256, 256)
				img.convert(Image.FORMAT_RGBA8)
				img.bump_map_to_normal_map(3.0)
				img.generate_mipmaps(true)
				_grain = ImageTexture.create_from_image(img)
			m.normal_enabled = true
			m.normal_texture = _grain
			m.normal_scale = grain * 0.45
			m.uv1_scale = Vector3.ONE * 26.0
		_cache[key] = m
	return _cache[key]

static func glow(c: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "g%s|%s" % [c, energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c * 0.3
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		m.roughness = 0.3
		_cache[key] = m
	return _cache[key]

static func glass(c: Color, alpha := 0.18, energy := 0.0) -> StandardMaterial3D:
	var key := "t%s|%s|%s" % [c, alpha, energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, alpha)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.2
		m.roughness = 0.05
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if energy > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]

## Scanned-style material with its own colour, normal and AO/roughness/metal maps (guns and fighters).
static func skin(path: String, rough := 1.0, tint := Color.WHITE) -> Material:
	var key := "s%s|%s|%s" % [path, rough, tint]
	if not _cache.has(key):
		var m := ORMMaterial3D.new()
		var c := path + "_c.jpg"
		m.albedo_texture = load(c if ResourceLoader.exists(c) else path + "_c.png")
		m.albedo_color = tint
		if ResourceLoader.exists(path + "_orm.jpg"):
			m.orm_texture = load(path + "_orm.jpg")
			m.metallic = 1.0
			m.normal_enabled = true
			m.normal_texture = load(path + "_n.jpg")
			m.ao_light_affect = 0.4
		m.roughness = rough
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache[key] = m
	return _cache[key]

## Weapons fill half the screen, so they get a finer surface than their maps alone: grain, scratches, worn spots.
const GUN_LOOK := {m4a1 = [2.7, 0.55, 9.0], mp5 = [2.0, 0.7, 9.0], mac10 = [1.9, 0.8, 7.0], shotgun = [2.1, 0.6, 9.0], rpg7 = [2.1, 0.9, 5.0], m14 = [1.3, 0.9, 9.0], m700 = [1.15, 0.9, 9.0], ak47 = [1.3, 0.9, 9.0], m1911 = [1.35, 0.9, 6.0]}
static func streak() -> Material:
	if not _cache.has("streak"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.disable_receive_shadows = true
		m.albedo_color = Color(0.82, 0.9, 1.0)
		_cache["streak"] = m
	return _cache["streak"]

static func gun(id: String) -> Material:
	var key := "w" + id
	if not _cache.has(key):
		var p := "res://assets/guns/" + id
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/gun.gdshader")
		m.set_shader_parameter("skin", load(p + ("_c.jpg" if ResourceLoader.exists(p + "_c.jpg") else "_c.png")))
		var full := ResourceLoader.exists(p + "_orm.jpg")
		m.set_shader_parameter("mapped", full)
		if full:
			m.set_shader_parameter("orm", load(p + "_orm.jpg"))
			m.set_shader_parameter("nrm", load(p + "_n.jpg"))
		m.set_shader_parameter("det", load("res://assets/guns/optic_d.png"))
		m.set_shader_parameter("dnrm", load("res://assets/guns/optic_n.png"))
		var l: Array = GUN_LOOK.get(id, [1.0, 1.0, 4.0])
		m.set_shader_parameter("gain", l[0])
		m.set_shader_parameter("metal_k", l[1])
		m.set_shader_parameter("fine", l[2])
		_cache[key] = m
	return _cache[key]
