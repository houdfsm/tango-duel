class_name Weapons extends RefCounted
## Weapon stats and models.
## Model convention: metres, barrel towards -Z, the palm holds the grip at the origin.
## hip/ads = spread in degrees, bloom = spread added per shot, kick = recoil in degrees.

const LIST := [
	{id = "ak47", name = "AK-47", kind = "gun", dmg = 11.0, head = 1.8, rpm = 600.0, auto = true, mag = 30, res = 120, reload = 2.1, hip = 0.45, ads = 0.05, bloom = 0.06, pel = 1, r0 = 28.0, r1 = 65.0, fall = 0.65, kick = 0.62, zoom = 0.72, move = 0.96, best = 16.0, price = 2700, info = "Hits hard, kicks hard. The classic.", col = Color("d8752a")},
	{id = "m4a1", name = "M4A1", kind = "gun", dmg = 9.0, head = 1.8, rpm = 760.0, auto = true, mag = 30, res = 120, reload = 1.9, hip = 0.35, ads = 0.04, bloom = 0.05, pel = 1, r0 = 28.0, r1 = 65.0, fall = 0.65, kick = 0.45, zoom = 0.7, move = 0.97, best = 18.0, price = 2900, info = "Fast, calm and precise.", col = Color("7f8a96")},
	{id = "mp5", name = "MP5", kind = "gun", dmg = 8.0, head = 1.6, rpm = 820.0, auto = true, mag = 30, res = 150, reload = 1.7, hip = 0.45, ads = 0.15, bloom = 0.05, pel = 1, r0 = 14.0, r1 = 36.0, fall = 0.5, kick = 0.34, zoom = 0.8, move = 1.05, best = 9.0, price = 1500, info = "Quick and light. Best indoors.", col = Color("4f7fa8")},
	{id = "mac10", name = "MAC-10", kind = "gun", dmg = 6.0, head = 1.5, rpm = 1080.0, auto = true, mag = 32, res = 160, reload = 1.5, hip = 0.85, ads = 0.45, bloom = 0.05, pel = 1, r0 = 10.0, r1 = 26.0, fall = 0.4, kick = 0.4, zoom = 0.85, move = 1.1, best = 6.0, price = 1000, info = "Cheap. Empties itself in two seconds.", col = Color("e0c02c")},
	{id = "shotgun", name = "PUMP SHOTGUN", kind = "gun", dmg = 5.5, head = 1.2, rpm = 78.0, auto = false, mag = 7, res = 28, reload = 2.3, hip = 2.9, ads = 2.2, bloom = 0.0, pel = 9, r0 = 8.0, r1 = 24.0, fall = 0.25, kick = 3.2, zoom = 0.85, move = 0.98, best = 5.0, price = 1300, info = "Nine pellets. Terrible news up close.", col = Color("b03028")},
	{id = "m700", name = "M700 SNIPER", kind = "gun", dmg = 55.0, head = 2.4, rpm = 46.0, auto = false, mag = 5, res = 25, reload = 2.7, hip = 1.6, ads = 0.0, bloom = 0.0, pel = 1, r0 = 100.0, r1 = 200.0, fall = 1.0, kick = 4.5, zoom = 0.25, move = 0.9, best = 34.0, scope = true, price = 4500, info = "One careful shot at a time.", col = Color("6d7a48")},
	{id = "m14", name = "M14 MARKSMAN", kind = "gun", dmg = 19.0, head = 1.9, rpm = 300.0, auto = false, mag = 15, res = 60, reload = 2.3, hip = 0.5, ads = 0.02, bloom = 0.15, pel = 1, r0 = 45.0, r1 = 90.0, fall = 0.75, kick = 1.5, zoom = 0.6, move = 0.92, best = 24.0, price = 3300, info = "Heavy single shots for long streets.", col = Color("8a5a36")},
	{id = "rpg7", name = "RPG-7", kind = "rocket", dmg = 60.0, head = 1.0, rpm = 60.0, auto = false, mag = 1, res = 5, reload = 2.5, hip = 0.5, ads = 0.15, bloom = 0.0, pel = 1, speed = 38.0, r0 = 99.0, r1 = 100.0, fall = 1.0, kick = 3.2, zoom = 0.75, move = 0.84, best = 20.0, price = 5000, info = "Goes boom. Mind your own feet.", col = Color("5a6e3c")},
	{id = "m1911", name = "M1911 PISTOL", kind = "gun", dmg = 14.0, head = 1.8, rpm = 380.0, auto = false, mag = 8, res = 48, reload = 1.3, hip = 0.35, ads = 0.08, bloom = 0.12, pel = 1, r0 = 16.0, r1 = 42.0, fall = 0.55, kick = 1.2, zoom = 0.85, move = 1.08, best = 10.0, price = 0, info = "Yours for free, every round.", col = Color("a7794c")},
	{id = "katana", name = "KATANA", kind = "melee", dmg = 30.0, head = 1.0, rpm = 105.0, auto = true, mag = 0, res = 0, reload = 0.0, hip = 0.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 2.9, r1 = 2.9, fall = 1.0, kick = 0.0, zoom = 1.0, move = 1.18, best = 1.5, price = 0, info = "Free, silent and very fast.", col = Color("c03040")},
]
## Sights. full = you look through the glass, the gun disappears from view.
const SIGHTS := [
	{id = "iron", name = "IRON SIGHTS"},
	{id = "dot", name = "RED DOT", zoom = 0.72},
	{id = "holo", name = "HOLO 2X", zoom = 0.5},
	{id = "scope4", name = "SCOPE 4X", zoom = 0.25, full = true},
	{id = "scope8", name = "SCOPE 8X", zoom = 0.125, full = true},
]
## Which sights fit which weapon; the first one is fitted from the start.
const FITS := {ak47 = [1, 2, 3, 0], m4a1 = [2, 3, 1, 0], mp5 = [1, 2, 0], mac10 = [1, 0], shotgun = [1, 2, 0], m700 = [3, 4], m14 = [3, 2, 1, 0], rpg7 = [0, 2], m1911 = [0, 1], katana = [0]}
## Top of the receiver, where a sight sits.
const RAIL := {ak47 = Vector3(0, 0.13, -0.035), m4a1 = Vector3(0, 0.131, -0.105), mp5 = Vector3(0, 0.155, -0.09), mac10 = Vector3(0, 0.088, -0.05), shotgun = Vector3(0, 0.066, -0.13),
	m700 = Vector3(0, 0.081, -0.2), m14 = Vector3(0, 0.09, -0.205), rpg7 = Vector3(-0.03, 0.12, -0.1), m1911 = Vector3(0, 0.09, -0.035)}
