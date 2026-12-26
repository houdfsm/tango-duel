"""TRALALERO: a shark on three legs in sky-blue running shoes."""
import numpy as np
from kit import *
from parts import *

NAME = "tralalero"
SIDE = np.stack([V(0, 1, 0), V(0, 0, 1), V(1, 0, 0)], 1)
ER = 0.0215
LINE = ([-0.40, -0.285, -0.255, -0.20, -0.12, -0.05, 0.10], [1.664, 1.660, 1.662, 1.662, 1.650, 1.627, 1.60])          # the mouth from the side: y, z


def wide(p, k): return Prim(lambda q: p.f(q * V(1 / k, 1, 1)), p.lo * [k, 1, 1], p.hi * [k, 1, 1])


SKULL = wide(curve([(0, 0.052, 1.440), (0, 0.046, 1.560), (0, 0.000, 1.664), (0, -0.090, 1.713), (0, -0.190, 1.725), (0, -0.285, 1.724), (0, -0.365, 1.717), (0, -0.402, 1.712)], [0.135, 0.128, 0.118, 0.1005, 0.0790, 0.0535, 0.0300, 0.0140], 10), 1.12)
CHIN = wide(curve([(0, 0.020, 1.480), (0, -0.050, 1.560), (0, -0.130, 1.618), (0, -0.205, 1.648), (0, -0.245, 1.658)], [0.120, 0.099, 0.070, 0.041, 0.022], 10), 1.14)


def white(q):
	"""Centimetres inside the white underside: snout, throat and belly."""
	x, y, z = q[..., 0], q[..., 1], q[..., 2]
	head = np.interp(y, [-0.42, -0.36, -0.28, -0.20, -0.10, 0.00, 0.06], [1.706, 1.704, 1.704, 1.697, 1.672, 1.600, 1.470]) - z
	y0 = np.interp(z, [0.80, 0.95, 1.33, 1.47, 1.56], [-0.050, -0.052, -0.050, -0.020, 0.030]); c = np.interp(z, [0.95, 1.33, 1.50], [5.0, 3.4, 0.4])
	belly = np.minimum(-(y - y0 + c * x * x), z - 0.800)
	return np.where(z > 1.56, head, np.where(z < 1.48, belly, belly + (head - belly) * np.clip((z - 1.48) / 0.08, 0, 1))) * 100


def gills(q):
	"""Five slits behind the head: 0..1."""
	y, z = q[..., 1], q[..., 2]; out = 0
	for i in range(5): out = np.maximum(out, np.exp(-((y - (-0.052 + i * 0.0215) - 2.2 * (z - 1.605) ** 2 - 0.10 * (z - 1.605)) / 0.0026) ** 2) * np.clip((0.056 - 0.004 * abs(i - 2) - np.abs(z - 1.603)) / 0.006, 0, 1))
	return out * np.clip((np.abs(q[..., 0]) - 0.080) / 0.012, 0, 1)


