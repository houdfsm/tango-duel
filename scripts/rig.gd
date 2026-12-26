class_name Rig extends RefCounted
## Poses a human skeleton: two-bone IK for arms and legs, and hands that close around a grip.
## Everything here works in skeleton space.

var sk: Skeleton3D
var rest: Array[Transform3D] = []
var _limb := {}       # name -> chain data
var _hand := {}
var _finger := {}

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
		var list := []
		for i in 5:
			for j: String in ["", "1", "2"]:
				var b := bone("%s Finger%d%s" % [d, i, j])
				var a := ax if i > 0 else (ax * 0.35 + f * (0.9 if d == "R" else -0.9)).normalized()
				list.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion(), (rest[b].basis.inverse() * a).normalized(), i, j])
		_finger[d] = list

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
	return rest[_limb["arm" + d].a].origin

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
	var wrist := at - f * back - palm * thick
	var want := Basis(f, t, f.cross(t)) * (_hand[d] as Basis)
	reach("arm" + d, wrist, pole)
	# share the wrist's roll with the forearm, or the skin twists like a candy wrapper
	var h := bone(d + " Hand")
	var fb: int = _limb["arm" + d].b
	var g := sk.get_bone_global_pose(fb).basis.orthonormalized()
	var natural := g * sk.get_bone_rest(h).basis.orthonormalized()
	var l := (wrist - sk.get_bone_global_pose(fb).origin).normalized()
	var q := (want.orthonormalized() * natural.inverse()).get_rotation_quaternion()
	var roll := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(l), q.w)
	roll = clampf(wrapf(roll, -PI, PI), -2.0, 2.0)
	face(fb, Basis(l, roll * 0.55) * g)
	face(h, want)

## 0 = open hand, 1 = tight fist. `index` lets the trigger finger differ.
func curl(d: String, amount: float, index := -1.0, thumb := 0.5) -> void:
	for e: Array in _finger[d]:
		var a := amount
		if e[3] == 1 and index >= 0.0: a = index
		if e[3] == 0: a = thumb
		var k: float = {"": 1.0, "1": 1.35, "2": 0.9}[e[4]]
		if e[3] == 0: k = {"": 0.5, "1": 0.7, "2": 0.6}[e[4]]
		sk.set_bone_pose_rotation(e[0], (e[1] as Quaternion) * Quaternion(e[2], a * k))
