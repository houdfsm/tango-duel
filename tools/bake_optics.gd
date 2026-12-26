extends SceneTree
## Models the sights in detail and saves them as assets/guns/optic_*.res. Only needed when changing them:
## godot --headless --path . -s tools/bake_optics.gd
## Origin: where the sight sits on the gun. The line of sight is at height h. The front is -Z.
const SEG := 56
var t := {}                   # surface -> [positions, wear, uv or null]
var h := 0.0

func _init() -> void:
	_run()
	quit()

func _run() -> void:
	for q: Array in [["dot", 0.03, _dot], ["holo", 0.031, _holo], ["scope4", 0.036, _scope.bind(0.66, 1.0, "TANGO 1.5-4x32")], ["scope8", 0.042, _scope.bind(1.0, 1.12, "TANGO 3-8x50")], ["acog", 0.036, _acog], ["rail", 0.0, _rail.bind(0.058, -0.052, 0.0)], ["rail_s", 0.0, _rail.bind(0.022, -0.024, 0.0)]]:
		t = {}
		h = q[1]
		(q[2] as Callable).call()
		_save("optic_" + q[0])

# --- shapes -------------------------------------------------------------------

func _tri(s: String, a: Vector3, b: Vector3, c: Vector3, w: float, uv := []) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-18:
		return
	if not t.has(s): t[s] = [PackedVector3Array(), PackedFloat32Array(), PackedVector2Array()]
	t[s][0].append_array([a, b, c])
	t[s][1].append_array([w, w, w])
	if not uv.is_empty(): t[s][2].append_array(uv)

## Skin over closed rings with the same number of points. Narrow strips are edges: paint wears off there.
func loft(s: String, rings: Array, xf := Transform3D.IDENTITY, corners := false, worn := true) -> void:
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		var long := 0.0
		for j in a.size(): long = maxf(long, a[j].distance_to(b[j]))
		for j in a.size():
			var k := (j + 1) % a.size()
			var side := maxf(a[j].distance_to(a[k]), b[j].distance_to(b[k]))
			var w := 1.0 if worn and (long < 0.0014 or corners and side < 0.0014 and side > 0.0) else 0.0
			_tri(s, xf * a[j], xf * b[j], xf * b[k], w)
			_tri(s, xf * a[j], xf * b[k], xf * a[k], w)

func ring(r: float, z: float, n := SEG) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in n: p.append(Vector3(cos(TAU * i / n) * r, sin(TAU * i / n) * r, z))
	return p

## Turned part: [radius, z] from front to back on the outside.
func turn(s: String, prof: Array, xf := Transform3D.IDENTITY, n := SEG, worn := true) -> void:
	loft(s, prof.map(func(q: Vector2) -> PackedVector3Array: return ring(q.x, q.y, n)), xf, false, worn)

