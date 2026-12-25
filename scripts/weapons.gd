class_name Weapons extends RefCounted
## Weapon stats and the code-built weapon models.
## Model convention: metres, barrel towards -Z, pistol grip at the origin.

const LIST := [
	{id = "ar", name = "VK-47 RIFLE", kind = "gun", snd = "ar", dmg = 24.0, head = 1.8, rpm = 600.0, auto = true, mag = 30, res = 120, reload = 2.0, hip = 2.4, ads = 0.35, bloom = 0.32, pel = 1, r0 = 25.0, r1 = 60.0, fall = 0.6, kick = 0.85, zoom = 0.72, move = 0.95, best = 16.0, col = Color("d8752a")},
	{id = "smg", name = "WASP SMG", kind = "gun", snd = "smg", dmg = 17.0, head = 1.6, rpm = 900.0, auto = true, mag = 35, res = 140, reload = 1.6, hip = 2.0, ads = 0.8, bloom = 0.24, pel = 1, r0 = 12.0, r1 = 32.0, fall = 0.45, kick = 0.55, zoom = 0.8, move = 1.05, best = 8.0, col = Color("e0c02c")},
	{id = "shotgun", name = "BULLDOG SHOTGUN", kind = "gun", snd = "shotgun", dmg = 11.0, head = 1.3, rpm = 78.0, auto = false, mag = 7, res = 28, reload = 2.3, hip = 4.2, ads = 3.2, bloom = 0.0, pel = 9, r0 = 7.0, r1 = 22.0, fall = 0.2, kick = 4.5, zoom = 0.85, move = 0.97, best = 5.0, col = Color("b03028")},
	{id = "sniper", name = "LONGSHOT 7.62", kind = "gun", snd = "sniper", dmg = 92.0, head = 2.5, rpm = 46.0, auto = false, mag = 5, res = 20, reload = 2.8, hip = 6.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 100.0, r1 = 200.0, fall = 1.0, kick = 6.0, zoom = 0.25, move = 0.88, best = 34.0, scope = true, col = Color("6d7a48")},
	{id = "lmg", name = "HAMMER LMG", kind = "gun", snd = "lmg", dmg = 22.0, head = 1.6, rpm = 720.0, auto = true, mag = 80, res = 160, reload = 3.4, hip = 3.4, ads = 0.9, bloom = 0.16, pel = 1, r0 = 25.0, r1 = 60.0, fall = 0.6, kick = 0.75, zoom = 0.75, move = 0.8, best = 18.0, col = Color("4c6a3a")},
	{id = "plasma", name = "VOLT PLASMA", kind = "plasma", snd = "plasma", dmg = 30.0, head = 1.4, rpm = 330.0, auto = true, mag = 24, res = 72, reload = 1.9, hip = 1.0, ads = 0.3, bloom = 0.18, pel = 1, speed = 62.0, r0 = 99.0, r1 = 100.0, fall = 1.0, kick = 0.7, zoom = 0.75, move = 0.97, best = 14.0, col = Color("38d8ff")},
	{id = "rocket", name = "THUNDER ROCKET", kind = "rocket", snd = "rocket", dmg = 115.0, head = 1.0, rpm = 60.0, auto = false, mag = 1, res = 4, reload = 2.5, hip = 0.8, ads = 0.2, bloom = 0.0, pel = 1, speed = 34.0, r0 = 99.0, r1 = 100.0, fall = 1.0, kick = 4.0, zoom = 0.75, move = 0.82, best = 20.0, col = Color("5a6e3c")},
	{id = "revolver", name = "COYOTE .44", kind = "gun", snd = "revolver", dmg = 56.0, head = 2.0, rpm = 150.0, auto = false, mag = 6, res = 30, reload = 2.2, hip = 1.8, ads = 0.2, bloom = 0.9, pel = 1, r0 = 22.0, r1 = 50.0, fall = 0.55, kick = 4.2, zoom = 0.8, move = 1.02, best = 15.0, col = Color("7a4a24")},
	{id = "pistol", name = "M9 SIDEARM", kind = "gun", snd = "pistol", dmg = 26.0, head = 1.9, rpm = 380.0, auto = false, mag = 12, res = 60, reload = 1.3, hip = 1.4, ads = 0.3, bloom = 0.5, pel = 1, r0 = 15.0, r1 = 40.0, fall = 0.5, kick = 1.5, zoom = 0.85, move = 1.06, best = 10.0, col = Color("8a8f98")},
	{id = "katana", name = "KATANA", kind = "melee", snd = "swing", dmg = 58.0, head = 1.0, rpm = 105.0, auto = true, mag = 0, res = 0, reload = 0.0, hip = 0.0, ads = 0.0, bloom = 0.0, pel = 1, r0 = 2.6, r1 = 2.6, fall = 1.0, kick = 0.0, zoom = 1.0, move = 1.15, best = 1.5, col = Color("c03040")},
]

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1

