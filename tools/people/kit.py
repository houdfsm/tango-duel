"""Modelling kit for the fighters, runs inside Blender (see make.py).

A body is a list of soft shapes around the bones of the skeleton all fighters share. It becomes a fine mesh, which is
painted with procedural materials; a light copy of it goes into the game with the paint baked into textures.
Space: metres, Z up, the face looks towards -Y, the left arm is at +X. The same as the skeleton files."""
import base64, json, math, time
from concurrent.futures import ThreadPoolExecutor
import bpy, numpy as np, openvdb
from mathutils import Matrix, Vector

DATA = ""          # folder with the skeleton and avatar files
B = {}             # bone name without "Bip01 " -> position
RAW = {}
T0 = time.time()
CROP = None         # (low corner, high corner, size of a cell): only this piece of a body is made, finer (see make_arms.py)


def log(*a):
	print("[%5.1f]" % (time.time() - T0), *a, flush=True)


def arr(s, kind):
	return np.frombuffer(base64.b64decode(s), dtype=kind).copy()


def b64(a, kind):
	return base64.b64encode(np.ascontiguousarray(a, dtype=kind).tobytes()).decode()


def avatar(name):
	"""A library person as plain arrays: list of surfaces with v, n, uv, ix, b, w and the bone names."""
	d = json.load(open(DATA + "/" + name + ".json"))
	for s in d["surf"]:
		k = s["k"]
		s["v"] = arr(s["v"], "<f4").reshape(-1, 3); s["n"] = arr(s["n"], "<f4").reshape(-1, 3)
		s["uv"] = arr(s["uv"], "<f4").reshape(-1, 2); s["ix"] = arr(s["ix"], "<i4").reshape(-1, 3)[:, ::-1]
		s["b"] = arr(s["b"], "<i4").reshape(-1, k); s["w"] = arr(s["w"], "<f4").reshape(-1, k)
	return d


def bones(d):
	return {q["n"].replace("Bip01 ", "") if q["n"] != "Bip01" else "": np.array([q["o"][0], -q["o"][2], q["o"][1]]) for q in d["bones"]}


def frames(d):
	"""Origin and matrix of every bone of an avatar, in mesh space."""
	T = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
	return {q["n"].replace("Bip01 ", "") if q["n"] != "Bip01" else "": (T @ np.array(q["o"]), q["p"]) for q in d["bones"]}


def rebone(d, v, b, w):
	"""Moves points of an avatar with another build onto the shared skeleton: every limb keeps its thickness and gets the new length."""
	F = frames(d); names = [q["n"].replace("Bip01 ", "") if q["n"] != "Bip01" else "" for q in d["bones"]]; kids = {}
	for s in "LR":
		kids.update({s + " Clavicle": s + " UpperArm", s + " UpperArm": s + " Forearm", s + " Forearm": s + " Hand", s + " Hand": s + " Finger2", s + " Thigh": s + " Calf", s + " Calf": s + " Foot"})
		for i in range(5): kids["%s Finger%d" % (s, i)] = "%s Finger%d1" % (s, i); kids["%s Finger%d1" % (s, i)] = "%s Finger%d2" % (s, i)
	kids.update({"Pelvis": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head"})
	bind = [n.replace("Bip01 ", "") for n in d["bind"]]; out = np.zeros_like(v, dtype=float); R = {}
	def turn(n):
		if n in R: return R[n]
		k = kids.get(n)
		if k is None:
			p = F[n][1]; R[n] = (turn(names[p])[0] if p >= 0 else np.eye(3), np.array([0, 0, 1.0]), 1.0); return R[n]
		a = F[k][0] - F[n][0]; c = B[k] - B[n]; la, lc = np.linalg.norm(a), np.linalg.norm(c); a = a / la; c = c / lc
		x = np.cross(a, c); co = a @ c; K = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]); R[n] = (np.eye(3) + K + K @ K / (1 + co), a, lc / la); return R[n]
	for i, n in enumerate(bind):
		m = np.where(b == i, w, 0).sum(1)
		if m.max() <= 0: continue
		r, a, k = turn(n); q = v - F[n][0]; al = q @ a; q = q + np.outer(al * (k - 1), a)
		out += (q @ r.T + B[n]) * m[:, None]
	return (out / w.sum(1, keepdims=True)).astype(np.float32)


def place(d, b, w):
	"""Bone numbers of an avatar -> numbers of the shared skeleton."""
	m = np.array([RAW["names"].index(n) for n in d["bind"]], np.int32)
	W = np.zeros((len(b), len(RAW["names"])), np.float32)
	for k in range(b.shape[1]): np.add.at(W, (np.arange(len(b)), m[b[:, k]]), w[:, k])
	return four(W)


def setup(data):
	global DATA
	DATA = data
	d = json.load(open(data + "/Police_Male_02.json"))
	B.update(bones(d))
	RAW["names"] = [q["n"] for q in d["bones"]]
	for s in "LR":
		for i in range(5):
			a, b, c = B["%s Finger%d" % (s, i)], B["%s Finger%d1" % (s, i)], B["%s Finger%d2" % (s, i)]
			B["%s Tip%d" % (s, i)] = c + (c - b) * (0.95 if i else 1.0)
	bpy.ops.wm.read_factory_settings(use_empty=True)