## Knurled ring.
func gear(s: String, r: float, deep: float, z0: float, z1: float, teeth: int, xf := Transform3D.IDENTITY, gap := 0.4) -> void:
	var g := func(rr: float, z: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		for i in teeth:
			for q: Array in [[0.0, 1.0], [gap * 0.25, 0.0], [gap * 0.75, 0.0], [gap, 1.0]]:
				var a: float = TAU * (i + q[0]) / teeth
				var x: float = rr - deep * (1.0 - q[1])
				p.append(Vector3(cos(a) * x, sin(a) * x, z))
		return p
	var b := 0.0006
	loft(s, [ring(0.0, z0, teeth * 4), g.call(r - b, z0), g.call(r, z0 + b), g.call(r, z1 - b), g.call(r - b, z1), ring(0.0, z1, teeth * 4)], xf)

func inset(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in p.size():
		var e0 := (p[i] - p[i - 1]).normalized()
		var e1 := (p[(i + 1) % p.size()] - p[i]).normalized()
		var n := (e0 + e1).normalized()
		o.append(p[i] + Vector2(-n.y, n.x) * d / maxf(0.3, n.dot(e0)))
	return o

func lift(p: PackedVector2Array, z: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q in p: o.append(Vector3(q.x, q.y, z))
	return o

## Straight part with bevelled ends. `p` runs counter-clockwise.
func prism(s: String, p: PackedVector2Array, z0: float, z1: float, bevel := 0.0008, xf := Transform3D.IDENTITY) -> void:
	var c := Vector2.ZERO
	for q in p: c += q / p.size()
	var mid := PackedVector2Array()
	for q in p: mid.append(c)
	var i := inset(p, bevel)
	loft(s, [lift(mid, z0), lift(i, z0), lift(p, z0 + bevel), lift(p, z1 - bevel), lift(i, z1), lift(mid, z1)], xf, true)

## A window frame: the outside `o`, the hole `i`.
func frame(s: String, o: PackedVector2Array, i: PackedVector2Array, z0: float, z1: float, b := 0.0008, xf := Transform3D.IDENTITY) -> void:
	loft(s, [lift(inset(i, -b), z0), lift(inset(o, b), z0), lift(o, z0 + b), lift(o, z1 - b), lift(inset(o, b), z1), lift(inset(i, -b), z1), lift(i, z1 - b), lift(i, z0 + b), lift(inset(i, -b), z0)], xf, true)

## Rectangle with cut (n = 1) or round corners.
func rect(x0: float, y0: float, x1: float, y1: float, r: float, n := 1) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in [[Vector2(x1 - r, y0 + r), -PI / 2], [Vector2(x1 - r, y1 - r), 0.0], [Vector2(x0 + r, y1 - r), PI / 2], [Vector2(x0 + r, y0 + r), PI]]:
		for k in n + 1:
			p.append(q[0] + Vector2.from_angle(q[1] + PI / 2 * k / n) * r)
	return p

func box(s: String, c: Vector3, size: Vector3, bevel := 0.0008, xf := Transform3D.IDENTITY) -> void:
	prism(s, rect(-size.x / 2, -size.y / 2, size.x / 2, size.y / 2, bevel), -size.z / 2, size.z / 2, bevel, xf * Transform3D(Basis.IDENTITY, c))

## Where a part that points along +Z has to go to point along `dir` instead.
func to(at: Vector3, dir: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(-dir, Vector3.BACK if absf(dir.y) > 0.9 else Vector3.UP), at)

func screw(at: Vector3, dir: Vector3, r := 0.0026, s := "steel") -> void:
	var hex := func(rr: float, z: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		for i in 24:
			var a := TAU * i / 24.0
			p.append(Vector3(cos(a), sin(a), 0) * rr * cos(PI / 6) / cos(fposmod(a, PI / 3) - PI / 6) + Vector3(0, 0, z))
		return p
	loft(s, [ring(r, -0.001, 24), ring(r, 0.0010, 24), ring(r - 0.0004, 0.0014, 24), hex.call(r * 0.55, 0.0014), hex.call(r * 0.5, 0.0002), ring(0.0, 0.0002, 24)], to(at, dir))

func text(what: String, size: float, xf: Transform3D, s := "paint") -> void:
	var m := TextMesh.new()
	m.text = what
	m.font = load("res://assets/fonts/Rajdhani-Bold.ttf")
	m.font_size = 32
	m.pixel_size = size / 32.0
	m.depth = 0.0
	m.curve_step = 4.0
	var a := m.surface_get_arrays(0)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		_tri(s, xf * a[0][ix[i]], xf * a[0][ix[i + 1]], xf * a[0][ix[i + 2]], 0.0)

## Curved glass; its UV runs from -1 to 1.
func disc(s: String, r: float, z: float, dome: float, front: bool, xf := Transform3D.IDENTITY) -> void:
	var n := 40
	for i in 6:
		for j in n:
			var pt := func(a: int, b: int) -> Array:
				var u := Vector2.from_angle(TAU * b / n) * a / 6.0
				return [xf * Vector3(u.x * r, u.y * r, z + (-1.0 if front else 1.0) * dome * (1.0 - u.length_squared())), Vector2(u.x if not front else -u.x, -u.y)]
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			for k: Array in ([[0, 1, 2], [0, 2, 3]] if front else [[0, 2, 1], [0, 3, 2]]):
				_tri(s, q[k[0]][0], q[k[1]][0], q[k[2]][0], 0.0, [q[k[0]][1], q[k[1]][1], q[k[2]][1]])

# --- the sights -----------------------------------------------------------------

## Piece of Picatinny rail, its top at y.
func _rail(z1: float, z0: float, y: float) -> void:
	var p := PackedVector2Array([Vector2(-0.0078, y - 0.009), Vector2(0.0078, y - 0.009), Vector2(0.0078, y - 0.0052), Vector2(0.0106, y - 0.0030), Vector2(0.0078, y), Vector2(-0.0078, y), Vector2(-0.0106, y - 0.0030), Vector2(-0.0078, y - 0.0052)])
	var low := PackedVector2Array([Vector2(-0.0078, y - 0.009), Vector2(0.0078, y - 0.009), Vector2(0.0078, y - 0.0050), Vector2(0.0082, y - 0.0046), Vector2(0.0080, y - 0.0028), Vector2(-0.0080, y - 0.0028), Vector2(-0.0082, y - 0.0046), Vector2(-0.0078, y - 0.0050)])
	prism("metal", low, z0, z1, 0.0005)
	prism("metal", rect(-0.0065, y - 0.028, 0.0065, y - 0.0085, 0.001), z0 + 0.004, z1 - 0.004, 0.0006)
	var n := int((z1 - z0) / 0.01)
	for i in n:
		var z := z0 + (i + 0.5) * (z1 - z0) / n
		prism("metal", p, z - 0.0024, z + 0.0024, 0.0005)

## Clamp on the rail: a jaw on each side and a cross bolt with a nut.
func _clamp(z: float, wide: float, top: float) -> void:
	for s: float in [-1.0, 1.0]:
		box("metal", Vector3(s * 0.0128, 0.0, z), Vector3(0.0052, 0.0125, wide), 0.001)
	box("metal", Vector3(0, top * 0.5 + 0.0005, z), Vector3(0.0255, top, wide), 0.001)
	var b := to(Vector3(-0.0150, -0.001, z), Vector3.LEFT)
	turn("steel", [Vector2(0, 0.0046), Vector2(0.0036, 0.0046), Vector2(0.0041, 0.0041), Vector2(0.0041, 0.0), Vector2(0, 0)].map(func(q: Vector2) -> Vector2: return Vector2(q.x, -q.y)), b * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 6)
	screw(Vector3(0.0154, -0.001, z), Vector3.RIGHT, 0.0034)

## Cap with knurling, a coin slot and a white mark. Points along `dir`.
func _cap(at: Vector3, dir: Vector3, r: float, tall: float, mark := true) -> void:
	var x := to(at, dir)
	turn("metal", [Vector2(r * 1.12, -0.004), Vector2(r * 1.12, 0.0016), Vector2(r * 1.05, 0.0024), Vector2(r * 0.94, 0.0024), Vector2(r * 0.94, 0.0034)], x)
	gear("metal", r, 0.0006, 0.0034, tall - 0.001, int(r * 3600.0), x)
	turn("metal", [Vector2(r - 0.0009, tall - 0.0012), Vector2(r - 0.0009, tall - 0.0004), Vector2(r - 0.0017, tall), Vector2(r * 0.62, tall), Vector2(r * 0.58, tall - 0.0008), Vector2(0, tall - 0.0008)], x)
	box("steel", Vector3(0, 0, tall - 0.0007), Vector3(r * 1.0, 0.0014, 0.0008), 0.0002, x)
	if mark:
		for i in 20:
			var a := TAU * i / 20.0
			box("paint", Vector3(r * 1.075, 0, 0.0024), Vector3(0.0013 if i % 5 == 0 else 0.0008, 0.00026, 0.0001), 0.0, x * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO))

func _dot() -> void:
	var a := Transform3D(Basis.IDENTITY, Vector3(0, h, 0))
	# the tube, thicker at both ends, with grooves
	turn("metal", _dot_profile(), a, 72)
	disc("pane", 0.0168, -0.0225, 0.0012, true, a)
	disc("pane", 0.0166, 0.0215, 0.0002, false, a)
	# body under and beside the tube
	prism("metal", rect(-0.0125, 0.0042, 0.0125, h - 0.0135, 0.0016), -0.0195, 0.0180, 0.001)
	prism("metal", rect(0.0140, h - 0.0110, 0.0212, h + 0.0110, 0.003, 3), -0.0155, 0.0135, 0.001)
	_cap(Vector3(0.0205, h, -0.001), Vector3.RIGHT, 0.0092, 0.0098)
	_cap(Vector3(0, h + 0.0192, -0.004), Vector3.UP, 0.0062, 0.0072, false)
	prism("metal", rect(-0.0082, h + 0.0165, 0.0082, h + 0.0205, 0.0012), -0.0125, 0.0045, 0.0008)
	for z: float in [-0.0150, 0.0135]:
		screw(Vector3(-0.0120, 0.0095, z), Vector3.LEFT, 0.0022)
	_clamp(-0.001, 0.0300, 0.0050)
	text("TANGO", 0.0062, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.0200, h + 0.0005, -0.0005)))
	for i in 7:
		var q := deg_to_rad(-60.0 + i * 20.0)
		text(str(i), 0.0021, to(Vector3(0.02125, h, -0.001), Vector3.RIGHT) * Transform3D(Basis.IDENTITY, Vector3(sin(q) * 0.0118, cos(q) * 0.0118, 0.0002)))

func _dot_profile() -> Array:
	return [Vector2(0.0165, 0.0), Vector2(0.0165, -0.0250), Vector2(0.0172, -0.0308), Vector2(0.0178, -0.0315), Vector2(0.0196, -0.0315), Vector2(0.0204, -0.0307), Vector2(0.0204, -0.0262), Vector2(0.0198, -0.0256), Vector2(0.0198, -0.0244), Vector2(0.0204, -0.0238), Vector2(0.0204, -0.0205), Vector2(0.0196, -0.0194),
		Vector2(0.0196, 0.0176), Vector2(0.0205, 0.0186), Vector2(0.0205, 0.0215), Vector2(0.0199, 0.0221), Vector2(0.0199, 0.0232), Vector2(0.0205, 0.0238), Vector2(0.0205, 0.0277), Vector2(0.0197, 0.0285), Vector2(0.0172, 0.0285), Vector2(0.0166, 0.0278), Vector2(0.0165, 0.0)]

func _holo() -> void:
	var w := 0.021
	var g := 0.020
	# hood around the window
	var hole := rect(-w, h - g, w, h + g, 0.0032, 3)
	var out := rect(-w - 0.0036, h - g - 0.004, w + 0.0036, h + g + 0.0036, 0.0062, 3)
	frame("metal", out, hole, -0.0310, 0.0060, 0.0009)
	frame("metal", rect(-w - 0.0049, h - g - 0.004, w + 0.0049, h + g + 0.0049, 0.0070, 3), rect(-w - 0.0030, h - g - 0.003, w + 0.0030, h + g + 0.0030, 0.0056, 3), -0.0285, -0.0225, 0.0007)
	frame("metal", rect(-w - 0.0049, h - g - 0.004, w + 0.0049, h + g + 0.0049, 0.0070, 3), rect(-w - 0.0030, h - g - 0.003, w + 0.0030, h + g + 0.0030, 0.0056, 3), -0.0030, 0.0030, 0.0007)
	for z: float in [-0.0262, -0.0008]:
		var p := [Vector3(-w, h - g, z), Vector3(w, h - g, z), Vector3(w, h + g, z), Vector3(-w, h + g, z)]
		_tri("pane", p[0], p[1], p[2], 0.0, [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)])
		_tri("pane", p[0], p[2], p[3], 0.0, [Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)])
	# base with the electronics, battery case in front
	var low := h - g - 0.0010
	prism("metal", PackedVector2Array([Vector2(-0.0185, 0.0012), Vector2(0.0185, 0.0012), Vector2(0.0252, 0.0062), Vector2(0.0252, low - 0.0012), Vector2(0.0240, low), Vector2(-0.0240, low), Vector2(-0.0252, low - 0.0012), Vector2(-0.0252, 0.0062)]), -0.0440, 0.0480, 0.0012)
	turn("metal", [Vector2(0, -0.0175), Vector2(0.0066, -0.0175), Vector2(0.0076, -0.0165), Vector2(0.0076, 0.0165), Vector2(0.0066, 0.0175), Vector2(0, 0.0175)], Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0.0086, -0.0455)))
	_cap(Vector3(0.0165, 0.0086, -0.0455), Vector3.RIGHT, 0.0070, 0.0072, false)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.0230, 0.0000]:
			screw(Vector3(s * 0.0252, 0.0083, z), Vector3(s, 0, 0), 0.0022)
		turn("steel", [Vector2(0.0030, 0.0), Vector2(0.0030, 0.0008), Vector2(0.0024, 0.0012), Vector2(0, 0.0012)], to(Vector3(0.0252, 0.0082, 0.0140 + s * 0.0060), Vector3.RIGHT), 20)
	# buttons at the back
	prism("rubber", rect(-0.0165, 0.0026, 0.0165, low - 0.0012, 0.0022, 3), 0.0470, 0.0492, 0.0006)
	for x: float in [-0.0100, 0.0, 0.0100]:
		prism("rubber", rect(x - 0.0036, 0.0040, x + 0.0036, low - 0.0024, 0.0012, 2), 0.0490, 0.0506, 0.0005)
	text("+", 0.0052, Transform3D(Basis.IDENTITY, Vector3(-0.0100, 0.0063, 0.0508)))
	text("NV", 0.0036, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0063, 0.0508)))
	text("-", 0.0052, Transform3D(Basis.IDENTITY, Vector3(0.0100, 0.0063, 0.0508)))
	# deck behind the window with cooling ribs
	for i in 5:
		box("metal", Vector3(0, low + 0.0002, 0.0140 + i * 0.0048), Vector3(0.0340, 0.0014, 0.0022), 0.0004)
	text("TANGO HWS", 0.0046, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.02535, 0.0083, 0.0230)))
	text("2x", 0.0052, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.02535, 0.0083, 0.0330)))
	_clamp(0.0200, 0.0140, 0.0030)
	_clamp(-0.0200, 0.0140, 0.0030)
	box("steel", Vector3(-0.0178, -0.0015, 0.0105), Vector3(0.0030, 0.0075, 0.0300), 0.001)

