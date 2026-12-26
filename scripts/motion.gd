class_name Motion extends RefCounted
## How weapons move in the hands: reloading and blade attacks. The view from your own eyes and the soldier
## everybody else sees both take their movement from here.

const POCKET := Vector3(-0.14, -0.46, 0.04)

static func bump(u: float, at: float, wide: float) -> float:
	var x := (u - at) / wide
	return maxf(0.0, 1.0 - x * x) if absf(x) < 1.0 else 0.0

static func span(u: float, a: float, b: float) -> float:
	return smoothstep(a, b, u)

## Reload at u (0..1), in the gun's own space:
## pos/rot: movement of the gun, mag: offset of the magazine, seen: is it in view, bolt: 0..1 pulled back,
## hand: where the free hand is, pull: 0 = open hand on its way, 1 = closed around something, shell: carries a cartridge
static func refill(id: String, w: Dictionary, u: float) -> Dictionary:
	var lift := span(u, 0.0, 0.14) * (1.0 - span(u, 0.86, 1.0))
	var r := {pos = Vector3(-0.02, 0.035, 0.03) * lift, rot = Vector3(0.24, 0.10, -0.38) * lift, mag = Vector3.ZERO, seen = true, bolt = 0.0, hand = w.left, pull = 1.0, shell = false, reach = 0.0}
	var home: Vector3 = w.left
	if id == "shotgun":
		# cartridge after cartridge into the port below, then one pump
		var port := Vector3(0, -0.02, -0.17)
		r.rot = Vector3(0.18, 0.16, -0.62) * lift
		if u < 0.80:
			var k := fposmod((u - 0.10) / 0.175, 1.0) if u > 0.10 else 0.0
			var arrive := span(k, 0.1, 0.55)
			r.hand = POCKET.lerp(port, arrive * (1.0 - span(k, 0.8, 1.0))) if u > 0.10 else home.lerp(POCKET, span(u, 0.0, 0.10))
			r.shell = u > 0.10 and k > 0.06 and k < 0.74
			r.pos += Vector3(0, 0.012, 0) * bump(k, 0.62, 0.16)
			r.rot.x += 0.03 * bump(k, 0.62, 0.16)
		else:
			r.hand = POCKET.lerp(home, span(u, 0.80, 0.86))
			r.mag = Vector3(0, 0, 0.09 * bump(u, 0.92, 0.06))
			r.hand += r.mag * span(u, 0.85, 0.87)
			r.pos.z += 0.02 * bump(u, 0.92, 0.06)
		return r
	if id == "rpg7":
		r.rot = Vector3(-0.34, 0.30, -0.2) * lift
		r.pos = Vector3(0.0, -0.03, 0.05) * lift
		var come := span(u, 0.3, 0.62)
		r.seen = u > 0.26
		r.mag = Vector3(-0.06, -0.24, -0.46).lerp(Vector3(0, 0, -0.16), come).lerp(Vector3.ZERO, span(u, 0.64, 0.78))
		var at: Vector3 = w.mag_hold + r.mag
		r.hand = home.lerp(POCKET, span(u, 0.02, 0.2)).lerp(at, span(u, 0.24, 0.32)).lerp(home, span(u, 0.84, 0.97))
		r.pos.z += 0.015 * bump(u, 0.79, 0.05)
		return r
	var pistol: bool = id in ["m1911", "deagle"]
	if pistol:
		r.rot = Vector3(0.30, 0.12, -0.42) * lift
		r.pos = Vector3(-0.03, 0.05, 0.05) * lift
	# the old magazine falls out, the new one is pushed in from below
	var fall := span(u, 0.12, 0.27)
	var up := span(u, 0.36, 0.56)
	var down := Vector3(-0.03, -0.42, 0.05)
	if pistol: down = Vector3(0.0, -0.4, 0.09)
	r.mag = down * (fall if u < 0.33 else 1.0 - up)
	r.seen = u < 0.27 or u > 0.35
	var on_mag: Vector3 = w.mag_hold + r.mag
	r.hand = home.lerp(w.mag_hold, span(u, 0.02, 0.12)).lerp(on_mag, span(u, 0.11, 0.13))
	r.pull = 1.0 - bump(u, 0.31, 0.06)
	var knock := bump(u, 0.575, 0.045)
	r.pos.y += 0.022 * knock
	r.rot.x += 0.05 * knock
	# then the bolt
	var rack: Vector3 = w.get("rack", Vector3(0, 0.1, 0.0))
	var back: float = w.get("travel", 0.05)
	var pulled := span(u, 0.70, 0.77) * (1.0 - span(u, 0.785, 0.81))
	if pistol: pulled = maxf(pulled, 1.0 - span(u, 0.785, 0.81)) if w.get("dry", false) else pulled
	r.bolt = pulled
	if id == "m700":          # the right hand works the bolt, the left one is already back
		r.reach = span(u, 0.59, 0.67) * (1.0 - span(u, 0.83, 0.92))
		r.hand = (r.hand as Vector3).lerp(home, span(u, 0.58, 0.67))
		r.pos.z += 0.012 * pulled - 0.015 * bump(u, 0.815, 0.03)
		return r
	var tug := Vector3(0, 0, back * span(u, 0.70, 0.77) * (1.0 - span(u, 0.79, 0.84) * 0.4))
	if id == "m4a1":          # no handle to pull: a slap with the flat hand lets the bolt fly forward
		tug = Vector3(-0.050, -0.012, 0.015) * (1.0 - span(u, 0.71, 0.765)) + Vector3(-0.030, -0.01, 0.0) * span(u, 0.785, 0.83)
		pulled = 1.0 - span(u, 0.765, 0.78) if w.get("dry", false) else 0.0
		r.bolt = pulled
		r.pos.x += 0.012 * bump(u, 0.79, 0.04)
		r.rot += Vector3(0.0, -0.05, -0.06) * bump(u, 0.79, 0.04)
	r.hand = (r.hand as Vector3).lerp(rack + tug, span(u, 0.60, 0.69)).lerp(home, span(u, 0.83, 0.95))
	r.pos.z += 0.014 * pulled - 0.02 * bump(u, 0.815, 0.03)
	var over := span(u, 0.58, 0.68) * (1.0 - span(u, 0.84, 0.95))
	r.rot.z += 0.14 * over
	if pistol or id == "mac10": r.pos.y -= 0.07 * over          # the arm that reaches over it must not hide what you look at
	return r

