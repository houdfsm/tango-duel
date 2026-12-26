class_name Rig extends RefCounted
## Poses a human skeleton: two-bone IK for arms and legs, and hands that close around a grip.
## Everything here works in skeleton space.

var sk: Skeleton3D
var rest: Array[Transform3D] = []
var _limb := {}       # name -> chain data
var _hand := {}
var _finger := {}
var bent := {L = 0.0, R = 0.0}      # how far the wrists are bent

func _init(s: Skeleton3D) -> void:
	sk = s
	for b in sk.get_bone_count():
		rest.append(sk.get_bone_global_rest(b))
	for d: String in ["L", "R"]:
		_limb["arm" + d] = _chain(bone(d + " UpperArm"), bone(d + " Forearm"), bone(d + " Hand"))
		_limb["leg" + d] = _chain(bone(d + " Thigh"), bone(d + " Calf"), bone(d + " Foot"))
		var h := bone(d + " Hand")
		var f := (rest[bone(d + " Finger2")].origin - rest[h].origin).normalized()
		var t := rest[bone(d + " Finger1")].origin - rest[bone(d + " Finger4")].origin
		t = (t - f * t.dot(f)).normalized()
		_hand[d] = (rest[h].basis.inverse() * Basis(f, t, f.cross(t))).orthonormalized().inverse()
		# curling turns the fingers from their own direction towards the palm
		var palm := t.cross(f) if d == "R" else f.cross(t)
		var ax := f.cross(palm).normalized()
		# the thumb bends across the palm, away from its nail
		var th := (rest[bone(d + " Finger02")].origin - rest[bone(d + " Finger01")].origin).normalized()
		var side := t * 0.85 - palm * 0.55
		var tx := -th.cross((side - th * side.dot(th)).normalized()).normalized()
		var sg := 1.0 if d == "L" else -1.0
		var list := []
		for i in 5:
			for j: String in ["", "1", "2"]:
				var b := bone("%s Finger%d%s" % [d, i, j])
				var own := rest[b].basis.inverse()
				var e := [b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), (own * (ax if i > 0 else tx)).normalized()]
				if j == "":
					e += [(own * palm * sg).normalized()] if i > 0 else [own * f * sg, own * t * sg, own * palm * sg]
				list.append(e)
		_finger[d] = list

## A limb that only some fighters have.
func chain(name: String, a: String, b: String, c: String) -> void:
	_limb[name] = _chain(bone(a), bone(b), bone(c))

func bone(n: String) -> int:
	return sk.find_bone("Bip01 " + n if n != "" else "Bip01")

func _chain(a: int, b: int, c: int) -> Dictionary:
	var u := (rest[b].origin - rest[a].origin).normalized()
	var l := (rest[c].origin - rest[b].origin).normalized()
	var n := u.cross(l).normalized()
	return {a = a, b = b, c = c, l1 = rest[a].origin.distance_to(rest[b].origin), l2 = rest[b].origin.distance_to(rest[c].origin),
		fa = (rest[a].basis.inverse() * Basis(u, n, u.cross(n))).orthonormalized().inverse(),
		fb = (rest[b].basis.inverse() * Basis(l, n, l.cross(n))).orthonormalized().inverse()}

## Where an arm starts.
func shoulder(d: String) -> Vector3:
	return sk.get_bone_global_pose(_limb["arm" + d].a).origin

## Arms seen through one's own eyes: where the eye is, and the angle from the middle of the picture down to its lower edge.
var eye := Transform3D.IDENTITY
var low := 0.0
var lead := {L = 2.0, R = 2.0}      # how much each elbow swings behind its hand
const REACH := 0.45      # so far a hand gets with a comfortably bent elbow
const SLEEVE := 0.095    # an upper arm is never thicker

## A shoulder comes along when its hand reaches far out, but it slides along the lower edge of the picture and never into view.
func _follow(d: String, wrist: Vector3) -> void:
	var c: Dictionary = _limb["arm" + d]
	var at: Vector3 = rest[c.a].origin
	var far := wrist - at
	if far.length() > REACH:
		at += far.normalized() * (far.length() - REACH)
		var out := eye.basis * Vector3(0, -cos(low), sin(low))
		var seen := SLEEVE - (at - eye.origin).dot(out)
		if seen > 0.0:
			var h := SLEEVE - (wrist - eye.origin).dot(out)
			var foot := wrist + out * h
			at = foot + (at + out * seen - foot).normalized() * sqrt(REACH * REACH - h * h) if absf(h) < REACH else wrist + out * minf(h, c.l1 + c.l2 - 0.01)
	sk.set_bone_pose_position(c.a, sk.get_bone_global_pose(sk.get_bone_parent(c.a)).affine_inverse() * at)

## Turns one bone to a rotation given in skeleton space.
func face(b: int, g: Basis) -> void:
	var p := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(p).basis if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b, (pb.orthonormalized().inverse() * g.orthonormalized()).get_rotation_quaternion())

## Bends a limb so its end reaches `to`; `pole` is where the elbow or knee points.
func reach(limb: String, to: Vector3, pole: Vector3, twist := 0.0) -> void:
	var c: Dictionary = _limb[limb]
	var a := sk.get_bone_global_pose(c.a).origin
	var v := to - a
	var d := clampf(v.length(), 0.1, c.l1 + c.l2 - 0.003)
	var dir := v.normalized()
	var perp := pole - dir * pole.dot(dir)
	perp = perp.normalized() if perp.length_squared() > 0.0001 else dir.cross(Vector3.RIGHT).normalized()
	var ca := clampf((c.l1 * c.l1 + d * d - c.l2 * c.l2) / (2.0 * c.l1 * d), -1.0, 1.0)
	var mid: Vector3 = a + dir * c.l1 * ca + perp * c.l1 * sqrt(1.0 - ca * ca)
	var n := perp.cross(dir).normalized()
	var u := (mid - a).normalized()
	var l := (a + dir * d - mid).normalized()
	face(c.a, Basis(u, n, u.cross(n)) * (c.fa as Basis))
	face(c.b, Basis(l, twist) * Basis(l, n, l.cross(n)) * (c.fb as Basis))