def shoe(b, s, H, R, m=0):
	"""Running shoe: H = middle of the heel on the ground, R = axes (across, forward, up)."""
	at = lambda x, y, z: H + R @ np.array([x, y, z]); RR = R.astype(np.float32); h = H.astype(np.float32)
	up = union([ball(at(0, 0.012, 0.064), [0.0385, 0.050, 0.052], RR), ball(at(m * 0.001, 0.080, 0.056), [0.0425, 0.074, 0.045], RR), ball(at(m * 0.005, 0.158, 0.042), [0.0470, 0.073, 0.034], RR), ball(at(m * 0.003, 0.205, 0.036), [0.0390, 0.040, 0.025], RR)], 0.030)
	b.add(up, "shoe" + s, 0.0)
	b.add(limb([at(0, 0.014, 0.075), at(0, 0.018, 0.124)], [0.0435, 0.0415]), "shoe" + s, 0.022); b.add(ring(at(0, 0.018, 0.127), 0.0395, 0.0085, RR), "shoe" + s, 0.008)
	b.add(curve([at(0, 0.128, 0.083), at(0, 0.088, 0.108), at(0, 0.062, 0.142), at(0, 0.056, 0.160)], [0.0190, 0.0215, 0.0195, 0.0130]), "shoe" + s, 0.009)        # tongue
	out = [(-0.034, -0.030), (0, -0.046), (0.034, -0.030), (0.0415, 0.010), (0.0400, 0.070), (0.0460 + m * 0.004, 0.130), (0.0470 + m * 0.004, 0.175), (0.0375 + m * 0.003, 0.222), (m * 0.004, 0.252), (-0.0375 + m * 0.003, 0.222), (-0.0470 + m * 0.004, 0.175), (-0.0460 + m * 0.004, 0.130), (-0.0400, 0.070), (-0.0415, 0.010)]
	P = np.array(out); fine = []
	for i in range(len(P)):
		a, c, d, e = P[i - 1], P[i], P[(i + 1) % len(P)], P[(i + 2) % len(P)]
		for t in (0, 0.25, 0.5, 0.75): fine.append(0.5 * (2 * c + (d - a) * t + (2 * a - 5 * c + 4 * d - e) * t * t + (3 * c - a - 3 * d + e) * t ** 3))
	S = slab(h, RR, fine, 0.06, 0.0); w = np.array(fine, np.float32)
	def sole(q):
		l = (q - h) @ RR; bottom = 0.030 * np.clip((l[..., 1] - 0.150) / 0.10, 0, 1) ** 2 + 0.010 * np.clip((-0.012 - l[..., 1]) / 0.035, 0, 1) ** 2; high = 0.034 - 0.010 * np.clip((l[..., 1] - 0.02) / 0.12, 0, 1) + bottom * 0.75
		return smax(smax(poly(l[..., :2], w) + 0.003, l[..., 2] - high, 0.010), bottom - l[..., 2], 0.004)
	b.add(Prim(sole, S.lo - 0.01, S.hi + 0.01), "sole" + s, 0.0)
	for i in range(5):
		y, z = 0.070 + i * 0.0185, 0.1165 - i * 0.0093; wd = 0.0215 + i * 0.0010
		for d in (-1, 1): b.add(limb([at(-d * wd, y, z - 0.0055), at(0, y + 0.007, z + 0.0055), at(d * wd, y + 0.013, z - 0.0085)], [0.0030, 0.0033, 0.0030]), "lace" + s, 0.0)
	for d in (-1, 1): b.add(curve([at(0, 0.066, 0.124), at(d * 0.020, 0.074, 0.134), at(d * 0.030, 0.092, 0.120), at(d * 0.010, 0.080, 0.122)], [0.0028] * 4), "lace" + s, 0.0)