# --- blades -------------------------------------------------------------------------
## One key: [seconds, grip, where the point looks, where the edge looks], seen from the eye (-Z forward, +X right).

static func _keys(w: Dictionary, heavy: bool, side: float) -> Array:
	var hit: float = w.hwait if heavy else w.wait
	var all: float = 60.0 / float(w.hrpm if heavy else w.rpm)
	if w.id == "katana":
		var rest := [Vector3(0.13, -0.15, -0.50), Vector3(-0.38, 0.78, -0.50), Vector3(-0.2, -0.5, -0.85)]
		if heavy:       # drawn back over the shoulder, then one long cut across the body
			return [[0.0] + rest,
				[hit * 0.62, Vector3(0.22, -0.01, -0.45), Vector3(0.28, 0.93, 0.22), Vector3(-0.1, 0.25, -0.95)],
				[hit * 0.86, Vector3(0.24, 0.02, -0.43), Vector3(0.38, 0.86, 0.34), Vector3(-0.1, 0.35, -0.93)],
				[hit, Vector3(0.06, -0.09, -0.57), Vector3(-0.12, 0.45, -0.88), Vector3(-0.35, -0.85, -0.4)],
				[hit + 0.07, Vector3(-0.08, -0.22, -0.52), Vector3(-0.64, -0.18, -0.75), Vector3(0.18, -0.98, 0.08)],
				[hit + 0.30, Vector3(-0.10, -0.235, -0.50), Vector3(-0.70, -0.22, -0.67), Vector3(0.21, -0.97, 0.10)],
				[all] + rest]
		if side > 0.0:
			return [[0.0] + rest,
				[hit * 0.55, Vector3(0.26, -0.08, -0.46), Vector3(0.70, 0.70, -0.15), Vector3(-0.6, 0.5, -0.6)],
				[hit, Vector3(0.08, -0.14, -0.56), Vector3(-0.10, 0.55, -0.83), Vector3(-0.95, -0.2, -0.02)],
				[hit + 0.09, Vector3(-0.13, -0.18, -0.52), Vector3(-0.88, 0.10, -0.46), Vector3(-0.35, -0.6, 0.5)],
				[hit + 0.18, Vector3(-0.14, -0.19, -0.50), Vector3(-0.92, 0.05, -0.38), Vector3(-0.3, -0.6, 0.55)],
				[all] + rest]
		return [[0.0] + rest,
			[hit * 0.55, Vector3(-0.12, -0.08, -0.48), Vector3(-0.80, 0.58, -0.18), Vector3(0.5, 0.5, -0.7)],
			[hit, Vector3(0.05, -0.14, -0.56), Vector3(0.05, 0.55, -0.83), Vector3(0.95, -0.25, 0.0)],
			[hit + 0.09, Vector3(0.23, -0.17, -0.50), Vector3(0.86, 0.12, -0.50), Vector3(0.4, -0.6, 0.5)],
			[hit + 0.18, Vector3(0.24, -0.18, -0.48), Vector3(0.90, 0.06, -0.43), Vector3(0.35, -0.6, 0.55)],
			[all] + rest]
	var stay := [Vector3(0.17, -0.17, -0.45), Vector3(-0.42, 0.45, -0.78), Vector3(-0.3, -0.85, -0.3)]
	if heavy:
		return [[0.0] + stay,
			[hit * 0.7, Vector3(0.24, -0.13, -0.33), Vector3(-0.25, 0.25, -0.93), Vector3(-0.8, -0.6, 0.0)],
			[hit, Vector3(0.05, -0.12, -0.64), Vector3(-0.22, 0.32, -0.92), Vector3(-0.8, -0.6, 0.0)],
			[hit + 0.10, Vector3(0.05, -0.13, -0.62), Vector3(-0.25, 0.28, -0.92), Vector3(-0.6, -0.8, 0.0)],
			[all] + stay]
	if side > 0.0:
		return [[0.0] + stay,
			[hit * 0.55, Vector3(0.28, -0.08, -0.43), Vector3(0.35, 0.65, -0.67), Vector3(-0.8, 0.1, -0.5)],
			[hit, Vector3(0.07, -0.13, -0.55), Vector3(-0.35, 0.40, -0.85), Vector3(-0.95, -0.2, 0.2)],
			[hit + 0.08, Vector3(-0.13, -0.17, -0.47), Vector3(-0.90, 0.15, -0.42), Vector3(0.2, -0.7, -0.7)],
			[all] + stay]
	return [[0.0] + stay,
		[hit * 0.55, Vector3(-0.11, -0.10, -0.47), Vector3(-0.85, 0.45, -0.28), Vector3(0.5, 0.3, -0.8)],
		[hit, Vector3(0.06, -0.13, -0.55), Vector3(-0.10, 0.45, -0.89), Vector3(0.95, -0.25, 0.0)],
		[hit + 0.08, Vector3(0.25, -0.16, -0.47), Vector3(0.60, 0.35, -0.72), Vector3(-0.16, -0.83, -0.53)],
		[all] + stay]

