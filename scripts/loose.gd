class_name Loose extends RefCounted
## What hangs on a fighter and moves by itself: the tail and the third leg of a shark, the peel of a banana.
## Every hanging part is a little weight on a spring that lags behind the body.

## spring, damping, how much it wants to hang straight down, widest swing (radians)
const KINDS := {XTail = [95.0, 7.5, 0.12, 0.7], XPeel = [70.0, 5.5, 0.55, 1.15]}
const NEAR := 900.0      # squared distance up to which parts swing

var rig: Rig
var sk: Skeleton3D
var parts := []
var third := false       # walks on three legs
var _thighs := []

## Null for everybody who has nothing loose.
static func of(r: Rig) -> Loose:
	for b in r.sk.get_bone_count():
		if r.sk.get_bone_name(b).begins_with("Bip01 X"): return Loose.new(r)
	return null

func _init(r: Rig) -> void:
	rig = r
	sk = r.sk
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b).trim_prefix("Bip01 ")
		for k: String in KINDS:
			if not n.begins_with(k): continue
			var at := rig.rest[b].origin
			var next := rig.bone("%s%d" % [k, n.right(1).to_int() + 1])
			var tip := Vector3(at.x, at.y - 0.42, at.z) + Vector3(at.x, 0, at.z).normalized() * 0.02
			if k == "XTail":
				tip = rig.rest[next].origin if next >= 0 else at + (at - rig.rest[b - 1].origin).normalized() * 0.24
			parts.append({b = b, tip = tip - at, out = Vector3(at.x, 0, at.z).normalized(), kind = KINDS[k], peel = k == "XPeel", p = Vector3.INF, v = Vector3.ZERO})
	third = rig.bone("XLeg0") >= 0
	if third: rig.chain("legX", "XLeg0", "XLeg1", "XLeg2")
	for d: String in ["L", "R"]: _thighs.append([rig.bone(d + " Thigh"), rig.bone(d + " Calf")])

## After the body has its pose. `x` is where the skeleton stands in the world.
func follow(delta: float, x: Transform3D, close: bool) -> void:
	if third: _step()
	if not close:
		for e: Dictionary in parts: e.p = Vector3.INF
		return
	delta = clampf(delta, 0.001, 0.04)
	var size := x.basis.get_scale().y
	var turn := x.basis.orthonormalized()
	for e: Dictionary in parts:
		var hold := sk.get_bone_global_pose(sk.get_bone_parent(e.b)) * sk.get_bone_rest(e.b)     # as if it were stiff
		hold.basis = hold.basis.orthonormalized()
		var o := x * hold.origin
		var far: float = (e.tip as Vector3).length() * size
		var stiff := turn * (hold.basis * (e.tip as Vector3).normalized())
		var goal := stiff.lerp(Vector3.DOWN, e.kind[2]).normalized() if e.peel else (stiff + Vector3.DOWN * float(e.kind[2])).normalized()
		var p: Vector3 = e.p
		if not p.is_finite() or p.distance_squared_to(o) > 4.0:
			p = o + goal * far
			e.v = Vector3.ZERO
		var was := p
		var v: Vector3 = e.v
		v += ((o + goal * far - p) * float(e.kind[0]) - v * float(e.kind[1])) * delta
		p += v * delta
		if e.peel:
			# never into the body, never through a lifted knee
			var out := turn * (hold.basis * (e.out as Vector3))
			var inside := (e.tip as Vector3).dot(e.out) * size - 0.02 - (p - o).dot(out)
			if inside > 0.0: p += out * inside
			for t: Array in _thighs:
				var a := x * sk.get_bone_global_pose(t[0]).origin
				var q := Geometry3D.get_closest_point_to_segment(p, a, x * sk.get_bone_global_pose(t[1]).origin)
				var gap := p - q
				if gap.length_squared() < 0.0144: p = q + (gap.normalized() if gap.length_squared() > 0.0004 else out) * 0.12
		var d := (p - o).normalized()
		var a := goal.angle_to(d)
		if a > float(e.kind[3]): d = goal.slerp(d, float(e.kind[3]) / a).normalized()
		p = o + d * far
		e.v = ((p - was) / delta).limit_length(12.0)
		e.p = p
		if absf(stiff.dot(d)) < 0.9999: rig.face(e.b, turn.inverse() * Basis(Quaternion(stiff, d)) * turn * hold.basis)
		else: rig.face(e.b, hold.basis)

## The third foot goes along with the left one, half as far, right behind the other two.
func _step() -> void:
	var c := rig.bone("XLeg2")
	var bl := rig.bone("L Foot")
	var l := sk.get_bone_global_pose(bl)
	var r := sk.get_bone_global_pose(rig.bone("R Foot"))
	var home := rig.rest[c].origin
	var dl := l.origin - rig.rest[bl].origin
	var dr := r.origin - rig.rest[rig.bone("R Foot")].origin
	var to := Vector3((l.origin.x + r.origin.x) * 0.5, home.y + maxf(dl.y * 0.75, minf(dl.y, dr.y)), home.z + (dl.z + dr.z) * 0.3 + (dl.z - dr.z) * 0.3)
	rig.reach("legX", to, Vector3(0, 0.1, 1.0))
	var q := (l.basis.orthonormalized() * rig.rest[bl].basis.orthonormalized().inverse()).get_rotation_quaternion()
	rig.face(c, Basis(Quaternion.IDENTITY.slerp(q, 0.7)) * rig.rest[c].basis)
