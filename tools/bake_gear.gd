extends "res://tools/bake_optics.gd"
## Models the Desert Eagle, the combat knife, the armour plate, the medical pouch, the folding wall, the
## paralyze grenade and the empty cartridges, and saves them in assets/guns. Only needed when changing them:
## godot --headless --path . -s tools/bake_gear.gd
const SIDE := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))     # outline seen from the right: x = forward, y = up

func _run() -> void:
	var only := OS.get_cmdline_user_args()
	for q: Array in [["deagle_body", _eagle_frame], ["deagle_bolt", _eagle_slide], ["deagle_mag", _eagle_mag], ["knife_body", _knife],
			["gear_plate", _plate, 0.05, 6.0], ["gear_medkit", _medkit, 0.04, 8.0], ["gear_wall", _wall, 0.16, 1.6], ["gear_stun", _stun],
			["shell_rifle", _shell.bind(0.0056, 0.0390, 0.0036)], ["shell_pistol", _shell.bind(0.0058, 0.0200, 0.0056)], ["shell_shot", _shot_shell]]:
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return (q[0] as String).begins_with(o)): continue
		t = {}
		(q[1] as Callable).call()
		if q.size() > 2: _save(q[0], q[2], q[3])
		else: _save(q[0])

func side(s: String, p: PackedVector2Array, wide: float, bevel := 0.001, x := 0.0) -> void:
	prism(s, p, x - wide * 0.5, x + wide * 0.5, bevel, Transform3D(SIDE, Vector3.ZERO))