def bone(name, parent, at):
	"""A bone that only this fighter has: a tail, a peel, a third leg. The game moves it (scripts/loose.gd)."""
	B[name] = np.array(at, float); RAW["names"].append("Bip01 " + name); RAW.setdefault("own", []).append(["Bip01 " + name, "Bip01 " + parent, [float(at[0]), float(at[2]), -float(at[1])]])


# --- shapes -----------------------------------------------------------------------------------------
def V(*a):
	return np.array(a, dtype=np.float32)


def norm(q):
	return np.sqrt(np.einsum("...i,...i->...", q, q))


def rot(x=0.0, y=0.0, z=0.0):
	"""Columns are the turned axes."""
	return np.array(Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X"), dtype=np.float32)


def aim(d, up=(0, 0, 1)):
	"""Rotation whose Z axis points along d."""
	z = np.array(d, dtype=float); z /= np.linalg.norm(z)
	x = np.cross(up, z)
	if np.linalg.norm(x) < 1e-4: x = np.cross((0, 1, 0), z)
	x /= np.linalg.norm(x)
	return np.stack([x, np.cross(z, x), z], axis=1).astype(np.float32)


class Prim:
	def __init__(s, f, lo, hi):
		s.f, s.lo, s.hi = f, np.array(lo, float), np.array(hi, float)


def limb(pts, rad):
	"""A tube through points with a radius at each one."""
	p = np.array(pts, dtype=np.float32); r = np.array(rad, dtype=np.float32); A, D = p[:-1], p[1:] - p[:-1]; L2 = np.maximum((D * D).sum(1), 1e-12)
	def f(q):
		out = None; pick = range(len(p) - 1)
		if q.ndim == 4 and len(p) > 4:          # a block of space: only the pieces close to it matter
			a, c = q[0, 0, 0], q[-1, -1, -1]; m = (a + c) * 0.5; half = float(norm(c - a)) * 0.5; t = np.clip(((m - A) * D).sum(1) / L2, 0, 1); d = norm(m - A - t[:, None] * D) - (r[:-1] + (r[1:] - r[:-1]) * t); pick = np.nonzero(d <= d.min() + 2.6 * half)[0]
		for i in pick:
			ba = p[i + 1] - p[i]
			pa = q - p[i]
			t = np.clip(pa @ ba / float(ba @ ba), 0, 1)
			d = norm(pa - t[..., None] * ba) - (r[i] + (r[i + 1] - r[i]) * t)
			out = d if out is None else np.minimum(out, d)
		return out
	return Prim(f, (p - r[:, None]).min(0), (p + r[:, None]).max(0))


def curve(pts, rad, n=10):
	"""limb() through a smooth curve instead of straight pieces."""
	p = np.array(pts, float); r = np.array(rad, float)
	P = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); R = np.concatenate([[r[0]], r, [r[-1]]])
	op, orr = [], []
	for i in range(len(p) - 1):
		a, b, c, d = P[i:i + 4]
		for t in np.linspace(0, 1, n, endpoint=False):
			op.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
			t2 = t * t * (3 - 2 * t); orr.append(R[i + 1] * (1 - t2) + R[i + 2] * t2)
	return limb(op + [p[-1]], orr + [r[-1]])


def ball(c, r, R=None):
	"""Ellipsoid with three radii."""
	c = np.array(c, dtype=np.float32); r = np.array([r] * 3 if np.isscalar(r) else r, dtype=np.float32); m = np.eye(3, dtype=np.float32) if R is None else R
	def f(q):
		l = (q - c) @ m
		k0 = norm(l / r); k1 = norm(l / (r * r)) + 1e-9
		return k0 * (k0 - 1.0) / k1
	e = np.abs(m) @ r
	return Prim(f, c - e, c + e)


def block(c, half, r, R=None):
	"""Box with round edges."""
	c = np.array(c, dtype=np.float32); h = np.array(half, dtype=np.float32) - r; m = np.eye(3, dtype=np.float32) if R is None else R
	def f(q):
		d = np.abs((q - c) @ m) - h
		return norm(np.maximum(d, 0)) + np.minimum(d.max(-1), 0) - r
	e = np.abs(m) @ (h + r)
	return Prim(f, c - e, c + e)


def ring(c, big, small, R=None):
	c = np.array(c, dtype=np.float32); m = np.eye(3, dtype=np.float32) if R is None else R
	def f(q):
		l = (q - c) @ m
		return np.sqrt((np.sqrt(l[..., 0] ** 2 + l[..., 1] ** 2) - big) ** 2 + l[..., 2] ** 2) - small
	e = np.abs(m) @ np.array([big + small, big + small, small])
	return Prim(f, c - e, c + e)


def lathe(c, prof, R=None):
	"""A body of revolution around the local Z axis: prof = [(radius, z), ...] as a closed outline from axis to axis."""
	c = np.array(c, dtype=np.float32); m = np.eye(3, dtype=np.float32) if R is None else R; w = np.array(prof, dtype=np.float32); g = table(w)
	def f(q):
		l = (q - c) @ m
		return g(np.sqrt(l[..., 0] ** 2 + l[..., 1] ** 2), l[..., 2])
	rr = w[:, 0].max(); e = np.abs(m) @ np.array([rr, rr, np.abs(w[:, 1]).max()])
	return Prim(f, c - e, c + e)