func _scope(l: float, r: float, name: String) -> void:
	var a := Transform3D(Basis.IDENTITY, Vector3(0, h, 0))
	var f := -0.172 * l
	var b := 0.166 * l
	var o := 0.0255 * r
	# objective bell, tube, ocular in one piece
	var prof := [Vector2(0.0212 * r, f + 0.012), Vector2(0.0232 * r, f + 0.0006), Vector2(0.0238 * r, f), Vector2(o - 0.0007, f), Vector2(o, f + 0.0007), Vector2(o, f + 0.0085), Vector2(o - 0.0007, f + 0.0091), Vector2(o - 0.0007, f + 0.0103), Vector2(o, f + 0.0109)]
	var z0 := f + 0.040 * l + 0.006
	var z1 := f + 0.100 * l
	for i in 11:
		var u := i / 10.0
		prof.append(Vector2(lerpf(o, 0.0132, smoothstep(0.0, 1.0, u)), lerpf(z0, z1, u)))
	var e0 := 0.074 * l
	prof.append(Vector2(0.0132, e0))
	for i in 6:
		prof.append(Vector2(lerpf(0.0132, 0.0170, smoothstep(0.0, 1.0, i / 5.0)), lerpf(e0 + 0.001, e0 + 0.013 * l, i / 5.0)))
	var e1 := e0 + 0.040 * l
	prof.append_array([Vector2(0.0170, e1), Vector2(0.0176, e1 + 0.0006), Vector2(0.0205, e1 + 0.010 * l), Vector2(0.0208, e1 + 0.012 * l), Vector2(0.0208, b - 0.0090)])
	turn("metal", prof, a, 72)
	# magnification ring with a lever
	gear("metal", 0.0192, 0.0009, e1 - 0.0165 * maxf(l, 0.8), e1 - 0.0012, 40, a)
	box("metal", Vector3(0.0118, h + 0.0185, e1 - 0.0080), Vector3(0.0042, 0.0095, 0.0052), 0.0008, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	# rubber at the eyepiece
	turn("rubber", [Vector2(0.0206, b - 0.0092), Vector2(0.0216, b - 0.0084), Vector2(0.0216, b - 0.0068), Vector2(0.0210, b - 0.0062), Vector2(0.0210, b - 0.0054), Vector2(0.0216, b - 0.0048), Vector2(0.0216, b - 0.0032), Vector2(0.0210, b - 0.0026), Vector2(0.0210, b - 0.0018), Vector2(0.0214, b - 0.0012), Vector2(0.0214, b + 0.0012), Vector2(0.0205, b + 0.0020), Vector2(0.0184, b + 0.0020), Vector2(0.0177, b + 0.0010), Vector2(0.0170, b - 0.0080)], a, 72, false)
	disc("lens", 0.0214 * r, f + 0.0085, 0.0034, true, a)
	disc("lens2", 0.0172, b - 0.0066, 0.0020, false, a)
	# saddle with three knobs
	var sd := 0.0170
	prism("metal", rect(-0.0150, h - 0.0150, 0.0150, h + 0.0150, 0.0060, 5), -sd, sd, 0.0016)
	turn("metal", [Vector2(0.0132, -sd - 0.006), Vector2(0.0142, -sd - 0.0045), Vector2(0.0150, -sd + 0.001)], a)
	turn("metal", [Vector2(0.0150, sd - 0.001), Vector2(0.0142, sd + 0.0045), Vector2(0.0132, sd + 0.006)], a)
	var k := 0.0102 if l > 0.9 else 0.0092
	_cap(Vector3(0, h + 0.0148, 0), Vector3.UP, k, 0.0175 if l > 0.9 else 0.0125)
	_cap(Vector3(0.0148, h, 0), Vector3.RIGHT, k, 0.0150 if l > 0.9 else 0.0115)
	if l > 0.9: _cap(Vector3(-0.0148, h, 0), Vector3.LEFT, 0.0108, 0.0120)
	else: text("4x32", 0.0062, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.0151, h, 0)))
	# rings: a base clamped to the rail, a cap over the tube, four screws each
	for z: float in [-0.050 * l - 0.004, 0.0565 * l + 0.002]:
		var q := 0.0078
		turn("metal", [Vector2(0.0130, z - q), Vector2(0.0162, z - q), Vector2(0.0170, z - q + 0.0008), Vector2(0.0170, z + q - 0.0008), Vector2(0.0162, z + q), Vector2(0.0130, z + q)], a)
		prism("metal", PackedVector2Array([Vector2(-0.0120, 0.0040), Vector2(0.0120, 0.0040), Vector2(0.0110, h - 0.0130), Vector2(-0.0110, h - 0.0130)]), z - q, z + q, 0.001)
		for s: float in [-1.0, 1.0]:
			box("metal", Vector3(s * 0.0184, h + 0.0021, z), Vector3(0.0064, 0.0036, q * 2.0), 0.0007)
			box("metal", Vector3(s * 0.0184, h - 0.0021, z), Vector3(0.0064, 0.0036, q * 2.0), 0.0007)
			for d: float in [-0.0042, 0.0042]:
				screw(Vector3(s * 0.0190, h + 0.0040, z + d), Vector3.UP, 0.0021)
		_clamp(z, q * 2.0, 0.0048)
	# lettering on the left of the bell and numbers on the ring
	var tz := lerpf(f + 0.0109, z0, 0.55)
	text("TANGO", 0.0050 + 0.0030 * l * l, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-o - 0.0001, h + 0.0004, tz + 0.001)))
	text(name.get_slice(" ", 1), 0.0034, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.0209, h, (e1 + 0.012 * l + b - 0.009) * 0.5)))
	turn("paint", [Vector2(o + 0.00006, f + 0.0125), Vector2(o + 0.00006, f + 0.0132)], a, 72, false)