func pts(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: Array in a: p.append(Vector2(q[0], q[1]))
	return p

## Rounds the corners of an outline.
func soft(p: PackedVector2Array, r: float, n := 3) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in p.size():
		var a := p[i - 1]
		var b := p[i]
		var c := p[(i + 1) % p.size()]
		var k := minf(r, minf(a.distance_to(b), b.distance_to(c)) * 0.45)
		var u := b + (a - b).normalized() * k
		var v := b + (c - b).normalized() * k
		for j in n + 1:
			var f := float(j) / n
			o.append(u.lerp(b, f).lerp(b.lerp(v, f), f))
	return o

# --- Desert Eagle -----------------------------------------------------------------

const BORE := 0.0735

func _eagle_section(wide: float, y0: float, top: float) -> PackedVector2Array:
	return pts([[-wide + 0.0008, y0], [wide - 0.0008, y0], [wide, y0 + 0.0008], [wide, 0.0745], [0.0086, top - 0.0012], [0.0074, top], [-0.0074, top], [-0.0086, top - 0.0012], [-wide, 0.0745], [-wide, y0 + 0.0008]])

func _eagle_frame() -> void:
	# barrel with its rail, and the block with the gas cylinder below it
	prism("chrome", _eagle_section(0.0154, 0.0668, 0.0892), -0.176, -0.0425, 0.0012)
	prism("chrome", soft(pts([[-0.0150, 0.0405], [0.0150, 0.0405], [0.0154, 0.0445], [0.0154, 0.0666], [-0.0154, 0.0666], [-0.0154, 0.0445]]), 0.0022), -0.1755, -0.1085, 0.0012)
	prism("chrome", rect(-0.0060, 0.0888, 0.0060, 0.0905, 0.0004), -0.163, -0.050, 0.0004)
	for i in 10:
		prism("chrome", pts([[-0.0068, 0.0900], [0.0068, 0.0900], [0.0074, 0.0914], [0.0062, 0.0934], [-0.0062, 0.0934], [-0.0074, 0.0914]]), -0.1605 + i * 0.0112, -0.1605 + i * 0.0112 + 0.0068, 0.0005)
	# muzzle
	var m := Transform3D(Basis.IDENTITY, Vector3(0, BORE + 0.0015, -0.176))
	turn("steel", [Vector2(0.0064, 0.002), Vector2(0.0064, -0.0004), Vector2(0.0072, -0.0010), Vector2(0.0092, -0.0006), Vector2(0.0096, 0.0010)], m, 40)
	disc("bore", 0.0066, 0.0002, 0.0004, true, Transform3D(Basis.IDENTITY, m.origin + Vector3(0, 0, -0.0004)))
	turn("steel", [Vector2(0, -0.0008), Vector2(0.0042, -0.0008), Vector2(0.0048, -0.0002), Vector2(0.0048, 0.001)], Transform3D(Basis.IDENTITY, Vector3(0, 0.0530, -0.1755)), 28)
	# front sight
	side("steel", pts([[0.1560, 0.0890], [0.1745, 0.0890], [0.1735, 0.0916], [0.1610, 0.0990], [0.1596, 0.0990]]), 0.0034, 0.0004)
	side("paint", pts([[0.15925, 0.0950], [0.15955, 0.0950], [0.15955, 0.0978], [0.15925, 0.0978]]), 0.0018, 0.0)
	# frame
	side("chrome", soft(pts([[-0.0440, 0.0400], [-0.0300, 0.0350], [0.0300, 0.0350], [0.1060, 0.0385], [0.1070, 0.0400], [0.1070, 0.0560], [-0.0500, 0.0560], [-0.0585, 0.0525], [-0.0600, 0.0500]]), 0.003), 0.0282, 0.0014)
	# trigger guard, square at the front
	frame("chrome", soft(pts([[0.0200, 0.0050], [0.0240, 0.0020], [0.0700, 0.0030], [0.0790, 0.0110], [0.0800, 0.0400], [0.0220, 0.0400]]), 0.005), soft(pts([[0.0262, 0.0095], [0.0290, 0.0075], [0.0680, 0.0085], [0.0735, 0.0140], [0.0745, 0.0352], [0.0330, 0.0352]]), 0.005), -0.0062, 0.0062, 0.0012, Transform3D(SIDE, Vector3.ZERO))
	for i in 5:
		side("chrome", rect(0.0790, 0.0130 + i * 0.0040, 0.0807, 0.0152 + i * 0.0040, 0.0005), 0.0100, 0.0004)
	side("steel", soft(pts([[0.0455, 0.0110], [0.0490, 0.0100], [0.0480, 0.0190], [0.0500, 0.0290], [0.0540, 0.0360], [0.0440, 0.0360], [0.0425, 0.0260], [0.0430, 0.0180]]), 0.002), 0.0074, 0.0010)
	# grip: metal core, rubber around it
	var g := pts([[-0.0430, -0.0780], [0.0100, -0.0780], [0.0255, 0.0000], [0.0310, 0.0380], [-0.0500, 0.0440], [-0.0390, 0.0270], [-0.0295, 0.0040]])
	side("chrome", soft(g, 0.004), 0.0236, 0.0040)
	var r := pts([[-0.0455, -0.0755], [0.0120, -0.0755], [0.0275, 0.0000], [0.0300, 0.0300], [-0.0375, 0.0330], [-0.0405, 0.0230], [-0.0318, 0.0030]])
	for w: Array in [[0.0270, 0.0, 0.0030], [0.0318, 0.0032, 0.0040], [0.0344, 0.0085, 0.0030]]:
		side("rubber", soft(inset(r, w[1]), 0.006, 4), w[0], w[2])
	for sx: float in [-1.0, 1.0]:
		for row in 12:
			var y := -0.0640 + row * 0.0068
			var mid := 0.2 * y - 0.0055
			for col in 5:
				var f := mid - 0.0140 + col * 0.0070 + (0.0035 if row % 2 else 0.0)
				if absf(y + 0.018) < 0.0085 and absf(f - (0.2 * -0.018 - 0.0050)) < 0.0090: continue
				prism("rubber", pts([[-0.0026, 0], [0, -0.0026], [0.0026, 0], [0, 0.0026]]), -0.0006, 0.0008, 0.0007, Transform3D(Basis(Vector3(0, 0, -sx), Vector3(0, 1, 0), Vector3(sx, 0, 0)), Vector3(sx * 0.0172, y, -f)))
		var med := to(Vector3(sx * 0.0172, -0.018, 0.0086), Vector3(sx, 0, 0))
		turn("steel", [Vector2(0.0074, -0.001), Vector2(0.0074, 0.0008), Vector2(0.0066, 0.0014), Vector2(0.0058, 0.0014), Vector2(0.0054, 0.0009), Vector2(0, 0.0009)], med, 32)
		text("T", 0.0080, med * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0011)))
		screw(Vector3(sx * 0.0168, 0.0225, 0.0060), Vector3(sx, 0, 0), 0.0032)
		screw(Vector3(sx * 0.0141, 0.0475, -0.0660), Vector3(sx, 0, 0), 0.0030)
		turn("steel", [Vector2(0.0026, -0.001), Vector2(0.0026, 0.0006), Vector2(0.0020, 0.0010), Vector2(0, 0.0010)], to(Vector3(sx * 0.0141, 0.0420, 0.0240), Vector3(sx, 0, 0)), 20)
	# slide stop, take-down lever, magazine button
	side("steel", soft(pts([[-0.0120, 0.0455], [0.0300, 0.0470], [0.0330, 0.0500], [0.0300, 0.0535], [-0.0080, 0.0530], [-0.0150, 0.0500]]), 0.002), 0.0022, 0.0006, -0.0150)
	for i in 4: side("steel", rect(-0.0110 + i * 0.0030, 0.0462, -0.0094 + i * 0.0030, 0.0525, 0.0004), 0.0030, 0.0004, -0.0154)
	side("steel", soft(pts([[0.0820, 0.0440], [0.0980, 0.0450], [0.0990, 0.0500], [0.0820, 0.0520]]), 0.002), 0.0020, 0.0006, -0.0148)
	turn("steel", [Vector2(0.0040, -0.001), Vector2(0.0040, 0.0016), Vector2(0.0034, 0.0022), Vector2(0, 0.0022)], to(Vector3(-0.0140, 0.0270, -0.0180), Vector3.LEFT), 24)
	# hammer
	side("steel", soft(pts([[-0.0600, 0.0540], [-0.0520, 0.0540], [-0.0535, 0.0690], [-0.0560, 0.0760], [-0.0665, 0.0800], [-0.0680, 0.0745], [-0.0610, 0.0700]]), 0.0018), 0.0076, 0.0010)
	for i in 4: side("steel", rect(-0.0672 + i * 0.0022, 0.0776 + i * 0.0006, -0.0660 + i * 0.0022, 0.0800 + i * 0.0006, 0.0003), 0.0080, 0.0003)
	# lettering
	var left := Basis(Vector3.UP, -PI / 2)
	text("DESERT EAGLE", 0.0086, Transform3D(left, Vector3(-0.01545, 0.0575, -0.1420)))
	text(".50 AE   TANGO ARMS", 0.0046, Transform3D(left, Vector3(-0.01545, 0.0492, -0.1420)))
	text(".50", 0.0110, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.01545, 0.0540, -0.1420)))

