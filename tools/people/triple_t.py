"""TRIPLE T: a log with a face that drums on people's doors at night. Brought his bat."""
import numpy as np
from kit import *
from parts import *

NAME = "triplet"
SQ = 0.90          # the log is a little flatter from front to back
AT = np.array([0, 0.012, 0], np.float32)


def trunk_shape(grow=0.0):
	prof = np.array([(0, 0.795), (0.150, 0.795), (0.171, 0.806), (0.180, 0.83), (0.186, 0.95), (0.192, 1.15), (0.193, 1.40), (0.187, 1.65), (0.181, 1.80), (0.176, 1.842), (0.163, 1.857), (0, 1.857)], np.float32)
	def f(q):
		l = (q - AT) / np.array([1, SQ, 1], np.float32)
		return poly(np.stack([np.sqrt(l[..., 0] ** 2 + l[..., 1] ** 2), l[..., 2]], -1), prof) * 0.95 - grow
	return Prim(f, (-0.2 - grow, -0.19 - grow, 0.78), (0.2 + grow, 0.21 + grow, 1.88))


def front(x, z, out=0.0):
	"""A point on the front of the log."""
	r = np.interp(z, [0.95, 1.15, 1.40, 1.65, 1.80], [0.186, 0.192, 0.193, 0.187, 0.181]) + out
	return np.array([x, AT[1] - np.sqrt(max(r * r - x * x, 0)) * SQ, z])


EYE = front(0.067, 1.655, -0.017); ER = 0.054