const PISTOL := 8
const MELEE := 9

## muzzle, left palm, sight line (rear sight), where the left hand grips the magazine, slope of the grip
const HOLD := {
	"ak47": {muzzle = Vector3(0, 0.09, -0.65), left = Vector3(0, 0.072, -0.3), sight = Vector3(0, 0.137, -0.13), mag_hold = Vector3(0, -0.03, -0.19), steep = 0.3},
	"m4a1": {muzzle = Vector3(0, 0.096, -0.6), left = Vector3(0, 0.072, -0.27), sight = Vector3(0, 0.147, 0.0), mag_hold = Vector3(0, -0.03, -0.14), steep = 0.3},
	"mp5": {muzzle = Vector3(0, 0.115, -0.41), left = Vector3(0, 0.086, -0.25), sight = Vector3(0, 0.167, 0.0), mag_hold = Vector3(0, -0.03, -0.18), steep = 0.25},
	"mac10": {muzzle = Vector3(0, 0.06, -0.17), left = Vector3(0, 0.03, -0.1), sight = Vector3(0, 0.094, 0.05), mag_hold = Vector3(0, -0.12, 0.0), steep = 0.1},
	"shotgun": {muzzle = Vector3(0, 0.054, -0.77), left = Vector3(0, 0.0, -0.44), sight = Vector3(0, 0.082, -0.15), mag_hold = Vector3(0, -0.02, -0.2), steep = 0.1, thick = 0.04},
	"m700": {muzzle = Vector3(0, 0.061, -0.78), left = Vector3(0, 0.016, -0.32), sight = Vector3(0, 0.118, 0.0), mag_hold = Vector3(0, 0.0, -0.2), steep = 0.1, thick = 0.04},
	"m14": {muzzle = Vector3(0, 0.072, -0.86), left = Vector3(0, 0.02, -0.33), sight = Vector3(0, 0.094, -0.13), mag_hold = Vector3(0, -0.03, -0.22), steep = 0.1, thick = 0.04},
	"rpg7": {muzzle = Vector3(0, 0.09, -0.5), left = Vector3(0, 0.052, -0.14), sight = Vector3(-0.03, 0.175, -0.05), mag_hold = Vector3(0, 0.06, -0.3), steep = 0.2},
	"m1911": {muzzle = Vector3(0, 0.077, -0.2), left = Vector3(0, 0, 0), sight = Vector3(0, 0.099, 0.0), mag_hold = Vector3(0, -0.08, 0.0), steep = 0.2},
	"katana": {muzzle = Vector3(0, 0, -0.85), left = Vector3(0, 0, 0.1), sight = Vector3(0, 0.1, 0), mag_hold = Vector3.ZERO, steep = 0.3},
}

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1