func _eagle_slide() -> void:
	var sec := _eagle_section(0.0162, 0.0572, 0.0900)
	prism("chrome", sec, -0.0415, 0.0530, 0.0014)
	# arms along the barrel
	prism("chrome", rect(-0.0162, 0.0572, 0.0162, 0.0662, 0.0010), -0.1078, -0.0405, 0.0010)
	# finger grooves at the back
	for i in 8:
		var z := 0.0215 + i * 0.0036
		prism("chrome", pts([[-0.0168, 0.0600], [0.0168, 0.0600], [0.0168, 0.0748], [0.0106, 0.0870], [-0.0106, 0.0870], [-0.0168, 0.0748]]), z, z + 0.0019, 0.0005)
	# open side: dark window with the chamber and the extractor
	prism("bore", pts([[0.0050, 0.0668], [0.01635, 0.0668], [0.01635, 0.0746], [0.00885, 0.0890], [0.0050, 0.0890]]), -0.0300, 0.0060, 0.0)
	prism("steel", pts([[0.0052, 0.0680], [0.01655, 0.0680], [0.01655, 0.0745], [0.00935, 0.0885], [0.0052, 0.0885]]), -0.0302, -0.0110, 0.0006)
	side("steel", rect(-0.0180, 0.0700, -0.0060, 0.0735, 0.0008), 0.0010, 0.0004, 0.0164)
	# rear sight
	side("steel", pts([[-0.0480, 0.0890], [-0.0260, 0.0890], [-0.0300, 0.0940], [-0.0330, 0.0950], [-0.0440, 0.0950]]), 0.0200, 0.0006)
	for sx: float in [-1.0, 1.0]:
		side("steel", rect(-0.0440, 0.0945, -0.0350, 0.0984, 0.0005), 0.0072, 0.0004, sx * 0.0062)
		turn("paint", [Vector2(0.0010, 0), Vector2(0, 0)], Transform3D(Basis.IDENTITY, Vector3(sx * 0.0060, 0.0964, 0.04412)), 14, false)
		# safety lever on both sides
		var x := to(Vector3(sx * 0.0160, 0.0650, 0.0400), Vector3(sx, 0, 0))
		turn("steel", [Vector2(0.0056, -0.001), Vector2(0.0056, 0.0018), Vector2(0.0048, 0.0026), Vector2(0, 0.0026)], x, 28)
		side("steel", soft(pts([[-0.0420, 0.0620], [-0.0230, 0.0660], [-0.0200, 0.0690], [-0.0230, 0.0710], [-0.0420, 0.0690]]), 0.0018), 0.0034, 0.0008, sx * 0.0176)
		screw(Vector3(sx * 0.0162, 0.0612, -0.0720), Vector3(sx, 0, 0), 0.0024)
	text("TANGO ARMS INC.", 0.0040, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.01625, 0.0705, -0.0080)))