def table(w, step=0.001, room=0.13):
	"""poly() for a whole neighbourhood, looked up instead of computed: f(radius, z)."""
	z0 = float(w[:, 1].min()) - room; nr, nz = int((w[:, 0].max() + room) / step) + 2, int((w[:, 1].max() + room - z0) / step) + 2
	T = poly(np.stack(np.meshgrid(np.arange(nr) * step, z0 + np.arange(nz) * step, indexing="ij"), -1).astype(np.float32), w).astype(np.float32)
	def f(a, z):
		x = np.clip(a / step, 0, nr - 1.001); y = np.clip((z - z0) / step, 0, nz - 1.001); i = x.astype(np.int32); j = y.astype(np.int32); u = (x - i).astype(np.float32); v = (y - j).astype(np.float32)
		return (T[i, j] * (1 - u) + T[i + 1, j] * u) * (1 - v) + (T[i, j + 1] * (1 - u) + T[i + 1, j + 1] * u) * v
	return f


def poly(x, w):
	"""Signed distance to a closed outline in 2D."""
	d = None; ins = np.zeros(x.shape[:-1], bool)
	for i in range(len(w)):
		a, b = w[i], w[(i + 1) % len(w)]
		e = b - a; k = x - a
		t = np.clip(k @ e / max(float(e @ e), 1e-12), 0, 1)
		h = norm(k - t[..., None] * e)
		d = h if d is None else np.minimum(d, h)
		if a[1] != b[1]:
			ins ^= ((a[1] > x[..., 1]) != (b[1] > x[..., 1])) & (x[..., 0] < (b[0] - a[0]) * (x[..., 1] - a[1]) / (b[1] - a[1]) + a[0])
	return np.where(ins, -d, d)


def slab(c, R, outline, half, r=0.0):
	"""An outline in the local XY plane, `half` thick on both sides, with round edges."""
	c = np.array(c, dtype=np.float32); w = np.array(outline, dtype=np.float32)
	def f(q):
		l = (q - c) @ R
		d = np.stack([poly(l[..., :2], w) + r, np.abs(l[..., 2]) - half + r], -1)
		return norm(np.maximum(d, 0)) + np.minimum(d.max(-1), 0) - r
	e = np.abs(R) @ np.array([np.abs(w[:, 0]).max(), np.abs(w[:, 1]).max(), half])
	return Prim(f, c - e, c + e)


def smin(a, b, k):
	if k <= 0: return np.minimum(a, b)
	h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
	return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
	return -smin(-a, -b, k)


_lat = {}
def noise(q, freq, seed=0):
	"""Soft noise, about -1..1."""
	if seed not in _lat: _lat[seed] = np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32)).astype(np.float32)
	g = _lat[seed]; x = q * freq + 97.3; i = np.floor(x).astype(np.int32); f = (x - i).astype(np.float32); f = f * f * (3 - 2 * f); i &= 31; j = (i + 1) & 31
	a, b, c = i[..., 0], i[..., 1], i[..., 2]; d, e, h = j[..., 0], j[..., 1], j[..., 2]; u, v, w = f[..., 0], f[..., 1], f[..., 2]
	x0 = (g[a, b, c] * (1 - u) + g[d, b, c] * u) * (1 - v) + (g[a, e, c] * (1 - u) + g[d, e, c] * u) * v
	x1 = (g[a, b, h] * (1 - u) + g[d, b, h] * u) * (1 - v) + (g[a, e, h] * (1 - u) + g[d, e, h] * u) * v
	return (x0 * (1 - w) + x1 * w) * 1.6


