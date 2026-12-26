class_name Weapons extends RefCounted
## Weapon stats and models.
## Model convention: metres, barrel towards -Z, the palm holds the grip at the origin.
## hip/ads = spread in degrees, bloom = spread added per shot, kick = recoil in degrees, move = running speed.
## fatal = damage of a hit to the head no matter the distance (kills through any shield).
## Blades: the left button is fast, the right button (hdmg, hwait = seconds until it lands, hrpm) slow and deadly.

const LIST := [
	{id = "ak47", name = "AK-47", kind = "gun", dmg = 20.0, head = 1.75, rpm = 480.0, auto = true, mag = 30, res = 120, reload = 2.4, hip = 0.5, ads = 0.05, bloom = 0.06, pel = 1, r0 = 45.0, r1 = 100.0, fall = 0.8, kick = 0.66, zoom = 0.72, move = 0.95, best = 16.0, price = 1500, info = "35 to the head, 20 to the body. Kicks hard.", col = Color("d8752a")},
	{id = "m4a1", name = "M4A1", kind = "gun", dmg = 20.0, head = 1.75, rpm = 540.0, auto = true, mag = 30, res = 120, reload = 2.2, hip = 0.4, ads = 0.04, bloom = 0.05, pel = 1, r0 = 40.0, r1 = 90.0, fall = 0.75, kick = 0.5, zoom = 0.7, move = 0.97, best = 18.0, price = 1600, info = "35 to the head, 20 to the body. Calm and precise.", col = Color("7f8a96")},
	{id = "mp5", name = "MP5", kind = "gun", dmg = 20.0, head = 1.75, rpm = 580.0, auto = true, mag = 30, res = 120, reload = 2.0, hip = 0.55, ads = 0.18, bloom = 0.06, pel = 1, r0 = 14.0, r1 = 40.0, fall = 0.55, kick = 0.4, zoom = 0.8, move = 1.03, best = 9.0, price = 1200, info = "35 to the head, 20 to the body. Weak far away.", col = Color("4f7fa8")},
	{id = "mac10", name = "MAC-10", kind = "gun", dmg = 13.0, head = 1.6, rpm = 850.0, auto = true, mag = 32, res = 128, reload = 1.9, hip = 0.95, ads = 0.5, bloom = 0.06, pel = 1, r0 = 10.0, r1 = 28.0, fall = 0.45, kick = 0.44, zoom = 0.85, move = 1.06, best = 6.0, price = 600, info = "Cheap. Empties itself in two seconds.", col = Color("e0c02c")},
	{id = "shotgun", name = "PUMP SHOTGUN", kind = "gun", dmg = 17.0, head = 1.6, rpm = 68.0, auto = false, mag = 7, res = 28, reload = 2.6, hip = 2.9, ads = 2.2, bloom = 0.0, pel = 9, r0 = 7.0, r1 = 22.0, fall = 0.15, kick = 3.2, zoom = 0.85, move = 0.96, best = 5.0, price = 1000, info = "Up close, one shot is enough.", col = Color("b03028")},
	{id = "m700", name = "M700 SNIPER", kind = "gun", dmg = 100.0, head = 2.5, fatal = 250.0, rpm = 42.0, auto = false, mag = 5, res = 20, reload = 3.0, hip = 1.8, ads = 0.0, bloom = 0.0, pel = 1, r0 = 200.0, r1 = 300.0, fall = 1.0, kick = 4.5, zoom = 0.25, move = 0.86, best = 34.0, scope = true, price = 2600, info = "One shot, one kill. The head always, the body without a shield.", col = Color("6d7a48")},
	{id = "m14", name = "M14 MARKSMAN", kind = "gun", dmg = 40.0, head = 2.5, rpm = 230.0, auto = false, mag = 15, res = 45, reload = 2.6, hip = 0.55, ads = 0.02, bloom = 0.15, pel = 1, r0 = 70.0, r1 = 130.0, fall = 0.8, kick = 1.6, zoom = 0.6, move = 0.91, best = 24.0, price = 1900, info = "100 to the head, 40 to the body. For long streets.", col = Color("8a5a36")},
	{id = "rpg7", name = "RPG-7", kind = "rocket", dmg = 130.0, head = 1.0, rpm = 60.0, auto = false, mag = 1, res = 3, reload = 3.0, hip = 0.5, ads = 0.15, bloom = 0.0, pel = 1, speed = 38.0, r0 = 99.0, r1 = 100.0, fall = 1.0, kick = 3.2, zoom = 0.75, move = 0.8, best = 20.0, price = 3000, info = "Goes boom. Mind your own feet.", col = Color("5a6e3c")},
	{id = "m1911", name = "M1911 PISTOL", kind = "gun", dmg = 18.0, head = 2.0, rpm = 330.0, auto = false, mag = 8, res = 8, endless = true, reload = 1.5, hip = 0.35, ads = 0.08, bloom = 0.12, pel = 1, r0 = 20.0, r1 = 50.0, fall = 0.6, kick = 1.2, zoom = 0.85, move = 1.1, best = 10.0, price = 0, info = "Always yours, and the bullets never run out.", col = Color("a7794c")},
	{id = "deagle", name = "DESERT EAGLE", kind = "gun", dmg = 48.0, head = 2.5, fatal = 250.0, rpm = 150.0, auto = false, mag = 7, res = 28, reload = 1.9, hip = 0.6, ads = 0.05, bloom = 0.5, pel = 1, r0 = 35.0, r1 = 80.0, fall = 0.7, kick = 3.6, zoom = 0.8, move = 1.06, best = 12.0, price = 1000, info = "One bullet to the head and it is over.", col = Color("b8bcc4")},
	{id = "knife", name = "COMBAT KNIFE", kind = "melee", dmg = 25.0, head = 1.0, rpm = 140.0, wait = 0.1, hdmg = 65.0, hwait = 0.36, hrpm = 58.0, back = 250.0, auto = true, mag = 0, res = 0, reload = 0.0, hip = 0.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 2.1, r1 = 2.1, fall = 1.0, kick = 0.0, zoom = 1.0, move = 1.22, best = 1.2, price = 0, info = "Always yours. The heavy stab in the back is deadly.", col = Color("8d96a0")},
	{id = "katana", name = "KATANA", kind = "melee", dmg = 40.0, head = 1.0, rpm = 112.0, wait = 0.13, hdmg = 250.0, hwait = 0.5, hrpm = 42.0, auto = true, mag = 0, res = 0, reload = 0.0, hip = 0.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 2.9, r1 = 2.9, fall = 1.0, kick = 0.0, zoom = 1.0, move = 1.18, best = 1.6, price = 800, info = "Left: quick cuts. Right: one slow, fatal strike.", col = Color("c03040")},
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
const FITS := {ak47 = [1, 2, 3, 0], m4a1 = [2, 3, 1, 0], mp5 = [1, 2, 0], mac10 = [1, 0], shotgun = [1, 2, 0], m700 = [3, 4], m14 = [3, 2, 1, 0], rpg7 = [0, 2], m1911 = [0, 1], deagle = [0, 1, 2], knife = [0], katana = [0]}
## Top of the receiver, where a sight sits.
const RAIL := {ak47 = Vector3(0, 0.13, -0.035), m4a1 = Vector3(0, 0.131, -0.105), mp5 = Vector3(0, 0.155, -0.09), mac10 = Vector3(0, 0.088, -0.05), shotgun = Vector3(0, 0.066, -0.13),
	m700 = Vector3(0, 0.081, -0.2), m14 = Vector3(0, 0.09, -0.205), rpg7 = Vector3(-0.03, 0.12, -0.1), m1911 = Vector3(0, 0.09, -0.035), deagle = Vector3(0, 0.0932, -0.098)}
const PISTOL := 8
const KNIFE := 10
const KATANA := 11

## muzzle, left palm, sight line (rear sight), where the left hand grips the magazine, slope of the grip,
## rack = where the bolt is pulled and how far it travels, port = where empty cartridges fly out
const HOLD := {
	"ak47": {muzzle = Vector3(0, 0.09, -0.65), left = Vector3(0, 0.072, -0.3), sight = Vector3(0, 0.137, -0.13), mag_hold = Vector3(0, -0.03, -0.19), steep = 0.3, rack = Vector3(0.022, 0.10, -0.12), travel = 0.07, butt = Vector3(0, 0.012, 0.285), port = Vector3(0.02, 0.1, -0.14)},
	"m4a1": {muzzle = Vector3(0, 0.096, -0.6), left = Vector3(0, 0.072, -0.27), sight = Vector3(0, 0.147, 0.0), mag_hold = Vector3(0, -0.03, -0.14), steep = 0.3, rack = Vector3(0, 0.118, 0.02), travel = 0.06, butt = Vector3(0, 0.02, 0.227), port = Vector3(0.02, 0.09, -0.11)},
	"mp5": {muzzle = Vector3(0, 0.115, -0.41), left = Vector3(0, 0.086, -0.25), sight = Vector3(0, 0.167, 0.0), mag_hold = Vector3(0, -0.03, -0.18), steep = 0.25, rack = Vector3(-0.022, 0.142, -0.30), travel = 0.06, butt = Vector3(0, 0.03, 0.283), port = Vector3(0.02, 0.12, -0.12)},
	"mac10": {muzzle = Vector3(0, 0.06, -0.17), left = Vector3(0, 0.03, -0.1), sight = Vector3(0, 0.094, 0.05), mag_hold = Vector3(0, -0.12, 0.0), steep = 0.1, rack = Vector3(0, 0.1, -0.09), travel = 0.05, port = Vector3(0.02, 0.06, -0.04)},
	"shotgun": {muzzle = Vector3(0, 0.054, -0.77), left = Vector3(0, 0.0, -0.44), sight = Vector3(0, 0.082, -0.15), mag_hold = Vector3(0, -0.02, -0.2), steep = 0.1, thick = 0.04, butt = Vector3(0, -0.065, 0.272), port = Vector3(0.02, 0.05, -0.14)},
	"m700": {muzzle = Vector3(0, 0.061, -0.78), left = Vector3(0, 0.016, -0.32), sight = Vector3(0, 0.118, 0.0), mag_hold = Vector3(0, 0.0, -0.2), steep = 0.1, thick = 0.04, rack = Vector3(0.02, 0.07, -0.02), travel = 0.08, butt = Vector3(0, -0.045, 0.237), port = Vector3(0.02, 0.06, -0.12)},
	"m14": {muzzle = Vector3(0, 0.072, -0.86), left = Vector3(0, 0.02, -0.33), sight = Vector3(0, 0.094, -0.13), mag_hold = Vector3(0, -0.03, -0.22), steep = 0.1, thick = 0.04, rack = Vector3(0.022, 0.07, -0.16), travel = 0.07, butt = Vector3(0, -0.04, 0.195), port = Vector3(0.02, 0.08, -0.15)},
	"rpg7": {muzzle = Vector3(0, 0.09, -0.5), left = Vector3(0, 0.052, -0.14), sight = Vector3(-0.03, 0.175, -0.05), mag_hold = Vector3(0, 0.06, -0.3), steep = 0.2},
	"m1911": {muzzle = Vector3(0, 0.077, -0.2), left = Vector3(0, 0, 0), sight = Vector3(0, 0.099, 0.0), mag_hold = Vector3(0, -0.08, 0.0), steep = 0.2, rack = Vector3(0, 0.088, 0.02), travel = 0.035, port = Vector3(0.015, 0.09, -0.06)},
	"deagle": {muzzle = Vector3(0, 0.075, -0.19), left = Vector3(0, 0, 0), sight = Vector3(0, 0.0985, 0.02), mag_hold = Vector3(0, -0.09, 0.02), steep = 0.2, thick = 0.028, rack = Vector3(0, 0.08, 0.03), travel = 0.04, port = Vector3(0.015, 0.085, -0.02)},
	"knife": {muzzle = Vector3(0, 0, -0.22), left = Vector3(0, 0, 0.1), sight = Vector3(0, 0.1, 0), mag_hold = Vector3.ZERO, steep = 0.0, thick = 0.02},
	"katana": {muzzle = Vector3(0, 0, -0.85), left = Vector3(0, 0, 0.1), sight = Vector3(0, 0.1, 0), mag_hold = Vector3.ZERO, steep = 0.3},
}

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1

## How hard somebody is thrown back by the last hit: [metres per second, was it an explosion].
static func punch(wname: String, head: bool) -> Array:
	for w: Dictionary in LIST:
		if w.name == wname:
			if w.kind == "rocket": return [7.5, true]
			if w.kind == "melee": return [2.6, false]
			return [clampf(1.4 + float(w.dmg) * float(w.pel) * 0.022, 1.8, 4.6) * (1.15 if head else 1.0), false]
	return [6.5, true] if wname == "GRENADE" else [1.5, false]

static var _proto := {}
static var _coats := {}
static var _meshes := {}         # kept, so nothing is read from disk in the middle of a fight

static func release() -> void:
	for i in _proto:
		_proto[i].node.free()
	_proto.clear()
	_coats.clear()
	_meshes.clear()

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
		if id not in ["m700", "deagle"]:                    # this one comes with a rail of its own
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
		# polished steel instead of a museum piece
		for q: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			for k in q.mesh.get_surface_count():
				var c := q.mesh.surface_get_material(k) as BaseMaterial3D
				if c:
					c = c.duplicate()
					c.albedo_color = Color(1.35, 1.36, 1.4)
					c.metallic = 0.72
					c.metallic_specular = 0.7
					c.roughness = 0.75
					q.set_surface_override_material(k, c)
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
	if not _meshes.has(f): _meshes[f] = load(f)
	m.mesh = _meshes[f]
	for s in m.mesh.get_surface_count():
		var n: String = m.mesh.surface_get_name(s)
		var skinned := ResourceLoader.exists("res://assets/guns/%s_c.jpg" % n) or ResourceLoader.exists("res://assets/guns/%s_c.png" % n)
		m.set_surface_override_material(s, Mats.gun(n) if skinned else _coat(n))
	return m

## A modelled piece of equipment from tools/bake_gear.gd: gear_plate, gear_medkit, gear_wall, shell_...
static func gear(file: String) -> MeshInstance3D:
	return _part("res://assets/guns/%s.res" % file, file)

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
		elif n == "glass":
			_coats[n] = Mats.glass(Color(0.42, 0.55, 0.5), 0.3)
		elif n == "volt":
			_coats[n] = Mats.glow(Color(0.12, 0.6, 1.0), 2.6)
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
				"chrome": set_all.call({coat = Color(0.56, 0.56, 0.57), rough = 0.27, metal = 0.92, wear = 0.35, bump = 0.22})
				"blade": set_all.call({coat = Color(0.46, 0.47, 0.49), rough = 0.3, metal = 0.9, wear = 0.8, bump = 0.3})
				"fuller": set_all.call({coat = Color(0.12, 0.12, 0.13), rough = 0.5, metal = 0.6, wear = 0.2, bump = 0.3})
				"bore": set_all.call({coat = Color(0.012, 0.012, 0.013), rough = 0.8, metal = 0.0, wear = 0.0, bump = 0.1})
				"brass": set_all.call({coat = Color(0.72, 0.5, 0.2), rough = 0.3, metal = 0.95, wear = 0.2, bump = 0.2})
				"copper": set_all.call({coat = Color(0.62, 0.32, 0.18), rough = 0.35, metal = 0.95, wear = 0.0, bump = 0.2})
				"shellred": set_all.call({coat = Color(0.5, 0.05, 0.04), rough = 0.5, metal = 0.0, wear = 0.0, bump = 0.3})
				"fabric": set_all.call({coat = Color(0.17, 0.18, 0.135), rough = 0.92, metal = 0.0, wear = 0.0, bump = 1.6})
				"web": set_all.call({coat = Color(0.12, 0.125, 0.095), rough = 0.95, metal = 0.0, wear = 0.0, bump = 1.8})
				"patch": set_all.call({coat = Color(0.42, 0.045, 0.04), rough = 0.85, metal = 0.0, wear = 0.0, bump = 1.0})
				"armor": set_all.call({coat = Color(0.30, 0.315, 0.27), rough = 0.62, metal = 0.25, wear = 1.0, bump = 1.0})
				"rubber": set_all.call({coat = Color(0.17, 0.17, 0.17), rough = 0.86, metal = 0.0, wear = 0.0, bump = 0.8})
				"lens": set_all.call({inner = Color(0.3, 0.1, 0.42), outer = Color(0.1, 0.42, 0.36)})
				"lens2": set_all.call({inner = Color(0.12, 0.3, 0.2), outer = Color(0.42, 0.25, 0.1)})
				"pane": set_all.call({tint = Color(0.42, 0.2, 0.34)})
			if m.shader.resource_path.ends_with("optic.gdshader"):
				set_all.call({det = load("res://assets/guns/optic_d.png"), nrm = load("res://assets/guns/optic_n.png")})
			_coats[n] = m
	return _coats[n]
