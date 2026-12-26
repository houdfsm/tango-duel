"""The team with the jawlines: MARLO, EL CHICO, CLAVICLE and MEWTIFUL. Library people with a sharper face, more shoulder and their own things."""
import json
import numpy as np
from kit import *
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import kit
from parts import *

WHO = {
	"marlo": dict(src="Male_Adult_01", jaw=1.15, bulk=1.0, slim=1.0, gear=["curls"], sleeve=0.038),
	"elchico": dict(src="Business_Male_06", jaw=1.15, bulk=0.30, gear=["glasses", "chain", "watch"], sleeve=0.045),
	"clavicle": dict(src="Male_Adult_03", head="Male_Adult_11", jaw=1.2, bulk=0.55, slim=0.8, gear=["studs", "watch"], metal="silver", sleeve=0.045),
	"mewtiful": dict(src="Business_Male_05", jaw=1.2, bulk=0.25, gear=["glasses", "chain2", "crown", "watch"], sleeve=0.054),
}


def bump(v, at, r, push):
	"""Pushes everything near a point (and near its mirror image) by a vector."""
	out = np.zeros_like(v)
	for m in ((1, -1) if at[0] else (1,)):
		d2 = (((v - np.array(at) * [m, 1, 1]) / np.array(r)) ** 2).sum(1)
		out += np.exp(-d2)[:, None] * np.array(push) * [m, 1, 1]
	return out


def sharper(v, k):
	"""Jaw angle, chin, cheekbones and brow, in a photo-model way."""
	d = bump(v, (0.062, -0.030, 1.597), (0.022, 0.030, 0.018), (0.0085, 0.0, -0.0045)) + bump(v, (0.050, -0.072, 1.588), (0.022, 0.026, 0.014), (0.0050, -0.001, -0.0030))
	d += bump(v, (0, -0.128, 1.578), (0.026, 0.022, 0.016), (0, -0.0075, -0.0050)) + bump(v, (0.020, -0.120, 1.576), (0.014, 0.018, 0.012), (0.0045, -0.0020, -0.0010))
	d += bump(v, (0.056, -0.092, 1.627), (0.015, 0.022, 0.014), (-0.0050, 0.0035, 0)) + bump(v, (0.062, -0.088, 1.658), (0.016, 0.024, 0.010), (0.0045, -0.0025, 0.0010))
	d += bump(v, (0.030, -0.122, 1.705), (0.020, 0.014, 0.008), (0, -0.0035, -0.0012))
	return v + d * k


def stronger(v, n, k):
	"""Shoulders, chest, arms and neck."""
	a = np.zeros(len(v))
	for at, r, h in (((0.225, 0.02, 1.415), (0.075, 0.09, 0.075), 0.020), ((0.10, -0.10, 1.36), (0.085, 0.07, 0.07), 0.016), ((0.31, 0.0, 1.325), (0.055, 0.07, 0.06), 0.013), ((0.11, 0.09, 1.38), (0.08, 0.06, 0.09), 0.012), ((0.46, 0.0, 1.18), (0.05, 0.05, 0.05), 0.005), ((0.045, 0.03, 1.50), (0.05, 0.06, 0.04), 0.009)):
		for m in (1, -1): a += h * np.exp(-(((v - np.array(at) * [m, 1, 1]) / np.array(r)) ** 2).sum(1))
	return v + n * (a * k)[:, None]


def slimmer(v, k):
	"""No belly: the waist goes in, front and sides."""
	z = v[:, 2]; t = np.clip((z - 0.86) / 0.16, 0, 1) * np.clip((1.36 - z) / 0.16, 0, 1); t = t * t * (3 - 2 * t) * (np.abs(v[:, 0]) < 0.24); o = v.copy()
	o[:, 0] *= 1 - 0.090 * k * t; o[:, 1] = np.where(v[:, 1] < 0, v[:, 1] * (1 - 0.17 * k * t), v[:, 1] * (1 - 0.05 * k * t)); return o