## Prism sight: short body, big glass, light-gathering strip on top.
func _acog() -> void:
	var a := Transform3D(Basis.IDENTITY, Vector3(0, h, 0))
	var body := func(w: float, up: float, dn: float, c: float, z: float) -> PackedVector3Array:
		var p := PackedVector2Array([Vector2(w - c, -dn), Vector2(w, -dn + c), Vector2(w, up - c), Vector2(w - c, up), Vector2(-w + c, up), Vector2(-w, up - c), Vector2(-w, -dn + c), Vector2(-w + c, -dn)])
		return lift(p, z)
	loft("metal", [body.call(0.0, 0.0, 0.0, 0.0, -0.0360), body.call(0.0172, 0.0172, 0.0172, 0.0068, -0.0360), body.call(0.0180, 0.0180, 0.0180, 0.0072, -0.0350), body.call(0.0180, 0.0180, 0.0180, 0.0072, -0.0230), body.call(0.0158, 0.0165, 0.0190, 0.0050, -0.0060), body.call(0.0150, 0.0165, 0.0195, 0.0045, 0.0060), body.call(0.0150, 0.0165, 0.0195, 0.0045, 0.0240), body.call(0.0165, 0.0165, 0.0170, 0.0060, 0.0390), body.call(0.0157, 0.0157, 0.0162, 0.0056, 0.0400), body.call(0.0, 0.0, 0.0, 0.0, 0.0400)], a, true)
	turn("metal", [Vector2(0.0170, -0.0560), Vector2(0.0182, -0.0688), Vector2(0.0188, -0.0695), Vector2(0.0203, -0.0695), Vector2(0.0210, -0.0688), Vector2(0.0210, -0.0610), Vector2(0.0203, -0.0602), Vector2(0.0203, -0.0590), Vector2(0.0210, -0.0582), Vector2(0.0210, -0.0440), Vector2(0.0198, -0.0400), Vector2(0.0180, -0.0350)], a, 72)
	turn("metal", [Vector2(0.0160, 0.0380), Vector2(0.0176, 0.0420), Vector2(0.0190, 0.0440), Vector2(0.0194, 0.0448), Vector2(0.0194, 0.0530)], a, 72)
	gear("metal", 0.0200, 0.0008, 0.0525, 0.0590, 44, a)
	turn("rubber", [Vector2(0.0192, 0.0586), Vector2(0.0204, 0.0594), Vector2(0.0204, 0.0660), Vector2(0.0196, 0.0668), Vector2(0.0178, 0.0668), Vector2(0.0172, 0.0660), Vector2(0.0166, 0.0580)], a, 72, false)
	disc("lens", 0.0174, -0.0600, 0.0028, true, a)
	disc("lens2", 0.0168, 0.0596, 0.0018, false, a)
	# the strip on top
	prism("metal", rect(-0.0068, h + 0.0150, 0.0068, h + 0.0198, 0.0014), -0.0330, -0.0040, 0.0008)
	prism("strip", rect(-0.0021, h + 0.0170, 0.0021, h + 0.0208, 0.0015, 4), -0.0310, -0.0065, 0.0006)
	for z: float in [-0.0318, -0.0055]:
		box("metal", Vector3(0, h + 0.0198, z), Vector3(0.0094, 0.0040, 0.0026), 0.0006)
	_cap(Vector3(0, h + 0.0158, 0.0130), Vector3.UP, 0.0078, 0.0098, false)
	_cap(Vector3(0.0146, h, 0.0130), Vector3.RIGHT, 0.0078, 0.0098, false)
	# foot
	prism("metal", PackedVector2Array([Vector2(-0.0118, 0.0030), Vector2(0.0118, 0.0030), Vector2(0.0098, h - 0.0160), Vector2(-0.0098, h - 0.0160)]), -0.0270, 0.0310, 0.0012)
	_clamp(-0.0170, 0.0150, 0.0044)
	_clamp(0.0210, 0.0150, 0.0044)
	for z: float in [-0.0020, 0.0310]:
		screw(Vector3(-0.0151, h + 0.0085, z * 0.6), Vector3.LEFT, 0.0019)
	text("TANGO", 0.0072, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.0152, h + 0.0014, 0.0150)))
	text("4x32", 0.0046, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.0152, h - 0.0062, 0.0150)))