func _eagle_mag() -> void:
	side("steel", pts([[-0.0400, -0.0800], [0.0060, -0.0800], [0.0265, 0.0240], [0.0225, 0.0330], [-0.0195, 0.0330]]), 0.0200, 0.0016)
	side("steel", soft(pts([[-0.0480, -0.0860], [0.0120, -0.0860], [0.0140, -0.0800], [0.0110, -0.0772], [-0.0460, -0.0772]]), 0.002), 0.0300, 0.0016)
	for i in 6:
		turn("bore", [Vector2(0.0013, 0), Vector2(0, 0)], to(Vector3(0.01012, -0.066 + i * 0.013, 0.0120 - i * 0.0026), Vector3.RIGHT), 12, false)
	var b := Transform3D(Basis.IDENTITY, Vector3(0, 0.0370, 0.0110))
	turn("brass", [Vector2(0, 0.0065), Vector2(0.0066, 0.0065), Vector2(0.0070, 0.0058), Vector2(0.0068, -0.0200)], b, 28)
	turn("copper", [Vector2(0.0066, -0.0200), Vector2(0.0062, -0.0270), Vector2(0.0046, -0.0330), Vector2(0.0030, -0.0340), Vector2(0, -0.0328)].map(func(q: Vector2) -> Vector2: return q), b * Transform3D(Basis(Vector3.BACK, 0.0), Vector3.ZERO), 28)

# --- knife -------------------------------------------------------------------------

func _oval(a: float, b: float, z: float, y := 0.0, n := 40) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in n:
		var q := Vector2.from_angle(TAU * i / n)
		# flat-sided oval, like a real handle
		var k := pow(pow(absf(q.x), 2.6) + pow(absf(q.y), 2.6), -1.0 / 2.6)
		p.append(Vector3(q.x * a * k, y + q.y * b * k, z))
	return p