def curls(name, v, n, ix, hair):
	"""Loose curls that grow from the crown and fall over the forehead. Every one is a flat lock on a lazy spiral."""
	g = np.random.default_rng(12); h = hair[ix].all(1); f = ix[h]; ar = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1); k = g.choice(len(f), 9000, p=ar / ar.sum()); a, b = np.sort(g.random((2, 9000)), 0)[:, :, None]
	p = v[f[k, 0]] * a + v[f[k, 1]] * (b - a) + v[f[k, 2]] * (1 - b); m = n[f[k, 0]] * a + n[f[k, 1]] * (b - a) + n[f[k, 2]] * (1 - b); m /= np.linalg.norm(m, axis=1, keepdims=True); crown = np.array([0.012, 0.030, 1.812]); got = []
	for i in range(len(p)):
		q = p[i]; gap = 0.0150 if q[1] < -0.055 and q[2] > 1.72 else (0.0170 if q[2] > 1.74 else 0.0185)
		if q[2] > 1.612 and all(((q - p[j]) ** 2).sum() > gap * gap for j in got): got.append(i)
	vs, fs, ns, uvs = [], [], [], []; R1, S1 = 8, 4
	for i in got:
		q, u = p[i], m[i]; front = np.clip((-q[1] - 0.045) / 0.04, 0, 1) * (q[2] > 1.715); top = np.clip((q[2] - 1.72) / 0.05, 0, 1); d = (q - crown) * [1, 1, 0.6] + [0, -0.030 * top, 0]; d = d / (np.linalg.norm(d) + 1e-6) + np.array([0, 0, -0.75]) + g.normal(0, 0.22, 3); d -= u * (d @ u); d /= np.linalg.norm(d); s = np.cross(d, u)
		L = (0.044 if front > 0.4 else 0.038 if top > 0.3 else 0.032) * g.uniform(0.80, 1.20); r0 = (0.0105 if top > 0.3 else 0.0080) * g.uniform(0.80, 1.20); T = g.uniform(0.95, 1.45); ph = g.uniform(0, 6.283); hand = g.choice([-1, 1]); w0 = (0.0098 if top > 0.3 else 0.0088) * g.uniform(0.80, 1.2); lift = (0.0150 if top > 0.3 else 0.0085) * g.uniform(0.7, 1.2); fall = 0.022 * front + 0.006
		t = np.linspace(0, 1, R1); c = q + d * (L * t)[:, None] + u * (lift * np.sin(np.minimum(t * 1.25, 1) * 1.9) - 0.002)[:, None] + np.array([0, 0, -1.0]) * (fall * t * t)[:, None] + np.array([0, -1.0, 0]) * (0.010 * front * np.sin(t * 2.6))[:, None]
		rr = r0 * np.clip(t * 3.5, 0, 1) * (1 - 0.35 * t); line = c + u * (rr * np.cos(ph + hand * 6.283 * T * t))[:, None] + s * (rr * np.sin(ph + hand * 6.283 * T * t))[:, None]
		low = np.minimum(line[:, 2] - 1.7130, 0) * (line[:, 1] < -0.085); line[:, 2] -= low          # the eyes stay free
		width = w0 * np.clip(0.45 + t * 2.0, 0, 1) * np.clip((1.02 - t) * 2.2, 0.06, 1) ** 0.8; tan = np.gradient(line, axis=0); tan /= np.linalg.norm(tan, axis=1, keepdims=True); base = len(vs) and sum(len(x) for x in vs)
		out = line - (q - u * 0.010); out -= tan * (out * tan).sum(1, keepdims=True); out /= np.linalg.norm(out, axis=1, keepdims=True); side = np.cross(tan, out); ring, rn, ru = [], [], []
		for j in range(S1 + 1): e = 6.283 * j / S1; ring.append(line + side * (width * math.cos(e))[:, None] + out * (width * 0.42 * math.sin(e))[:, None]); nn = side * math.cos(e) * 0.75 + out * math.sin(e) * 1.1 + u * 0.75; rn.append(nn / np.linalg.norm(nn, axis=1, keepdims=True)); ru.append(np.stack([np.full(R1, j / S1 * 0.5 + (i * 0.377) % 1.0), 1 - t], 1))
		vs.append(np.stack(ring, 1).reshape(-1, 3)); ns.append(np.stack(rn, 1).reshape(-1, 3)); uvs.append(np.stack(ru, 1).reshape(-1, 2)); I = np.arange(R1 - 1)[:, None] * (S1 + 1) + np.arange(S1); I = I.ravel() + base; fs.append(np.stack([I, I + S1 + 1, I + S1 + 2, I + 1], 1))
	mat = bpy.data.materials.new("hair"); mat.use_nodes = True; o = obj("curls", np.concatenate(vs), np.concatenate(fs), mat, np.concatenate(uvs)); o.data.normals_split_custom_set_from_vertices(np.concatenate(ns).tolist()); print("curls", len(got), "triangles", len(o.data.polygons) * 2); return o