def build(quick):
	bone("XTail0", "Pelvis", (0, 0.165, 0.925)); bone("XTail1", "XTail0", (0, 0.365, 0.800)); B["XTail2"] = np.array([0, 0.600, 0.800])
	bone("XLeg0", "Pelvis", (0, 0.140, 0.860)); bone("XLeg1", "XLeg0", (0, 0.118, 0.480)); bone("XLeg2", "XLeg1", (0, 0.200, 0.100)); B["XLeg3"] = np.array([0, 0.05, 0.03])
	CHAINS["tail"] = ["Pelvis", "XTail0", "XTail1"]; CHAINS["legT"] = ["XLeg0", "XLeg1", "XLeg2"]; CHAINS["footT"] = ["XLeg1", "XLeg2"]
	b = Body()
	# a barrel of a body, thick neck, long snout
	b.add(curve([(0, 0.012, 0.915), (0, -0.004, 1.060), (0, -0.002, 1.210), (0, 0.014, 1.340), (0, 0.034, 1.440)], [0.139, 0.155, 0.164, 0.162, 0.137]), "torso", 0.02)
	for m in (1, -1): b.add(limb([(m * 0.05, 0.030, 1.440), (m * 0.165, 0.028, 1.418)], [0.090, 0.064]), "torso", 0.06)
	head = union([SKULL, CHIN], 0.020); b.add(head, "head", 0.045)
	for m in (1, -1): b.add(curve([(m * 0.050, -0.262, 1.750), (m * 0.074, -0.205, 1.768), (m * 0.092, -0.135, 1.776)], [0.010, 0.014, 0.012]), "head", 0.030)      # a hard brow
	b.add(Prim(lambda q: 0.0036 * gills(q), (-0.17, -0.10, 1.53), (0.17, 0.10, 1.68)), "", 0, "~")
	slit = Prim(lambda q: np.maximum(np.maximum(np.abs(q[..., 2] - np.interp(q[..., 1], *LINE)) - 0.0030, -head.f(q) - 0.013), np.maximum(-0.285 - q[..., 1], q[..., 1] + 0.052)), (-0.14, -0.295, 1.61), (0.14, -0.04, 1.69))
	for m in (1, -1): b.add(ball((m * 0.108, -0.052, 1.626), [0.010, 0.012, 0.010]), "head", 0.014)                                    # corner of the mouth
	b.add(slit, "", 0.004, "-")
	for m in (1, -1):
		b.add(ball((m * 0.034, -0.338, 1.7065), [0.0050, 0.0105, 0.0085], rot(0, m * 30, m * 18)), "", 0.004, "-"); b.add(ball((m * 0.031, -0.347, 1.709), [0.0055, 0.0060, 0.0080]), "head", 0.004)
	eyes = {}
	for m in (1, -1):
		o = np.array([m * 0.30, -0.222, 1.7385], np.float32); t = np.arange(0, 0.3, 0.001, dtype=np.float32); d = b.at(o + t[:, None] * V(-m, 0.10, 0)); i = int(np.argmax(d < 0)); e = o + t[i] * V(-m, 0.10, 0) + V(-m * 0.0125, 0, 0); eyes[m] = e
		lids(b, e, ER, almond(e, (m * 1.0, -0.42, 0.02), 62, 44, 47, m * 6), 0.0042, "lid", 0.010)
	# fins: a big one on the back, a small one above the tail
	b.add(slab((0, 0, 0), SIDE, [(0.060, 1.690), (0.140, 1.735), (0.225, 1.762), (0.300, 1.768), (0.352, 1.752), (0.300, 1.700), (0.255, 1.630), (0.225, 1.550), (0.205, 1.470), (0.160, 1.410), (0.06, 1.38)], 0.0145, 0.0135), "fin", 0.030)
	b.add(curve([(0, 0.075, 0.985), (0, 0.170, 0.905), (0, 0.285, 0.828), (0, 0.400, 0.790), (0, 0.520, 0.796), (0, 0.585, 0.820)], [0.112, 0.088, 0.064, 0.046, 0.032, 0.022]), "tail", 0.06)
	b.add(slab((0, 0, 0), SIDE, [(0.500, 0.795), (0.560, 0.850), (0.628, 0.955), (0.690, 1.060), (0.748, 1.128), (0.735, 1.030), (0.700, 0.930), (0.655, 0.850), (0.640, 0.800), (0.662, 0.735), (0.700, 0.665), (0.640, 0.690), (0.575, 0.745)], 0.0120, 0.0110), "tail", 0.022)
	b.add(slab((0, 0, 0), SIDE, [(0.250, 0.880), (0.330, 0.945), (0.372, 0.955), (0.362, 0.905), (0.380, 0.830), (0.30, 0.80)], 0.0085, 0.0075), "tail", 0.014)
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(ball(A + [-m * 0.004, 0, -0.002], [0.063, 0.062, 0.063]), "arm" + s, 0.055)
		b.add(curve([A, A * 0.5 + F * 0.5, F], [0.0600, 0.0520, 0.0420]), "arm" + s, 0.035)
		b.add(curve([F, F * 0.70 + H * 0.30, F * 0.3 + H * 0.7, H], [0.0420, 0.0430, 0.0325, 0.0265]), "arm" + s, 0.02)
		o = F * 0.62 + H * 0.38; ax = (H - F) / np.linalg.norm(H - F); back = np.array([0, 1.0, 0]) - ax * ax[1]; back /= np.linalg.norm(back); Rf = np.stack([ax, back, np.cross(ax, back)], 1).astype(np.float32)
		b.add(slab(o, Rf, [(-0.095, 0.0), (-0.060, 0.050), (-0.015, 0.084), (0.034, 0.100), (0.022, 0.066), (0.034, 0.034), (0.070, 0.0)], 0.0080, 0.0070), "fin", 0.020)
		hand(b, s, 1.04, 0.0265, bony=0.7)
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]
		b.add(curve([T + [0, 0.008, -0.01], T * 0.60 + K * 0.40, K + [0, -0.002, 0.01], K * 0.70 + O * 0.30 + [0, 0.012, 0], K * 0.25 + O * 0.75 + [0, 0.004, 0], O + [0, 0, 0.025]], [0.093, 0.0785, 0.0590, 0.0570, 0.0420, 0.0370]), "leg" + s, 0.04)
		a = math.radians(9 * m); shoe(b, s, np.array([O[0], 0.034, 0.0]), np.array([[math.cos(a), math.sin(a), 0], [math.sin(a), -math.cos(a), 0], [0, 0, 1]], np.float32), m)
	# the third leg
	T, K, O = B["XLeg0"], B["XLeg1"], B["XLeg2"]
	b.add(curve([T + [0, -0.01, 0.03], T * 0.55 + K * 0.45, K, K * 0.70 + O * 0.30 + [0, 0.010, 0], K * 0.25 + O * 0.75, O + [0, 0, 0.025]], [0.088, 0.0690, 0.0540, 0.0520, 0.0400, 0.0365]), "legT", 0.05)
	shoe(b, "T", np.array([0, 0.219, 0.0]), np.array([[1, 0, 0], [0, -1, 0], [0, 0, 1]], np.float32))
	floor(b)
	v, f = b.mesh(0.0042 if quick else 0.0028)

	def skin(p):
		x, y, z = p.axis(0), p.axis(1), p.axis(2); ax = p.math("ABSOLUTE", x); n = p.noise(7, 4); fine = p.noise(420, 2); spots = p.noise(26, 3, 0.6); streak = p.noise(1.0, 4, 0.6, p.pos((38, 14, 9)))
		grey = p.mix(p.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), "46545f", "66747e"); grey = p.mix(p.ramp(streak, [(0.45, 0.0), (0.75, 0.45)]), grey, "33404a"); grey = p.mix(p.ramp(spots, [(0.58, 0.0), (0.72, 0.35)]), grey, "7f8a90"); pale = p.mix(n, "d9d6cc", "f3f1ea")
		wob = p.add(p.mul(p.math("SUBTRACT", p.noise(16, 3), 0.5), 3.2), p.mul(p.math("SUBTRACT", p.noise(70, 2), 0.5), 1.0)); w = p.step(p.add(p.attr("white"), wob), -0.7, 0.9)
		legs = p.math("MAXIMUM", p.math("MAXIMUM", p.step(p.attr("legL"), -10, 2), p.step(p.attr("legR"), -10, 2)), p.math("MAXIMUM", p.math("MAXIMUM", p.step(p.attr("arm"), -8, 2), p.step(p.attr("legT"), -10, 2)), p.step(p.attr("tail"), -8, 2))); w = p.mul(w, p.math("SUBTRACT", 1.0, legs))
		hands = p.math("MAXIMUM", p.step(p.attr("hand"), -3, 3), p.step(p.attr("finger"), -3, 3)); nor = p.node("SeparateXYZ", {0: p.node("NewGeometry").outputs["Normal"]}); palm = p.mul(hands, p.step(p.math("MULTIPLY", nor.outputs[0], p.math("SIGN", x)), -0.15, -0.6)); w = p.math("MAXIMUM", w, p.mul(palm, 0.75))
		limbs = p.math("MAXIMUM", legs, hands); col = p.mix(p.mul(limbs, 0.35), grey, "2f3a43"); col = p.mix(w, col, pale); h = p.add(p.mul(fine, 0.00018), p.mul(spots, 0.0005)); rough = p.mixf(w, 0.33, 0.42)
		tip = p.step(p.attr("fin"), 2, 14); col = p.mix(p.mul(tip, 0.35), col, "2a343c")
		g = p.attr("gills"); col = p.mix(p.mul(g, 0.85), col, "1d2023")
		fold = p.attr("fold"); col = p.mix(p.mul(fold, 0.35), col, "28323a"); h = p.add(h, p.mul(p.mul(fold, p.math("SINE", p.mul(p.attr("ring"), 3.0))), 0.0002)); nail = p.step(p.attr("nail"), -0.3, 0.3); col = p.mix(nail, col, "8d979c")
		# mouth, nostrils, a dark ring around the eye
		lip = p.step(p.attr("lip"), 5.0, 1.0); col = p.mix(p.mul(lip, 0.45), col, "8a6a5c"); mo = p.step(p.attr("mouth"), -1.0, 0.6); col = p.mix(mo, col, p.mix(p.noise(60, 2), "2b0f10", "541f20")); rough = p.mixf(mo, rough, 0.6)
		nose = p.math("MINIMUM", p.dist((0.034, -0.338, 1.7055)), p.dist((-0.034, -0.338, 1.7055))); col = p.mix(p.step(nose, 0.0145, 0.0085), col, "0d0e10")
		lid = p.step(p.attr("lid"), -0.5, 0.5); o = p.attr("open"); col = p.mix(p.mul(lid, p.step(o, 4.5, 1.0)), col, "14181b"); col = p.mix(p.mul(p.step(o, 16, 4), 0.4), col, "2a333a")
		# shoes
		for s in "LRT":
			u = p.step(p.attr("shoe" + s), -0.4, 0.4); so = p.step(p.attr("sole" + s), -0.3, 0.3); la = p.step(p.attr("lace" + s), -0.2, 0.3)
			lx, ly, lz = [p.node("VectorMath", {0: p.node("VectorMath", {0: p.pos(), 1: tuple(float(a) for a in SHOE[s][0])}, operation="SUBTRACT").outputs[0], 1: tuple(float(a) for a in SHOE[s][1][:, i])}, operation="DOT_PRODUCT").outputs["Value"] for i in range(3)]
			mesh = p.cells(420); cl = p.mix(p.step(ly, 0.02, 0.21), "1a7ecb", "3aa3e8"); cl = p.mix(p.mul(p.step(mesh, 0.45, 0.15), 0.35), cl, "0f5f9f"); alx = p.math("ABSOLUTE", lx)
			toe = p.step(p.math("SUBTRACT", ly, p.mul(p.math("SUBTRACT", lz, 0.030), 0.55)), 0.222, 0.226); cl = p.mix(p.mul(toe, 0.9), cl, "15344f"); heel = p.mul(p.step(p.add(ly, p.mul(lz, 0.15)), 0.004, -0.001), p.step(lz, 0.120, 0.112)); cl = p.mix(p.mul(heel, 0.75), cl, "125f9c")
			wave = p.math("SUBTRACT", lz, p.math("ADD", p.math("MULTIPLY_ADD", ly, -0.10, 0.072), p.mul(p.math("SINE", p.mul(p.math("SUBTRACT", ly, 0.020), 74)), 0.0085))); side = p.step(alx, 0.024, 0.029); thick = p.math("MULTIPLY_ADD", p.step(ly, 0.160, 0.040), 0.0040, 0.0036); mark = p.mul(p.mul(p.step(p.math("SUBTRACT", p.math("ABSOLUTE", wave), thick), 0.0008, -0.0006), side), p.mul(p.step(ly, 0.022, 0.026), p.step(ly, 0.168, 0.162))); cl = p.mix(mark, cl, "f7f9fb"); collar = p.step(lz, 0.128, 0.132); cl = p.mix(collar, cl, "12568e")
			hs = p.add(p.mul(p.step(mesh, 0.45, 0.15), -0.0005), p.mul(mark, 0.0010)); sc = p.mix(p.noise(30, 3), "e4e6e6", "fafaf8"); line = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", lz, 0.0185)), 0.0012, 0.0004); sc = p.mix(p.mul(line, 0.8), sc, "3aa3e8"); sc = p.mix(p.step(p.math("SUBTRACT", lz, p.mul(p.step(ly, 0.15, 0.25), 0.024)), 0.0065, 0.0035), sc, "1b2a36")
			col = p.mix(u, col, cl); col = p.mix(so, col, sc); col = p.mix(la, col, "eef3f7"); k = p.math("MAXIMUM", u, p.math("MAXIMUM", so, la)); rough = p.mixf(k, rough, 0.5); h = p.mixf(k, h, hs)
		return col, rough, 0.0, h
	high = obj("shark", v, f, Paint("skin", skin).m)
	masks(high, b, ["torso", "head", "fin", "tail", "legL", "legR", "legT", "arm", "hand", "finger", "lid", "nail"] + [k + s for k in ("shoe", "sole", "lace") for s in "LRT"], {"mouth": slit}); creases(high)
	attr(high, "white", np.clip(white(v), -30, 30)); attr(high, "gills", gills(v)); attr(high, "lip", np.where((v[:, 1] > -0.285) & (v[:, 1] < -0.048) & (v[:, 2] > 1.6), np.abs(v[:, 2] - np.interp(v[:, 1], *LINE)) * 1000, 30).astype(np.float32))
	o = [almond(eyes[m], (m * 1.0, -0.42, 0.02), 62, 44, 47, m * 6)(v) for m in (1, -1)]; attr(high, "open", np.clip(np.minimum(o[0], o[1]) * 1000, -30, 30))
	extra = []
	for m, s in ((1, "L"), (-1, "R")):
		extra.append((eye("eye" + s, eyes[m], ER, (m * 1.0, -0.42, 0.02), Paint("eye" + s, eye_paint(tuple(eyes[m]), (m * 0.86, -0.52, 0.02), "4d3b25", "120d08", 0.74, 0.42, "5a5650", 0.0, False, 0.17)).m, 14), "Head"))
	b2 = Body(); names = {"lid": "head"}
	for it in b.items:
		if it[3] != "+": continue
		t = it[1]
		if t[:4] in ("shoe", "sole", "lace"): t = "foot" + t[4]
		elif t == "fin": x = (it[0].lo[0] + it[0].hi[0]) / 2; t = "chest" if abs(x) < 0.1 else ("armL" if x > 0 else "armR")
		else: t = names.get(t, t)
		b2.items.append((it[0], t, *it[2:]))
	face = lambda q: (q[:, 2] > 1.58) & (q[:, 1] < 0.03)
	keep = lambda q: np.clip(np.where(face(q), 0.9, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + np.where(q[:, 2] < 0.15, 0.55, 0) + 0.08, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.38, 1.4, np.where(face(verts(o)), 1.35, 0.9)) if o.name.startswith("shark") else 1.0
	return dict(high=high, tris=10500, keep=keep, weigh=lambda q: weigh(q, b2, 0.012), extra=extra, roomy=roomy, reach=0.007)


SHOE = {"T": (np.array([0, 0.219, 0.0]), np.array([[1, 0, 0], [0, -1, 0], [0, 0, 1.0]]))}
for _s, _m in (("L", 1), ("R", -1)):
	_a = math.radians(9 * _m); SHOE[_s] = (np.array([_m * 0.117, 0.034, 0.0]), np.array([[math.cos(_a), math.sin(_a), 0], [math.sin(_a), -math.cos(_a), 0], [0, 0, 1]]))