func _knife() -> void:
	# blade: hollow-ground, clip point. Each section: spine, shoulder, edge
	var rings := []
	var n := 34
	for i in n + 1:
		var u := i / float(n)
		var z := lerpf(-0.0480, -0.2280, u)
		var top := 0.0150
		if u > 0.62: top = lerpf(0.0150, -0.0010, pow((u - 0.62) / 0.38, 1.25))
		var low := -0.0165 if u > 0.045 else -0.0110
		if u > 0.70: low = lerpf(-0.0165, -0.0022, pow((u - 0.70) / 0.30, 2.1))
		var th := 0.0024 * (1.0 if u < 0.62 else lerpf(1.0, 0.10, (u - 0.62) / 0.38))
		var mid := lerpf(low, top, 0.50)
		if u > 0.985: th *= 0.3
		rings.append(PackedVector3Array([Vector3(-th * 0.75, top, z), Vector3(-th, top - minf(0.0012, (top - low) * 0.2), z), Vector3(-th, mid, z), Vector3(-0.00025, low + 0.0010, z), Vector3(0.0, low, z), Vector3(0.00025, low + 0.0010, z), Vector3(th, mid, z), Vector3(th, top - minf(0.0012, (top - low) * 0.2), z), Vector3(th * 0.75, top, z)]))
	rings.reverse()
	loft("blade", rings, Transform3D.IDENTITY, false, false)
	# groove along the flat, saw teeth on the back
	for sx: float in [-1.0, 1.0]:
		prism("fuller", soft(rect(-0.1350, 0.0040, -0.0600, 0.0090, 0.0020, 3), 0.001), -0.00006, 0.00006, 0.0, Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)) * Basis(Vector3.BACK, 0.0), Vector3(sx * 0.00244, 0, -0.1950)))
	for i in 11:
		side("blade", pts([[0.0660 + i * 0.0050, 0.0140], [0.0702 + i * 0.0050, 0.0140], [0.0690 + i * 0.0050, 0.0172], [0.0672 + i * 0.0050, 0.0172]]), 0.0030, 0.0003)
	text("TANGO", 0.0062, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.00250, -0.0010 + 0.0030, -0.0720)))
	# guard
	loft("steel", [_oval(0.0, 0.0, -0.0500, 0.0010), _oval(0.0088, 0.0290, -0.0500, 0.0010), _oval(0.0094, 0.0297, -0.0492, 0.0010), _oval(0.0094, 0.0297, -0.0448, 0.0010), _oval(0.0088, 0.0290, -0.0440, 0.0010), _oval(0.0, 0.0, -0.0440, 0.0010)])
	# handle with rings pressed into the rubber
	var h_rings := []
	for i in 61:
		var u := i / 60.0
		var z := lerpf(-0.0442, 0.0640, u)
		var fat := 1.0 + 0.10 * sin(u * PI) - 0.07 * exp(-pow((u - 0.10) / 0.08, 2.0))
		var cut := 0.0011 if i % 6 in [2, 3] and i > 5 and i < 56 else 0.0
		h_rings.append(_oval(0.0118 * fat - cut, 0.0158 * fat - cut, z))
	loft("rubber", h_rings, Transform3D.IDENTITY, false, false)
	loft("steel", [_oval(0.0120, 0.0160, 0.0632), _oval(0.0132, 0.0172, 0.0640), _oval(0.0132, 0.0172, 0.0742), _oval(0.0116, 0.0156, 0.0768), _oval(0.0, 0.0, 0.0768)])
	turn("bore", [Vector2(0.0034, 0), Vector2(0, 0)], to(Vector3(0.0133, 0, 0.0690), Vector3.RIGHT), 20, false)
	turn("bore", [Vector2(0.0034, 0), Vector2(0, 0)], to(Vector3(-0.0133, 0, 0.0690), Vector3.LEFT), 20, false)

# --- equipment ------------------------------------------------------------------------

## Ceramic armour plate in its cover, slightly curved.
func _plate() -> void:
	var o := soft(pts([[-0.122, -0.150], [0.122, -0.150], [0.127, -0.144], [0.127, 0.078], [0.076, 0.152], [-0.076, 0.152], [-0.127, 0.078], [-0.127, -0.144]]), 0.012, 5)
	var bend := func(p: PackedVector2Array, z: float) -> PackedVector3Array:
		var r := PackedVector3Array()
		for q in p: r.append(Vector3(q.x, q.y, z - q.x * q.x * 1.3 - q.y * q.y * 0.25))
		return r
	var shells := []
	for k: Array in [[0.0, -0.013], [0.0022, -0.0148]]: shells.append(k)
	var rings := []
	for d: float in [0.100, 0.080, 0.060, 0.040, 0.020, 0.004]: rings.append(bend.call(inset(o, d) if d < 0.09 else _shrink(o, 0.02), -0.012))
	rings.append(bend.call(o, -0.009))
	rings.append(bend.call(o, 0.009))
	rings.append(bend.call(inset(o, 0.004), 0.012))
	for d: float in [0.020, 0.040, 0.060, 0.080]: rings.append(bend.call(inset(o, d), 0.012))
	rings.append(bend.call(_shrink(o, 0.02), 0.012))
	loft("fabric", rings, Transform3D.IDENTITY, false, false)
	# stitching, straps and the label
	for y: float in [0.052, 0.014, -0.024]:
		for x in 9: box("web", Vector3(-0.092 + x * 0.023, y, 0.0135 - pow(-0.092 + x * 0.023, 2.0) * 1.3 - y * y * 0.25), Vector3(0.0218, 0.0200, 0.0030), 0.0008, Transform3D.IDENTITY)
	text("TANGO", 0.030, Transform3D(Basis.IDENTITY, Vector3(0, -0.068, 0.0112)))
	text("LEVEL IV   MULTI-HIT", 0.0135, Transform3D(Basis.IDENTITY, Vector3(0, -0.092, 0.0106)))
	text("STRIKE FACE", 0.0135, Transform3D(Basis.IDENTITY, Vector3(0, 0.100, 0.0098)))