def build(name):
	w = WHO[name]; d = avatar(w["src"]); e = avatar(w.get("head", w["src"])); parts = []; skin = {}; gear = []
	for d, s in [(d, s) for s in d["surf"] if "_body" in s["name"]] + [(e, s) for s in e["surf"] if "_head" in s["name"]]:
		part = s["name"].split("_")[1]
		v = stronger(s["v"], s["n"], w["bulk"] * (1.0 if part == "body" else 0.8))
		if part == "body" and "slim" in w: v = slimmer(v, w["slim"])
		if part == "head": v = sharper(v, w["jaw"])
		if part == "head" and "curls" in w["gear"]:
			# the long hair of the library person shrinks to the skull, the curls grow out of it
			hair = np.array(json.load(open("%s/%s_scalp.json" % (kit.DATA, name))), bool); k = hair.astype(float); key = np.round(s["v"] * 5000).astype(int); _, same = np.unique(key, axis=0, return_inverse=True); same = same.ravel(); cnt = np.bincount(same)
			for _ in range(3): q = np.zeros(len(v)); c = np.zeros(len(v)); [(np.add.at(q, s["ix"][:, i], k[s["ix"][:, j]]), np.add.at(c, s["ix"][:, i], 1.0)) for i in range(3) for j in range(3)]; k = q / np.maximum(c, 1); k = (np.bincount(same, k) / cnt)[same]
			v = v - s["n"] * (k * np.interp(v[:, 2], [1.60, 1.70, 1.78], [0.0125, 0.0105, 0.0070]))[:, None]
		uv = s["uv"].copy(); uv[:, 1] = 1 - uv[:, 1]; m = bpy.data.materials.new(part); m.use_nodes = True
		o = obj(part, v, s["ix"], m, uv)
		# the library's own normals keep the seams of the clothes invisible
		n = smooth(v, s["ix"], s["v"], s["n"]); o.data.normals_split_custom_set_from_vertices(n.tolist())
		bi, bw = place(d, s["b"], s["w"]); parts.append((part, o, (bi, bw))); skin[part] = (v, n, s["ix"])
		if part == "head" and "curls" in w["gear"]: o = curls(name, v, n, s["ix"], hair); parts.append(("hair", o, fixed(len(o.data.vertices), "Head")))
	gear = things(w, skin)
	return parts, gear


