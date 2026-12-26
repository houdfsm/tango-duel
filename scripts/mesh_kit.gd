class_name MeshKit extends RefCounted
## Builds bevelled, UV-mapped meshes in code and merges them per material (few draw calls).

var _tools := {}
var world_uv := false      # texture runs on across neighbouring pieces

func _tool(mat: Material) -> SurfaceTool:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_tools[mat] = st
	return _tools[mat]

static func _uv(p: Vector3, n: Vector3) -> Vector2:
	var a := n.abs()
	if a.y >= a.x and a.y >= a.z:
		return Vector2(p.x, p.z)
	if a.x >= a.z:
		return Vector2(p.z * signf(n.x) * -1.0, -p.y)
	return Vector2(p.x * signf(n.z), -p.y)

func _poly(st: SurfaceTool, xf: Transform3D, pts: Array) -> void:
	var c := Vector3.ZERO
	for p: Vector3 in pts:
		c += p
	c /= pts.size()
	var n: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
	if n.dot(c) < 0.0:
		n = -n
		pts.reverse()
	var wn := (xf.basis * n).normalized()
	for i in range(1, pts.size() - 1):
		for p: Vector3 in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(wn)
			st.set_uv(_uv(xf * p if world_uv else p, n))
			st.add_vertex(xf * p)

func box(mat: Material, size: Vector3, xf := Transform3D.IDENTITY, bevel := 0.004) -> MeshKit:
	var st := _tool(mat)
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.6)
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			var q := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = h[ax] * s
				p[u] = (h[u] - b) * k[0]
				p[v] = (h[v] - b) * k[1]
				q.append(p)
			_poly(st, xf, q)
			if b <= 0.0:
				continue
			for s2 in [-1.0, 1.0]:
				var e := []
				for k in [[0, -1], [0, 1], [1, 1], [1, -1]]:
					var p := Vector3.ZERO
					p[ax] = (h[ax] if k[0] == 0 else h[ax] - b) * s
					p[u] = (h[u] - b if k[0] == 0 else h[u]) * s2
					p[v] = (h[v] - b) * k[1]
					e.append(p)
				_poly(st, xf, e)
	if b > 0.0:
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_poly(st, xf, [
						Vector3(h.x * sx, (h.y - b) * sy, (h.z - b) * sz),
						Vector3((h.x - b) * sx, h.y * sy, (h.z - b) * sz),
						Vector3((h.x - b) * sx, (h.y - b) * sy, h.z * sz)])
	return self

## Surface of revolution around Z. profile = [Vector2(radius, z), ...] from front (-Z) to back.
func lathe(mat: Material, profile: Array, xf := Transform3D.IDENTITY, seg := 16) -> MeshKit:
	var st := _tool(mat)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var d := b - a
		var sl := Vector2(d.y, -d.x).normalized()
		if sl == Vector2.ZERO:
			continue
		for s in seg:
			var t0 := TAU * s / seg
			var t1 := TAU * (s + 1) / seg
			var v := []
			for q in [[a, t0], [b, t0], [b, t1], [a, t1]]:
				var r: Vector2 = q[0]
				var th: float = q[1]
				v.append([Vector3(cos(th) * r.x, sin(th) * r.x, r.y), Vector3(cos(th) * sl.x, sin(th) * sl.x, sl.y), Vector2(th / TAU * maxf(a.x, b.x) * 6.28, r.y + r.x)])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal((xf.basis * (v[k][1] as Vector3)).normalized())
				st.set_uv(v[k][2])
				st.add_vertex(xf * (v[k][0] as Vector3))
	return self

func cyl(mat: Material, r: float, z0: float, z1: float, at := Vector3.ZERO, seg := 14, bevel := 0.0015) -> MeshKit:
	var a := minf(z0, z1)
	var b := maxf(z0, z1)
	return lathe(mat, [Vector2(0, a), Vector2(r - bevel, a), Vector2(r, a + bevel), Vector2(r, b - bevel), Vector2(r - bevel, b), Vector2(0, b)], Transform3D(Basis.IDENTITY, at), seg)

func ball(mat: Material, r: Vector3, xf := Transform3D.IDENTITY, seg := 16, rings := 10) -> MeshKit:
	var st := _tool(mat)
	var g := func(i: int, j: int) -> Array:
		var ph := PI * i / rings
		var th := TAU * j / seg
		var n := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
		return [n * r, (n / r).normalized(), Vector2(float(j) / seg * r.x * 6.28, float(i) / rings * r.y * 3.14)]
	for i in rings:
		for j in seg:
			var v := [g.call(i, j), g.call(i + 1, j), g.call(i + 1, j + 1), g.call(i, j + 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal((xf.basis * (v[k][1] as Vector3)).normalized())
				st.set_uv(v[k][2])
				st.add_vertex(xf * (v[k][0] as Vector3))
	return self

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in _tools:
		var st: SurfaceTool = _tools[mat]
		st.index()
		st.generate_tangents()
		st.commit(m)
	return m

func node() -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh()
	return n

static func at(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz)), Vector3(x, y, z))