class Body:
	"""Soft shapes that melt into each other. tag names what a shape belongs to (paint and bones go by it)."""
	def __init__(s):
		s.items = []

	def add(s, p, tag, k=0.02, op="+", base=None):
		s.items.append((p, tag, k, op, base))
		return p

	def field(s, q, lo=None, hi=None):
		"""Distance at any points; tags -> distance to that part alone."""
		parts = {}; todo = [(p, tag) for p, tag, k, op, base in s.items if op == "+"]; n = 30000
		with ThreadPoolExecutor(8) as pool:
			got = list(pool.map(lambda j: todo[j[0]][0].f(q[j[1]:j[1] + n]), [(i, a) for i in range(len(todo)) for a in range(0, len(q), n)]))
		m = len(range(0, len(q), n))
		for i, (p, tag) in enumerate(todo):
			e = np.concatenate(got[i * m:i * m + m]) if m else np.zeros(0, np.float32); parts[tag] = np.minimum(parts[tag], e) if tag in parts else e
		return parts

	def at(s, q):
		"""Distance to the finished surface (so far) at any points."""
		D = np.full(q.shape[:-1], 0.06, np.float32)
		for p, tag, k, op, base in s.items:
			e = p.f(q)
			if op == "~": D = D + e * ((q >= p.lo) & (q <= p.hi)).all(-1)
			elif op == "+": D = smin(D, e, k) if base is None else np.minimum(D, smin(base.f(q), e, k))
			elif op == "-": D = smax(D, -e, k)
			else: D = smax(D, e, k)
		return D

	def skin(s, x, z, out=0.0, far=-0.34):
		"""The point of the surface (so far) that is seen first from the front at (x, z), moved out by some metres."""
		y = np.arange(far, 0.05, 0.004, dtype=np.float32); q = np.stack([np.full_like(y, x), y, np.full_like(y, z)], -1); d = s.at(q); i = int(np.argmax(d < 0))
		if d[i] >= 0: return np.array([x, 0.0, z])
		return np.array([x, float(y[i - 1] + (y[i] - y[i - 1]) * d[i - 1] / (d[i - 1] - d[i])) - out, z]) if i else np.array([x, far, z])

	def mesh(s, h=0.003):
		lo = np.min([p.lo for p, *_ in s.items if _[2] == "+"], 0) - 0.02; hi = np.max([p.hi for p, *_ in s.items if _[2] == "+"], 0) + 0.02
		if CROP: lo, hi, h = np.array(CROP[0]), np.array(CROP[1]), CROP[2]
		n = np.ceil((hi - lo) / h).astype(int) + 1
		D = np.full(n, 0.06, np.float32); store = {}
		ax = [(lo[i] + np.arange(n[i]) * h).astype(np.float32) for i in range(3)]
		log("shapes ready", len(s.items))
		def work(job):
			p, k, op, base, sl = job; q = np.stack(np.meshgrid(ax[0][sl[0]], ax[1][sl[1]], ax[2][sl[2]], indexing="ij"), -1)
			if op == "~": D[sl] += p.f(q); return          # changes the whole surface: distance += f(points)
			e = p.f(q)
			if op == "+":
				if base is not None: D[sl] = np.minimum(D[sl], smin(base.f(q), e, k))     # melts only into one part, not into its neighbours
				else: D[sl] = smin(D[sl], e, k)
			elif op == "-": D[sl] = smax(D[sl], -e, k)
			elif op == "&": D[sl] = smax(D[sl], e, k)
		N = 26
		with ThreadPoolExecutor(8) as pool:
			for p, tag, k, op, base in s.items:
				m = max(k * 1.5, 4 * h) + (0.012 if op == "~" else 0)
				a = np.maximum(0, np.floor((p.lo - m - lo) / h).astype(int)); b = np.minimum(n, np.ceil((p.hi + m - lo) / h).astype(int) + 1)
				if (b <= a).any(): continue
				list(pool.map(work, [(p, k, op, base, (slice(i, min(i + N, b[0])), slice(j, min(j + N, b[1])), slice(l, min(l + N, b[2])))) for i in range(a[0], b[0], N) for j in range(a[1], b[1], N) for l in range(a[2], b[2], N)]))
		if CROP: D = np.where(np.isfinite(D), D, 0.06)
		g = openvdb.FloatGrid(0.06); g.copyFromArray(np.clip(D, -0.06, 0.06), tolerance=0.0)
		pts, quads = g.convertToQuads(isovalue=0.0)
		pts = pts * h + lo
		log("mesh", n, len(pts), "points")
		return pts.astype(np.float32), outward(pts, quads)


# --- Blender meshes ---------------------------------------------------------------------------------
def obj(name, v, faces, mat=None, uv=None, smooth=True):
	me = bpy.data.meshes.new(name)
	f = np.asarray(faces)
	me.vertices.add(len(v)); me.vertices.foreach_set("co", np.asarray(v, np.float32).ravel())
	me.loops.add(f.size); me.loops.foreach_set("vertex_index", f.ravel().astype(np.int32))
	me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, f.size, f.shape[1], dtype=np.int32))
	me.update(calc_edges=True); me.validate()
	me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), smooth))
	o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
	if mat: me.materials.append(mat)
	if uv is not None:
		l = me.uv_layers.new(name="UV"); l.data.foreach_set("uv", np.asarray(uv, np.float32)[f.ravel()].ravel())
	return o


def verts(o):
	v = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("co", v)
	return v.reshape(-1, 3)


def attr(o, name, val):
	val = np.asarray(val, np.float32)
	a = o.data.attributes.new(name, "FLOAT" if val.ndim == 1 else "FLOAT_VECTOR", "POINT")
	a.data.foreach_set("value" if val.ndim == 1 else "vector", val.ravel())


def only(o):
	bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o


def apply(o, kind, **kw):
	m = o.modifiers.new("m", kind)
	for k, x in kw.items(): setattr(m, k, x)
	only(o); bpy.ops.object.modifier_apply(modifier=m.name)
	return o


def lighter(high, tris, keep=None):
	"""A copy with about this many triangles. keep(points) -> 0..1: where detail matters most."""
	o = high.copy(); o.data = high.data.copy(); o.name = high.name + "_low"; bpy.context.scene.collection.objects.link(o)
	n = sum(len(p.vertices) - 2 for p in o.data.polygons)
	# a cheap step to get rid of the bulk, then a careful one that spares the places where detail matters
	if n > 60000: apply(o, "DECIMATE", ratio=40000 / n, use_collapse_triangulate=True); m = len(o.data.polygons)
	else: m = n
	extra = {}
	if keep is not None:
		w = np.round(np.clip(keep(verts(o)), 0, 0.9), 1); g = o.vertex_groups.new(name="keep")
		for q in np.unique(w): g.add(np.nonzero(w == q)[0].tolist(), float(1 - q), "REPLACE")
		extra = {"vertex_group": "keep", "vertex_group_factor": 0.0004}
	apply(o, "DECIMATE", ratio=min(1.0, tris / m), use_collapse_triangulate=True, **extra)
	o.vertex_groups.clear()
	log(high.name, n, "->", len(o.data.polygons), "triangles")
	return o


def revolve(name, prof, c, R=None, n=32, mat=None, sx=1.0, sy=1.0):
	"""Clean lathe mesh, prof from bottom to top as (radius, z)."""
	m = np.eye(3) if R is None else np.asarray(R, float); v, f = [], []
	for r, z in prof:
		for i in range(n):
			a = 2 * math.pi * i / n; v.append(m @ np.array([math.cos(a) * r * sx, math.sin(a) * r * sy, z]) + np.asarray(c, float))
	for j in range(len(prof) - 1):
		for i in range(n):
			k = (i + 1) % n; f.append([j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i])
	o = obj(name, np.array(v), f, mat)
	apply(o, "WELD", merge_threshold=1e-5)
	return o


