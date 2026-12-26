"""TRALALERO: a shark on three legs in blue sneakers. The third one serves as his tail."""
import numpy as np
from kit import *
from parts import *

NAME = "tralalero"
EYE = np.array([0.070, -0.128, 1.757]); ER = 0.035; LOOK = np.array([0.40, -0.91, 0.02])
SKULL = curve([(0, 0.060, 1.590), (0, -0.020, 1.690), (0, -0.110, 1.722), (0, -0.190, 1.731), (0, -0.255, 1.733), (0, -0.312, 1.730)], [0.116, 0.122, 0.099, 0.067, 0.037, 0.012], 6)
CHIN = curve([(0, 0.010, 1.590), (0, -0.090, 1.612), (0, -0.165, 1.624), (0, -0.205, 1.630)], [0.100, 0.076, 0.052, 0.026], 6)
JAW = [(-0.058, 1.640), (-0.15, 1.676), (-0.30, 1.699), (-0.40, 1.70), (-0.40, 1.60), (-0.26, 1.640), (-0.15, 1.642)]        # y, z of the open mouth seen from the side
SIDE = np.stack([V(0, 1, 0), V(0, 0, 1), V(1, 0, 0)], 1)


def shoe(b, s, H, R, m=0):
	"""Sneaker: H = middle of the heel on the ground, R = axes (across, forward, up)."""
	at = lambda x, y, z: H + R @ np.array([x, y, z])
	up = R[:, 2].astype(np.float32); h = H.astype(np.float32)
	last = curve([at(0, 0.0, 0.050), at(m * 0.004, 0.075, 0.052), at(m * 0.008, 0.150, 0.046), at(m * 0.006, 0.205, 0.042)], [0.047, 0.047, 0.051, 0.043], 6)
	foot = "foot" + s if s in "LR" else "tail"
	b.add(last, "shoe" + s, 0.01)
	b.add(limb([at(0, 0.010, 0.07), at(0, 0.012, 0.155)], [0.050, 0.047]), "shoe" + s, 0.03)
	b.add(ring(at(0, 0.012, 0.158), 0.040, 0.0125, R), "shoe" + s, 0.012)
	b.add(Prim(lambda q: smax(last.f(q) - 0.0075, np.abs((q - h) @ up - 0.014) - 0.0215, 0.006), last.lo - 0.02, last.hi + 0.02), "sole" + s, 0.0)
	b.add(limb([at(0, 0.060, 0.135), at(0, 0.052, 0.185)], [0.021, 0.019]), "shoe" + s, 0.008)        # tongue
	for i in range(5): b.add(limb([at(-0.024, 0.070 + i * 0.019, 0.110 - i * 0.0065), at(0, 0.075 + i * 0.019, 0.1175 - i * 0.0080), at(0.024, 0.070 + i * 0.019, 0.110 - i * 0.0065)], [0.0036, 0.0040, 0.0036]), "lace" + s, 0.0)
	return at