## Lifts a shoulder and brings it forward (radians), seen by somebody who looks along `g`.
func shrug(d: String, g: Basis, up: float, ahead: float) -> void:
	var b := bone(d + " Clavicle")
	var s := 1.0 if d == "R" else -1.0
	face(b, g * Basis(Vector3.UP, ahead * s) * Basis(Vector3.BACK, up * s) * g.inverse() * sk.get_bone_global_pose(b).basis.orthonormalized())

## How much of the arm is missing for the wrist to get to `to` and keep the elbow bent.
func short(d: String, to: Vector3, bent := 0.9) -> float:
	var c: Dictionary = _limb["arm" + d]
	return maxf(0.0, sk.get_bone_global_pose(c.a).origin.distance_to(to) - (c.l1 + c.l2) * bent)

## Arm and hand together. `f` is where the knuckles point, `t` is the thumb side, `at` the middle of the palm.
func grab(d: String, at: Vector3, f: Vector3, t: Vector3, pole: Vector3, thick := 0.03, back := 0.078) -> void:
	f = f.normalized()
	t = (t - f * t.dot(f)).normalized()
	var palm := t.cross(f) if d == "R" else f.cross(t)
	lay(d, at - f * back - palm * thick, f, t, pole)

## The same with the place of the wrist.
func lay(d: String, wrist: Vector3, f: Vector3, t: Vector3, pole: Vector3) -> void:
	f = f.normalized()
	t = (t - f * t.dot(f)).normalized()
	var want := Basis(f, t, f.cross(t)) * (_hand[d] as Basis)
	if low > 0.0:
		_follow(d, wrist)
		# the elbow swings behind the hand, that keeps the wrist straight, but never up into the picture, ahead of the hand or to the wrong side
		var swing := -f
		swing -= eye.basis.y * maxf(0.0, swing.dot(eye.basis.y) - 0.1)
		swing += eye.basis.z * maxf(0.0, -swing.dot(eye.basis.z))
		var side := eye.basis.x * (1.0 if d == "R" else -1.0)
		swing += side * maxf(0.0, -swing.dot(side) - 0.2)
		pole = pole.normalized() + swing * float(lead[d])
	reach("arm" + d, wrist, pole)
	# share the wrist's roll with the forearm, or the skin twists like a candy wrapper
	var h := bone(d + " Hand")
	var fb: int = _limb["arm" + d].b
	var g := sk.get_bone_global_pose(fb).basis.orthonormalized()
	var natural := g * sk.get_bone_rest(h).basis.orthonormalized()
	var l := (wrist - sk.get_bone_global_pose(fb).origin).normalized()
	bent[d] = l.angle_to(f)
	var q := (want.orthonormalized() * natural.inverse()).get_rotation_quaternion()
	var roll := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(l), q.w)
	roll = clampf(wrapf(roll, -PI, PI), -2.0, 2.0)
	face(fb, Basis(l, roll * 0.55) * g)
	face(h, want)

## Turns of the 15 finger bones for 21 angles: four fingers with spread and three joints, then the thumb: turn (3) and two joints.
func bends(d: String, a: Array) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	var list: Array = _finger[d]
	for i in 5:
		var n := (i - 1) * 4 if i > 0 else 16
		var e: Array = list[i * 3]
		if i > 0:
			out.append((e[1] as Quaternion) * Quaternion(e[3], a[n]) * Quaternion(e[2], a[n + 1]))
		else:
			var v: Vector3 = (e[3] as Vector3) * float(a[n]) + (e[4] as Vector3) * float(a[n + 1]) + (e[5] as Vector3) * float(a[n + 2])
			out.append((e[1] as Quaternion) * (Quaternion(v.normalized(), v.length()) if v.length_squared() > 0.000001 else Quaternion.IDENTITY))
		n += 2 if i > 0 else 3
		for j in 2:
			e = list[i * 3 + 1 + j]
			out.append((e[1] as Quaternion) * Quaternion(e[2], a[n + j]))
	return out

## Puts the fingers in place, `k` of the way from one hand to another. `pull` squeezes the trigger finger.
func fingers(d: String, from: Array[Quaternion], to: Array[Quaternion] = from, k := 0.0, pull := 0.0) -> void:
	var list: Array = _finger[d]
	for n in 15:
		var q := from[n] if k <= 0.0 else from[n].slerp(to[n], k)
		if pull > 0.0 and (n == 4 or n == 5): q = q * Quaternion(list[n][2], pull)
		sk.set_bone_pose_rotation(list[n][0], q)

## A hand on a weapon that stands at `xf`, as in Grips: a = [wrist, knuckles, thumb side, fingers]. `by` moves the hand along the weapon.
func hold(d: String, xf: Transform3D, a: Array, pole: Vector3, by := Vector3.ZERO, b: Array = a, k := 0.0, pull := 0.0) -> void:
	var o := xf.basis.orthonormalized()
	lay(d, xf * ((a[0] as Vector3).lerp(b[0], k) + by), o * (a[1] as Vector3).lerp(b[1], k), o * (a[2] as Vector3).lerp(b[2], k), pole)
	fingers(d, a[3], b[3], k, pull)