def tube(name, pts, rad, n=12, mat=None, cap=True):
	"""Clean tube mesh through points."""
	p = np.array(pts, float); r = np.broadcast_to(np.array(rad, float), (len(p),)); v, f = [], []; up = None
	for i in range(len(p)):
		d = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]; d /= np.linalg.norm(d)
		if up is None: up = np.cross(d, (0.3, 0.2, 0.93)); up /= np.linalg.norm(up)
		up = up - d * (up @ d); up /= np.linalg.norm(up); s = np.cross(d, up)
		for k in range(n):
			a = 2 * math.pi * k / n; v.append(p[i] + (up * math.cos(a) + s * math.sin(a)) * r[i])
	for i in range(len(p) - 1):
		for k in range(n):
			j = (k + 1) % n; f.append([i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k])
	if cap:
		for i, flip in ((0, True), (len(p) - 1, False)):
			v.append(p[i]); c = len(v) - 1
			for k in range(n):
				a, b = i * n + k, i * n + (k + 1) % n; f.append([c, b, a, c] if flip else [c, a, b, c])
	bm = [q if q[0] != q[-1] else q[:3] for q in f]
	me = bpy.data.meshes.new(name); me.from_pydata([tuple(x) for x in v], [], bm); me.update()
	me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), True))
	o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
	if mat: me.materials.append(mat)
	return o


def join(name, objs):
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs: o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	if len(objs) > 1: bpy.ops.object.join()
	objs[0].name = name
	return objs[0]


# --- paint ------------------------------------------------------------------------------------------
class Paint:
	"""Builds a procedural material. fn(p) returns (colour, roughness, metal, height in metres)."""
	made = []

	def __init__(s, name, fn):
		s.fn = fn; s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree
		Paint.made.append(s); s.mode("look")

	def mode(s, how):
		s.t.nodes.clear(); s._pos = None
		col, rough, metal, height = s.fn(s)
		out = s.node("OutputMaterial")
		if how in ("look", "normal"):
			b = s.node("BsdfPrincipled", {"Base Color": col, "Roughness": rough, "Metallic": metal})
			if isinstance(height, tuple): s.link(height[1], b.inputs["Normal"])
			elif height is not None:
				u = s.node("Bump", {"Strength": 1.0, "Distance": 1.0, "Height": height}); s.link(u.outputs[0], b.inputs["Normal"])
			s.link(b.outputs[0], out.inputs[0])
		else:
			if how == "orm":
				ao = s.node("AmbientOcclusion", samples=6); ao.inputs["Distance"].default_value = 0.12
				c = s.node("CombineColor", {0: s.ramp(ao.outputs["AO"], [(0.0, 0.0), (0.85, 1.0)]), 1: rough, 2: metal}); col = c.outputs[0]
			e = s.node("Emission", {"Color": col, "Strength": 1.0}); s.link(e.outputs[0], out.inputs[0])

	def link(s, a, b): s.t.links.new(a, b)

	def put(s, sock, x):
		if x is None: return
		if hasattr(x, "is_output"): s.link(x, sock)
		elif isinstance(x, str): sock.default_value = hexa(x)
		elif sock.type == "RGBA" and np.isscalar(x): sock.default_value = (x, x, x, 1)
		elif sock.type == "RGBA" and len(x) == 3: sock.default_value = (*x, 1)
		else: sock.default_value = x

	def node(s, kind, inp=None, **kw):
		n = s.t.nodes.new("ShaderNode" + kind)
		for k, x in kw.items(): setattr(n, k, x)
		for k, x in (inp or {}).items(): s.put(n.inputs[k], x)
		return n

	def pos(s, scale=(1, 1, 1), turn=None, shift=(0, 0, 0)):
		if s._pos is None: s._pos = s.node("TexCoord").outputs["Object"]
		at = s._pos
		if turn: at = s.node("Mapping", {"Vector": at, "Rotation": [math.radians(a) for a in turn]}).outputs[0]
		return s.node("Mapping", {"Vector": at, "Scale": scale, "Location": shift}).outputs[0]

	def noise(s, scale, detail=4.0, rough=0.55, at=None, warp=0.0):
		return s.node("TexNoise", {"Vector": at if at is not None else s.pos(), "Scale": scale, "Detail": detail, "Roughness": rough, "Distortion": warp}).outputs["Fac"]

	def cells(s, scale, at=None, feature="F1", rand=1.0):
		return s.node("TexVoronoi", {"Vector": at if at is not None else s.pos(), "Scale": scale, "Randomness": rand}, feature=feature).outputs["Distance"]

	def attr(s, name): return s.node("Attribute", attribute_name=name).outputs["Fac"]

	def ramp(s, x, stops, smooth=True):
		"""stops = [(x, value or colour), ...]"""
		n = s.node("ValToRGB", {"Fac": x}); r = n.color_ramp; r.interpolation = "EASE" if smooth and len(stops) == 2 else "LINEAR"
		while len(r.elements) < len(stops): r.elements.new(0.5)
		for e, (a, c) in zip(r.elements, sorted(stops, key=lambda q: q[0])):
			e.position = a; e.color = hexa(c) if isinstance(c, str) else ((c, c, c, 1) if np.isscalar(c) else (*c, 1))
		return n.outputs[0]

	def math(s, op, a, b=None, c=None):
		n = s.node("Math", operation=op); s.put(n.inputs[0], a)
		if b is not None: s.put(n.inputs[1], b)
		if c is not None: s.put(n.inputs[2], c)
		return n.outputs[0]

	def add(s, a, b): return s.math("ADD", a, b)
	def mul(s, a, b): return s.math("MULTIPLY", a, b)

	def step(s, x, a, b):
		"""0 below a, 1 above b (or the other way round when a > b)."""
		n = s.node("MapRange", {"Value": x, "From Min": a, "From Max": b, "To Min": 0.0, "To Max": 1.0}, interpolation_type="SMOOTHSTEP")
		return n.outputs[0]

	def mix(s, f, a, b, how="MIX"):
		n = s.node("Mix", data_type="RGBA", blend_type=how)
		s.put(n.inputs[0], f); s.put(n.inputs[6], a); s.put(n.inputs[7], b)
		return n.outputs[2]

	def mixf(s, f, a, b):
		n = s.node("Mix", data_type="FLOAT"); s.put(n.inputs[0], f); s.put(n.inputs[2], a); s.put(n.inputs[3], b)
		return n.outputs[0]

	def picture(s, path, data=False):
		"""A picture on the first set of UVs, the one an avatar came with."""
		im = bpy.data.images.load(path, check_existing=True)
		if data: im.colorspace_settings.name = "Non-Color"
		return s.node("TexImage", {"Vector": s.node("UVMap", uv_map="UV").outputs[0]}, image=im).outputs[0]

	def split(s, c):
		return s.node("SeparateColor", {0: c}).outputs

	def dist(s, c, scale=(1, 1, 1)):
		"""Distance to a point, optionally squashed."""
		q = s.pos(scale, shift=tuple(-np.array(c) * np.array(scale)))
		return s.node("VectorMath", {0: q}, operation="LENGTH").outputs["Value"]

	def axis(s, i):
		return s.node("SeparateXYZ", {0: s.pos()}).outputs[i]