static func _frame(k: Array) -> Transform3D:
	var d: Vector3 = (k[2] as Vector3).normalized()
	var e: Vector3 = k[3]
	e = (e - d * e.dot(d)).normalized()
	return Transform3D(Basis(d.cross(-e), -e, -d), k[1])      # blade along -Z, edge along -Y

## Where the blade is t seconds after the attack began. t < 0 = at rest.
static func blade(w: Dictionary, heavy: bool, side: float, t: float) -> Transform3D:
	var k := _keys(w, heavy, side)
	if t < 0.0 or t >= float(k[-1][0]):
		return _frame(k[0])
	var i := 0
	while i < k.size() - 2 and t >= float(k[i + 1][0]):
		i += 1
	var u := (t - float(k[i][0])) / (float(k[i + 1][0]) - float(k[i][0]))
	# wind up softly, cut fast, come back softly
	u = smoothstep(0.0, 1.0, u) if i == 0 or i == k.size() - 2 else u
	var a := _frame(k[i])
	var b := _frame(k[i + 1])
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u)), a.origin.lerp(b.origin, u))

## The streak a fast blade leaves in the air, drawn into `im` in the same space as blade().
static func trail(im: ImmediateMesh, w: Dictionary, heavy: bool, side: float, t: float) -> void:
	im.clear_surfaces()
	var hit: float = w.hwait if heavy else w.wait
	if t < hit * 0.6 or t > hit + 0.16:
		return
	var long := 0.78 if w.id == "katana" else 0.19
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var at := maxf(hit * 0.58, t - 0.075 * (1.0 - i / 12.0))
		var f := blade(w, heavy, side, at)
		var a := pow(i / 12.0, 1.6) * (1.0 - smoothstep(hit + 0.06, hit + 0.16, t))
		im.surface_set_color(Color(1, 1, 1, 0.0))
		im.surface_add_vertex(f * Vector3(0, 0, -long * 0.3))
		im.surface_set_color(Color(1, 1, 1, a * 0.34))
		im.surface_add_vertex(f * Vector3(0, 0, -long))
	im.surface_end()

static func streak() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ImmediateMesh.new()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.material_override = Mats.streak()
	return m