def smooth(v, ix, old_v, old_n):
	"""New normals: the old ones, turned as much as the surface around them turned."""
	def face(q):
		f = np.cross(q[ix[:, 1]] - q[ix[:, 0]], q[ix[:, 2]] - q[ix[:, 0]]); n = np.zeros_like(q); key = np.round(old_v * 5000).astype(int); _, k = np.unique(key, axis=0, return_inverse=True); k = k.ravel(); g = np.zeros((k.max() + 1, 3))
		for j in range(3): np.add.at(g, k[ix[:, j]], f)
		n = g[k]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
	n = old_n + (face(v) - face(old_v)); return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def things(w, skin):
	"""Accessories: list of (object, weights)."""
	gold = Paint("silver", lambda p: (p.mix(p.noise(60, 3), "8d9299", "d3d7dd"), p.mixf(p.noise(90, 3), 0.16, 0.30), 1.0, None)) if w.get("metal") == "silver" else Paint("gold", lambda p: (p.mix(p.noise(60, 3), "c8922e", "f1c95c"), p.mixf(p.noise(90, 3), 0.18, 0.34), 1.0, None))
	black = Paint("black", lambda p: (p.mix(p.noise(80, 3), "0b0b0d", "1b1b1f"), 0.32, 0.0, None)); soft = Paint("soft", lambda p: (p.mix(p.noise(120, 3), "141416", "27272b"), 0.85, 0.0, p.mul(p.noise(300, 2), 0.0004)))
	glass = Paint("glass", lambda p: (p.mix(p.step(p.axis(2), 1.670, 1.715), "2b2118", "060608"), 0.05, 0.35, None)); out = []
	white = Paint("white", lambda p: (p.mix(p.noise(60, 2), "e4e6ea", "fbfcff"), 0.28, 0.0, None)); lit = Paint("lit", lambda p: ("36e4ff", 0.4, 0.0, None)); knit = Paint("knit", lambda p: (p.mix(p.math("GREATER_THAN", p.math("SINE", p.mul(p.axis(2), 2400)), 0.0), "b3161c", "8d1015"), 0.9, 0.0, None))
	tree = {k: BVHTree.FromPolygons(q[0].tolist(), q[2].tolist()) for k, q in skin.items()}
	def surf(o, dr, half=0.0, most=0.3, on=("head", "body")):      # how far the person reaches from o along dr
		dr = Vector(np.array(dr, float)).normalized(); t = [most - h[3] for h in (tree[k].ray_cast(Vector(o) + dr * most, -dr, most) for k in on) if h[0] is not None]
		return max(t) if t else None
	for g in w["gear"]:
		if g == "glasses":
			ye = -0.1330; obs = []
			for m in (1, -1):
				c = np.array([m * 0.0325, ye, 1.6870]); ol = [(0.0, 0.0195), (0.016, 0.0190), (0.0255, 0.0150), (0.0275, 0.004), (0.0235, -0.012), (0.013, -0.0190), (0.0, -0.0190), (-0.013, -0.0165), (-0.0215, -0.008), (-0.0235, 0.004), (-0.0215, 0.0150), (-0.013, 0.0190)]
				pt = lambda x, z, k=1.0, o=0.0: c + np.array([m * x * k, 0.0 + 0.55 * max(0, (x * k + 0.004)) ** 2 * 22 * 0.35 + o, z * k])
				ring_ = [pt(x, z) for x, z in ol]; vs = [pt(0, 0, 1, -0.0016)] + [pt(x, z, 0.97, -0.0006) for x, z in ol]; n = len(ol); fs = [[0, 1 + (i + 1) % n, 1 + i] for i in range(n)]; fs = fs if m > 0 else [f[::-1] for f in fs]; lens = obj("lens", np.array(vs), fs, glass.m); obs.append(lens)
				back = obj("lensb", np.array(vs) + [0, 0.0012, 0], [f[::-1] for f in fs], glass.m); obs.append(back)
				obs.append(tube("rim", ring_ + ring_[:2], 0.0021, 6, black.m, False)); hinge = pt(0.0262, 0.0105); ear = np.array([m * (surf(np.array([0, -0.005, 1.692]), (m, 0, 0), 0.010) or 0.085) * 1.0, -0.004, 1.694]); ear[0] = m * min(abs(ear[0]) + 0.001, 0.084); mid = (hinge + ear) / 2; mid[0] = m * max(abs(mid[0]) + 0.004, (surf(np.array([0, mid[1], 1.694]), (m, 0, 0), 0.010) or 0.07) + 0.0025)
				obs.append(tube("temple", [hinge, hinge * 0.6 + mid * 0.4 + [m * 0.003, 0, 0], mid, ear, ear + [0, 0.018, -0.012]], [0.0030, 0.0029, 0.0027, 0.0025, 0.0020], 6, black.m))
			obs.append(tube("bridge", [(-0.0105, ye - 0.0004, 1.6945), (0, ye - 0.0030, 1.6975), (0.0105, ye - 0.0004, 1.6945)], 0.0024, 6, black.m)); out.append((join("glasses", obs), "Head"))
		if g in ("chain", "chain2"):
			deep, thick = (1.372, 0.0050) if g == "chain" else (1.350, 0.0058); pts = []
			for t in np.linspace(0, 2 * math.pi, 65)[:-1]:      # behind the neck, over the shoulders, down the chest like a V
				x, y = math.sin(t), math.cos(t); o = np.array([0.086 * x, 0.012 + 0.020 * y, 1.440 + (deep - 1.440) * (1 - abs(x)) * (y < 0)]); dr = np.array([0.30 * x, y, abs(x) + 0.45 * max(0, y) + 0.05]); dr /= np.linalg.norm(dr)
				pts.append(o + dr * ((surf(o, dr, 0, 0.24, ("body",)) or 0.09) + thick * 0.75))
			p = np.array(pts)
			for _ in range(3): p = (np.roll(p, 1, 0) + p * 2 + np.roll(p, -1, 0)) / 4
			q = np.vstack([p, p[:2]]); fine = []; rr = []
			for i in range(len(p)):
				for t in (0.0, 0.5): fine.append(q[i] * (1 - t) + q[i + 1] * t); rr.append(thick * (1.0 if t == 0 else 0.52))
			fine.append(fine[0]); rr.append(rr[0]); o = tube("chain", fine, rr, 6, gold.m, False); obs = [o]
			low = p[np.argmin(p[:, 2])]
			if g == "chain2":      # a little mirror to check the angle
				obs.append(revolve("pendant", [(0, -0.0022), (0.0170, -0.0022), (0.0185, 0.0), (0.0170, 0.0022), (0, 0.0022)], low + [0, -0.004, -0.020], aim((0, -1, 0.12)), 18, gold.m)); obs.append(revolve("mirror", [(0.0142, 0.0024), (0, 0.0030)], low + [0, -0.004, -0.020], aim((0, -1, 0.12)), 18, white.m))
			out.append((join("chain", obs), "Spine2"))
		if g == "watch":
			F, H = B["L Forearm"], B["L Hand"]; a = (H - F) / np.linalg.norm(H - F); c = H - a * 0.030; R = aim(a); r = 0.0335 if w["sleeve"] < 0.05 else 0.036; c = H - a * 0.006 if w["sleeve"] > 0.04 else c
			obs = [revolve("strap", [(r, -0.0085), (r + 0.0028, -0.0075), (r + 0.0028, 0.0075), (r, 0.0085)], c, R, 20, gold.m, 1.0, 0.86)]; up = np.array([0.55, 0.62, 0.56]); up -= a * (up @ a); up /= np.linalg.norm(up); lx, ly = up @ R[:, 0], up @ R[:, 1]; e = 1 / math.sqrt((lx / (r + 0.0028)) ** 2 + (ly / ((r + 0.0028) * 0.86)) ** 2)
			obs.append(revolve("case", [(0.0, -0.002), (0.0168, -0.002), (0.0172, 0.0045), (0.0150, 0.0068), (0.0142, 0.0068)], c + up * e, aim(up), 18, gold.m)); obs.append(revolve("dial", [(0.0142, 0.0066), (0, 0.0066)], c + up * e, aim(up), 18, black.m)); out.append((join("watch", obs), "L Hand" if w["sleeve"] > 0.04 else "L Forearm"))
		if g == "headphones":
			obs = []
			for m in (1, -1):
				e = np.array([m * ((surf(np.array([0, 0.004, 1.672]), (m, 0, 0), 0.03) or 0.09) + 0.002), 0.004, 1.670]); R = aim((m, 0.10, 0.02)); obs.append(revolve("pad", [(0.018, -0.004), (0.036, -0.004), (0.040, 0.004), (0.036, 0.013), (0.030, 0.014)], e, R, 20, soft.m, 0.86, 1.08)); obs.append(revolve("cup", [(0.036, 0.011), (0.0375, 0.018), (0.033, 0.029), (0.022, 0.0325), (0.0, 0.0330)], e, R, 20, black.m, 0.86, 1.08)); obs.append(revolve("glow", [(0.0225, 0.0318), (0.0225, 0.0338), (0.0190, 0.0342), (0.0190, 0.0325)], e, R, 20, lit.m, 0.86, 1.08))
				obs.append(tube("arm", [e + [m * 0.016, 0, 0.030], e + [m * 0.013, 0.002, 0.062]], [0.0060, 0.0062], 8, black.m))
			top = []
			for t in np.linspace(-1.22, 1.22, 15): top.append(np.array([math.sin(t) * 0.1135, 0.012, 1.712 + math.cos(t) * 0.1105]))
			band = strip("band", top, [0.0125] * 15, lambda i: top[i] - np.array([0, 0.012, 1.712]), black.m, 0.009, 5); inner = strip("cushion", [q * np.array([0.955, 1, 1]) - [0, 0, 0.0055] for q in top[4:11]], [0.0135] * 7, lambda i: top[i + 4] - np.array([0, 0.012, 1.712]), soft.m, 0.009, 5); obs += [band, inner]
			out.append((join("headphones", obs), "Head"))
		if g == "crown":
			c = np.array([0.0, -0.006, 1.7665]); n = 30; vs, fs = [], []; R = rot(-9, 5, 0)
			for r0, inn in ((0.0790, 0), (0.0755, 1)):
				for i in range(n):
					a = 2 * math.pi * i / n; tip = [0.052, 0.034, 0.022, 0.022, 0.034][i % 5]
					for z, rr in ((0.0, r0), (0.012, r0 + 0.0014 * (1 - inn)), (tip, r0 + 0.006)): vs.append(c + R @ np.array([math.cos(a) * rr * 0.93, math.sin(a) * rr * 1.13, z]))
			for k in range(2):
				for i in range(n):
					j = (i + 1) % n
					for q in range(2): f = [k * n * 3 + i * 3 + q, k * n * 3 + j * 3 + q, k * n * 3 + j * 3 + q + 1, k * n * 3 + i * 3 + q + 1]; fs.append(f if k == 0 else f[::-1])
			for i in range(n): j = (i + 1) % n; fs.append([i * 3 + 2, j * 3 + 2, n * 3 + j * 3 + 2, n * 3 + i * 3 + 2])
			obs = [obj("crown", np.array(vs), fs, gold.m, smooth=False)]
			for i in range(0, n, 5): a = 2 * math.pi * i / n; o_ = c + R @ np.array([math.cos(a) * 0.0855 * 0.93, math.sin(a) * 0.0855 * 1.13, 0.0545]); obs.append(revolve("pearl", [(0, -0.006), (0.0045, -0.004), (0.006, 0), (0.0045, 0.004), (0, 0.006)], o_, None, 8, white.m))
			out.append((join("crown", obs), "Head"))
		if g == "band":
			pts = []
			for t in np.linspace(0, 2 * math.pi, 29)[:-1]:
				dr = np.array([math.sin(t), -math.cos(t), 0]); o = np.array([0, -0.010, 1.7345 + 0.010 * math.cos(t)]); pts.append(o + dr * (max(surf(o + [0, 0, h], dr, 0, 0.16) or 0.08 for h in (-0.012, 0, 0.012)) + 0.0010))
			p = np.array(pts)
			for _ in range(2): p = (np.roll(p, 1, 0) + p * 2 + np.roll(p, -1, 0)) / 4
			c = p.mean(0); n = len(p); vs, fs = [], []
			for z, k in ((-0.014, 1.0), (-0.011, 1.035), (0.011, 1.035), (0.014, 1.0)): vs += [c + (q - c) * k + np.array([0, 0, z]) for q in p]
			for j in range(3):
				for i in range(n): k = (i + 1) % n; fs.append([j * n + i, j * n + k, (j + 1) * n + k, (j + 1) * n + i])
			out.append((obj("sweatband", np.array(vs), fs, knit.m), "Head"))
			for s in "LR":
				F, H = B[s + " Forearm"], B[s + " Hand"]; a = (H - F) / np.linalg.norm(H - F); out.append((revolve("wrist" + s, [(0.0310, -0.034), (0.0355, -0.030), (0.0350, 0.022), (0.0305, 0.026)], H - a * 0.030, aim(a), 20, knit.m, 1.0, 0.90), s + " Forearm"))
		if g == "studs":      # a little stone in each ear
			for m in (1, -1):
				e = np.array([m * ((surf(np.array([0, -0.014, 1.6440]), (m, 0, 0), 0.03, 0.12, ("head",)) or 0.078) - 0.0002), -0.014, 1.6440]); R = aim((m, -0.45, 0.0)); out.append((join("stud", [revolve("seat", [(0.0030, -0.001), (0.0034, 0.0008), (0.0026, 0.0014)], e, R, 10, gold.m), revolve("stone", [(0.0026, 0.0010), (0.0024, 0.0022), (0.0014, 0.0028), (0, 0.0028)], e, R, 8, white.m)]), "Head"))
		if g == "buds":
			for m in (1, -1): e = np.array([m * 0.0800, -0.002, 1.668]); out.append((join("bud", [revolve("budhead", [(0, -0.006), (0.006, -0.004), (0.0075, 0.001), (0.005, 0.006), (0, 0.007)], e, aim((m, -0.3, 0)), 10, white.m), tube("stem", [e + [m * 0.004, -0.004, 0], e + [m * 0.005, -0.009, -0.024]], [0.0034, 0.0030], 8, white.m)]), "Head"))
	return out
