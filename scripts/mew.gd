class_name Mew extends RefCounted
## The mewing emote: a finger on the lips, then it draws the jaw line up to the ear, the head turns so that
## everybody can see it, and nods along with the beat (tools/make_mew.py: four bars, one round of this).

## The lips and six points of the jaw line up to the ear on the right side, seen from the head bone, measured on every fighter.
const FACE := {
	marlo = [Vector3(0.038, 0.120, 0.000), Vector3(0.011, 0.113, -0.030), Vector3(0.009, 0.086, -0.045), Vector3(0.012, 0.067, -0.059), Vector3(0.017, 0.047, -0.068), Vector3(0.028, 0.026, -0.073), Vector3(0.043, 0.007, -0.079)],
	elchico = [Vector3(0.039, 0.122, 0.000), Vector3(0.011, 0.113, -0.030), Vector3(0.009, 0.087, -0.046), Vector3(0.012, 0.067, -0.060), Vector3(0.017, 0.047, -0.068), Vector3(0.028, 0.025, -0.073), Vector3(0.043, 0.007, -0.080)],
	clavicle = [Vector3(0.038, 0.117, 0.000), Vector3(0.011, 0.111, -0.029), Vector3(0.009, 0.085, -0.044), Vector3(0.012, 0.066, -0.058), Vector3(0.017, 0.045, -0.063), Vector3(0.028, 0.025, -0.066), Vector3(0.044, 0.008, -0.066)],
	mewtiful = [Vector3(0.039, 0.124, 0.000), Vector3(0.011, 0.112, -0.029), Vector3(0.009, 0.084, -0.044), Vector3(0.012, 0.065, -0.057), Vector3(0.017, 0.046, -0.066), Vector3(0.028, 0.025, -0.069), Vector3(0.044, 0.008, -0.074)],
	triplet = [Vector3(-0.056, 0.174, 0.000), Vector3(-0.082, 0.172, -0.044), Vector3(-0.083, 0.158, -0.085), Vector3(-0.082, 0.123, -0.112), Vector3(-0.079, 0.091, -0.138), Vector3(-0.071, 0.050, -0.162), Vector3(-0.058, 0.013, -0.173)],
	cappuccina = [Vector3(0.015, 0.133, 0.000), Vector3(-0.012, 0.128, -0.034), Vector3(-0.012, 0.115, -0.063), Vector3(-0.008, 0.099, -0.096), Vector3(-0.004, 0.071, -0.117), Vector3(0.004, 0.035, -0.122), Vector3(0.018, 0.005, -0.137)],
	tralalero = [Vector3(0.172, 0.379, 0.000), Vector3(0.149, 0.320, -0.017), Vector3(0.143, 0.296, -0.031), Vector3(0.133, 0.241, -0.046), Vector3(0.121, 0.190, -0.067), Vector3(0.102, 0.121, -0.088), Vector3(0.088, 0.066, -0.106)],
	chimpanzini = [Vector3(0.058, 0.148, 0.000), Vector3(0.028, 0.127, -0.035), Vector3(0.025, 0.098, -0.055), Vector3(0.028, 0.072, -0.069), Vector3(0.033, 0.052, -0.086), Vector3(0.043, 0.027, -0.106), Vector3(0.057, 0.001, -0.113)]}
const BEAT := 60.0 / 144.0
const BAR := BEAT * 4.0

static var _tip := Vector3.ZERO

static func _span(u: float, a: float, b: float) -> float:
	return smoothstep(a, b, u)