def build(quick):
	b = Body()
	b.add(ball((0, 0.006, 1.315), [0.182, 0.132, 0.165]), "torso", 0.04); b.add(ball((0, 0.000, 1.095), [0.150, 0.122, 0.175]), "torso", 0.06); b.add(ball((0, 0.008, 0.935), [0.152, 0.120, 0.105]), "torso", 0.05)
	for m in (1, -1):
		b.add(ball((m * 0.075, -0.075, 1.345), [0.080, 0.052, 0.062], rot(0, m * 14, 0)), "torso", 0.03)                       # chest
		b.add(limb([(m * 0.05, 0.03, 1.50), (m * 0.16, 0.03, 1.440)], [0.070, 0.060]), "torso", 0.05)
		for i in range(3): b.add(ball((m * 0.034, -0.112 + 0.004 * i, 1.215 - i * 0.062), [0.031, 0.018, 0.026]), "torso", 0.016)      # it is hard work, three legs
	b.add(limb([(0, 0.025, 1.40), (0, 0.030, 1.58)], [0.118, 0.120]), "torso", 0.05)
	b.add(SKULL, "head", 0.045); b.add(CHIN, "head", 0.03)
	mouth = slab((0, 0, 0), SIDE, JAW, 0.25, 0.004); b.add(mouth, "", 0.006, "-")
	b.add(limb([(0, -0.06, 1.628), (0, -0.115, 1.640), (0, -0.160, 1.646)], [0.040, 0.034, 0.021]), "tongue", 0.004)
	b.add(ball((0, -0.045, 1.655), [0.085, 0.040, 0.030]), "throat", 0.0)
	for m in (1, -1):
		e = EYE * [m, 1, 1]; lid = ball(e, ER + 0.0055); t = np.array([m * 0.42, 0.10, 1.0]); t = (t / np.linalg.norm(t)).astype(np.float32)
		b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=t: smax(l.f(q), -((q - e) @ t - 0.0145), 0.004), lid.lo, lid.hi), "lid", 0.014)
		low = np.array([m * 0.2, 0.2, -1.0]); low = (low / np.linalg.norm(low)).astype(np.float32); b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=low: smax(l.f(q), -((q - e) @ t - 0.024), 0.004), lid.lo, lid.hi), "head", 0.010)
		b.add(curve([(m * 0.026, -0.180, 1.778), (m * 0.062, -0.145, 1.796), (m * 0.086, -0.085, 1.796)], [0.009, 0.014, 0.010]), "head", 0.030)
		b.add(ball((m * 0.030, -0.252, 1.748), [0.0065, 0.009, 0.0045]), "", 0.004, "-")
	fin = [(0.06, 1.545), (0.135, 1.555), (0.205, 1.520), (0.262, 1.445), (0.285, 1.360), (0.240, 1.375), (0.185, 1.350), (0.145, 1.290), (0.05, 1.21)]
	b.add(slab((0, 0, 0), SIDE, fin, 0.013, 0.011), "fin", 0.028)
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(ball(A + [m * 0.004, 0, -0.004], [0.070, 0.068, 0.070]), "arm" + s, 0.045)
		b.add(curve([A, A * 0.55 + F * 0.45 + [0, -0.004, 0], F], [0.060, 0.056, 0.044]), "arm" + s, 0.035); b.add(ball(A * 0.55 + F * 0.45 + [0, -0.024, 0.0], [0.036, 0.034, 0.050], rot(0, -m * 46, 0)), "arm" + s, 0.03)
		b.add(curve([F, F * 0.68 + H * 0.32, H], [0.044, 0.049, 0.029]), "arm" + s, 0.02)
		o = F * 0.62 + H * 0.38; ax = (H - F) / np.linalg.norm(H - F); back = np.array([0, 1.0, 0]) - ax * ax[1]; back /= np.linalg.norm(back); Rf = np.stack([ax, back, np.cross(ax, back)], 1).astype(np.float32)
		b.add(slab(o, Rf, [(-0.085, 0.0), (-0.055, 0.052), (-0.015, 0.092), (0.030, 0.112), (0.018, 0.075), (0.030, 0.040), (0.070, 0.0)], 0.0075, 0.006), "fin", 0.018)
		hand(b, s, 1.06, 0.027)
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]
		b.add(curve([T + [0, 0.008, -0.01], T * 0.62 + K * 0.38, K + [0, -0.002, 0.01], K * 0.74 + O * 0.26 + [0, 0.014, 0], O + [0, 0, 0.09]], [0.092, 0.081, 0.057, 0.061, 0.043]), "leg" + s, 0.035)
		x = O[0]; a = math.radians(14 * m); shoe(b, s, np.array([x, 0.036, 0.0]), np.array([[math.cos(a), math.sin(a), 0], [math.sin(a), -math.cos(a), 0], [0, 0, 1]], np.float32), m)
	# the third leg
	b.add(curve([(0, 0.075, 0.955), (0, 0.165, 0.850), (0, 0.215, 0.715), (0, 0.222, 0.580), (0, 0.262, 0.440)], [0.092, 0.072, 0.056, 0.052, 0.043]), "tail", 0.05)
	c, q = math.cos(math.radians(35)), math.sin(math.radians(35)); shoe(b, "T", np.array([0, 0.350, 0.305]), np.array([[1, 0, 0], [0, -c, -q], [0, -q, c]], np.float32), 0)
	b.add(Prim(lambda q: -q[..., 2], (-1, -1, -0.2), (1, 1, 0.012)), "", 0.004, "&")
	v, f = b.mesh(0.0045 if quick else 0.0030)

	def skin(p):
		x, y, z = p.axis(0), p.axis(1), p.axis(2); ax = p.math("ABSOLUTE", x); n = p.noise(9, 4); fine = p.noise(230, 3); spots = p.noise(22, 3, 0.6)
		blue = p.mix(p.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), "2f5674", "4f82a6"); blue = p.mix(p.ramp(spots, [(0.56, 0.0), (0.70, 0.55)]), blue, "213f57"); white = p.mix(n, "dfe6e6", "f4f6f2")
		wob = p.mul(p.math("SUBTRACT", p.noise(14, 3), 0.5), 0.05)
		# white: belly, throat, lower jaw, underside of the snout, palms
		belly = p.math("ADD", y, p.add(p.mul(p.mul(ax, ax), 3.4), wob)); belly = p.mul(p.step(belly, -0.030, -0.052), p.mul(p.step(z, 0.86, 0.90), p.step(z, 1.50, 1.44))); body = p.math("MAXIMUM", p.step(p.attr("torso"), -14, -2), p.step(z, 1.48, 1.52)); belly = p.mul(belly, body)
		chin = p.mul(p.step(p.add(p.add(z, p.mul(y, 0.10)), p.mul(wob, 0.5)), 1.672, 1.655), p.mul(p.step(z, 1.40, 1.46), p.step(p.add(p.add(y, p.mul(p.math("SUBTRACT", z, 1.52), 0.62)), p.mul(wob, 0.7)), 0.050, 0.020))); chin = p.mul(chin, p.math("MAXIMUM", p.step(p.attr("head"), -40, -6), p.step(p.attr("torso"), -14, -2)))
		w = p.math("MAXIMUM", belly, chin); hands = p.math("MAXIMUM", p.math("MAXIMUM", p.step(p.attr("handL"), -3, 3), p.step(p.attr("handR"), -3, 3)), p.math("MAXIMUM", p.step(p.attr("fingerL"), -3, 3), p.step(p.attr("fingerR"), -3, 3)))
		nor = p.node("SeparateXYZ", {0: p.node("NewGeometry").outputs["Normal"]}); palm = p.mul(hands, p.step(p.math("MULTIPLY", nor.outputs[0], p.math("SIGN", x)), -0.15, -0.6)); w = p.math("MAXIMUM", w, palm)
		col = p.mix(w, blue, white); h = p.add(p.mul(fine, 0.00035), p.mul(spots, 0.0008)); rough = p.mixf(w, 0.34, 0.42)
		# gills
		g = p.math("FRACT", p.math("DIVIDE", p.add(p.add(y, 0.5), p.mul(p.math("POWER", p.math("SUBTRACT", z, 1.550), 2), 5.0)), 0.021)); slit = p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", g, 0.5)), 0.13, 0.04), p.mul(p.mul(p.step(y, -0.036, -0.030), p.step(y, 0.050, 0.044)), p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", z, 1.552)), 0.036, 0.029), p.step(ax, 0.085, 0.092)))); col = p.mix(slit, col, "1a1014"); h = p.add(h, p.mul(slit, -0.004))
		tip = p.step(p.attr("fin"), -3, 6); col = p.mix(p.mul(tip, 0.45), col, "203c53")
		# mouth
		mo = p.step(p.attr("mouth"), -0.4, 0.5); gum = p.mix(p.noise(40, 2), "7c1f26", "a83a3f"); deep = p.step(y, -0.10, -0.05); gum = p.mix(deep, gum, "2a0709"); col = p.mix(mo, col, gum); rough = p.mixf(mo, rough, 0.25); t = p.math("MAXIMUM", p.step(p.attr("tongue"), -0.2, 0.3), 0.0); col = p.mix(t, col, p.mix(p.noise(120, 2), "b8525a", "d98287")); th = p.step(p.attr("throat"), -0.2, 0.3); col = p.mix(th, col, "240608"); rough = p.mixf(t, rough, 0.28)
		# sneakers
		for s in "LRT":
			u = p.step(p.attr("shoe" + s), -0.4, 0.4); so = p.step(p.attr("sole" + s), -0.3, 0.3); la = p.step(p.attr("lace" + s), -0.2, 0.3)
			lx, ly, lz = [p.node("VectorMath", {0: p.node("VectorMath", {0: p.pos(), 1: tuple(float(a) for a in SHOE[s][0])}, operation="SUBTRACT").outputs[0], 1: tuple(float(a) for a in SHOE[s][1][:, i])}, operation="DOT_PRODUCT").outputs["Value"] for i in range(3)]
			mesh = p.cells(330); cl = p.mix(p.noise(60, 2), "0f4fc4", "2a78ea"); toe = p.step(ly, 0.150, 0.156); toe = p.math("MAXIMUM", toe, p.mul(p.step(ly, 0.028, 0.020), p.step(lz, 0.125, 0.119))); cl = p.mix(toe, cl, p.mix(p.noise(50, 2), "0b3a94", "134bb4"))
			wave = p.math("SUBTRACT", lz, p.math("ADD", 0.066, p.mul(p.math("SINE", p.mul(ly, 62)), 0.011))); side = p.step(p.math("ABSOLUTE", lx), 0.026, 0.032); mark = p.mul(p.mul(p.step(p.math("ABSOLUTE", wave), 0.0078, 0.0062), side), p.mul(p.step(ly, 0.022, 0.027), p.step(ly, 0.140, 0.135))); cl = p.mix(mark, cl, "f6f8fa"); collar = p.step(lz, 0.146, 0.150); cl = p.mix(collar, cl, "f2f4f6")
			seam = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", ly, 0.153)), 0.0022, 0.0008); hs = p.add(p.mul(mesh, 0.0005), p.add(p.mul(seam, -0.0012), p.mul(mark, 0.0010)))
			sc = p.mix(p.noise(30, 3), "dcdcd6", "f7f7f3"); line = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", lz, 0.027)), 0.0014, 0.0004); sc = p.mix(line, sc, "2a78ea"); sc = p.mix(p.step(lz, 0.008, 0.003), sc, "77705f")
			col = p.mix(u, col, cl); col = p.mix(so, col, sc); col = p.mix(la, col, "f4f5f7"); k = p.math("MAXIMUM", u, p.math("MAXIMUM", so, la)); rough = p.mixf(k, rough, 0.48); h = p.mixf(k, h, hs)
		return col, rough, 0.0, h
	high = obj("shark", v, f, Paint("skin", skin).m)
	masks(high, b, ["torso", "head", "fin", "handL", "handR", "fingerL", "fingerR", "tongue", "throat", "lid"] + [k + s for k in ("shoe", "sole", "lace") for s in "LRT"], {"mouth": mouth})
	extra = []
	for m, s in ((1, "L"), (-1, "R")):
		extra.append((eye("eye" + s, EYE * [m, 1, 1], ER, LOOK * [m, 1, 1], Paint("eye" + s, eye_paint(tuple(EYE), tuple(LOOK * [0.80, 1, 1] + [0, 0, -0.02]), "1e6fae", "06131f", 0.46, 0.25)).m), "Head"))
	# teeth along both jaws, set where the skin of the jaw is
	enamel = Paint("teeth", lambda p: (p.mix(p.step(p.attr("along"), 0.0, 0.5), "cbb691", "f8f5ea"), 0.2, 0.0, None)); teeth = []
	for body, zf, d, n, size in ((SKULL, lambda y: np.interp(-y, [0.058, 0.15, 0.30], [1.640, 1.676, 1.699]), -1, 17, 0.026), (CHIN, lambda y: np.interp(-y, [0.058, 0.15, 0.26], [1.640, 1.642, 1.640]), 1, 13, 0.022)):
		for i in range(n):
			a = math.radians(-104 + 208 * i / (n - 1)); dr = np.array([math.sin(a), -math.cos(a), 0]); o = np.array([0, -0.115, 0]); r = 0.0
			while r < 0.2:
				q = o + dr * r; q[2] = zf(q[1])
				if body.f(np.array(q, np.float32)[None])[0] > -0.012: break
				r += 0.001
			big = size * (1.0 + 0.25 * math.cos(a) + (0.12 if i % 2 else -0.06)); q[2] -= d * 0.004; t = np.array([dr[1], -dr[0], 0]); w = big * 0.36
			base = [q + t * w, q + dr * w * 0.45, q - t * w, q - dr * w * 0.45]; top = q + np.array([0, 0, d * big]) - dr * big * 0.12; mid = [q + (c - q) * 0.72 + np.array([0, 0, d * big * 0.45]) for c in base]
			vs = np.array(base + mid + [top]); fs = [[j, (j + 1) % 4, (j + 1) % 4 + 4, j + 4] for j in range(4)] + [[j + 4, (j + 1) % 4 + 4, 8, 8] for j in range(4)]
			if d < 0: fs = [x[::-1] for x in fs]
			me = bpy.data.meshes.new("tooth"); me.from_pydata([tuple(x) for x in vs], [], [list(dict.fromkeys(x)) for x in fs]); me.update(); me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), True)); ob = bpy.data.objects.new("tooth", me); bpy.context.scene.collection.objects.link(ob); me.materials.append(enamel.m); attr(ob, "along", [0] * 4 + [0.5] * 4 + [1]); teeth.append(ob)
	extra.append((join("teeth", teeth), "Head"))
	b2 = Body(); names = {"fin": None, "tongue": "head", "throat": "head", "lid": "head", "tail": "pelvis"}
	for it in b.items:
		if it[3] != "+": continue
		t = it[1]
		if t[:4] in ("shoe", "sole", "lace"): t = "pelvis" if t[4] == "T" else "foot" + t[4]
		elif t == "fin": x = (it[0].lo[0] + it[0].hi[0]) / 2; t = "chest" if abs(x) < 0.1 else ("handL" if x > 0 else "handR"); t = {"handL": "armL", "handR": "armR"}.get(t, t)
		else: t = names.get(t, t)
		b2.items.append((it[0], t, *it[2:]))
	keep = lambda q: np.clip(np.where((q[:, 2] > 1.55) & (q[:, 1] < -0.02), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + np.where(q[:, 2] < 0.19, 0.35, 0) + 0.12, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.38, 1.5, np.where((verts(o)[:, 2] > 1.56) & (verts(o)[:, 1] < 0.0), 1.35, 0.9)) if o.name.startswith("shark") else 1.0
	return dict(high=high, tris=9200, keep=keep, weigh=lambda q: weigh(q, b2, 0.012), extra=extra, roomy=roomy)


SHOE = {}
for _s, _m in (("L", 1), ("R", -1)):
	_a = math.radians(14 * _m); SHOE[_s] = (np.array([_m * 0.117, 0.036, 0.0]), np.array([[math.cos(_a), math.sin(_a), 0], [math.sin(_a), -math.cos(_a), 0], [0, 0, 1]]))
_c, _q = math.cos(math.radians(35)), math.sin(math.radians(35)); SHOE["T"] = (np.array([0, 0.350, 0.305]), np.array([[1, 0, 0], [0, -_c, -_q], [0, -_q, _c]]))
