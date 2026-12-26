"""CHIMPANZINI: a chimp who grew out of a banana, or the other way round. Nobody dares to ask."""
import numpy as np
from kit import *
from parts import *

NAME = "chimpanzini"
EYE = np.array([0.0345, -0.1045, 1.722]); ER = 0.0225
FUR = lambda q, d, a: noise(q * np.array(d, np.float32), 1.0, 11) * a


def banana_r(z): return float(np.interp(z, [0.80, 0.86, 0.95, 1.10, 1.25, 1.38, 1.47, 1.53], [0.03, 0.105, 0.150, 0.172, 0.178, 0.170, 0.150, 0.118]))


def build(quick):
	b = Body()
	core = limb([(0, 0.012 - 0.03 * math.sin((z - 0.8) / 0.73 * math.pi), z) for z in np.linspace(0.835, 1.505, 14)], [banana_r(z) for z in np.linspace(0.835, 1.505, 14)])
	def five(q):      # a banana has edges
		a = np.arctan2(q[..., 1] + 0.01, q[..., 0]); return core.f(q) * 0.92 - 0.0065 * np.cos(5 * a + math.pi / 2) * np.clip((q[..., 2] - 0.85) * 12, 0, 1)
	b.add(Prim(five, core.lo - 0.01, core.hi + 0.01), "banana", 0.02)
	b.add(limb([(0, 0.006, 1.47), (0, 0.004, 1.535)], [0.118, 0.098]), "flesh", 0.012)
	# head
	b.add(limb([(0, 0.012, 1.50), (0, 0.004, 1.64)], [0.066, 0.070]), "fur", 0.02)
	b.add(ball((0, 0.012, 1.728), [0.094, 0.108, 0.104]), "fur", 0.02); b.add(ball((0, 0.02, 1.665), [0.090, 0.090, 0.075]), "fur", 0.03)
	for m in (1, -1):
		b.add(ball((m * 0.070, -0.020, 1.640), [0.034, 0.040, 0.052], rot(0, m * 12, 0)), "fur", 0.025)       # whiskers on the cheeks
		b.add(ball((m * 0.112, 0.020, 1.712), [0.034, 0.013, 0.044], rot(0, m * 14, m * 24)), "ear", 0.010); b.add(ball((m * 0.121, 0.003, 1.712), [0.022, 0.012, 0.030], rot(0, m * 14, m * 24)), "", 0.008, "-")
	b.add(ball((0, -0.068, 1.712), [0.066, 0.040, 0.050]), "face", 0.018)
	b.add(curve([(-0.066, -0.076, 1.746), (-0.036, -0.102, 1.759), (0, -0.101, 1.752), (0.036, -0.102, 1.759), (0.066, -0.076, 1.746)], [0.012, 0.0165, 0.0145, 0.0165, 0.012]), "face", 0.012)
	b.add(ball((0, -0.092, 1.645), [0.066, 0.064, 0.050]), "face", 0.022); b.add(ball((0, -0.088, 1.612), [0.050, 0.050, 0.032]), "face", 0.02)
	b.add(ball((0, -0.128, 1.690), [0.022, 0.020, 0.013]), "face", 0.014)
	for m in (1, -1): b.add(ball((m * 0.0095, -0.150, 1.686), [0.0050, 0.010, 0.0042], rot(0, m * 24, 0)), "", 0.003, "-")
	for m in (1, -1):
		e = EYE * [m, 1, 1]; lid = ball(e, ER + 0.0045); t = np.array([m * 0.10, -0.25, 1.0]); t = (t / np.linalg.norm(t)).astype(np.float32)
		b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=t: smax(l.f(q), -((q - e) @ t - 0.0095), 0.003), lid.lo, lid.hi), "face", 0.006)
		low = np.array([m * 0.1, 0.1, -1.0]); low = (low / np.linalg.norm(low)).astype(np.float32); b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=low: smax(l.f(q), -((q - e) @ t - 0.0125), 0.003), lid.lo, lid.hi), "face", 0.006)
	grin = slab((0, -0.12, 1.640), FACING, smile(0.0, 0.052, 0.052, 0.019, 0.026), 0.075, 0.003); b.add(grin, "", 0.005, "-")
	muzzle = ball((0, -0.092, 1.645), [0.060, 0.0580, 0.046]); tooth = b.add(Prim(lambda q: smax(smax(muzzle.f(q), slab((0, -0.12, 1.640), FACING, smile(-0.002, 0.056, 0.052, 0.019, 0.026), 0.075).f(q), 0.002), 0.0011 - np.abs((q[..., 2] - 1.640) - 0.019 * (q[..., 0] / 0.052) ** 2 + 0.0115 * (1 - (q[..., 0] / 0.052) ** 2)), 0.002), grin.lo, grin.hi), "teeth", 0.0)
	# arms and legs
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(curve([A - [m * 0.055, 0, -0.006], A, A * 0.5 + F * 0.5, F, F * 0.65 + H * 0.35, H], [0.052, 0.060, 0.052, 0.043, 0.044, 0.030]), "arm" + s, 0.02)
		hand(b, s, 1.06, 0.027)
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]; x = O[0]
		b.add(curve([T + [0, 0.008, -0.01], T * 0.6 + K * 0.4, K, K * 0.7 + O * 0.3 + [0, 0.014, 0], O + [0, 0.004, 0.02], O + [0, 0.004, -0.04]], [0.082, 0.071, 0.054, 0.056, 0.038, 0.036]), "leg" + s, 0.025)
		b.add(curve([(x - m * 0.003, 0.050, 0.034), (x + m * 0.004, -0.010, 0.040), (x + m * 0.016, -0.080, 0.032)], [0.036, 0.040, 0.038]), "foot" + s, 0.025); sole = b.items[-1][0]
		for i, (dx, l) in enumerate(((-0.030, 0.050), (-0.010, 0.062), (0.011, 0.060), (0.031, 0.050))): x0 = x + m * (0.020 + dx); b.add(curve([(x0, -0.090, 0.028), (x0 + m * dx * 0.12, -0.115 - l * 0.35, 0.026), (x0 + m * dx * 0.2, -0.115 - l, 0.014)], [0.0145, 0.0125, 0.0105]), "foot" + s, 0.012, base=sole)
		b.add(curve([(x - m * 0.026, -0.030, 0.024), (x - m * 0.054, -0.070, 0.024), (x - m * 0.062, -0.108, 0.016)], [0.018, 0.0155, 0.0125]), "foot" + s, 0.014, base=sole)
	# tufts: long soft bumps that follow the hair
	hairy = Prim(lambda q: (np.abs(q[..., 0]) > 0.16) * noise(q @ rot(0, 45, 0) * np.where(q[..., :1] > 0, 1, 1), 34, 5) * 0.0030 + (q[..., 2] > 1.60) * noise(q * np.array([1, 1, 0.5], np.float32), 42, 6) * 0.0034 + (q[..., 2] < 0.84) * noise(q * np.array([1, 1, 0.35], np.float32), 38, 7) * 0.0032, (-0.60, -0.2, 0.08), (0.60, 0.2, 1.9))
	b.add(Prim(lambda q: hairy.f(q) * np.clip((q[..., 1] + 0.062) * 60, 0, 1) * np.clip((0.555 - np.abs(q[..., 0])) * 40, 0, 1), hairy.lo, hairy.hi), "", 0, "~")
	floor(b)
	v, f = b.mesh(0.0045 if quick else 0.0028)

	def ape(p):
		x, y, z = p.axis(0), p.axis(1), p.axis(2); ax = p.math("ABSOLUTE", x)
		def hair(turn): return p.noise(1.0, 5, 0.6, p.pos((230, 230, 16), turn), 0.4), p.noise(1.0, 3, 0.5, p.pos((52, 52, 9), turn), 0.6)
		G = hair(None); L = hair((0, 45, 0)); R = hair((0, -45, 0)); al = p.step(x, 0.17, 0.21); ar = p.step(x, -0.17, -0.21); st, cl = [p.mixf(ar, p.mixf(al, a, c), d) for a, c, d in zip(G, L, R)]
		fur = p.mix(p.ramp(st, [(0.3, 0.0), (0.7, 1.0)]), "1d120c", "5a3a26"); fur = p.mix(p.ramp(cl, [(0.4, 0.0), (0.68, 0.6)]), fur, "120a07"); hf = p.add(p.mul(st, 0.0024), p.mul(cl, 0.0022)); col = fur; h = hf; rough = 0.72
		# skin of the face, the ears, hands and feet, with an uneven hairline
		wob = p.mul(p.math("SUBTRACT", p.noise(60, 3), 0.5), 9.0); n = p.noise(26, 4); sk = p.mix(p.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), "a9785a", "d3a482"); wr = p.noise(1.0, 4, 0.6, p.pos((60, 60, 130)))
		face = p.step(p.add(p.math("MAXIMUM", p.attr("face"), p.attr("ear")), wob), -2.5, 1.5); d = p.math("MAXIMUM", p.math("MAXIMUM", p.attr("hand"), p.attr("finger")), p.math("SUBTRACT", p.attr("foot"), p.mul(p.step(z, 0.055, 0.085), 30.0))); paw = p.step(p.add(d, wob), 1.0, 6.0); dark = p.mix(p.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), "3b2a24", "6b4c3e"); bone = p.math("MAXIMUM", face, paw)
		col = p.mix(face, col, sk); col = p.mix(paw, col, dark); h = p.mixf(bone, h, p.add(p.mul(wr, 0.0012), p.mul(p.noise(210, 2), 0.0003))); rough = p.mixf(bone, rough, 0.48)
		shade = p.math("MAXIMUM", p.step(p.dist((0.0345, -0.118, 1.722), (1, 0.7, 1)), 0.040, 0.024), p.step(p.dist((-0.0345, -0.118, 1.722), (1, 0.7, 1)), 0.040, 0.024)); col = p.mix(p.mul(p.mul(shade, face), 0.45), col, "5a3728")
		# mouth
		mo = p.step(p.attr("mouth"), -0.4, 0.4); col = p.mix(mo, col, "4a1513"); t = p.step(p.attr("teeth"), 0.2, 0.6); gap = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.math("DIVIDE", p.add(x, 0.5005), 0.0118)), 0.5)), 0.44, 0.49); col = p.mix(t, col, p.mix(p.mul(gap, 0.8), "f4ecd4", "7d5f3c")); rough = p.mixf(t, rough, 0.2); h = p.mixf(t, h, p.mul(gap, -0.0015))
		# banana
		bn = p.step(p.attr("banana"), -1.5, 1.0); m1 = p.noise(6, 4); yel = p.mix(p.ramp(m1, [(0.3, 0.0), (0.7, 1.0)]), "e3b012", "f7d23a"); green = p.step(z, 0.93, 0.85); yel = p.mix(p.mul(green, 0.55), yel, "8d9a2a"); lon = p.noise(1.0, 4, 0.6, p.pos((60, 60, 3.5)))
		freck = p.mul(p.step(p.add(p.cells(58), p.mul(p.noise(40, 2), 0.25)), 0.30, 0.20), p.step(p.noise(5.5, 2), 0.46, 0.60)); yel = p.mix(p.mul(freck, 0.85), yel, "4d2f12"); yel = p.mix(p.mul(p.ramp(lon, [(0.55, 0.0), (0.75, 1.0)]), 0.30), yel, "a8791c")
		ang = p.math("ARCTAN2", p.add(y, 0.01), x); rid = p.math("COSINE", p.math("ADD", p.mul(ang, 5.0), math.pi / 2)); yel = p.mix(p.mul(p.step(rid, 0.965, 0.995), 0.45), yel, "9a6d16"); col = p.mix(bn, col, yel); rough = p.mixf(bn, rough, 0.42); h = p.mixf(bn, h, p.add(p.mul(lon, 0.0010), p.mul(freck, -0.0004)))
		fl = p.step(p.attr("flesh"), -0.6, 0.6); pulp = p.noise(1.0, 4, 0.6, p.pos((90, 90, 9))); col = p.mix(fl, col, p.mix(pulp, "e8d6a2", "fbf2d2")); rough = p.mixf(fl, rough, 0.55); h = p.mixf(fl, h, p.mul(pulp, 0.0014))
		return col, rough, 0.0, h
	high = obj("chimp", v, f, Paint("ape", ape).m)
	masks(high, b, ["banana", "flesh", "face", "ear", "hand", "finger", "foot"], {"teeth": tooth, "mouth": grin})
	extra = []
	for m, s in ((1, "L"), (-1, "R")): extra.append((eye("eye" + s, EYE * [m, 1, 1], ER, (m * 0.08, -1, 0.0), Paint("eye" + s, eye_paint(tuple(EYE), (0.0, -1, 0.0), "8a4a18", "1c0d05", 0.62, 0.30, "e9dfd0", 0.55)).m, 16), "Head"))
	# the peel hangs open around his neck
	def peel(p):
		sd = p.step(p.attr("side"), 0.4, 0.6); ac = p.math("ABSOLUTE", p.attr("across")); al = p.attr("along"); n = p.noise(1.0, 4, 0.6, p.pos((70, 70, 12))); inn = p.mix(n, "ecdca8", "fbf4d8"); inn = p.mix(p.mul(p.step(p.noise(1.0, 2, 0.5, p.pos((150, 150, 9))), 0.55, 0.7), 0.35), inn, "c9ae6a"); m1 = p.noise(9, 4); out = p.mix(m1, "e0ab10", "f7d23a"); fr = p.mul(p.step(p.cells(62), 0.30, 0.20), p.step(p.noise(7, 2), 0.46, 0.60)); out = p.mix(p.mul(fr, 0.85), out, "4d2f12"); out = p.mix(p.mul(p.step(ac, 0.06, 0.0), 0.4), out, "9a6d16")
		c = p.mix(sd, out, inn); c = p.mix(p.mul(p.step(al, 0.90, 0.99), 0.9), c, "4a2f14"); c = p.mix(p.mul(p.step(ac, 0.90, 0.99), 0.55), c, "c98f18"); return c, p.mixf(sd, 0.42, 0.6), 0.0, p.mul(n, 0.0009)
	pm = Paint("peel", peel); flaps = []
	for a, size, w0 in ((-62, 0.72, 0.062), (-118, 0.72, 0.062), (38, 0.95, 0.070), (90, 1.12, 0.074), (142, 0.95, 0.070)):
		r = math.radians(a); d = np.array([math.cos(r), math.sin(r), 0]); prof = [(0.108, 1.475), (0.128, 1.512), (0.152, 1.538), (0.182, 1.545), (0.212, 1.530), (0.236, 1.494), (0.250, 1.446), (0.254, 1.396)]
		line = [np.array([0, 0.006, 0]) + d * (0.108 + (q - 0.108) * (0.62 + 0.38 * size)) + [0, 0, 1.475 + (z - 1.475) * (size if z < 1.5 and q > 0.2 else 1.0) + 0.0] for q, z in prof]; wide = [w0 * k for k in (0.92, 1.0, 1.0, 0.95, 0.84, 0.66, 0.42, 0.12)]
		ups = [np.array(line[min(i + 1, 7)]) - np.array(line[max(i - 1, 0)]) for i in range(8)]; s_ = np.cross([0, 0, 1.0], d); up = lambda i, u=ups, s_=s_: np.cross(s_, u[i]) * -1
		flaps.append(strip("flap", line, wide, up, pm.m, 0.0065, 5, -0.10))
	extra.append((join("peel", flaps), "Spine2"))
	# and the end of it sits on his head
	def stalk(p): t = p.attr("along"); n = p.noise(1.0, 4, 0.6, p.pos((80, 80, 10))); c = p.mix(p.step(t, 0.30, 0.62), p.mix(n, "e0ab10", "f7d23a"), p.mix(n, "8d9a2a", "b0b43c")); c = p.mix(p.step(t, 0.93, 0.97), c, "3a2412"); return c, 0.45, 0.0, p.mul(n, 0.0012)
	R = rot(-14, 10, 0); prof = [(0.066, -0.004), (0.070, 0.006), (0.060, 0.022), (0.043, 0.036), (0.027, 0.050), (0.0165, 0.068), (0.0125, 0.092), (0.0125, 0.108), (0.0145, 0.118), (0.0, 0.119)]; c0 = np.array([0.005, 0.018, 1.800]); hat = revolve("hat", prof, c0, R, 15, Paint("stalk", stalk).m); attr(hat, "along", ((verts(hat) - c0) @ R[:, 2]) / 0.119); extra.append((hat, "Head"))
	b2 = Body()
	for it in b.items:
		if it[3] == "+": b2.items.append((it[0], {"banana": "torso", "flesh": "torso", "fur": "head", "ear": "head", "face": "head", "teeth": "head"}.get(it[1], it[1]), *it[2:]))
	keep = lambda q: np.clip(np.where((q[:, 2] > 1.59) & (q[:, 1] < -0.03), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + np.where(q[:, 2] < 0.10, 0.4, 0) + 0.12, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.38, 1.5, np.where((verts(o)[:, 2] > 1.56) & (verts(o)[:, 1] < -0.02), 1.7, 0.9)) if o.name.startswith("chimp") else 0.85
	return dict(high=high, tris=8800, keep=keep, weigh=lambda q: weigh(q, b2, 0.012), extra=extra, roomy=roomy)
