"""TRIPLE T: a polished log with a carved face that drums on people's doors at night. Brought his bat."""
import numpy as np
from kit import *
from parts import *

NAME = "triplet"
SQ = 0.93          # the log is a little flatter from front to back
AT = np.array([0, 0.014, 0], np.float32)
PROF = [(0, 0.770), (0.142, 0.770), (0.158, 0.7745), (0.1665, 0.788), (0.1690, 0.86), (0.1720, 1.0), (0.1740, 1.2), (0.1750, 1.45), (0.1750, 1.72), (0.1742, 1.858), (0.1715, 1.877), (0.1625, 1.889), (0.146, 1.893), (0, 1.893)]


def trunk_shape(grow=0.0):
	g = table(np.array(PROF, np.float32))
	def f(q):
		l = (q - AT) / np.array([1, SQ, 1], np.float32)
		return g(np.sqrt(l[..., 0] ** 2 + l[..., 1] ** 2), l[..., 2]) * 0.96 - grow
	return Prim(f, (-0.18 - grow, -0.17 - grow, 0.76), (0.18 + grow, 0.19 + grow, 1.90))


def front(x, z, out=0.0):
	"""A point on the front of the log."""
	r = np.interp(z, [0.86, 1.0, 1.2, 1.45, 1.72, 1.858], [0.1690, 0.1720, 0.1740, 0.1750, 0.1750, 0.1742]) + out
	return np.array([x, AT[1] - np.sqrt(max(r * r - x * x, 0)) * SQ, z])


ER = 0.0535
EYE = front(0.0735, 1.690, -0.0285)
LOOK = np.array([0.20, -1.0, -0.01])