def build(quick):
	b = Body(); trunk = trunk_shape()
	b.add(trunk, "torso", 0.02)
	# uneven, like something that grew
	b.add(Prim(lambda q: noise(q * np.array([1, 1, 0.35], np.float32), 13, 3) * 0.0035 + noise(q * np.array([1, 1, 0.12], np.float32), 60, 4) * 0.0011, (-0.21, -0.2, 0.78), (0.21, 0.22, 1.9)), "", 0, "~")
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(limb([A - [m * 0.05, 0, -0.01], A * 0.6 + F * 0.4, F], [0.047, 0.040, 0.036]), "arm" + s, 0.018)
		b.add(ball(F, 0.0425), "arm" + s, 0.012)
		b.add(limb([F, F * 0.4 + H * 0.6, H], [0.036, 0.034, 0.028]), "arm" + s, 0.008)
		b.add(ball(F * 0.72 + A * 0.28 + [0, -0.034, 0.0], [0.015, 0.012, 0.015]), "arm" + s, 0.014)       # knots
		b.add(ball(F * 0.45 + H * 0.55 + [0, 0.03, 0.012], [0.013, 0.011, 0.014]), "arm" + s, 0.014)
		hand(b, s, 1.0, 0.026)
		T, C, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]
		b.add(limb([T + [0, 0.005, -0.02], T * 0.5 + C * 0.5, C], [0.074, 0.062, 0.049]), "leg" + s, 0.02)
		b.add(ball(C + [0, -0.006, 0], [0.055, 0.057, 0.055]), "leg" + s, 0.012)
		b.add(limb([C, C * 0.55 + O * 0.45, O + [0, 0, 0.03]], [0.049, 0.050, 0.040]), "leg" + s, 0.01)
		b.add(ball(C * 0.4 + O * 0.6 + [m * 0.04, -0.012, 0], [0.013, 0.016, 0.017]), "leg" + s, 0.014)
		x = O[0]
		b.add(limb([(x - m * 0.002, 0.052, 0.046), (x + m * 0.012, -0.045, 0.050), (x + m * 0.033, -0.150, 0.040)], [0.050, 0.054, 0.052]), "foot" + s, 0.025)
	# the face
	for m in (1, -1):
		e = EYE * [m, 1, 1]
		lid = ball(e, ER + 0.0065); tilt = np.array([m * 0.30, -0.22, 1.0]); tilt /= np.linalg.norm(tilt)
		b.add(Prim(lambda q, l=lid, e=e, t=tilt.astype(np.float32): smax(l.f(q), -((q - e.astype(np.float32)) @ t - 0.014), 0.004), lid.lo, lid.hi), "lid", 0.012)
		low = np.array([m * 0.12, 0.05, -1.0]); low /= np.linalg.norm(low)
		b.add(Prim(lambda q, l=lid, e=e, t=low.astype(np.float32): smax(l.f(q), -((q - e.astype(np.float32)) @ t - 0.036), 0.004), lid.lo, lid.hi), "lid", 0.010)
		b.add(curve([front(m * 0.018, 1.712, 0.022), front(m * 0.066, 1.732, 0.026), front(m * 0.125, 1.738, 0.012)], [0.0165, 0.0165, 0.009]), "brow", 0.004)
	b.add(limb([front(0, 1.603, -0.03), front(0.003, 1.594, 0.078)], [0.030, 0.0235]), "nose", 0.016)
	b.add(slab(front(0.003, 1.594, 0.115), aim((0, -1, -0.08)), [(-0.05, -0.05), (0.05, -0.05), (0.05, 0.05), (-0.05, 0.05)], 0.0245), "", 0.003, "-")
	mouth = slab((0, -0.17, 1.532), FACING, smile(0.0, 0.088), 0.085, 0.004)
	b.add(mouth, "", 0.007, "-")
	inner = trunk_shape(-0.0085); teeth = slab((0, -0.17, 1.532), FACING, smile(-0.003, 0.092), 0.085)
	tooth = b.add(Prim(lambda q: smax(smax(inner.f(q), teeth.f(q), 0.002), 0.0015 - np.abs((q[..., 2] - 1.532) - 0.028 * (q[..., 0] / 0.088) ** 2 + 0.024 * (1 - (q[..., 0] / 0.088) ** 2)), 0.003), teeth.lo, teeth.hi), "teeth", 0.0)
	# strap of the bat
	n = np.array([0.66, 0.0, -0.75], np.float32); n /= np.linalg.norm(n); band = trunk_shape(0.0065)
	b.add(Prim(lambda q: smax(band.f(q), np.abs((q - V(0, 0, 1.225)) @ n) - 0.021, 0.004), (-0.22, -0.2, 0.95), (0.22, 0.22, 1.5)), "strap", 0.0)
	floor(b)
	v, f = b.mesh(0.0045 if quick else 0.0030)

	def wood(p):
		"""Grain along every part, pale rings where it is cut, rough bark at both ends."""
		g = lambda turn: (p.noise(1.0, 7, 0.62, p.pos((95, 95, 4.5), turn), 0.35), p.noise(1.0, 3, 0.5, p.pos((20, 20, 1.3), turn), 0.6), p.noise(1.0, 2, 0.4, p.pos((38, 38, 1.7), turn), 0.8))
		G = g(None); L = g((0, 45, 0)); R = g((0, -45, 0)); al = p.step(p.attr("armL"), -6, 6); ar = p.step(p.attr("armR"), -6, 6)
		fine, broad, crack = [p.mixf(ar, p.mixf(al, a, c), d) for a, c, d in zip(G, L, R)]
		col = p.ramp(fine, [(0.25, "5a3318"), (0.45, "8f5a30"), (0.60, "a96f3f"), (0.8, "c78d57")])
		col = p.mix(p.ramp(broad, [(0.38, 0.0), (0.70, 0.6)]), col, "6b3c1c")
		line = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", crack, 0.52)), 0.009, 0.001)
		col = p.mix(p.mul(line, 0.62), col, "2c170a")
		h = p.add(p.mul(fine, 0.0016), p.mul(line, -0.0022))
		# bark
		z = p.axis(2); ragged = p.add(z, p.mul(p.math("SUBTRACT", p.noise(26, 3), 0.5), 0.085)); body = p.step(p.attr("torso"), -2, 1)
		bark = p.mul(p.math("MAXIMUM", p.step(ragged, 1.782, 1.796), p.step(ragged, 0.880, 0.868)), body); bark = p.mul(bark, p.step(z, 1.856, 1.850))
		bark = p.math("MAXIMUM", bark, p.step(p.attr("brow"), -0.6, 0.6)); bark = p.math("MAXIMUM", bark, p.mul(p.math("MAXIMUM", p.step(p.attr("footL"), -1, 1), p.step(p.attr("footR"), -1, 1)), p.step(p.add(z, p.mul(p.noise(40, 2), 0.02)), 0.082, 0.074)))
		plate = p.cells(1.0, p.pos((44, 44, 15)), "DISTANCE_TO_EDGE"); bn = p.noise(60, 5, 0.65)
		bc = p.mix(p.ramp(bn, [(0.3, 0.0), (0.7, 1.0)]), "2f1c10", "5d3d27"); bc = p.mix(p.step(plate, 0.11, 0.0), bc, "150b05")
		col = p.mix(bark, col, bc); h = p.mixf(bark, h, p.add(p.mul(p.step(plate, 0.0, 0.2), 0.0052), p.mul(bn, 0.003)))
		# rings on the top, and on the end of the nose
		q = p.node("SeparateXYZ", {0: p.pos((1, 1 / SQ, 1), shift=(-0.012, 0, 0))}); r = p.math("SQRT", p.add(p.mul(q.outputs[0], q.outputs[0]), p.mul(q.outputs[1], q.outputs[1])))
		wave = p.math("SINE", p.mul(p.add(r, p.mul(p.noise(9, 3), 0.02)), 520)); cut = p.mul(p.mul(p.step(z, 1.8545, 1.8565), p.step(r, 0.172, 0.166)), body)
		n = p.math("SQRT", p.add(p.math("POWER", p.math("SUBTRACT", p.axis(0), 0.003), 2), p.math("POWER", p.math("SUBTRACT", z, 1.590), 2))); wn = p.math("SINE", p.mul(n, 1500))
		tip = p.mul(p.step(p.attr("nose"), -1, 1), p.step(p.axis(1), float(front(0, 1.594, 0.0885)[1]) + 0.0035, float(front(0, 1.594, 0.0885)[1]) + 0.0015))
		rings = p.ramp(p.math("MULTIPLY_ADD", p.mixf(tip, wave, wn), 0.5, 0.5), [(0.0, "9c6433"), (0.5, "d7a469"), (1.0, "e7bd88")])
		both = p.math("MAXIMUM", cut, tip); col = p.mix(both, col, rings); h = p.mixf(both, h, p.mul(p.mixf(tip, wave, wn), 0.0006))
		# mouth and teeth
		t = p.step(p.attr("teeth"), 0.2, 0.7); x = p.axis(0)
		gap = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.math("DIVIDE", p.add(x, 0.5), 0.0215)), 0.5)), 0.455, 0.49)
		tc = p.mix(p.noise(30, 3), "e9dcc0", "fbf5e4"); tc = p.mix(p.mul(gap, 0.9), tc, "6f4a2b"); deep = p.step(p.attr("mouth"), -0.6, 0.4)
		col = p.mix(deep, col, "3a0f0b"); col = p.mix(t, col, tc); h = p.mixf(t, h, p.mul(gap, -0.0025))
		# strap
		s = p.step(p.attr("strap"), -0.3, 0.3); lc = p.mix(p.noise(70, 4), "2b1a12", "4a2f20")
		across = p.math("ABSOLUTE", p.math("SUBTRACT", p.node("VectorMath", {0: p.pos(), 1: tuple(float(a) for a in n_strap)}, operation="DOT_PRODUCT").outputs["Value"], float(1.225 * n_strap[2])))
		seam = p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", across, 0.0165)), 0.0016, 0.0006), 1.0); lc = p.mix(p.mul(seam, 0.7), lc, "c9a878")
		col = p.mix(s, col, lc); h = p.mixf(s, h, p.add(p.mul(p.noise(260, 2), 0.0006), p.mul(seam, -0.0009)))
		rough = p.ramp(fine, [(0.2, 0.72), (0.8, 0.5)]); rough = p.mixf(bark, rough, 0.92); rough = p.mixf(t, rough, 0.22); rough = p.mixf(s, rough, 0.55); rough = p.mixf(both, rough, 0.7)
		return col, rough, 0.0, h
	n_strap = n
	high = obj("log", v, f, Paint("wood", wood).m)
	masks(high, b, ["torso", "armL", "armR", "brow", "nose", "strap", "footL", "footR", "lid"], {"teeth": tooth, "mouth": mouth})
	extra = []
	for m, s in ((1, "L"), (-1, "R")):
		extra.append((eye("eye" + s, EYE * [m, 1, 1], ER, (m * -0.02, -1, 0.0), Paint("eye" + s, eye_paint(tuple(EYE), (-0.10, -1, -0.02), "7a4a1e", "2a1407", 0.50, 0.27)).m), fixed(400, "Head")))
	# a sprout on the head: he is not dead wood yet
	def green(p):
		v = p.noise(70, 4); q = p.math("ABSOLUTE", p.attr("vein")); rib = p.step(q, 0.10, 0.02)
		return p.mix(p.mul(rib, 0.7), p.ramp(v, [(0.3, "3f7d22"), (0.7, "74b83a")]), "c9e58a"), 0.45, 0.0, p.mul(rib, -0.0008)
	gm = Paint("green", green)
	stem = [(0.035, 0.0, 1.85), (0.037, -0.002, 1.885), (0.030, -0.006, 1.915)]
	st = tube("stem", stem, [0.0055, 0.0042, 0.003], 7, gm.m); attr(st, "vein", np.ones(len(st.data.vertices))); leaf = [st]
	for turn, size, up in ((35, 0.088, 0.55), (200, 0.066, 0.75)):
		vs, fs, vein = [], [], []; a = math.radians(turn); d = np.array([math.cos(a), math.sin(a) * 0.9, 0]); side = np.array([-d[1], d[0], 0]); n1, n2 = 9, 5
		for i in range(n1):
			t = i / (n1 - 1); w = size * 0.36 * math.sin(math.pi * min(1, t * 0.93 + 0.05)) ** 0.8; p0 = np.array(stem[-1]) + d * size * t + np.array([0, 0, size * (up * t - 0.75 * t * t)])
			for j in range(n2):
				u = j / (n2 - 1) * 2 - 1; vs.append(p0 + side * w * u + np.array([0, 0, abs(u) * w * 0.45])); vein.append(u)
		for i in range(n1 - 1):
			for j in range(n2 - 1): k = i * n2 + j; fs.append([k, k + 1, k + n2 + 1, k + n2])
		k = len(vs); fs += [[q + k for q in x[::-1]] for x in fs]; vs += [x - np.array([0, 0, 0.0012]) for x in vs]; o = obj("leaf", np.array(vs), fs, gm.m); attr(o, "vein", vein * 2); leaf.append(o)
	leaf = join("sprout", leaf); extra.append((leaf, fixed(400, "Head")))
	# the bat on his back
	def bat(p):
		g = p.noise(1.0, 6, 0.6, p.pos((90, 90, 5), (0, 23, 0)), 0.3); t = p.attr("along"); c = p.ramp(g, [(0.3, "c08a4c"), (0.7, "e3b87a")]); tape = p.step(t, 0.262, 0.258)
		w = p.math("SINE", p.mul(t, 560)); c = p.mix(tape, c, p.mix(p.ramp(w, [(0.0, 0.0), (0.3, 1.0)]), "0c0c0d", "2a2a2c")); ringm = p.mul(p.step(t, 0.505, 0.507), p.step(t, 0.517, 0.515)); c = p.mix(ringm, c, "7a1410")
		return c, p.mixf(tape, 0.3, 0.75), 0.0, p.mixf(tape, p.mul(g, 0.0004), p.mul(w, 0.0008))
	lo, hi = np.array([0.175, 0.226, 0.93]), np.array([-0.150, 0.226, 1.67]); ln = np.linalg.norm(hi - lo)
	prof = [(0.0, 0.0), (0.020, 0.0), (0.024, 0.006), (0.024, 0.014), (0.0145, 0.026), (0.0125, 0.06), (0.0125, 0.24), (0.0165, 0.36), (0.026, 0.50), (0.0335, 0.62), (0.0345, 0.74), (0.031, 0.785), (0.018, 0.803), (0.0, 0.806)]
	o = revolve("bat", [(r, z * ln / 0.806) for r, z in prof], lo, aim(hi - lo), 18, Paint("bat", bat).m); attr(o, "along", (verts(o) - lo) @ ((hi - lo) / ln)); extra.append((o, fixed(400, "Spine2")))

	def bend(q):
		"""The log is stiff around the face: neck and head bones take over below the mouth."""
		keep = {k: B[k].copy() for k in ("Spine2", "Neck", "Head")}
		B["Spine2"][2], B["Neck"][2], B["Head"][2] = 1.20, 1.31, 1.41
		w = weigh(q, b2, 0.012); B.update(keep)
		return w
	b2 = Body()
	for it in b.items:
		if it[3] != "+": continue
		tag = {"lid": "torso", "brow": "torso", "nose": "torso", "teeth": "torso", "strap": "torso"}.get(it[1], it[1]); b2.items.append((it[0], tag, *it[2:]))
	keep = lambda q: np.clip(np.where((q[:, 2] > 1.44) & (q[:, 1] < -0.06), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + 0.15, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.40, 1.5, np.where((verts(o)[:, 2] > 1.44) & (verts(o)[:, 1] < -0.05), 1.25, 0.9)) if o.name.startswith("log") else {"bat": 0.7}.get(o.name, 1.0)
	return dict(high=high, tris=8200, keep=keep, weigh=bend, extra=extra, roomy=roomy)