# --- light, normals, saving --------------------------------------------------------

## `reach`: how far crevices darken, `grid`: how often the surface detail repeats per metre.
func _save(name: String, reach := 0.02, grid := 16.0) -> void:
	var all := PackedVector3Array()
	for s: String in t:
		if s not in ["pane", "paint", "bore"]: all.append_array(t[s][0])
	var tm := TriangleMesh.new()
	tm.create_from_faces(all)
	var dirs := PackedVector3Array()
	for i in 26:
		var y := 1.0 - 2.0 * (i + 0.5) / 26.0
		dirs.append(Vector3(cos(i * 2.39996) * sqrt(1.0 - y * y), y, sin(i * 2.39996) * sqrt(1.0 - y * y)))
	var im := ImporterMesh.new()
	var tris := 0
	for s: String in t:
		var pos: PackedVector3Array = t[s][0]
		var at := {}
		var fn := PackedVector3Array()
		for i in range(0, pos.size(), 3):
			var n := (pos[i + 2] - pos[i]).cross(pos[i + 1] - pos[i])
			fn.append(n)
			for k in 3:
				var key := Vector3i((pos[i + k] * 200000.0).round())
				if not at.has(key): at[key] = []
				at[key].append(i / 3)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seen := {}
		for i in pos.size():
			var key := Vector3i((pos[i] * 200000.0).round())
			var own := fn[i / 3].normalized()
			var n := Vector3.ZERO
			for f: int in at[key]:
				if own.dot(fn[f].normalized()) > 0.8: n += fn[f]
			n = n.normalized()
			var ak := [key, Vector3i((n * 20.0).round())]
			if not seen.has(ak):
				var open := 0.0
				var sum := 0.0
				for d in dirs:
					var c := d.dot(n)
					if c < 0.08: continue
					sum += c
					var hit := tm.intersect_ray(pos[i] + n * 0.006 * reach, d)
					open += c * (1.0 if hit.is_empty() else clampf((hit.position as Vector3).distance_to(pos[i]) / reach, 0.0, 1.0))
				seen[ak] = open / sum
			var uv := Vector2.ZERO
			if t[s][2].size() == pos.size(): uv = t[s][2][i]
			else:
				var q := own.abs()
				uv = (Vector2(pos[i].x, pos[i].z) if q.y > q.x and q.y > q.z else (Vector2(pos[i].z, pos[i].y) if q.x > q.z else Vector2(pos[i].x, pos[i].y))) * grid
			st.set_color(Color(seen[ak], t[s][1][i], 0.0))
			st.set_normal(n)
			st.set_uv(uv)
			st.add_vertex(pos[i])
		st.index()
		st.generate_tangents()
		tris += pos.size() / 3
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, s)
	im.generate_lods(60.0, 25.0, [])
	var am := im.get_mesh()
	ResourceSaver.save(am, "res://assets/guns/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("%s surfaces %s tris %d %s" % [name, t.keys(), tris, am.get_aabb()])