func _shrink(p: PackedVector2Array, k: float) -> PackedVector2Array:
	var r := PackedVector2Array()
	for q in p: r.append(q * k)
	return r

## Field medical pouch.
func _medkit() -> void:
	prism("fabric", rect(-0.082, -0.056, 0.082, 0.052, 0.016, 5), -0.030, 0.026, 0.009)
	prism("fabric", rect(-0.066, -0.048, 0.066, 0.012, 0.010, 5), 0.018, 0.037, 0.006)
	prism("fabric", rect(-0.084, 0.004, 0.084, 0.057, 0.012, 5), -0.022, 0.0305, 0.007)
	# zip and piping
	for z: float in [-0.012, 0.010]: frame("web", rect(-0.0845, -0.0585, 0.0845, 0.0545, 0.017, 5), rect(-0.079, -0.053, 0.079, 0.049, 0.014, 5), z - 0.0018, z + 0.0018, 0.0008)
	# straps with buckles
	for x: float in [-0.054, 0.054]:
		prism("web", rect(x - 0.011, -0.0585, x + 0.011, 0.0605, 0.001), 0.0340, 0.0395, 0.0008)
		box("web", Vector3(x, 0.0600, 0.002), Vector3(0.022, 0.003, 0.068), 0.0008)
		prism("rubber", rect(x - 0.0145, -0.022, x + 0.0145, 0.010, 0.003, 3), 0.0385, 0.0455, 0.0014)
		prism("bore", rect(x - 0.0085, -0.012, x + 0.0085, 0.000, 0.001), 0.0452, 0.0457, 0.0)
	# carrying handle
	for i in 12:
		var a0 := PI * i / 12.0
		var a1 := PI * (i + 1) / 12.0
		var p0 := Vector3(cos(a0) * 0.034, 0.056 + sin(a0) * 0.020, 0.0)
		var p1 := Vector3(cos(a1) * 0.034, 0.056 + sin(a1) * 0.020, 0.0)
		box("web", Vector3.ZERO, Vector3(0.0040, p0.distance_to(p1) * 1.12, 0.018), 0.0008, Transform3D(Basis(Vector3.BACK, atan2(p1.y - p0.y, p1.x - p0.x) - PI / 2), (p0 + p1) * 0.5))
	# patch with a cross
	turn("patch", [Vector2(0.0, 0.0012), Vector2(0.0255, 0.0012), Vector2(0.0265, 0.0004), Vector2(0.0265, -0.002)].map(func(q: Vector2) -> Vector2: return Vector2(q.x, -q.y)), Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.018, 0.0375)), 48)
	for q: Vector2 in [Vector2(0.034, 0.0115), Vector2(0.0115, 0.034)]: box("paint", Vector3(0, -0.018, 0.0390), Vector3(q.x, q.y, 0.0010), 0.0002)
	text("MED", 0.013, Transform3D(Basis.IDENTITY, Vector3(0, 0.0340, 0.0308)))

