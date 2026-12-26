class_name Weapons extends RefCounted
## Weapon stats and models.
## Model convention: metres, barrel towards -Z, the palm holds the grip at the origin.
## hip/ads = spread in degrees, bloom = spread added per shot, kick = recoil in degrees.

const LIST := [
	{id = "ak47", name = "AK-47", kind = "gun", snd = "ar", pit = 0.9, dmg = 29.0, head = 2.0, rpm = 600.0, auto = true, mag = 30, res = 120, reload = 2.1, hip = 0.45, ads = 0.05, bloom = 0.06, pel = 1, r0 = 28.0, r1 = 65.0, fall = 0.65, kick = 0.62, zoom = 0.72, move = 0.96, best = 16.0, col = Color("d8752a")},
	{id = "m4a1", name = "M4A1", kind = "gun", snd = "ar", pit = 1.14, dmg = 24.0, head = 1.9, rpm = 760.0, auto = true, mag = 30, res = 120, reload = 1.9, hip = 0.35, ads = 0.04, bloom = 0.05, pel = 1, r0 = 28.0, r1 = 65.0, fall = 0.65, kick = 0.45, zoom = 0.7, move = 0.97, best = 18.0, col = Color("7f8a96")},
	{id = "mp5", name = "MP5", kind = "gun", snd = "smg", pit = 0.95, dmg = 20.0, head = 1.7, rpm = 820.0, auto = true, mag = 30, res = 150, reload = 1.7, hip = 0.45, ads = 0.15, bloom = 0.05, pel = 1, r0 = 14.0, r1 = 36.0, fall = 0.5, kick = 0.34, zoom = 0.8, move = 1.05, best = 9.0, col = Color("4f7fa8")},
	{id = "mac10", name = "MAC-10", kind = "gun", snd = "smg", pit = 1.15, dmg = 16.0, head = 1.6, rpm = 1080.0, auto = true, mag = 32, res = 160, reload = 1.5, hip = 0.85, ads = 0.45, bloom = 0.05, pel = 1, r0 = 10.0, r1 = 26.0, fall = 0.4, kick = 0.4, zoom = 0.85, move = 1.1, best = 6.0, col = Color("e0c02c")},
	{id = "shotgun", name = "PUMP SHOTGUN", kind = "gun", snd = "shotgun", pit = 1.0, dmg = 12.0, head = 1.3, rpm = 78.0, auto = false, mag = 7, res = 28, reload = 2.3, hip = 2.9, ads = 2.2, bloom = 0.0, pel = 9, r0 = 8.0, r1 = 24.0, fall = 0.25, kick = 3.2, zoom = 0.85, move = 0.98, best = 5.0, col = Color("b03028")},
	{id = "m700", name = "M700 SNIPER", kind = "gun", snd = "sniper", pit = 1.0, dmg = 95.0, head = 2.5, rpm = 46.0, auto = false, mag = 5, res = 25, reload = 2.7, hip = 1.6, ads = 0.0, bloom = 0.0, pel = 1, r0 = 100.0, r1 = 200.0, fall = 1.0, kick = 4.5, zoom = 0.25, move = 0.9, best = 34.0, scope = true, col = Color("6d7a48")},
	{id = "m14", name = "M14 MARKSMAN", kind = "gun", snd = "lmg", pit = 0.85, dmg = 46.0, head = 2.1, rpm = 300.0, auto = false, mag = 15, res = 60, reload = 2.3, hip = 0.5, ads = 0.02, bloom = 0.15, pel = 1, r0 = 45.0, r1 = 90.0, fall = 0.75, kick = 1.5, zoom = 0.6, move = 0.92, best = 24.0, col = Color("8a5a36")},
	{id = "rpg7", name = "RPG-7", kind = "rocket", snd = "rocket", pit = 1.0, dmg = 120.0, head = 1.0, rpm = 60.0, auto = false, mag = 1, res = 5, reload = 2.5, hip = 0.5, ads = 0.15, bloom = 0.0, pel = 1, speed = 38.0, r0 = 99.0, r1 = 100.0, fall = 1.0, kick = 3.2, zoom = 0.75, move = 0.84, best = 20.0, col = Color("5a6e3c")},
	{id = "m1911", name = "M1911 PISTOL", kind = "gun", snd = "revolver", pit = 1.15, dmg = 34.0, head = 2.0, rpm = 380.0, auto = false, mag = 8, res = 48, reload = 1.3, hip = 0.35, ads = 0.08, bloom = 0.12, pel = 1, r0 = 16.0, r1 = 42.0, fall = 0.55, kick = 1.2, zoom = 0.85, move = 1.08, best = 10.0, col = Color("a7794c")},
	{id = "katana", name = "KATANA", kind = "melee", snd = "swing", pit = 1.0, dmg = 62.0, head = 1.0, rpm = 105.0, auto = true, mag = 0, res = 0, reload = 0.0, hip = 0.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 2.9, r1 = 2.9, fall = 1.0, kick = 0.0, zoom = 1.0, move = 1.18, best = 1.5, col = Color("c03040")},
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
const RAIL := {ak47 = Vector3(0, 0.127, -0.03), m4a1 = Vector3(0, 0.138, -0.05), mp5 = Vector3(0, 0.163, -0.08), mac10 = Vector3(0, 0.09, -0.02), shotgun = Vector3(0, 0.075, -0.08),
	m700 = Vector3(0, 0.076, -0.14), m14 = Vector3(0, 0.09, -0.07), rpg7 = Vector3(-0.03, 0.12, -0.1), m1911 = Vector3(0, 0.092, 0.0)}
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
static var _glass := {}

static func release() -> void:
	for i in _proto:
		_proto[i].node.free()
	_proto.clear()
	for i in _glass:
		_glass[i].free()
	_glass.clear()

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
		if not _glass.has(optic):
			_glass[optic] = _optic(optic, h)
		var o: MeshInstance3D = _glass[optic].duplicate()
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

## Sights are built around the point where they sit on the gun; `h` is the height of the line of sight.
static func _optic(kind: int, h: float) -> MeshInstance3D:
	var k := MeshKit.new()
	var tube := Mats.flat(Color(0.03, 0.031, 0.034), 0.55, 0.42, 0.12)
	var ring := Mats.flat(Color(0.06, 0.062, 0.066), 0.8, 0.35, 0.1)
	var glass := Mats.flat(Color(0.05, 0.12, 0.25), 0.9, 0.05)
	var at := MeshKit.at(0, h, 0)
	match kind:
		1:  # red dot: a short open tube
			k.lathe(tube, [Vector2(0.0165, -0.026), Vector2(0.0205, -0.026), Vector2(0.0205, 0.026), Vector2(0.0165, 0.026), Vector2(0.0165, -0.026)], at, 36)
			k.lathe(Mats.glass(Color(0.45, 0.25, 0.6), 0.05), [Vector2(0, -0.02), Vector2(0.0165, -0.02)], at, 28)
			k.box(ring, Vector3(0.024, 0.012, 0.044), MeshKit.at(0, 0.004, 0), 0.002)
			k.cyl(ring, 0.006, -0.027, -0.016, Vector3.ZERO, 14)
			k.lathe(ring, [Vector2(0, -0.028), Vector2(0.007, -0.028), Vector2(0.007, -0.02)], MeshKit.at(0, h, 0, 0, -PI / 2), 18)
		2:  # holographic: a square window in a hood
			var w := 0.021
			var t := 0.02
			k.box(tube, Vector3(0.05, 0.018, 0.078), MeshKit.at(0, 0.002, 0.004), 0.003)
			for s: float in [-1.0, 1.0]:
				k.box(tube, Vector3(0.004, t * 2.0 + 0.004, 0.034), MeshKit.at(s * (w + 0.002), h, -0.012), 0.001)
				k.cyl(ring, 0.004, -0.002, 0.002, Vector3(s * 0.012, 0.004, 0.043), 12)
			k.box(tube, Vector3(w * 2.0 + 0.008, 0.004, 0.034), MeshKit.at(0, h + t, -0.012), 0.001)
			k.box(Mats.glass(Color(0.3, 0.5, 0.55), 0.05), Vector3(w * 2.0, t * 2.0, 0.001), MeshKit.at(0, h, -0.02), 0.0)
		_:  # scopes
			var l := 1.0 if kind == 4 else 0.62
			var r := 1.12 if kind == 4 else 1.0
			k.lathe(tube, [Vector2(0.019 * r, -0.17 * l), Vector2(0.0255 * r, -0.17 * l), Vector2(0.0255 * r, -0.11 * l), Vector2(0.0135, -0.07 * l), Vector2(0.0135, 0.08 * l), Vector2(0.021, 0.115 * l), Vector2(0.021, 0.165 * l), Vector2(0.017, 0.165 * l)], at, 32)
			k.lathe(glass, [Vector2(0, -0.162 * l), Vector2(0.024 * r, -0.162 * l)], at, 28)
			k.lathe(glass, [Vector2(0.0195, 0.16 * l), Vector2(0, 0.16 * l)], at, 28)
			k.cyl(tube, 0.0168, -0.018, 0.018, Vector3(0, h, 0), 24)
			k.lathe(ring, [Vector2(0, -0.031), Vector2(0.0105, -0.031), Vector2(0.0105, 0.0)], MeshKit.at(0, h, 0, PI / 2), 20)
			k.lathe(ring, [Vector2(0, -0.029), Vector2(0.0095, -0.029), Vector2(0.0095, 0.0)], MeshKit.at(0, h, 0, 0, -PI / 2), 20)
			for z: float in [-0.05 * l, 0.06 * l]:
				k.box(ring, Vector3(0.018, h, 0.02), MeshKit.at(0, h * 0.35, z), 0.002)
				k.cyl(ring, 0.0168, z - 0.01, z + 0.01, Vector3(0, h, 0), 24)
	var n := k.node()
	n.name = "optic"
	return n