static var _proto := {}

static func release() -> void:
	for i in _proto:
		_proto[i].node.free()
	_proto.clear()

## Returns {node, muzzle, left, sight, mag}. Meshes are built once, then instanced.
static func build(i: int) -> Dictionary:
	if not _proto.has(i):
		_proto[i] = _make(i)
	var src: Dictionary = _proto[i]
	var r := src.duplicate()
	r.node = (src.node as Node3D).duplicate()
	if src.mag:
		r.mag = r.node.get_child((src.mag as Node).get_index())
	return r

static func _make(i: int) -> Dictionary:
	var w: Dictionary = LIST[i]
	var gm := Mats.flat(Color(0.12, 0.125, 0.135), 0.9, 0.36, 0.12)
	var st := Mats.flat(Color(0.42, 0.43, 0.45), 1.0, 0.27, 0.08)
	var pl := Mats.flat(Color(0.035, 0.037, 0.042), 0.0, 0.62, 0.5)
	var ac := Mats.flat((w.col as Color).darkened(0.25), 0.25, 0.45, 0.25)
	var dot := Mats.glow(Color(1, 0.12, 0.08), 5.0)
	var root := Node3D.new()
	var k := MeshKit.new()
	var m := MeshKit.new()
	var r := {node = root, muzzle = Vector3(0, 0.08, -0.6), left = Vector3(0, 0.03, -0.32), sight = Vector3(0, 0.165, -0.05), mag = null}
	var b := func(kit: MeshKit, mat: Material, x: float, y: float, z: float, sx: float, sy: float, sz: float, rx := 0.0, bev := 0.004) -> void:
		kit.box(mat, Vector3(sx, sy, sz), MeshKit.at(x, y, z, rx), bev)
	var rail := func(y: float, z0: float, z1: float) -> void:
		b.call(k, gm, 0, y, (z0 + z1) * 0.5, 0.02, 0.006, absf(z1 - z0))
		var z := z0
		while z > z1:
			b.call(k, gm, 0, y + 0.005, z, 0.022, 0.006, 0.006, 0.0, 0.001)
			z -= 0.012
	var reddot := func(y: float, z: float) -> void:
		b.call(k, pl, 0, y - 0.03, z, 0.036, 0.016, 0.062)
		for s in [-1, 1]:
			b.call(k, pl, 0.021 * s, y, z - 0.012, 0.004, 0.046, 0.026)
		b.call(k, pl, 0, y + 0.023, z - 0.012, 0.046, 0.005, 0.026)
		b.call(k, Mats.glass(Color(0.4, 0.7, 1.0), 0.07), 0, y, z - 0.014, 0.038, 0.042, 0.002, 0.0, 0.0)
		k.ball(dot, Vector3.ONE * 0.0011, MeshKit.at(0, y, z - 0.016), 8, 6)
		r.sight = Vector3(0, y, z)
	var grip := func(mat: Material) -> void:
		b.call(k, mat, 0, -0.035, 0.012, 0.032, 0.105, 0.046, -0.32, 0.01)
		for gy in 4:
			b.call(k, mat, 0, -0.012 - gy * 0.018, 0.004 + gy * 0.006, 0.0355, 0.006, 0.044, -0.32, 0.002)
		b.call(k, gm, 0, -0.012, -0.045, 0.008, 0.004, 0.06, 0.0, 0.001)
		b.call(k, gm, 0, 0.002, -0.075, 0.008, 0.03, 0.004, 0.0, 0.001)
		b.call(k, st, 0, 0.004, -0.043, 0.006, 0.026, 0.006, 0.25, 0.001)
	match w.id:
		"ar":
			b.call(k, pl, 0, 0.042, -0.06, 0.044, 0.06, 0.27, 0.0, 0.007)
			b.call(k, gm, 0, 0.09, -0.07, 0.04, 0.042, 0.31, 0.0, 0.008)
			b.call(k, st, 0.021, 0.094, -0.06, 0.003, 0.02, 0.07)
			b.call(k, ac, 0, 0.082, -0.345, 0.05, 0.054, 0.25, 0.0, 0.012)
			for z in 6:
				for s in [-1, 1]:
					b.call(k, pl, 0.0255 * s, 0.082, -0.25 - z * 0.038, 0.003, 0.016, 0.026, 0.0, 0.001)
			rail.call(0.114, 0.08, -0.46)
			k.cyl(gm, 0.0105, -0.62, -0.45, Vector3(0, 0.084, 0)).cyl(gm, 0.0165, -0.69, -0.61, Vector3(0, 0.084, 0), 12)
			for z in 3:
				b.call(k, pl, 0, 0.084, -0.63 - z * 0.02, 0.036, 0.008, 0.008, 0.0, 0.001)
			b.call(m, ac, 0, -0.03, -0.128, 0.028, 0.10, 0.062, 0.12, 0.006)
			b.call(m, ac, 0, -0.105, -0.108, 0.028, 0.08, 0.06, 0.34, 0.006)
			b.call(m, pl, 0, -0.147, -0.094, 0.032, 0.014, 0.066, 0.34)
			k.cyl(gm, 0.014, 0.08, 0.24, Vector3(0, 0.075, 0))
			b.call(k, pl, 0, 0.055, 0.215, 0.036, 0.075, 0.13, 0.12, 0.012)
			b.call(k, pl, 0, 0.04, 0.285, 0.04, 0.13, 0.024, 0.0, 0.008)
			grip.call(pl)
			reddot.call(0.158, -0.03)
			r.muzzle = Vector3(0, 0.084, -0.7)
			r.left = Vector3(0, 0.045, -0.36)
		"smg":
			b.call(k, pl, 0, 0.05, -0.06, 0.046, 0.075, 0.26, 0.0, 0.012)
			b.call(k, gm, 0, 0.098, -0.09, 0.038, 0.03, 0.33, 0.0, 0.009)
			b.call(k, ac, 0, 0.06, -0.245, 0.042, 0.05, 0.12, 0.0, 0.01)
			b.call(k, ac, 0, 0.012, -0.25, 0.03, 0.07, 0.034, 0.25, 0.01)
			k.cyl(gm, 0.02, -0.43, -0.25, Vector3(0, 0.086, 0), 16).cyl(pl, 0.0125, -0.434, -0.42, Vector3(0, 0.086, 0), 12)
			for z in 5:
				k.cyl(pl, 0.0212, -0.41 + z * 0.026, -0.4 + z * 0.026, Vector3(0, 0.086, 0), 16)
			rail.call(0.115, 0.06, -0.2)
			b.call(m, gm, 0, -0.065, -0.13, 0.024, 0.19, 0.036, 0.1)
			b.call(m, pl, 0, -0.162, -0.12, 0.028, 0.014, 0.042, 0.1)
			for s in [-1, 1]:
				b.call(k, gm, 0.016 * s, 0.08, 0.15, 0.007, 0.012, 0.18)
			b.call(k, pl, 0, 0.055, 0.24, 0.044, 0.1, 0.02, 0.0, 0.007)
			grip.call(pl)
			reddot.call(0.158, -0.04)
			r.muzzle = Vector3(0, 0.086, -0.44)
			r.left = Vector3(0, 0.0, -0.25)
		"shotgun":
			b.call(k, gm, 0, 0.065, -0.05, 0.046, 0.085, 0.25, 0.0, 0.012)
			b.call(k, st, 0.0235, 0.075, -0.05, 0.002, 0.03, 0.085)
			k.cyl(gm, 0.0145, -0.74, -0.16, Vector3(0, 0.094, 0), 18).cyl(gm, 0.013, -0.68, -0.16, Vector3(0, 0.058, 0), 16)
			b.call(k, gm, 0, 0.076, -0.66, 0.03, 0.05, 0.02)
			b.call(k, gm, 0, 0.113, -0.45, 0.009, 0.006, 0.56, 0.0, 0.001)
			k.ball(Mats.glow(Color(1, 0.5, 0.1), 2.0), Vector3.ONE * 0.004, MeshKit.at(0, 0.121, -0.725), 8, 6)
			b.call(m, ac, 0, 0.056, -0.38, 0.046, 0.046, 0.17, 0.0, 0.016)
			for z in 7:
				b.call(m, pl, 0, 0.052, -0.32 - z * 0.02, 0.0475, 0.03, 0.007, 0.0, 0.001)
			for s in 5:
				k.cyl(Mats.flat(Color(0.6, 0.06, 0.04), 0.0, 0.4), 0.0095, 0, 0.05, Vector3(-0.034, 0.075, -0.13 + 0.0), 10) if s == 0 else k.lathe(Mats.flat(Color(0.6, 0.06, 0.04), 0.0, 0.4), [Vector2(0, -0.025), Vector2(0.0095, -0.025), Vector2(0.0095, 0.025), Vector2(0, 0.025)], MeshKit.at(-0.034, 0.07, -0.11 + s * 0.022, PI / 2), 10)
			b.call(k, ac, 0, 0.03, 0.14, 0.036, 0.06, 0.18, 0.22, 0.014)
			b.call(k, ac, 0, 0.008, 0.25, 0.038, 0.115, 0.08, 0.1, 0.014)
			b.call(k, pl, 0, 0.004, 0.296, 0.04, 0.125, 0.02, 0.1, 0.006)
			grip.call(ac)
			r.muzzle = Vector3(0, 0.094, -0.75)
			r.left = Vector3(0, 0.03, -0.38)
			r.sight = Vector3(0, 0.13, 0.0)
			r.pump = true
		"sniper":
			var s := _prop("bolt_action_rifle_7_62", ["bullet", "bolt_b", "scope"])
			s.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.005, -0.30))
			root.add_child(s)
			k.lathe(gm, [Vector2(0.017, -0.31), Vector2(0.0235, -0.31), Vector2(0.0235, -0.25), Vector2(0.0135, -0.215), Vector2(0.0135, -0.03), Vector2(0.02, 0.0), Vector2(0.02, 0.045), Vector2(0.015, 0.045)], MeshKit.at(0, 0.118, 0), 22)
			k.lathe(Mats.flat(Color(0.05, 0.12, 0.25), 0.9, 0.05), [Vector2(0, -0.3), Vector2(0.022, -0.3)], MeshKit.at(0, 0.118, 0), 22)
			k.lathe(Mats.flat(Color(0.05, 0.12, 0.25), 0.9, 0.05), [Vector2(0.0185, 0.038), Vector2(0, 0.038)], MeshKit.at(0, 0.118, 0), 22)
			k.cyl(gm, 0.0165, -0.135, -0.105, Vector3(0, 0.118, 0), 18)
			k.lathe(gm, [Vector2(0, -0.03), Vector2(0.01, -0.03), Vector2(0.01, 0.0)], MeshKit.at(0, 0.118, -0.12, PI / 2), 14)
			for z in [-0.18, -0.06]:
				b.call(k, gm, 0, 0.088, z, 0.018, 0.05, 0.022)
				k.cyl(gm, 0.0165, z - 0.01, z + 0.01, Vector3(0, 0.118, 0), 18)
			r.muzzle = Vector3(0, 0.045, -0.9)
			r.left = Vector3(0, -0.005, -0.3)
			r.sight = Vector3(0, 0.118, 0.05)
		"lmg":
			b.call(k, gm, 0, 0.06, -0.06, 0.06, 0.1, 0.34, 0.0, 0.01)
			b.call(k, ac, 0, 0.118, -0.06, 0.056, 0.02, 0.3, 0.0, 0.007)
			b.call(k, ac, 0, 0.055, -0.33, 0.056, 0.06, 0.2, 0.0, 0.014)
			k.cyl(gm, 0.0175, -0.76, -0.23, Vector3(0, 0.09, 0), 16).cyl(gm, 0.023, -0.82, -0.74, Vector3(0, 0.09, 0), 14)
			for z in 9:
				k.cyl(gm, 0.0235, -0.68 + z * 0.026, -0.668 + z * 0.026, Vector3(0, 0.09, 0), 14)
			for s in [-1, 1]:
				b.call(k, gm, 0.03 * s, 0.03, -0.55, 0.01, 0.01, 0.24, 0.12)
			b.call(m, pl, -0.012, -0.045, -0.11, 0.09, 0.12, 0.13, 0.0, 0.014)
			b.call(m, ac, -0.012, -0.045, -0.11, 0.093, 0.03, 0.134, 0.0, 0.004)
			for s in 6:
				k.lathe(Mats.flat(Color(0.72, 0.5, 0.2), 1.0, 0.3), [Vector2(0, -0.03), Vector2(0.003, -0.022), Vector2(0.006, -0.012), Vector2(0.006, 0.03), Vector2(0, 0.03)], MeshKit.at(-0.036 - 0.0005 * s * s, 0.095 - s * 0.017, -0.11), 8)
			b.call(k, pl, 0, 0.05, 0.19, 0.042, 0.075, 0.17, 0.08, 0.014)
			b.call(k, pl, 0, 0.04, 0.285, 0.044, 0.14, 0.03, 0.0, 0.008)
			grip.call(pl)
			reddot.call(0.175, -0.08)
			r.muzzle = Vector3(0, 0.09, -0.83)
			r.left = Vector3(0, 0.02, -0.34)
		"plasma":
			var white := Mats.flat(Color(0.72, 0.75, 0.78), 0.15, 0.32, 0.1)
			var cy := Mats.glow(Color(0.1, 0.75, 1.0), 4.0)
			b.call(k, white, 0, 0.07, -0.05, 0.062, 0.09, 0.3, 0.0, 0.022)
			b.call(k, pl, 0, 0.035, -0.08, 0.05, 0.05, 0.3, 0.0, 0.012)
			for s in [-1, 1]:
				b.call(k, white, 0.026 * s, 0.075, -0.36, 0.014, 0.07, 0.36, 0.0, 0.006)
				b.call(k, cy, 0.0325 * s, 0.075, -0.05, 0.002, 0.012, 0.2, 0.0, 0.0)
			k.cyl(cy, 0.012, -0.5, -0.19, Vector3(0, 0.075, 0), 12)
			for z in 6:
				k.cyl(gm, 0.019, -0.5 + z * 0.05, -0.485 + z * 0.05, Vector3(0, 0.075, 0), 16)
			m.cyl(cy, 0.017, -0.16, -0.05, Vector3(0, -0.012, 0), 14).cyl(gm, 0.0195, -0.17, -0.15, Vector3(0, -0.012, 0), 14).cyl(gm, 0.0195, -0.06, -0.04, Vector3(0, -0.012, 0), 14)
			b.call(k, white, 0, 0.055, 0.17, 0.04, 0.07, 0.15, 0.1, 0.016)
			b.call(k, pl, 0, 0.045, 0.25, 0.042, 0.12, 0.022, 0.0, 0.008)
			grip.call(pl)
			reddot.call(0.16, -0.03)
			r.muzzle = Vector3(0, 0.075, -0.56)
			r.left = Vector3(0, 0.025, -0.33)
		"rocket":
			k.lathe(ac, [Vector2(0.05, -0.72), Vector2(0.058, -0.72), Vector2(0.058, -0.66), Vector2(0.046, -0.64), Vector2(0.046, 0.3), Vector2(0.062, 0.42), Vector2(0.055, 0.42)], MeshKit.at(0, 0.11, 0), 22)
			k.cyl(pl, 0.0435, -0.7, 0.35, Vector3(0, 0.11, 0), 18)
			for z in [-0.5, -0.2, 0.15]:
				k.cyl(gm, 0.05, z, z + 0.03, Vector3(0, 0.11, 0), 22)
			b.call(k, Mats.flat(Color(0.8, 0.6, 0.05), 0.0, 0.5), 0, 0.157, -0.36, 0.03, 0.002, 0.1, 0.0, 0.0)
			b.call(k, pl, 0, 0.045, -0.04, 0.03, 0.05, 0.16, 0.0, 0.008)
			b.call(k, pl, 0, 0.02, -0.3, 0.03, 0.1, 0.036, 0.15, 0.01)
			b.call(k, pl, -0.065, 0.15, -0.1, 0.03, 0.05, 0.12, 0.0, 0.008)
			m.lathe(Mats.flat(Color(0.25, 0.3, 0.18), 0.2, 0.5), [Vector2(0, -0.86), Vector2(0.012, -0.84), Vector2(0.04, -0.77), Vector2(0.04, -0.7), Vector2(0, -0.7)], MeshKit.at(0, 0.11, 0), 18)
			grip.call(pl)
			r.muzzle = Vector3(0, 0.11, -0.8)
			r.left = Vector3(0, 0.0, -0.3)
			r.sight = Vector3(-0.065, 0.19, -0.05)
		"revolver":
			b.call(k, st, 0, 0.05, -0.05, 0.028, 0.07, 0.15, 0.0, 0.008)
			b.call(k, st, 0, 0.086, -0.17, 0.02, 0.022, 0.24, 0.0, 0.004)
			k.cyl(st, 0.0125, -0.29, -0.1, Vector3(0, 0.068, 0), 16)
			b.call(k, st, 0, 0.045, -0.2, 0.014, 0.03, 0.17, 0.0, 0.005)
			m.cyl(gm, 0.026, -0.1, -0.035, Vector3(0, 0.055, 0), 24, 0.003)
			for s in 6:
				m.cyl(pl, 0.006, -0.102, -0.09, Vector3(cos(s * TAU / 6) * 0.0265, 0.055 + sin(s * TAU / 6) * 0.0265, 0), 8)
			b.call(k, gm, 0, 0.103, -0.275, 0.004, 0.016, 0.02, 0.0, 0.001)
			for s in [-1, 1]:
				b.call(k, gm, 0.007 * s, 0.1, 0.01, 0.006, 0.012, 0.01, 0.0, 0.001)
			b.call(k, st, 0, 0.09, 0.035, 0.008, 0.024, 0.014, -0.5, 0.002)
			b.call(k, Mats.flat(w.col, 0.0, 0.42, 0.4), 0, -0.02, 0.028, 0.032, 0.12, 0.044, -0.42, 0.012)
			b.call(k, gm, 0, -0.004, -0.04, 0.007, 0.004, 0.05, 0.0, 0.001)
			b.call(k, st, 0, 0.012, -0.03, 0.005, 0.024, 0.006, 0.25, 0.001)
			r.muzzle = Vector3(0, 0.068, -0.3)
			r.left = Vector3(-0.012, -0.03, 0.01)
			r.sight = Vector3(0, 0.108, 0.0)
		"pistol":
			var s := _prop("service_pistol", ["_b", "magazine", "bullet"])
			s.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.03, -0.01))
			root.add_child(s)
			r.muzzle = Vector3(0, 0.085, -0.2)
			r.left = Vector3(-0.012, -0.03, 0.01)
			r.sight = Vector3(0, 0.11, 0.0)
		"katana":
			var s := _prop("antique_katana_01", [])
			s.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.UP, PI / 2), Vector3(0, 0, -0.18))
			root.add_child(s)
			r.muzzle = Vector3(0, 0, -0.85)
			r.left = Vector3(0, -0.01, 0.1)
			r.sight = Vector3(0, 0.1, 0)
	if not k._tools.is_empty():
		root.add_child(k.node())
	if not m._tools.is_empty():
		var mn := m.node()
		root.add_child(mn)
		r.mag = mn
	return r

static func _prop(name: String, hide: Array) -> Node3D:
	var s: Node3D = (load("res://assets/models/%s/%s.gltf" % [name, name]) as PackedScene).instantiate()
	for c in s.find_children("*", "MeshInstance3D", true, false):
		for h: String in hide:
			if h in String(c.name):
				(c as Node3D).visible = false
	return s