## Paralyze grenade: a dark core with glowing rings between two six-sided steel caps, a lever and a pin.
func _stun() -> void:
	var up := to(Vector3.ZERO, Vector3.UP)
	turn("rubber", [Vector2(0.0, -0.046), Vector2(0.0200, -0.046), Vector2(0.0200, 0.040), Vector2(0.0, 0.040)], up, 40, false)
	for z: float in [-0.0265, -0.0030, 0.0205]:
		turn("volt", [Vector2(0.0200, z - 0.0058), Vector2(0.0221, z - 0.0044), Vector2(0.0221, z + 0.0044), Vector2(0.0200, z + 0.0058)], up, 40, false)
	for z: float in [-0.0148, 0.0088]:
		turn("steel", [Vector2(0.0200, z - 0.0052), Vector2(0.0243, z - 0.0040), Vector2(0.0243, z + 0.0040), Vector2(0.0200, z + 0.0052)], up, 40)
	var hex := func(rr: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in 6: p.append(Vector2.from_angle(TAU * i / 6.0) * rr)
		return soft(p, 0.005, 3)
	prism("metal", hex.call(0.0298), -0.0580, -0.0425, 0.0022, up)
	prism("metal", hex.call(0.0298), 0.0365, 0.0500, 0.0022, up)
	for i in 6:      # the cage
		var a := TAU * (i + 0.5) / 6.0
		box("metal", Vector3(0.0248, 0, -0.003), Vector3(0.0034, 0.0062, 0.082), 0.0008, up * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO))
		screw(up * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO) * Vector3(0.0256, 0, 0.0432), (up.basis * Vector3(cos(a), sin(a), 0)).normalized(), 0.0024)
	# fuse
	turn("steel", [Vector2(0.0118, 0.049), Vector2(0.0118, 0.0545), Vector2(0.0105, 0.0560), Vector2(0.0090, 0.0560), Vector2(0.0090, 0.0665), Vector2(0.0080, 0.0680), Vector2(0.0, 0.0680)], up, 36)
	# lever, folded down over the side
	box("metal", Vector3(0.0080, 0.0700, 0.0), Vector3(0.0360, 0.0024, 0.0125), 0.0008)
	box("metal", Vector3(0.0000, 0.0, 0.0), Vector3(0.0024, 0.0220, 0.0125), 0.0008, Transform3D(Basis(Vector3.BACK, 0.42), Vector3(0.0300, 0.0612, 0.0)))
	box("metal", Vector3(0.0342, 0.0180, 0.0), Vector3(0.0024, 0.0680, 0.0125), 0.0008)
	box("paint", Vector3(0.0355, 0.0080, 0.0), Vector3(0.0004, 0.0300, 0.0050), 0.0)
	# pin and ring
	turn("steel", [Vector2(0.0, -0.016), Vector2(0.0014, -0.016), Vector2(0.0014, 0.016), Vector2(0.0, 0.016)], Transform3D(Basis.IDENTITY, Vector3(0, 0.0620, 0.0)), 14)
	var ringxf := Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 0.0500, 0.0185))
	for i in 22:
		var a := TAU * i / 22.0
		box("steel", Vector3(0.0125, 0, 0), Vector3(0.0018, 0.0040, 0.0018), 0.0004, ringxf * Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO))
	text("6 SEC", 0.0085, Transform3D(Basis.IDENTITY, Vector3(0, -0.0500, 0.0262)))