def hexa(c):
	c = c.lstrip("#"); q = [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	return (*[x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in q], 1)


# --- bones ------------------------------------------------------------------------------------------
CHAINS = {"torso": ["Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head"], "head": ["Head"], "pelvis": ["Pelvis"], "chest": ["Spine2"]}
for _s in "LR":
	CHAINS["arm" + _s] = [_s + " Clavicle", _s + " UpperArm", _s + " Forearm", _s + " Hand"]
	CHAINS["hand" + _s] = [_s + " Forearm", _s + " Hand"]
	CHAINS["leg" + _s] = ["Pelvis", _s + " Thigh", _s + " Calf", _s + " Foot", _s + " Toe0"]
	CHAINS["foot" + _s] = [_s + " Calf", _s + " Foot", _s + " Toe0"]
	for _i in range(5):
		CHAINS["finger%s%d" % (_s, _i)] = [_s + " Hand"] + ["%s Finger%d%s" % (_s, _i, j) for j in ("", "1", "2")]
SOFT = {"XTail": 0.05, "XLeg": 0.035, "XPeel": 0.03, "Finger": 0.007, "Hand": 0.022, "Forearm": 0.04, "UpperArm": 0.045, "Thigh": 0.07, "Calf": 0.055, "Foot": 0.03, "Toe0": 0.022, "Spine": 0.06, "Neck": 0.03, "Head": 0.03}


def chain(names, q, end=None):
	"""Weights along a chain of bones, soft around every joint."""
	n = len(names); u = [np.ones(len(q), np.float32)]
	for i in range(1, n):
		j = B[names[i]]; a = B[names[i - 1]]
		nx = B[names[i + 1]] if i + 1 < n else B.get(names[i][:2] + "Tip" + names[i][8] if "Finger" in names[i] else "", None)
		d1 = (j - a) / max(np.linalg.norm(j - a), 1e-6)
		if nx is None: d = d1
		else:
			d2 = (nx - j) / max(np.linalg.norm(nx - j), 1e-6); d = d1 + d2
		if np.linalg.norm(d) < 1e-3: d = np.array([0, 0, -1.0]) if "Thigh" in names[i] else np.array([0, 0, 1.0])
		if "Thigh" in names[i]: d = np.array([0, 0, -1.0])
		if "Spine" in names[i] or names[i] in ("Neck", "Head"): d = np.array([0, 0, 1.0])
		d = d / np.linalg.norm(d)
		w = next(x for k, x in SOFT.items() if k in names[i]) * 1.0
		t = np.clip(((q - j) @ d) / w * 0.5 + 0.5, 0, 1); u.append(t * t * (3 - 2 * t))
	out = {}
	for i in range(n):
		w = np.prod(u[:i + 1], 0)
		if i + 1 < n: w = w * (1 - u[i + 1])
		out[names[i]] = out.get(names[i], 0) + w
	return out


def weigh(q, body, soft=0.010):
	"""Bone weights of points from the parts they belong to: 4 bones each."""
	parts = body.field(q); names = [t for t in parts if t in CHAINS]
	D = np.stack([parts[t] for t in names]); D = D - D.min(0)
	S = np.array([0.0035 if t.startswith("finger") else soft for t in names])[:, None]
	M = np.exp(-(D / S) ** 1.0); M /= M.sum(0)
	W = np.zeros((len(q), len(RAW["names"])), np.float32); idx = {n.replace("Bip01 ", ""): i for i, n in enumerate(RAW["names"])}
	for t, m in zip(names, M):
		for b, w in chain(CHAINS[t], q).items(): W[:, idx[b]] += m * w
	return four(W)


def fixed(n, bone):
	W = np.zeros((n, len(RAW["names"])), np.float32); W[:, RAW["names"].index("Bip01 " + bone)] = 1
	return four(W)


def four(W):
	i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1); w /= w.sum(1, keepdims=True)
	return i.astype(np.int32), w.astype(np.float32)