## Poses the fighter `t` seconds after the emote began; `k` = how much of it (it fades in and out).
static func pose(f: Fighter, t: float, k: float) -> void:
	var rig := f.rig
	var sk := f.sk
	var u := fposmod(t, BAR * 4.0) / BAR
	var lips := 1.0 - _span(u, 0.92, 1.16) + _span(u, 3.72, 3.98)
	var along := _span(u, 1.16, 1.86) * (1.0 - _span(u, 3.70, 3.90))
	var show := (_span(u, 1.05, 1.7) * (1.0 - _span(u, 3.66, 3.96))) * k
	var hit := exp(-fposmod(t, BEAT) / BEAT * 4.5) * _span(u, 1.8, 2.1) * (1.0 - _span(u, 3.5, 3.7)) * k      # nods on the beat
	# the body stands proud and a little side on, the head turns to show the profile and lifts the chin
	for e: Array in [["Spine1", 0.5], ["Spine2", 1.0]]:
		var b: int = f._b[e[0]]
		var goal := f._turn((0.05 + 0.20 * show) * e[1], 0.05 * e[1]) * rig.rest[b].basis
		rig.face(b, sk.get_bone_global_pose(b).basis.orthonormalized().slerp(goal.orthonormalized(), 0.8 * k))
	var hb: int = f._b["Head"]
	for e: Array in [[f._b["Neck"], 0.45], [hb, 1.0]]:
		var goal := f._turn((0.05 + 0.62 * show) * e[1], (0.03 + 0.13 * show - 0.12 * hit) * e[1], -0.10 * show * e[1]) * rig.rest[e[0]].basis
		rig.face(e[0], sk.get_bone_global_pose(e[0]).basis.orthonormalized().slerp(goal.orthonormalized(), k))
	var head := sk.get_bone_global_pose(hb)
	var h := head.basis.orthonormalized() * rig.rest[hb].basis.orthonormalized().inverse()
	var ahead := h * Vector3(0, 0, 1)
	var up := h * Vector3.UP
	var right := h * Vector3(-1, 0, 0)
	var line: Array = FACE.get(f.look, FACE.marlo)
	# the finger stands on the lips ...
	var tip1: Vector3 = head * (line[0] as Vector3) + up * 0.024 + ahead * (0.010 + 0.002 * sin(t * 9.0))
	var f1 := (up - right * 0.16).normalized()
	var p1 := -ahead
	# ... or follows the jaw, from below and outside
	var s := along * 5.0
	var i := mini(int(s), 4)
	var on: Vector3 = head * (line[1 + i] as Vector3).lerp(line[2 + i], s - i)
	var mid := head * Vector3((line[1 + i] as Vector3).x, 0.02, 0.0)
	var out := on - mid
	out = (out - up * out.dot(up)).normalized()
	var tip2 := on + out * 0.009
	var f2 := (up * 0.86 - out * 0.40 - ahead * 0.22).normalized()
	var p2 := (-out - ahead * 0.35).normalized()
	var way := lips
	var tip := tip2.lerp(tip1, way) + (ahead * 0.045 + right * 0.03) * sin(way * PI)
	var fd := f2.slerp(f1, way)
	var pd := p2.slerp(p1, way)
	var td := fd.cross(pd).normalized()
	# from wherever the hand hangs up to the face
	var now := sk.get_bone_global_pose(rig.bone("R Hand"))
	var hold := now.basis.orthonormalized() * (rig._hand["R"] as Basis).inverse()
	var g := Basis(Vector3.UP, PI)
	var pole := g * Vector3(0.62, -1.0, -0.10)
	var wrist := tip - fd * 0.17 - td * 0.022
	var e := smoothstep(0.0, 1.0, k)
	var fx := hold.x.slerp(fd, e)
	var tx := hold.y.slerp(td, e)
	var point := Grips.bare(rig, "R", "point")
	var last := rig.bone("R Finger12")
	if _tip == Vector3.ZERO: _tip = rig.rest[last].basis.orthonormalized().inverse() * (rig.rest[last].origin - rig.rest[rig.bone("R Finger11")].origin).normalized() * 0.022
	for n in 2:            # the second time the finger tip is exactly where it should be
		rig.lay("R", now.origin.lerp(wrist, e), fx, tx, pole)
		rig.fingers("R", Grips.bare(rig, "R", "calm"), point, e)
		var at := sk.get_bone_global_pose(last)
		if e > 0.99: wrist += tip - (at.origin + at.basis.orthonormalized() * _tip)
	# the other arm lies across and holds the elbow
	var elbow := sk.get_bone_global_pose(rig.bone("R Forearm")).origin
	var lh := sk.get_bone_global_pose(rig.bone("L Hand"))
	var lo := lh.basis.orthonormalized() * (rig._hand["L"] as Basis).inverse()
	var body := f._turn(0.2 * show, 0.0)
	var wide: float = Fighter.CHEST.get(f.look, 0.12)
	var to := elbow + body * Vector3(0.075, -0.052, 0.012 + maxf(0.0, wide - 0.12) * 0.4)
	rig.lay("L", lh.origin.lerp(to, e), lo.x.slerp(body * Vector3(-1.0, 0.06, 0.05).normalized(), e), lo.y.slerp(body * Vector3(0.05, 0.25, 1.0).normalized(), e), g * Vector3(-0.75, -1.0, 0.0))
	rig.fingers("L", Grips.bare(rig, "L", "calm"))