static var _proto := {}
static var _coats := {}

static func release() -> void:
	for i in _proto:
		_proto[i].node.free()
	_proto.clear()
	_coats.clear()

## A sight that fits the weapon: the wanted one, or its standard sight.
static func fit(i: int, want: int) -> int:
	var f: Array = FITS[LIST[i].id]
	return want if want in f else f[0]

## Returns {node, muzzle, left, sight, mag, bolt, ...}. Meshes are loaded once, then instanced.
static func build(i: int, optic := -1) -> Dictionary:
	optic = fit(i, optic)
	if not _proto.has(i):
		_proto[i] = _make(i)
	var src: Dictionary = _proto[i]
	var r := src.duplicate()
	r.node = (src.node as Node3D).duplicate()
	for p: String in ["mag", "bolt"]:
		r[p] = r.node.get_node_or_null(p)
		r[p + "_rest"] = r[p].position if r[p] else Vector3.ZERO
	r.optic = optic
	if optic > 0:
		var at: Vector3 = RAIL[LIST[i].id]
		var h: float = [0.0, 0.03, 0.031, 0.036, 0.042][optic]
		var id: String = LIST[i].id
		var o := _optic("acog" if optic == 3 and id in ["ak47", "m4a1"] else SIGHTS[optic].id)
		if id != "m700":                    # this one comes with a rail of its own
			var base := _optic("rail" if optic > 1 and id != "rpg7" else "rail_s")
			at.y += 0.007
			base.position = at
			r.node.add_child(base)
		o.position = at
		r.node.add_child(o)
		r.sight = at + Vector3(0, h, 0)
	return r

static func _make(i: int) -> Dictionary:
	var id: String = LIST[i].id
	var root := Node3D.new()
	var r: Dictionary = (HOLD[id] as Dictionary).duplicate()
	r.node = root
	if id == "katana":
		var s: Node3D = (load("res://assets/models/antique_katana_01/antique_katana_01.gltf") as PackedScene).instantiate()
		s.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, PI / 2), Vector3(0, 0, -0.18))
		root.add_child(s)
		return r
	if id == "shotgun":
		r.pump = true
	for p: String in ["body", "mag", "bolt"]:
		var f := "res://assets/guns/%s_%s.res" % [id, p]
		if ResourceLoader.exists(f):
			root.add_child(_part(f, p))
	return r

static func _part(f: String, name: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = name
	m.mesh = load(f)
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, Mats.skin("res://assets/guns/" + m.mesh.surface_get_name(s)))
	return m

## The sight itself (a file from tools/bake_optics.gd) and, on guns without one, a piece of rail under it.
static func _optic(file: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "optic"
	m.mesh = load("res://assets/guns/optic_%s.res" % file)
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, _coat(m.mesh.surface_get_name(s)))
	return m

static func _coat(n: String) -> Material:
	if not _coats.has(n):
		if n == "paint":
			_coats[n] = Mats.flat(Color(0.62, 0.62, 0.6), 0.0, 0.6)
		elif n == "strip":
			_coats[n] = Mats.glow(Color(1.0, 0.12, 0.05), 0.5)
		else:
			var m := ShaderMaterial.new()
			m.shader = load("res://scripts/%s.gdshader" % ("lens" if n.begins_with("lens") else ("pane" if n == "pane" else "optic")))
			var set_all := func(d: Dictionary) -> void:
				for k: String in d: m.set_shader_parameter(k, d[k])
			match n:
				"metal": set_all.call({coat = Color(0.235, 0.235, 0.24), rough = 0.58, metal = 0.2, wear = 1.0, bump = 0.6})
				"steel": set_all.call({coat = Color(0.3, 0.3, 0.31), rough = 0.4, metal = 0.8, wear = 1.0, bump = 0.4})
				"rubber": set_all.call({coat = Color(0.17, 0.17, 0.17), rough = 0.86, metal = 0.0, wear = 0.0, bump = 0.8})
				"lens": set_all.call({inner = Color(0.3, 0.1, 0.42), outer = Color(0.1, 0.42, 0.36)})
				"lens2": set_all.call({inner = Color(0.12, 0.3, 0.2), outer = Color(0.42, 0.25, 0.1)})
				"pane": set_all.call({tint = Color(0.42, 0.2, 0.34)})
			if m.shader.resource_path.ends_with("optic.gdshader"):
				set_all.call({det = load("res://assets/guns/optic_d.png"), nrm = load("res://assets/guns/optic_n.png")})
			_coats[n] = m
	return _coats[n]