# --- textures and files -----------------------------------------------------------------------------
def unwrap(lows, big=None, margin=0.006):
	"""Smart UVs for all parts in one square. big: {object name: factor} gives a part more room."""
	bpy.ops.object.select_all(action="DESELECT")
	new = []
	for o in lows:
		if not o.data.uv_layers: o.data.uv_layers.new(name="UV"); new.append(o); o.select_set(True)
		else:                          # an avatar: its own layout is copied and only packed again
			old = o.data.uv_layers[0]; u = np.empty(len(old.data) * 2, np.float32); old.data.foreach_get("uv", u)
			l = o.data.uv_layers.new(name="atlas"); l.data.foreach_set("uv", u); o.data.uv_layers.active = l; l.active_render = True
	bpy.context.view_layer.objects.active = new[0]
	bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=0.3, correct_aspect=False, scale_to_bounds=False)
	bpy.ops.object.mode_set(mode="OBJECT")
	for o in lows: o.select_set(True)
	bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale()
	bpy.ops.object.mode_set(mode="OBJECT")
	for o in lows:
		k = big(o) if big else None
		if k is None: continue
		l = o.data.uv_layers.active; u = np.empty(len(l.data) * 2, np.float32); l.data.foreach_get("uv", u); u = u.reshape(-1, 2)
		li = np.empty(len(l.data), np.int32); o.data.loops.foreach_get("vertex_index", li)
		# whole islands grow around their own middle
		isl = islands(o, u, li); kk = np.broadcast_to(np.asarray(k, np.float32), (len(o.data.vertices),))[li]
		n = isl.max() + 1; cnt = np.bincount(isl, minlength=n); cen = np.stack([np.bincount(isl, u[:, 0], n), np.bincount(isl, u[:, 1], n)], 1) / cnt[:, None]; f = np.bincount(isl, kk, n) / cnt
		u = cen[isl] + (u - cen[isl]) * f[isl][:, None]; l.data.foreach_set("uv", u.astype(np.float32).ravel())
	bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
	bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=margin, scale=True)
	bpy.ops.object.mode_set(mode="OBJECT")


def islands(o, u, li):
	"""Number of the UV island for every face corner."""
	key = np.round(u * 1e5).astype(np.int64); key = np.stack([li, key[:, 0], key[:, 1]], 1)
	_, idc = np.unique(key, axis=0, return_inverse=True); idc = idc.ravel(); par = np.arange(idc.max() + 1)
	st = np.empty(len(o.data.polygons), np.int32); o.data.polygons.foreach_get("loop_start", st); to = np.empty(len(st), np.int32); o.data.polygons.foreach_get("loop_total", to)
	a = np.repeat(idc[st], to)
	for _ in range(200):          # spread the smallest number over connected corners
		m = np.minimum(par[a], par[idc]); q = par.copy(); np.minimum.at(q, idc, m); np.minimum.at(q, a, m)
		if (q == par).all(): break
		par = q
	return np.unique(par[idc], return_inverse=True)[1].ravel()


