"""CAPPUCCINA: a ballerina with a big cup of cappuccino for a head."""
import numpy as np
from kit import *
from parts import *

NAME = "cappuccina"
C = np.array([0.0, -0.022, 0.0])          # middle of the cup
CUP = [(0, 1.520), (0.040, 1.521), (0.074, 1.534), (0.102, 1.561), (0.1255, 1.604), (0.1430, 1.656), (0.1560, 1.713), (0.1655, 1.776), (0.1715, 1.832), (0.1710, 1.848), (0, 1.848)]
ER = 0.0520
LOOK = np.array([0.20, -1.0, 0.03])


def cup_r(z): return float(np.interp(z, [q[1] for q in CUP[1:10]], [q[0] for q in CUP[1:10]]))


def suit(q):
	"""The leotard: how many millimetres a point is inside its edge. Low at the back, thin straps over the shoulders."""
	x, y, z = np.abs(q[..., 0]), q[..., 1], q[..., 2]
	edge = 1.370 + 0.013 * np.exp(-((x - 0.050) / 0.028) ** 2) - 0.055 * np.clip((y + 0.015) / 0.06, 0, 1) - 0.022 * np.clip((x - 0.085) / 0.04, 0, 1)
	strap = np.where(z > 1.29, 4.6 - np.abs(x - 0.080 - 0.014 * np.clip((z - 1.37) / 0.09, 0, 1)) * 1000, -30)
	c = np.maximum((edge - z) * 1000, strap); c = np.where(z > 1.2, np.minimum(c, (0.150 - x) * 1000), c)
	return np.minimum(np.minimum(c, (z - 0.850 - 0.42 * x) * 1000), (0.185 - x) * 1000)