## Folding steel wall that a fighter can carry: three plates, a window of armoured glass, props at the back.
func _wall() -> void:
	var x0 := 0.42
	for i: int in [-1, 0, 1]:
		var a := Transform3D(Basis(Vector3.UP, i * -0.16), Vector3(i * 0.835, 0, absf(i) * 0.065))
		var w := x0
		if i == 0:
			prism("armor", rect(-w, 0.03, w, 1.02, 0.02), -0.022, 0.022, 0.006, a)
			prism("armor", rect(-w, 1.30, w, 1.62, 0.02), -0.022, 0.022, 0.006, a)
			for s: float in [-1.0, 1.0]: prism("armor", rect(minf(s * w, s * (w - 0.10)), 1.00, maxf(s * w, s * (w - 0.10)), 1.32, 0.004), -0.022, 0.022, 0.006, a)
			frame("metal", rect(-0.345, 0.99, 0.345, 1.33, 0.02), rect(-0.300, 1.035, 0.300, 1.285, 0.015), -0.040, 0.040, 0.005, a)
			box("glass", Vector3(0, 1.16, 0), Vector3(0.62, 0.27, 0.030), 0.002, a)
		else:
			prism("armor", PackedVector2Array([Vector2(-w, 0.05), Vector2(-w + 0.02, 0.03), Vector2(w - 0.02, 0.03), Vector2(w, 0.05), Vector2(w, 1.44 if i > 0 else 1.60), Vector2(w - 0.16 if i > 0 else w - 0.02, 1.62), Vector2(-w + 0.02 if i > 0 else -w + 0.16, 1.62), Vector2(-w, 1.60 if i > 0 else 1.44)]), -0.022, 0.022, 0.006, a)
		# ribs, kick plate, bolts
		var top := 0.95 if i == 0 else 1.50
		for s: float in [-0.24, 0.0, 0.24]:
			prism("armor", rect(s - 0.028, 0.16, s + 0.028, top, 0.008), -0.040, -0.018, 0.008, a)
		prism("metal", rect(-w + 0.01, 0.03, w - 0.01, 0.13, 0.008), -0.034, 0.034, 0.005, a)
		for yy: float in [0.08, 0.36, 0.64, 0.92, 1.45]:
			if i == 0 and yy > 1.0: yy = 1.50
			for s: float in [-0.38, 0.38]:
				if absf(s) > 0.3 and yy > 1.44 and i != 0 and signf(s) == float(i): continue
				turn("steel", [Vector2(0.0, 0.014), Vector2(0.010, 0.014), Vector2(0.016, 0.009), Vector2(0.018, 0.0), Vector2(0.018, -0.004)].map(func(q: Vector2) -> Vector2: return Vector2(q.x, -q.y)), a * Transform3D(Basis.IDENTITY, Vector3(s, yy, -0.022 if yy > 0.13 else -0.034)), 14)
		# stripes at the bottom of the middle plate, name on the right one
		if i == 0:
			for k in 6: prism("paint", pts([[-0.36 + k * 0.125, 0.135], [-0.30 + k * 0.125, 0.135], [-0.27 + k * 0.125, 0.165], [-0.33 + k * 0.125, 0.165]]), 0.0225, 0.0230, 0.0, a)
		var back := a * Transform3D(Basis.IDENTITY, Vector3(0, 0.72 if i == 0 else 0.98, 0.0235))
		text(["COVER 01", "TANGO", "MK II"][i + 1], 0.105 if i == 0 else 0.075, back)
		# props that hold it up
		var leg := a * Transform3D(Basis(Vector3.RIGHT, -0.52), Vector3(0, 0.50, 0.16))
		box("metal", Vector3(0, 0, 0), Vector3(0.040, 1.02, 0.026), 0.005, leg)
		prism("metal", rect(-0.10, 0.0, 0.10, 0.022, 0.006), 0.32, 0.50, 0.005, a)
	# hinges
	for s: float in [-1.0, 1.0]:
		for yy: float in [0.26, 0.80, 1.36]:
			turn("steel", [Vector2(0, -0.09), Vector2(0.018, -0.09), Vector2(0.022, -0.085), Vector2(0.022, -0.032), Vector2(0.019, -0.030), Vector2(0.019, -0.027), Vector2(0.022, -0.025), Vector2(0.022, 0.025), Vector2(0.019, 0.027), Vector2(0.019, 0.030), Vector2(0.022, 0.032), Vector2(0.022, 0.085), Vector2(0.018, 0.09), Vector2(0, 0.09)], to(Vector3(s * 0.419, yy, 0.004), Vector3.UP), 16)

# --- cartridges --------------------------------------------------------------------------

func _shell(r: float, l: float, neck: float) -> void:
	var p := [Vector2(0, l * 0.5), Vector2(r - 0.0004, l * 0.5), Vector2(r, l * 0.5 - 0.0004), Vector2(r, l * 0.5 - 0.0012), Vector2(r * 0.86, l * 0.5 - 0.0018), Vector2(r * 0.86, l * 0.5 - 0.0026), Vector2(r, l * 0.5 - 0.0034)]
	if neck < r * 0.9: p.append_array([Vector2(r * 0.96, -l * 0.22), Vector2(neck, -l * 0.34)])
	p.append_array([Vector2(neck, -l * 0.5), Vector2(neck * 0.88, -l * 0.5), Vector2(neck * 0.86, -l * 0.3)])
	p.reverse()
	turn("brass", p, Transform3D.IDENTITY, 14, false)

func _shot_shell() -> void:
	turn("shellred", [Vector2(0.0078, -0.030), Vector2(0.0088, -0.031), Vector2(0.0098, -0.030), Vector2(0.0100, 0.014)], Transform3D.IDENTITY, 18, false)
	turn("brass", [Vector2(0.0103, 0.013), Vector2(0.0103, 0.0285), Vector2(0.0112, 0.0290), Vector2(0.0112, 0.0305), Vector2(0.0, 0.0305)], Transform3D.IDENTITY, 18, false)