def bake(pairs, size, out, ao=8, reach=0.02, cage=None):
	"""pairs = [(light object, fine object or None)]. Writes out_c.png, out_n.png, out_orm.png. cage: how far outside the rays start at every point, instead of reach everywhere."""
	sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.use_denoising = False
	sc.view_settings.view_transform = "Standard"; bk = sc.render.bake; bk.margin = max(6, size // 200); bk.margin_type = "EXTEND"
	for how, kind, spp in (("color", "EMIT", 3), ("orm", "EMIT", ao), ("normal", "NORMAL", 3)):
		for p in Paint.made: p.mode(how)
		px = size // 2 if how == "orm" else size
		im = bpy.data.images.new("bake_" + how, px, px, alpha=False, float_buffer=False, is_data=how != "color")
		im.generated_color = (0.5, 0.5, 1, 1) if how == "normal" else ((1, 0.8, 0, 1) if how == "orm" else (0.2, 0.2, 0.2, 1))
		sc.cycles.samples = spp
		for low, high in pairs:
			for m in low.data.materials:
				n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = im; n.select = True; m.node_tree.nodes.active = n
			bpy.ops.object.select_all(action="DESELECT")
			others = [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in (low, high)]
			for o in others: o.hide_render = how != "orm" or o in [q for q, h in pairs if h is not None]
			if high is not None:
				high.hide_render = False; high.select_set(True)
			for k in ("visible_diffuse", "visible_glossy", "visible_shadow", "visible_transmission"): setattr(low, k, high is None)      # must not shade the fine one it sits in
			low.hide_render = False; low.select_set(True); bpy.context.view_layer.objects.active = low
			more = {}
			if cage and high is not None:
				c = low.copy(); c.data = low.data.copy(); c.name = "cage"; sc.collection.objects.link(c); c.select_set(False); q = verts(low); nr = np.empty(len(q) * 3, np.float32); low.data.vertices.foreach_get("normal", nr); c.data.vertices.foreach_set("co", (q + nr.reshape(-1, 3) * cage(low, q)[:, None]).astype(np.float32).ravel()); c.data.update(); more = dict(use_cage=True, cage_object=c.name)
			bpy.ops.object.bake(type=kind, use_selected_to_active=high is not None, cage_extrusion=reach, max_ray_distance=reach * 2.2, use_clear=False, margin=bk.margin, normal_space="TANGENT", **more)
			if more: bpy.data.objects.remove(c)
		im.filepath_raw = out + {"color": "_c.png", "orm": "_orm.png", "normal": "_n.png"}[how]; im.file_format = "PNG"; im.save()
		log("baked", how)
	for p in Paint.made: p.mode("look")
	for o in bpy.context.scene.objects: o.hide_render = False


def outward(v, f):
	"""Faces turned so that they all look out of the body: a game draws only that side."""
	if CROP: return np.asarray(f)[:, ::-1] if _inside(v, f) else np.asarray(f)
	q = np.asarray(v, np.float64); q = q - q.mean(0); f = np.asarray(f)
	vol = sum(np.einsum("ij,ij->i", q[f[:, 0]], np.cross(q[f[:, i]], q[f[:, i + 1]])).sum() for i in range(1, f.shape[1] - 1))
	return f if vol > 0 else f[:, ::-1]


def _inside(v, f):
	"""Do the faces of an open piece look inwards? Its middle line is inside."""
	q = np.asarray(v, np.float64); f = np.asarray(f); n = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]]); c = q[f].mean(1); H, F = B["L Hand"], B["L Forearm"]; d = H - F; t = np.clip((c - F) @ d / (d @ d), 0, 1); k = (t > 0.1) & (t < 0.9)
	return np.einsum("ij,ij->i", n[k], (c - F - t[:, None] * d)[k]).sum() < 0


def export(path, parts, both=False):
	"""parts = [(surface name, object, (bone indices, weights))]"""
	out = []
	for name, o, (bi, bw) in parts:
		me = o.data; me.calc_loop_triangles(); n = len(me.loop_triangles) * 3
		li = np.empty(n, np.int32); me.loop_triangles.foreach_get("loops", li); vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", vi)
		nr = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", nr); nr = nr.reshape(-1, 3)
		uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
		v = verts(o)
		key = np.concatenate([vi[li][:, None], np.round(uv[li] * 8192), np.round(nr[li] * 64)], 1)
		_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); l = li[first]
		uvg = uv[l].copy(); uvg[:, 1] = 1 - uvg[:, 1]
		if both and name.endswith("+"):          # the other arm is the same one in a mirror
			names = RAW["names"]; other = np.array([names.index(n.replace("Bip01 L ", "Bip01 R ")) if n.startswith("Bip01 L ") else i for i, n in enumerate(names)], np.int32); f = np.array([-1, 1, 1], np.float32)
			out.append(dict(name=name[:-1], v=b64(v[vi[l]] * f, "<f4"), n=b64(nr[l] * f, "<f4"), uv=b64(uvg, "<f4"), ix=b64(inv.reshape(-1, 3), "<i4"), b=b64(other[bi[vi[l]]], "<i4"), w=b64(bw[vi[l]], "<f4"), nv=len(l))); name = name[:-1]
		out.append(dict(name=name, v=b64(v[vi[l]], "<f4"), n=b64(nr[l], "<f4"), uv=b64(uvg, "<f4"), ix=b64(inv.reshape(-1, 3)[:, ::-1], "<i4"), b=b64(bi[vi[l]], "<i4"), w=b64(bw[vi[l]], "<f4"), nv=len(l)))
		log("export", name, len(l), "vertices", n // 3, "triangles")
	json.dump(dict(surf=out, bones=RAW.get("own", [])), open(path, "w"))


def look(out, views=((0, 0), (40, 0), (180, 0)), size=(420, 760), at=(0, 0, 0.93), wide=2.05, spp=10, hide=()):
	"""Quick pictures from around: views = (turn, height) in degrees."""
	sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = spp; sc.cycles.use_denoising = True
	sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = size
	if sc.world is None:
		w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.45, 0.5, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.75
		for e, p in ((3.2, (-35, 0, -35)), (1.2, (-50, 0, 140))):
			l = bpy.data.lights.new("sun", "SUN"); l.energy = e; l.angle = 0.2; lo = bpy.data.objects.new("sun", l); lo.rotation_euler = [math.radians(a) for a in (-p[0] + 10, 0, p[2])]; sc.collection.objects.link(lo)
		c = bpy.data.cameras.new("cam"); c.type = "ORTHO"; co = bpy.data.objects.new("cam", c); sc.collection.objects.link(co); sc.camera = co
	for o in hide: o.hide_render = True
	cam = sc.camera; cam.data.ortho_scale = wide
	for i, (a, h) in enumerate(views):
		a, h = math.radians(a), math.radians(h)
		d = Vector((math.sin(a) * math.cos(h), -math.cos(a) * math.cos(h), math.sin(h)))
		cam.location = Vector(at) + d * 4; cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
		sc.render.filepath = "%s_%d.png" % (out, i); bpy.ops.render.render(write_still=True)
	for o in hide: o.hide_render = False
	log("pictures", out)