def build(quick):
	b = Body()
	# a slender dancer
	b.add(curve([(0, 0.016, 1.400), (0, 0.010, 1.470), (0, 0.000, 1.545)], [0.050, 0.0400, 0.0390]), "torso", 0.02)
	b.add(ball((0, 0.012, 1.352), [0.118, 0.080, 0.105]), "torso", 0.045); b.add(ball((0, 0.012, 1.235), [0.099, 0.071, 0.100]), "torso", 0.05); b.add(ball((0, 0.010, 1.120), [0.0960, 0.071, 0.095]), "torso", 0.05)
	b.add(ball((0, 0.016, 0.945), [0.133, 0.100, 0.092]), "pelvis", 0.055)
	for m in (1, -1):
		b.add(ball((m * 0.050, -0.040, 1.316), [0.052, 0.026, 0.050]), "torso", 0.040)
		b.add(limb([(m * 0.030, 0.022, 1.462), (m * 0.135, 0.026, 1.447)], [0.032, 0.036]), "torso", 0.045)
		b.add(ball((m * 0.075, 0.066, 1.375), [0.050, 0.026, 0.070]), "torso", 0.04)                                                     # shoulder blades
		b.add(curve([(m * 0.014, -0.036, 1.4365), (m * 0.075, -0.034, 1.4460), (m * 0.150, -0.004, 1.4620)], [0.0036, 0.0044, 0.0046]), "torso", 0.018)      # collar bones
		b.add(ball((m * 0.055, 0.082, 0.925), [0.062, 0.050, 0.062]), "pelvis", 0.03)
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(ball(A + [-m * 0.008, 0, 0.002], [0.0405, 0.0405, 0.0405]), "arm" + s, 0.045)
		b.add(curve([A, A * 0.5 + F * 0.5 + [0, -0.001, 0], F], [0.0400, 0.0345, 0.0275]), "arm" + s, 0.030)
		b.add(ball(F + [m * 0.004, 0.010, -0.002], [0.022, 0.020, 0.022]), "arm" + s, 0.014)
		b.add(curve([F, F * 0.74 + H * 0.26, F * 0.35 + H * 0.65, H], [0.0280, 0.0302, 0.0222, 0.0180]), "arm" + s, 0.015)
		hand(b, s, 0.84, 0.0180, 0.010, 0.0004, 0.55)
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]; x = O[0]
		b.add(curve([T + [0, 0.014, 0.0], T * 0.66 + K * 0.34 + [0, 0.004, 0], K + [0, 0.004, 0.025], K * 0.74 + O * 0.26 + [0, 0.020, 0], K * 0.38 + O * 0.62 + [0, 0.012, 0], O + [0, 0.006, 0.005], O + [0, 0.004, -0.045]], [0.083, 0.0735, 0.0510, 0.0555, 0.0415, 0.0300, 0.0310]), "leg" + s, 0.03)
		b.add(ball(K + [0, -0.024, 0.008], [0.027, 0.026, 0.032]), "leg" + s, 0.03); b.add(ball(K * 0.78 + O * 0.22 + [m * 0.012, 0.034, 0], [0.034, 0.032, 0.062]), "leg" + s, 0.03)
		b.add(curve([(x - m * 0.002, 0.052, 0.034), (x + m * 0.004, 0.0, 0.041), (x + m * 0.016, -0.075, 0.034), (x + m * 0.027, -0.130, 0.026), (x + m * 0.033, -0.170, 0.021)], [0.032, 0.033, 0.034, 0.029, 0.0195]), "foot" + s, 0.022)
	cloth = lambda q: -0.0013 * np.clip(suit(q) / 1.6 + 0.5, 0, 1)
	b.add(Prim(cloth, (-0.150, -0.16, 0.84), (0.150, 0.17, 1.50)), "", 0, "~")
	# the cup
	cup = lathe(C, rounded(CUP, 4)); b.add(cup, "cup", 0.004)
	b.add(lathe(C, [(0, 1.829), (0.1605, 1.829), (0.1618, 1.90), (0, 1.90)]), "", 0.002, "-"); b.add(ring(C + [0, 0, 1.8465], 0.1662, 0.0062), "cup", 0.003)
	b.add(lathe(C, [(0, 1.80), (0.1600, 1.80), (0.1612, 1.8385), (0.150, 1.8440), (0.115, 1.8515), (0.06, 1.8560), (0, 1.8570)]), "foam", 0.0)
	b.add(curve([C + [-0.150, 0.004, 1.812], C + [-0.196, 0.005, 1.829], C + [-0.240, 0.006, 1.805], C + [-0.256, 0.006, 1.742], C + [-0.238, 0.006, 1.674], C + [-0.196, 0.005, 1.630], C + [-0.135, 0.003, 1.622]], [0.0170, 0.0148, 0.0142, 0.0142, 0.0145, 0.0152, 0.0185]), "cup", 0.013)
	# her face grows out of the porcelain
	for m in (1, -1): b.add(ball(b.skin(m * 0.078, 1.612, -0.034), [0.054, 0.042, 0.050], rot(0, 0, m * 28)), "cup", 0.045)
	b.add(ball(b.skin(0, 1.558, -0.020), [0.050, 0.030, 0.034]), "cup", 0.034); b.add(ball(b.skin(0, 1.541, -0.012), [0.024, 0.018, 0.017]), "cup", 0.024)
	eyes = {}
	for m in (1, -1):
		e = b.skin(m * 0.0715, 1.7045, -0.0375); eyes[m] = e
	for m in (1, -1):
		lids(b, eyes[m], ER, almond(eyes[m], LOOK * [m, 1, 1], 60, 21, 37, m * 10), 0.0050, "lid", 0.015)
		b.add(curve([b.skin(m * x, z, -0.0030) for x, z in ((0.024, 1.7860), (0.046, 1.8000), (0.074, 1.8045), (0.100, 1.7970), (0.120, 1.7820))], [0.0048, 0.0070, 0.0068, 0.0054, 0.0022]), "brow", 0.004)
	b.add(curve([b.skin(0, 1.715, -0.011), b.skin(0, 1.680, -0.0065), b.skin(0, 1.6440, 0.0045)], [0.0085, 0.0085, 0.0092]), "nose", 0.022)
	b.add(ball(b.skin(0, 1.6335, 0.0000), [0.0125, 0.0120, 0.0105]), "nose", 0.010)
	for m in (1, -1): b.add(ball(b.skin(m * 0.0135, 1.6300, -0.0040), [0.0080, 0.0095, 0.0075]), "nose", 0.008)
	for m in (1, -1): b.add(ball(b.skin(m * 0.0068, 1.6235, -0.0005), [0.0034, 0.0050, 0.0026]), "", 0.002, "-")
	z = 1.5835; bow = lambda x: 0.0050 * np.exp(-((abs(x) - 0.0085) / 0.0065) ** 2); curl_ = lambda x: 0.0072 * (abs(x) / 0.030) ** 2
	hi = [b.skin(x, z + 0.0030 + bow(x) + curl_(x), -0.0018) for x in np.linspace(-0.0255, 0.0255, 9)]; lo = [b.skin(x, z - 0.0066 + curl_(x) * 1.3, -0.0022) for x in np.linspace(-0.0205, 0.0205, 7)]
	gap = curve([b.skin(x, z - 0.0005 + curl_(x), 0.0012) for x in np.linspace(-0.030, 0.030, 9)], [0.0012, 0.0020, 0.0023, 0.0024, 0.0024, 0.0024, 0.0023, 0.0020, 0.0012])
	b.add(curve(hi, [0.0014, 0.0030, 0.0042, 0.0048, 0.0040, 0.0048, 0.0042, 0.0030, 0.0014]), "lips", 0.0035); b.add(curve(lo, [0.0026, 0.0054, 0.0068, 0.0072, 0.0068, 0.0054, 0.0026]), "lips", 0.0035); b.add(gap, "", 0.0014, "-")
	floor(b)
	v, f = b.mesh(0.0036 if quick else 0.0025)
	face_y = float(C[1])

	def doll(p):
		z = p.axis(2); x = p.axis(0); y = p.axis(1); ax = p.math("ABSOLUTE", x)
		on = lambda *t: (lambda l: l[0] if len(l) == 1 else p.math("MAXIMUM", l[0], l[1]))([p.step(p.attr(q), -0.6, 0.6) for q in t])
		spot = lambda c, r, sc=(1, 1, 1): p.step(p.node("VectorMath", {0: p.node("VectorMath", {0: p.node("VectorMath", {0: p.node("CombineXYZ", {0: ax, 1: y, 2: z}).outputs[0], 1: tuple(float(a) for a in c)}, operation="SUBTRACT").outputs[0], 1: sc}, operation="MULTIPLY").outputs[0]}, operation="LENGTH").outputs["Value"], r, r * 0.12)
		# warm peach skin
		n = p.noise(7, 3); skin = p.mix(n, "e4946b", "f1b38a"); skin = p.mix(p.mul(p.step(p.noise(160, 2), 0.45, 0.75), 0.10), skin, "c9714c"); rough = 0.42; h = p.add(p.mul(p.noise(340, 2), 0.00006), 0.0)
		K, A, F = B["L Calf"], B["L UpperArm"], B["L Forearm"]
		for c, r, k in ((K + [0, -0.045, 0.01], 0.055, 0.35), (F + [0, 0.03, 0], 0.045, 0.35), (A + [0.02, 0, 0.03], 0.06, 0.22)): skin = p.mix(p.mul(spot(c, r), k), skin, "d2694a")
		fold = p.attr("fold"); skin = p.mix(p.mul(fold, 0.32), skin, "c4583d"); h = p.add(h, p.mul(p.mul(fold, p.math("SINE", p.mul(p.attr("ring"), 3.2))), 0.00012)); skin = p.mix(p.mul(p.attr("tips"), 0.40), skin, "e07f62"); skin = p.mix(p.mul(p.attr("inner"), 0.30), skin, "c4583d")
		nail = p.step(p.attr("nail"), -0.3, 0.3); skin = p.mix(nail, skin, "f3b7a4"); rough = p.mixf(nail, rough, 0.18)
		# the head: porcelain that turns into skin on the front
		cheek = spot(front_(0.092, 1.628), 0.066, (0.85, 0.5, 1.1)); sk = p.mix(n, "ea9b73", "f4b68f"); sk = p.mix(p.mul(cheek, 0.60), sk, "e6795a"); sk = p.mix(p.mul(spot(front_(0, 1.634), 0.022), 0.5), sk, "e0694a"); sk = p.mix(p.mul(p.step(p.dist(tuple(float(a) for a in front_(0, 1.536)), (1, 0.7, 1)), 0.045, 0.01), 0.35), sk, "d98460")
		cream = p.mix(p.noise(10, 2), "f2d8bd", "fbecd9"); fr = p.mul(p.step(y, face_y + 0.030, face_y - 0.075), p.step(z, 1.846, 1.795)); hc = p.mix(fr, cream, sk); hr = p.mixf(fr, 0.13, 0.27)
		head = p.math("MAXIMUM", on("cup", "nose"), on("lid", "brow")); head = p.math("MAXIMUM", head, on("lips")); col = p.mix(head, skin, hc); rough = p.mixf(head, rough, hr); h = p.mixf(head, h, 0.0)
		# eyes: shadow on the lids, a crease, a black line along the edge
		lid = on("lid"); o = p.attr("open"); upper = p.step(z, 1.700, 1.716); shade = p.mul(p.mul(p.step(o, 17.0, 3.0), upper), p.step(ax, 0.020, 0.038)); col = p.mix(p.mul(p.mul(shade, 0.42), head), col, "c9754c"); lc = p.mix(p.mul(shade, 0.42), hc, "c9754c"); lc = p.mix(p.mul(p.mul(upper, p.step(o, 6.5, 1.0)), 0.8), lc, "8a4226"); lc = p.mix(p.mul(p.math("SUBTRACT", 1.0, upper), p.step(o, 2.6, 0.6)), lc, "b8623f"); lc = p.mix(p.mul(upper, p.step(o, 3.0, 2.1)), lc, "120604"); col = p.mix(lid, col, lc); rough = p.mixf(lid, rough, 0.34)
		crease = p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", o, 12.5)), 2.4, 0.5), p.mul(upper, p.step(ax, 0.030, 0.052))); col = p.mix(p.mul(p.mul(crease, 0.65), head), col, "9c4f2c")
		br = p.step(p.attr("brow"), -0.9, 0.7); hair = p.noise(1.0, 3, 0.6, p.pos((420, 200, 160), (0, 25, 0))); col = p.mix(br, col, p.mix(hair, "3f1b0c", "7a3f20")); rough = p.mixf(br, rough, 0.6); h = p.mixf(br, h, p.mul(hair, 0.0007))
		lp = p.step(p.attr("lips"), -0.2, 1.6); col = p.mix(lp, col, p.mix(p.step(z, 1.574, 1.590), "dd7a62", "c65f4c")); rough = p.mixf(lp, rough, 0.20); mo = p.step(p.attr("mouth"), -0.6, 0.6); col = p.mix(mo, col, "7a2c1f")
		# coffee with wavy rings of milk
		fo = p.step(p.attr("foam"), -0.3, 0.3); q = p.pos((1, 1, 0), shift=(0.006, float(-C[1]) - 0.004, 0)); w = p.node("VectorMath", {0: q, 1: p.node("VectorMath", {0: p.node("TexNoise", {"Vector": q, "Scale": 17.0, "Detail": 2.0}).outputs["Color"], 1: (0.040, 0.040, 0.0)}, operation="MULTIPLY").outputs[0]}, operation="ADD").outputs[0]
		w = p.node("VectorMath", {0: w, 1: (-0.020, -0.020, 0)}, operation="ADD").outputs[0]; r = p.node("VectorMath", {0: w}, operation="LENGTH").outputs["Value"]; rr = p.dist((float(C[0]), float(C[1]), 0), (1, 1, 0)); wave = p.math("SINE", p.mul(r, 560)); fc = p.mix(p.step(wave, 0.35, 0.85), "eec184", "b56a2a"); fc = p.mix(p.step(r, 0.112, 0.126), fc, p.mix(p.noise(30, 3), "b8621f", "cf7c30")); fc = p.mix(p.step(rr, 0.1545, 0.1585), fc, "e2a860")
		col = p.mix(fo, col, fc); rough = p.mixf(fo, rough, 0.30); h = p.mixf(fo, h, p.mul(wave, 0.0004))
		# silk leotard
		su = p.mul(p.step(p.attr("suit"), -0.4, 0.4), p.math("SUBTRACT", 1.0, head)); sat = p.noise(1.0, 3, 0.5, p.pos((26, 26, 5)), 0.5); sc = p.mix(p.step(z, 1.05, 1.36), "ecd3b6", "f7e8d6"); sc = p.mix(p.mul(p.ramp(sat, [(0.35, 0.0), (0.7, 1.0)]), 0.28), sc, "fff8ee"); panel = p.math("ABSOLUTE", p.math("SUBTRACT", ax, p.math("MULTIPLY_ADD", p.math("ABSOLUTE", p.math("SUBTRACT", z, 1.12)), 0.17, 0.040))); seam = p.mul(p.step(panel, 0.0024, 0.0010), p.step(z, 1.345, 1.335)); sc = p.mix(p.mul(seam, 0.45), sc, "a86a3a"); hem = p.step(p.attr("suit"), 7.6, 7.0); sash = p.mul(p.step(z, 1.030, 1.031), p.step(z, 1.094, 1.093)); trim = p.math("MAXIMUM", p.mul(hem, p.step(z, 1.2, 1.21)), sash); sc = p.mix(trim, sc, p.mix(sat, "c4566b", "e58a98"))          # rose satin along the edge, over the shoulders and around the waist
		col = p.mix(su, col, sc); rough = p.mixf(su, rough, 0.27); h = p.mixf(su, h, p.add(p.mul(sat, 0.0005), p.mul(seam, -0.0006)))
		# satin shoes with ribbons
		edge = p.math("ADD", z, p.mul(p.step(y, -0.09, 0.02), -0.022)); shoe = p.mul(p.step(edge, 0.050, 0.047), p.step(z, 0.2, 0.1)); shoe = p.math("MAXIMUM", shoe, p.mul(p.step(y, 0.040, 0.046), p.step(z, 0.079, 0.076)))
		turn = p.math("ARCTAN2", p.math("SUBTRACT", y, 0.020), p.math("SUBTRACT", ax, 0.116)); wind = p.math("DIVIDE", p.math("SUBTRACT", z, 0.085), 0.050)
		ribbon = lambda sign: p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.add(wind, p.mul(turn, sign / (2 * math.pi)))), 0.5)), 0.120, 0.100)
		rb = p.mul(p.math("MAXIMUM", ribbon(1), ribbon(-1)), p.mul(p.step(z, 0.074, 0.078), p.step(z, 0.140, 0.137))); band = p.mul(p.step(z, 0.136, 0.138), p.step(z, 0.152, 0.150)); sh = p.math("MAXIMUM", shoe, p.math("MAXIMUM", rb, band))
		s2 = p.noise(1.0, 4, 0.5, p.pos((200, 60, 200))); col = p.mix(sh, col, p.mix(s2, "dda27c", "f3cba8")); rough = p.mixf(sh, rough, 0.27); h = p.mixf(sh, h, p.add(0.0011, p.mul(s2, 0.0003))); sole = p.step(z, 0.007, 0.004); col = p.mix(sole, col, "8a6248"); rough = p.mixf(sole, rough, 0.8)
		return col, rough, 0.0, h
	front_ = lambda x, zz: b.skin(x, zz)
	high = obj("doll", v, f, Paint("doll", doll).m)
	masks(high, b, ["cup", "foam", "lid", "brow", "nose", "lips", "nail"], {"mouth": gap}); creases(high)
	attr(high, "suit", np.clip(suit(v), -30, 30)); o = [almond(eyes[m], LOOK * [m, 1, 1], 60, 21, 37, m * 10)(v) for m in (1, -1)]; attr(high, "open", np.clip(np.minimum(o[0], o[1]) * 1000, -30, 30))
	extra = []; gaze = (-0.36, -1, -0.01)
	for m, s in ((1, "L"), (-1, "R")):
		extra.append((eye("eye" + s, eyes[m], ER, LOOK * [m, 1, 1], Paint("eye" + s, eye_paint(tuple(eyes[m]), gaze, "8a4820", "1c0905", 0.56, 0.29, "fbf4ea", 0.25, False, 0.15)).m), "Head"))
	# lashes that end in a little wing
	ink = Paint("ink", lambda p: ("0c0503", 0.45, 0.0, None)); fine = []
	for m in (1, -1):
		e = eyes[m]; al = almond(e, LOOK * [m, 1, 1], 60, 21, 37, m * 10); a = LOOK * [m, 1, 1]; a = a / np.linalg.norm(a); u = np.array([0, 0, 1.0]) - a * a[2]; u /= np.linalg.norm(u); s = np.cross(a, u) * -m * (1 if np.cross(a, u)[0] * -1 > 0 else -1); s = s * (1 if s[0] * m > 0 else -1)
		def rim(az, out=0.0):      # on the upper edge of the opening, az = degrees to the outside
			w = s * math.sin(math.radians(az)) + a * math.cos(math.radians(az)); lo_, hi_ = 0.0, 1.2
			for _ in range(18):
				t = (lo_ + hi_) / 2; d = w * math.cos(t) + u * math.sin(t)
				if al(np.array(e + d * (ER + 0.004), np.float32)[None])[0] < 0: lo_ = t
				else: hi_ = t
			return e + d * (ER + 0.0052 + out), d
		az = np.linspace(-50, 56, 12); pts = [rim(q)[0] for q in az]; fine.append(tube("line", pts, [0.0010, 0.0016, 0.0021, 0.0025, 0.0028, 0.0030, 0.0031, 0.0032, 0.0033, 0.0033, 0.0030, 0.0022], 6, ink.m))
		for q, l, r in ((-18, 0.009, 0.0016), (2, 0.011, 0.0017), (20, 0.0135, 0.0019), (35, 0.017, 0.0022), (47, 0.021, 0.0025), (55, 0.024, 0.0026)):
			p0, d = rim(q); g = s * (0.25 + max(q, 0) / 60 * 0.95) + a * (0.95 - max(q, 0) / 60 * 0.45) + u * 0.40; g /= np.linalg.norm(g); fine.append(tube("lash", [p0 - g * 0.002, p0 + g * l * 0.5 + u * l * 0.06, p0 + g * l + u * l * 0.34], [r, r * 0.72, 0.0004], 5, ink.m))
	extra.append((join("lashes", fine), "Head"))
	# the tutu: three wide layers of pleated tulle
	def tulle(p):
		r = p.attr("out"); a = p.attr("turn"); k = p.noise(1.0, 3, 0.6, p.node("CombineXYZ", {0: p.mul(a, 30), 1: p.mul(r, 1.1)}).outputs[0]); wave = p.math("SINE", p.mul(a, 26 * 3)); c = p.mix(p.ramp(k, [(0.3, 0.0), (0.7, 1.0)]), "dc977c", "f2c0a8"); c = p.mix(p.mul(p.step(wave, -0.2, -1.0), 0.35), c, "b96f5c"); c = p.mix(p.mul(p.step(r, 0.30, 0.0), 0.55), c, "b8705a"); c = p.mix(p.mul(p.step(r, 0.72, 1.0), 0.55), c, "f8d9cb")
		net = p.math("MAXIMUM", p.math("ABSOLUTE", p.math("SINE", p.mul(p.add(p.axis(0), p.axis(1)), 1100))), p.math("ABSOLUTE", p.math("SINE", p.mul(p.math("SUBTRACT", p.axis(0), p.axis(1)), 1100)))); c = p.mix(p.mul(p.step(net, 0.95, 0.99), 0.22), c, "fff0e8")
		return c, 0.62, 0.0, p.add(p.mul(wave, 0.0010), p.mul(net, 0.0002))
	tm = Paint("tulle", tulle); rings = []
	for li, (r1, z0, dz, per, ph, amp) in enumerate(((0.352, 1.044, -0.084, 4, 0.0, 0.0075), (0.342, 1.034, -0.116, 3, 0.7, 0.0080), (0.318, 1.022, -0.148, 3, 1.9, 0.0080))):
		n = 26; seg, rows = n * per, 5; vs, fs, u, tn = [], [], [], []
		for j in range(rows):
			t = j / (rows - 1)
			for i in range(seg):
				a = 2 * math.pi * i / seg; k = t ** 0.8; rx, ry = 0.082 + (r1 - 0.082) * t, 0.056 + (r1 * 0.97 - 0.056) * t; wave = math.cos(a * n + ph) if per == 4 else math.sin(a * n + ph + 0.5); big = 1 + 0.030 * k * math.sin(a * 5 + ph * 2)
				vs.append((math.cos(a) * rx * big, 0.012 + math.sin(a) * ry * big, z0 + dz * t ** 1.5 + 0.020 * math.sin(t * math.pi * 0.62) + wave * amp * k + 0.006 * k * math.sin(a * 3 + ph))); u.append(t); tn.append(a)
		for j in range(rows - 1):
			for i in range(seg): q = (i + 1) % seg; fs.append([j * seg + i, j * seg + q, (j + 1) * seg + q, (j + 1) * seg + i])
		k = len(vs); fs += [[q + k for q in x[::-1]] for x in fs]; vs += [(x_, y_, zz - 0.0016) for x_, y_, zz in vs]; o = obj("ring", np.array(vs), fs, tm.m); attr(o, "out", u * 2); attr(o, "turn", tn * 2); rings.append(o)
	tutu = join("tutu", rings); q = verts(tutu); W = np.zeros((len(q), len(RAW["names"])), np.float32); idx = lambda n: RAW["names"].index("Bip01 " + n); rr = np.clip((np.hypot(q[:, 0], q[:, 1]) - 0.13) / 0.18, 0, 1)
	for s, m in (("L", 1), ("R", -1)): W[:, idx(s + " Thigh")] = 0.26 * rr * np.clip(0.5 + m * q[:, 0] / 0.25, 0, 1) * np.where(q[:, 1] < 0.05, 1.0, 0.4)
	W[:, idx("Pelvis")] = 1 - W.sum(1); extra.append((tutu, four(W)))
	b2 = Body()
	for it in b.items:
		if it[3] == "+": b2.items.append((it[0], "head" if it[1] in ("cup", "foam", "lid", "brow", "nose", "lips") else it[1], *it[2:]))
	face = lambda q: (q[:, 2] > 1.53) & (q[:, 2] < 1.82) & (q[:, 1] < -0.07)
	keep = lambda q: np.clip(np.where(face(q), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.54, 0.75, 0) + np.where(q[:, 2] > 1.82, 0.5, 0.1), 0, 1)
	def roomy(o):
		q = verts(o)
		if o.name.startswith("doll"): return np.where(np.abs(q[:, 0]) > 0.40, 1.4, np.where(face(q), 1.5, np.where(q[:, 2] > 1.829, 1.1, 0.85)))
		return {"tutu": 0.6, "lashes": 0.6}.get(o.name, 1.2)
	return dict(high=high, tris=10000, keep=keep, weigh=lambda q: weigh(q, b2, 0.010), extra=extra, roomy=roomy, reach=0.006)