def build(quick):
	b = Body(); trunk = trunk_shape()
	b.add(trunk, "torso", 0.0)
	b.add(Prim(lambda q: noise(q * np.array([1, 1, 0.10], np.float32), 42, 4) * 0.0006, (-0.2, -0.2, 0.75), (0.2, 0.22, 1.92)), "", 0, "~")
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(limb([(m * 0.150, 0.018, 1.440), A], [0.030, 0.031]), "arm" + s, 0.010)
		b.add(ball(A + [m * 0.002, 0, 0.002], 0.0345), "arm" + s, 0.010)
		b.add(limb([A, A * 0.55 + F * 0.45, F], [0.0300, 0.0265, 0.0235]), "arm" + s, 0.012)
		b.add(ball(F + [0, 0.004, 0.0], [0.0275, 0.0285, 0.0285]), "arm" + s, 0.010)
		b.add(curve([F, F * 0.7 + H * 0.3, F * 0.25 + H * 0.75, H], [0.0240, 0.0268, 0.0215, 0.0205]), "arm" + s, 0.008)
		hand(b, s, 0.98, 0.0205)
		T, C, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]
		b.add(curve([T + [0, 0.008, -0.03], T * 0.55 + C * 0.45 + [0, 0.004, 0], C + [0, 0, 0.045]], [0.058, 0.0465, 0.0405]), "leg" + s, 0.012)
		b.add(ball(C + [0, -0.008, 0.004], [0.0430, 0.0455, 0.0460]), "leg" + s, 0.016)
		b.add(ball(C + [0, -0.034, 0.006], [0.027, 0.024, 0.030]), "leg" + s, 0.012)
		b.add(curve([C + [0, 0.004, -0.03], C * 0.72 + O * 0.28 + [0, 0.010, 0], C * 0.30 + O * 0.70 + [0, 0.004, 0], O + [0, 0.002, 0.02]], [0.0375, 0.0415, 0.0315, 0.0270]), "leg" + s, 0.012)
		foot(b, s, long=1.12, big=1.16)
	# deep eye sockets under heavy brows
	for m in (1, -1):
		b.add(ball(front(m * 0.076, 1.704, 0.012), [0.064, 0.038, 0.068], rot(0, 0, m * 24)), "", 0.020, "-")
	for m in (1, -1):
		X = lambda x, z, o: front(m * x, z, o)
		b.add(curve([X(0.016, 1.727, 0.006), X(0.040, 1.768, 0.013), X(0.076, 1.789, 0.014), X(0.112, 1.777, 0.007), X(0.142, 1.742, -0.002)], [0.0085, 0.0112, 0.0115, 0.0095, 0.0045]), "brow", 0.017)
		b.add(ball(X(0.086, 1.603, -0.018), [0.056, 0.038, 0.040], rot(0, 0, m * 25)), "torso", 0.034)                  # round cheeks
	b.add(ball(front(0, 1.500, -0.024), [0.104, 0.046, 0.080]), "torso", 0.034)                                          # mouth and chin stand out as one
	b.add(ball(front(0, 1.442, -0.010), [0.050, 0.034, 0.028]), "torso", 0.030)
	for m in (1, -1): lids(b, EYE * [m, 1, 1], ER, almond(EYE * [m, 1, 1], LOOK * [m, 1, 1], 62, 46, 47, m * -5), 0.0060, "lid", 0.0055)
	# a long straight nose with wide wings
	b.add(curve([front(0, 1.760, -0.012), front(0, 1.712, 0.007), front(0, 1.640, 0.028), front(0, 1.592, 0.046)], [0.0135, 0.0125, 0.0150, 0.0200]), "nose", 0.016)
	b.add(ball(front(0, 1.582, 0.047), [0.0250, 0.0220, 0.0200]), "nose", 0.012)
	for m in (1, -1): b.add(ball(front(m * 0.0270, 1.5765, 0.026), [0.0175, 0.0230, 0.0160]), "nose", 0.013)
	for m in (1, -1): b.add(ball(front(m * 0.0165, 1.5600, 0.042), [0.0100, 0.0165, 0.0100], rot(0, 0, m * 12)), "", 0.005, "-")
	# smile folds, two lips and the dark line between them
	for m in (1, -1):
		b.add(curve([b.skin(m * x, z, 0.0025) for x, z in ((0.046, 1.590), (0.072, 1.574), (0.099, 1.548), (0.112, 1.515), (0.110, 1.488))], [0.0020, 0.0042, 0.0050, 0.0042, 0.0020]), "", 0.016, "-")
	up = lambda x: 0.036 * (abs(x) / 0.092) ** 1.8
	line = lambda xs, z, o: [b.skin(x, z + up(x), o * (1 - (abs(x) / 0.098) ** 4)) for x in xs]
	top_, low_, gap = line(np.linspace(-0.080, 0.080, 9), 1.5150, -0.0015), line(np.linspace(-0.070, 0.070, 9), 1.4915, -0.0020), None
	b.add(curve(top_, [0.0030, 0.0055, 0.0070, 0.0082, 0.0068, 0.0082, 0.0070, 0.0055, 0.0030]), "lips", 0.007)
	b.add(curve(low_, [0.0035, 0.0072, 0.0100, 0.0118, 0.0122, 0.0118, 0.0100, 0.0072, 0.0035]), "lips", 0.008)
	mouth = curve(line(np.linspace(-0.094, 0.094, 13), 1.5055, 0.0015), [0.0028, 0.0040, 0.0050, 0.0054, 0.0056, 0.0056, 0.0056, 0.0056, 0.0056, 0.0054, 0.0050, 0.0040, 0.0028]); b.add(mouth, "", 0.0035, "-")
	b.add(curve([b.skin(x, 1.4665 + 0.10 * x * x / 0.04, 0.0030) for x in (-0.045, -0.022, 0, 0.022, 0.045)], [0.0020, 0.0040, 0.0050, 0.0040, 0.0020]), "", 0.014, "-")
	floor(b)
	v, f = b.mesh(0.0042 if quick else 0.0027)

	def wood(p):
		"""Lacquered wood: long quiet grain, golden at the top and red-brown at the bottom, a few seams, burnt-in shadows in the face."""
		g = lambda turn: (p.noise(1.0, 6, 0.6, p.pos((85, 85, 3.4), turn), 0.25), p.noise(1.0, 3, 0.5, p.pos((17, 17, 0.9), turn), 0.5))
		G = g(None); L = g((0, 45, 0)); R = g((0, -45, 0)); al = p.step(p.attr("armL"), -4, 4); ar = p.step(p.attr("armR"), -4, 4)
		fine, broad = [p.mixf(ar, p.mixf(al, a, c), d) for a, c, d in zip(G, L, R)]
		z = p.axis(2); x = p.axis(0); y = p.axis(1); body = p.step(p.attr("torso"), -2, 1)
		col = p.ramp(p.step(z, 0.0, 1.9), [(0.0, "a04f1c"), (0.40, "963f12"), (0.70, "b85c19"), (1.0, "dc8d2e")])
		col = p.mix(p.mul(p.ramp(broad, [(0.36, 0.0), (0.72, 1.0)]), 0.42), col, "6f2f0e")
		col = p.mix(p.mul(p.ramp(fine, [(0.42, 1.0), (0.62, 0.0)]), 0.34), col, "5a260c"); col = p.mix(p.mul(p.ramp(fine, [(0.60, 0.0), (0.80, 1.0)]), 0.30), col, "e59a40")
		# staves: thin lines from top to bottom
		turn = p.math("DIVIDE", p.math("ARCTAN2", p.math("SUBTRACT", x, 0.004), p.math("DIVIDE", p.math("SUBTRACT", y, 0.014), SQ)), 2 * math.pi); face = p.step(p.dist((0, -0.16, 1.60), (0.95, 0.6, 0.72)), 0.150, 0.120)
		seam = p.mul(p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.mul(p.add(turn, 0.513), 13)), 0.5)), 0.012, 0.004), body), p.math("SUBTRACT", 1.0, face))
		col = p.mix(p.mul(seam, 0.55), col, "3a1606"); h = p.add(p.mul(fine, 0.00035), p.mul(seam, -0.0011))
		# burnt shadows: brows, sockets, lids, nostrils, mouth
		ax = p.math("ABSOLUTE", x); e = tuple(float(a) for a in front(0.077, 1.712, 0.004)); near = p.node("VectorMath", {0: p.node("CombineXYZ", {0: ax, 1: y, 2: z}).outputs[0], 1: e}, operation="SUBTRACT").outputs[0]
		near = p.node("VectorMath", {0: p.node("VectorMath", {0: near, 1: (1.0, 0.7, 0.92)}, operation="MULTIPLY").outputs[0]}, operation="LENGTH").outputs["Value"]
		hollow = p.mul(p.step(near, 0.082, 0.056), p.math("SUBTRACT", 1.0, p.step(p.attr("lid"), -0.6, 0.6))); col = p.mix(p.mul(hollow, p.mixf(p.step(z, 1.655, 1.735), 0.45, 0.92)), col, "2a0e05")
		col = p.mix(p.mul(p.step(p.attr("brow"), -4.5, 0.6), 0.93), col, p.mix(p.noise(1.0, 3, 0.6, p.pos((260, 260, 90))), "1c0a04", "42200f"))
		o = p.attr("open"); lid = p.step(p.attr("lid"), -0.8, 0.4); lc = p.mix(p.step(z, 1.67, 1.73), "c98a5c", "a8643a"); lc = p.mix(p.math("MAXIMUM", p.step(o, 2.2, 1.2), p.step(p.math("ABSOLUTE", p.math("SUBTRACT", o, 7.6)), 1.6, 0.7)), lc, "1f0a05"); col = p.mix(lid, col, lc)
		lp = p.step(p.attr("lips"), -1.0, 0.6); under = p.mul(p.step(p.dist(tuple(float(a) for a in front(0, 1.552, 0.030)), (0.62, 1.0, 1.0)), 0.040, 0.014), p.step(z, 1.575, 1.560)); col = p.mix(p.mul(under, 0.6), col, "35110a"); col = p.mix(p.mul(lp, 0.60), col, "cf7f43"); mo = p.step(p.attr("mouth"), -1.6, 0.5); col = p.mix(mo, col, "240a04")
		n1 = p.math("MINIMUM", p.dist(tuple(float(a) for a in front(0.016, 1.560, 0.040))), p.dist(tuple(float(a) for a in front(-0.016, 1.560, 0.040)))); nost = p.step(n1, 0.0165, 0.0105); col = p.mix(p.mul(nost, p.step(z, 1.571, 1.564)), col, "1c0803")
		# end grain on the flat top
		q = p.node("SeparateXYZ", {0: p.pos((1, 1 / SQ, 1), shift=(-0.02, 0, 0))}); r = p.math("SQRT", p.add(p.mul(q.outputs[0], q.outputs[0]), p.mul(q.outputs[1], q.outputs[1]))); wave = p.math("SINE", p.mul(p.add(r, p.mul(p.noise(8, 3), 0.018)), 430)); top = p.mul(p.step(z, 1.8885, 1.8915), body)
		col = p.mix(top, col, p.ramp(p.math("MULTIPLY_ADD", wave, 0.5, 0.5), [(0.0, "b9752f"), (0.6, "dda457"), (1.0, "ecc07c")]))
		# hands and feet: skin of wood, with creases and nails
		fold = p.attr("fold"); ln = p.math("SINE", p.mul(p.attr("ring"), 3.0)); col = p.mix(p.mul(fold, 0.30), col, "5a260c"); h = p.add(h, p.mul(p.mul(fold, ln), 0.00022)); nail = p.step(p.attr("nail"), -0.3, 0.3); col = p.mix(nail, col, p.mix(p.noise(80, 2), "e3a868", "f0c690")); col = p.mix(p.mul(p.attr("tips"), 0.25), col, "d98a45")
		rough = p.ramp(fine, [(0.2, 0.40), (0.8, 0.27)]); rough = p.mixf(lp, rough, 0.22); rough = p.mixf(nail, rough, 0.18); rough = p.mixf(top, rough, 0.5); rough = p.mixf(mo, rough, 0.6)
		return col, rough, 0.0, h
	high = obj("log", v, f, Paint("wood", wood).m)
	masks(high, b, ["torso", "armL", "armR", "brow", "nose", "lips", "lid", "nail"], {"mouth": mouth}); creases(high)
	o = [almond(EYE * [m, 1, 1], LOOK * [m, 1, 1], 62, 46, 47, m * -5)(verts(high)) for m in (1, -1)]; attr(high, "open", np.clip(np.minimum(o[0], o[1]) * 1000, -30, 30))
	extra = []
	for m, s in ((1, "L"), (-1, "R")):
		c = EYE * [m, 1, 1]; gaze = np.array([m * 0.10 - 0.07, -1, -0.03])
		extra.append((eye("eye" + s, c, ER, LOOK * [m, 1, 1], Paint("eye" + s, eye_paint(tuple(c), tuple(gaze), "4a2410", "160803", 0.60, 0.40, "fbf7ef", 0.35, False, 0.17)).m), fixed(400, "Head")))
	# the bat on his back
	def bat(p):
		g = p.noise(1.0, 6, 0.6, p.pos((80, 80, 4), (0, 23, 0)), 0.3); t = p.attr("along"); c = p.ramp(g, [(0.3, "9a5a22"), (0.7, "c98a3e")]); c = p.mix(p.step(t, 0.30, 0.0), c, "7a3a12")
		return c, 0.28, 0.0, p.mul(g, 0.0004)
	lo, hi = np.array([0.165, 0.214, 0.93]), np.array([-0.140, 0.214, 1.70]); ln = np.linalg.norm(hi - lo)
	prof = [(0.0, 0.0), (0.018, 0.0), (0.0225, 0.005), (0.0225, 0.013), (0.0150, 0.024), (0.0135, 0.06), (0.0145, 0.24), (0.0200, 0.36), (0.0290, 0.50), (0.0365, 0.62), (0.0380, 0.74), (0.0345, 0.785), (0.020, 0.803), (0.0, 0.806)]
	o = revolve("bat", [(r, z * ln / 0.806) for r, z in prof], lo, aim(hi - lo), 18, Paint("bat", bat).m); attr(o, "along", (verts(o) - lo) @ ((hi - lo) / ln)); extra.append((o, fixed(400, "Spine2")))

	def bend(q):
		"""The log is stiff around the face: neck and head bones take over below the chin."""
		keep = {k: B[k].copy() for k in ("Spine2", "Neck", "Head")}
		B["Spine2"][2], B["Neck"][2], B["Head"][2] = 1.17, 1.27, 1.36
		w = weigh(q, b2, 0.010); B.update(keep)
		return w
	b2 = Body()
	for it in b.items:
		if it[3] != "+": continue
		tag = {"lid": "torso", "brow": "torso", "nose": "torso", "lips": "torso"}.get(it[1], it[1]); b2.items.append((it[0], tag, *it[2:]))
	face = lambda q: (q[:, 2] > 1.40) & (q[:, 2] < 1.81) & (q[:, 1] < -0.06)
	keep = lambda q: np.clip(np.where(face(q), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + np.where((q[:, 2] < 0.05) & (q[:, 1] < -0.08), 0.6, 0) + 0.1, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.40, 1.4, np.where(face(verts(o)), 1.45, 0.85)) if o.name.startswith("log") else {"bat": 0.7}.get(o.name, 1.0)
	return dict(high=high, tris=10500, keep=keep, weigh=bend, extra=extra, roomy=roomy, reach=0.006)
