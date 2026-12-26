"""The arms of the moggers for the view from their own eyes: skin with veins, wrinkles and nails, and the sleeves they wear. See make_arms.py."""
import numpy as np
from kit import *
from parts import *

WHO = {
	"marlo": dict(skin="b97f66", fat=1.05, wrist=0.0250, vein=1.0, hair=1.0, wear="polo", cloth="1b2b63"),
	"clavicle": dict(skin="bb7e61", fat=1.0, wrist=0.0240, vein=0.75, hair=0.0, wear="suit", cloth="2e2e31", cuff="19191c", metal=("aab0b8", "eceff3"), end=0.880, watch=True),
	"elchico": dict(skin="b1775e", fat=1.0, wrist=0.0240, vein=0.6, hair=0.0, wear="linen", cloth="d2cec6", cuff="dedad2", metal=("b57a1c", "f3cd62"), end=0.890, watch=True),
	"mewtiful": dict(skin="a16b4d", fat=1.03, wrist=0.0245, vein=0.85, hair=0.0, wear="suit", cloth="17171b", cuff="e9e8e6", metal=("b57a1c", "f3cd62"), end=0.880, watch=True, ring=True),
}
unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)


def axes():
	"""Elbow, wrist, along the arm, thumb side, back of the hand."""
	f, h = B["L Forearm"], B["L Hand"]; a = unit(h - f); t = B["L Finger1"] - B["L Finger4"]; t = unit(t - a * (t @ a)); up = back_of("L"); up = unit(up - a * (up @ a) - t * (up @ t)); return f, h, a, t, up


def limbs(b, w):
	"""Muscles, bones and tendons between elbow and wrist."""
	f, h, a, t, up = axes(); L = np.linalg.norm(h - f); P = lambda u, x, y: f + a * (L * u) + t * x + up * y; S = B["L UpperArm"]; k = w["wrist"] / 0.0245
	b.add(limb([S * 0.62 + f * 0.38, S * 0.2 + f * 0.8, f], [0.0480, 0.0435, 0.0385]), "armL", 0.0)
	b.add(curve([P(-0.04, 0.012, 0), P(0.35, 0.0135, 0.001), P(0.70, 0.0120, 0), P(1.02, 0.0105 * k, -0.001)], [0.0310, 0.0285, 0.0228 * k, 0.0192 * k]), "armL", 0.020)
	b.add(curve([P(-0.04, -0.014, 0), P(0.35, -0.0135, -0.001), P(0.70, -0.0115, -0.001), P(1.02, -0.0105 * k, -0.002)], [0.0310, 0.0285, 0.0222 * k, 0.0188 * k]), "armL", 0.018)
	b.add(curve([S * 0.24 + f * 0.76 + t * 0.020 + up * 0.012, P(0.04, 0.027, 0.010), P(0.22, 0.0255, 0.008), P(0.52, 0.0165, 0.003)], [0.0170, 0.0235, 0.0220, 0.0110]), "armL", 0.020)          # the muscle on the thumb side
	b.add(curve([P(-0.02, -0.012, -0.012), P(0.20, -0.015, -0.0165), P(0.48, -0.008, -0.010)], [0.0220, 0.0265, 0.0150]), "armL", 0.020)          # the ones that close the hand
	b.add(curve([P(0.02, 0.004, 0.015), P(0.24, -0.002, 0.0150), P(0.52, -0.004, 0.008)], [0.0180, 0.0190, 0.0110]), "armL", 0.018)          # and open it
	b.add(curve([P(0.10, -0.030, 0.010), P(0.50, -0.0275, 0.004), P(0.90, -0.0225 * k, 0.003)], [0.0060, 0.0050, 0.0050]), "armL", 0.012)          # edge of the ulna
	b.add(ball(P(-0.075, -0.012, 0.022), [0.021, 0.022, 0.022]), "armL", 0.018)
	for x, r in ((0.0035, 0.0026), (-0.0040, 0.0023)): b.add(curve([P(0.62, x * 1.6, -0.0165), P(0.82, x * 1.2, -0.0178 * k), P(1.0, x, -0.0170 * k)], [0.0012, r, r * 0.9]), "armL", 0.007)          # two cords at the wrist
	return P


def onto(b, o, d, far=0.075, deep=0.0):
	"""Where the skin is, seen from inside the arm at o in the direction d."""
	d = unit(d); s = np.arange(far, 0.0, -0.0005); e = b.at((o + d * s[:, None]).astype(np.float32)); i = int(np.argmax(e < 0)); return o + d * ((s[i] if e[i] < 0 else 0.03) - deep)


def onto_many(b, O, D, far=0.075, deep=0.0):
	s = np.arange(far, 0.0, -0.0008); q = (O[:, None] + D[:, None] * s[None, :, None]).astype(np.float32); e = b.at(q.reshape(-1, 3)).reshape(len(O), -1); i = np.argmax(e < 0, 1); return O + D * (s[i] - deep)[:, None]


def flow(pts, n=7):
	"""A smooth way through points, and how far it is from its ends (0 there, 1 inside)."""
	p = np.array(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
	for i in range(1, len(p) - 2):
		q, c, d, e = p[i - 1:i + 3]
		for x in np.linspace(0, 1, n, endpoint=False): out.append(0.5 * (2 * c + (d - q) * x + (2 * q - 5 * c + 4 * d - e) * x * x + (3 * c - q - 3 * d + e) * x ** 3))
	out.append(p[-2]); k = np.arange(len(out)); k = np.clip(np.minimum(k, len(out) - 1 - k) / (n * 1.1), 0, 1); return np.array(out), k * k * (3 - 2 * k)


def veins(b, w, P):
	"""Under the skin of the forearm (along it 0..1, degrees around it from the back of the arm) and of the hand (from the wrist to the knuckles, between which fingers)."""
	f, h, a, t, up = axes(); lines = []; g = np.random.default_rng(4)
	arm = lambda u, deg, k: onto(b, P(u, 0, 0), up * math.cos(math.radians(deg)) + t * math.sin(math.radians(deg)), 0.075, 0.0009 + 0.0024 * (1 - k) + 0.0010 * np.clip((0.30 - u) / 0.25, 0, 1))
	for pts, r in (([(1.03, 58), (0.92, 50), (0.80, 58), (0.66, 46), (0.52, 55), (0.36, 42), (0.20, 52), (0.05, 66)], 0.0019), ([(0.98, 4), (0.86, -10), (0.74, 4), (0.62, 24), (0.52, 55)], 0.0015), ([(1.0, -48), (0.84, -58), (0.68, -52), (0.52, -68), (0.36, -80), (0.20, -96)], 0.0015),
			([(0.68, -52), (0.58, -30), (0.44, -18), (0.32, 4), (0.20, 16)], 0.0012), ([(0.97, 160), (0.84, 152), (0.70, 166), (0.54, 150), (0.40, 160)], 0.0011), ([(0.70, 166), (0.60, 190), (0.46, 200)], 0.0010)):
		q, k = flow(pts); lines.append(([arm(*x, z) for x, z in zip(q, k)], r * (0.35 + 0.65 * k)))
	root = [B["L Finger%d" % i] for i in range(1, 5)]; d_ = back_of("L")
	def hnd(v, s, k): i = min(int(s) - 1, 2); q = root[i] * (1 - (s - 1 - i)) + root[i + 1] * (s - 1 - i); return onto(b, h * (1 - v) + q * v, d_, 0.045, 0.0008 + 0.0022 * (1 - k))
	for pts, r in (([(-0.04, 1.5), (0.16, 1.8), (0.36, 2.25), (0.56, 2.55), (0.74, 2.45), (0.93, 2.52)], 0.0016), ([(0.36, 2.25), (0.52, 1.75), (0.70, 1.62), (0.90, 1.50)], 0.0013), ([(0.16, 1.8), (0.30, 2.7), (0.48, 3.25), (0.68, 3.42), (0.90, 3.52)], 0.0014), ([(0.02, 3.4), (0.16, 3.1), (0.30, 2.7)], 0.0012)):
		q, k = flow(pts); lines.append(([hnd(*x, z) for x, z in zip(q, k)], r * (0.35 + 0.65 * k)))
	out = [limb(p, r) for p, r in lines]
	for c in out: b.add(c, "", 0.0042 / max(w["vein"], 0.3))
	return out


def skin_paint(tone, cream="e7b08f"):
	def fn(p):
		big, mid, small = p.noise(26, 3, 0.55), p.noise(120, 4, 0.6), p.noise(520, 3, 0.6); palm = p.step(p.attr("palmar"), -0.25, 0.55); fold = p.attr("fold"); inner = p.attr("inner"); ln = p.attr("ring"); tips = p.attr("tips"); nail = p.step(p.attr("nail"), -0.25, 0.25)
		c = p.mix(p.mul(p.ramp(big, [(0.35, 0.0), (0.68, 1.0)]), 0.22), tone, "b4604a"); c = p.mix(p.mul(p.ramp(mid, [(0.45, 0.0), (0.75, 1.0)]), 0.22), c, "dca07e"); c = p.mix(p.mul(p.ramp(mid, [(0.24, 1.0), (0.46, 0.0)]), 0.18), c, "96523c")
		c = p.mix(p.mul(palm, 0.50), c, p.mix(p.ramp(mid, [(0.3, 0.0), (0.7, 1.0)]), "cf7f68", cream)); c = p.mix(p.mul(p.ramp(small, [(0.55, 0.0), (0.80, 1.0)]), 0.20), c, "8a4632")
		c = p.mix(p.mul(p.math("MAXIMUM", fold, p.mul(tips, 0.75)), 0.42), c, "b5503f")          # blood close to the surface: knuckles and finger tips
		vein = p.step(p.attr("vein"), 1.6, -0.6); c = p.mix(p.mul(vein, p.mixf(palm, 0.24, 0.30)), c, "6f7f86")
		# wrinkles across the knuckles, never quite parallel
		w = p.noise(170, 3, 0.6); s = p.math("SINE", p.add(p.mul(ln, 3.6), p.mul(w, 11.0))); s2 = p.math("SINE", p.add(p.mul(ln, 7.9), p.mul(w, 17.0))); wr = p.mul(fold, p.add(p.mul(p.step(s, 0.35, -0.8), 0.75), p.mul(p.step(s2, 0.4, -0.7), 0.35)))
		crease = p.math("MAXIMUM", p.mul(p.math("POWER", inner, 5.0), 1.0), p.mul(p.step(p.attr("lines"), 1.25, -0.3), 0.75)); c = p.mix(p.mul(wr, 0.34), c, "7a3a2a"); c = p.mix(p.mul(crease, 0.42), c, "9c4f3a")
		# the fine net of skin
		at = p.pos(); net = p.cells(1050, at); net2 = p.cells(420, p.pos((1, 1, 0.6), (20, 35, 10)), "DISTANCE_TO_EDGE"); pores = p.noise(1500, 2, 0.5); back = p.math("SUBTRACT", 1.0, p.mul(palm, 0.6))
		height = p.add(p.mul(p.mul(net, back), 0.00016), p.add(p.mul(p.mul(p.step(net2, 0.10, 0.0), back), -0.00007), p.mul(pores, 0.00006))); height = p.add(height, p.add(p.mul(wr, -0.00042), p.mul(crease, -0.00055))); c = p.mix(p.mul(p.mul(p.step(net2, 0.09, 0.0), back), 0.10), c, "7d402e")
		dot = p.cells(58, p.pos((1, 1, 1), (12, 40, 77))); c = p.mix(p.mul(p.step(dot, 0.075, 0.045), 0.42), c, "6a3322")          # a few moles
		# nails: pink, a pale moon, a white edge, a groove around them
		up_, x_ = p.attr("nailu"), p.attr("nail"); nc = p.mix(p.noise(60, 2), "c98975", "d69c88"); nc = p.mix(p.step(up_, -0.52, -0.66), nc, "e0b8a6"); nc = p.mix(p.mul(p.step(up_, 0.84, 0.94), 0.7), nc, "e6d3c0"); edge = p.step(p.math("ABSOLUTE", p.add(x_, 0.15)), 0.55, 0.1); c = p.mix(nail, c, nc); c = p.mix(p.mul(edge, 0.50), c, "8d3f30"); height = p.mixf(nail, height, p.mul(p.noise(900, 2, 0.5, p.pos((1, 1, 0.1))), 0.00003)); height = p.add(height, p.mul(edge, -0.00035))
		rough = p.ramp(mid, [(0.25, 0.62), (0.75, 0.50)]); rough = p.mixf(p.mul(palm, 0.6), rough, 0.58); rough = p.mixf(tips, rough, 0.50); rough = p.mixf(nail, rough, 0.33)
		return c, rough, 0.0, height
	return fn


def cloth_paint(w):
	linen = w["wear"] == "linen"; pitch = {"suit": 0.0013, "linen": 0.0015, "polo": 0.0019}[w["wear"]]
	def fn(p):
		u, v = p.attr("su"), p.attr("sv"); n, m = p.noise(30, 4, 0.6), p.noise(240, 3, 0.6); k = 2 * math.pi / pitch
		if w["wear"] == "suit": yarn = p.math("SINE", p.mul(p.add(u, v), k)); yarn = p.mul(p.math("MULTIPLY_ADD", yarn, 0.5, 0.5), p.math("MULTIPLY_ADD", p.math("SINE", p.mul(p.math("SUBTRACT", u, v), k * 2)), 0.25, 0.75))          # twill
		else: yarn = p.math("MULTIPLY_ADD", p.mul(p.math("SINE", p.mul(u, k)), p.math("SINE", p.mul(v, k))), 0.5, 0.5)          # plain weave or pique
		c = p.mix(p.mul(p.ramp(n, [(0.35, 0.0), (0.7, 1.0)]), 0.30), w["cloth"], "8f8a80" if linen else "000000"); c = p.mix(p.mul(yarn, 0.16 if linen else 0.20), c, "ffffff" if linen else p.mix(0.5, w["cloth"], "8c8c96")); c = p.mix(p.mul(p.ramp(m, [(0.55, 0.0), (0.8, 1.0)]), 0.12), c, "77726a" if linen else "6c6c74")
		h = p.add(p.mul(yarn, 0.00016), p.mul(m, 0.00012)); seam = p.step(p.math("ABSOLUTE", p.attr("seam")), 0.9, 0.2); stitch = p.mul(p.step(p.math("ABSOLUTE", p.attr("stitch")), 0.55, 0.25), p.step(p.math("SINE", p.mul(u if False else v, 2 * math.pi / 0.0034)), -0.2, 0.3)); c = p.mix(p.mul(seam, 0.55), c, "6d675d" if linen else "050506"); h = p.add(h, p.mul(seam, -0.0006)); c = p.mix(p.mul(stitch, 0.55), c, "f2efe8" if linen else p.mix(0.5, w["cloth"], "9a9aa6")); h = p.add(h, p.mul(stitch, 0.00025))
		rough = p.ramp(yarn, [(0.0, 0.92), (1.0, 0.78)]); metal = 0.0
		if "cuff" in w:
			cu = p.step(p.attr("cuff"), -0.2, 0.2); th = p.mul(p.math("SINE", p.mul(u, 2 * math.pi / 0.0009)), p.math("SINE", p.mul(v, 2 * math.pi / 0.0009))); cc = p.mix(p.mul(p.ramp(n, [(0.35, 0.0), (0.7, 1.0)]), 0.18), w["cuff"], "8a8a8c" if w["cuff"][0] in "de" else "000000"); c = p.mix(cu, c, cc); h = p.mixf(cu, h, p.mul(th, 0.00007)); rough = p.mixf(cu, rough, 0.62)
			bt = p.step(p.attr("button"), -0.2, 0.2); c = p.mix(bt, c, "0c0c0e" if w["wear"] == "suit" else "f0ece2"); rough = p.mixf(bt, rough, 0.28)
		return c, rough, metal, h
	return fn


def sleeve(w):
	"""A sleeve that is open at the wrist: outside, hollow, hem, buttons and the folds of the cloth."""
	f, h, a, t, up = axes(); L = np.linalg.norm(h - f); S = B["L UpperArm"]; b = Body(); P = lambda u, x, y: f + a * (L * u) + t * x + up * y; polo = w["wear"] == "polo"
	if polo:          # short: it ends above the elbow
		d = unit(f - S); n = np.linalg.norm(f - S); Q = lambda u: S + d * (n * u); e = 0.60; cut_ = (Q(e), d); o = curve([Q(0.05), Q(0.35), Q(0.70)], [0.0600, 0.0585, 0.0600]); inn = curve([Q(0.05), Q(0.35), Q(0.75)], [0.0575, 0.0560, 0.0578]); along = lambda q: (q - S) @ d - n * e; side = lambda q: (q - S) - np.outer((q - S) @ d, d); t0 = unit(t - d * (t @ d)); u0 = np.cross(d, t0)
	else:
		e = w["end"]; cut_ = (P(e, 0, 0), a); X = 0.0105; k = 1.06 if w["wear"] == "linen" else 1.0
		two = lambda g: (curve([S * 0.55 + f * 0.45 + t * X, P(-0.02, X, 0.002), P(0.35, X, 0.001), P(0.70, X, 0), P(1.05, X * 0.9, 0)], [(0.0560 * k) + g, (0.0540 * k) + g, (0.0455 * k) + g, (0.0375 * k) + g, 0.0318 + g]), curve([S * 0.55 + f * 0.45 - t * X, P(-0.02, -X, 0.002), P(0.35, -X, -0.001), P(0.70, -X, -0.001), P(1.05, -X * 0.9, -0.001)], [(0.0560 * k) + g, (0.0540 * k) + g, (0.0455 * k) + g, (0.0372 * k) + g, 0.0312 + g]))
		o = union(list(two(0.0)), 0.02); inn = union(list(two(-0.0024)), 0.02); along = lambda q: (q - f) @ a - L * e; side = lambda q: (q - f) - np.outer((q - f) @ a, a); t0, u0 = t, up
	b.add(o, "armL", 0.0)
	# folds: long soft waves that run around the arm, strong at the elbow, calm at the hem
	g = np.random.default_rng({"suit": 3, "linen": 8, "polo": 5}[w["wear"]]); wave = []
	for i in range(9 if not polo else 4): wave.append((g.uniform(-0.235, -0.045) if not polo else g.uniform(-0.12, -0.03), g.uniform(0, 6.28), g.uniform(0.5, 1.2) * g.choice([-1, 1]), g.uniform(0.0055, 0.0100), g.uniform(0.9, 1.7), g.uniform(0.6, 1.0)))
	size = {"suit": 0.0030, "linen": 0.0036, "polo": 0.0022}[w["wear"]]
	def folds(q):
		s = q.shape; q = q.reshape(-1, 3); x = along(q); r = side(q); ang = np.arctan2(r @ u0, r @ t0); d = np.zeros(len(q), np.float32)
		for at, ph, slope, wide, span, amp in wave:
			da = np.angle(np.exp(1j * (ang - ph))); c = x - at - slope * 0.016 * da; d += amp * np.exp(-(c / wide) ** 2) * np.exp(-(da / span) ** 2)
		d += 0.35 * noise(q, 38, 6) * np.clip(-x / 0.05, 0, 1); return (-size * d * np.clip(-x / 0.022, 0, 1)).astype(np.float32).reshape(s[:-1])
	b.add(Prim(folds, o.lo, o.hi), "", 0, "~")
	c, n_ = cut_; c = np.array(c, np.float32); n_ = np.array(n_, np.float32); b.add(Prim(lambda q: (q - c) @ n_, o.lo, o.hi), "", 0.0016, "&")
	deep_ = 0.034 if polo else 0.050; b.add(Prim(lambda q: np.maximum(inn.f(q) + np.clip((-along(q.reshape(-1, 3)).reshape(q.shape[:-1]) - 0.012) * 0.12, 0, 0.005), (c - n_ * deep_ - q) @ n_), inn.lo, inn.hi), "", 0.0008, "-")          # hollow only as far as you can look into it
	extra = {}
	if "cuff" in w:          # the shirt looks out from under the jacket
		out_ = 0.050 if w["wear"] == "suit" else 0.040; two2 = union(list(two(-0.0042)), 0.02); two3 = union(list(two(-0.0064)), 0.02); ce = np.array(P(e + out_, 0, 0), np.float32); cs = np.array(P(e - 0.16, 0, 0), np.float32)
		shell = Prim(lambda q: smax(smax(two2.f(q), -two3.f(q), 0.0008), smax((q - ce) @ n_, (cs - q) @ n_, 0.001), 0.0012), o.lo, o.hi); b.add(shell, "cuff", 0.0); extra["cuff"] = shell
		for i in range(4 if w["wear"] == "suit" else 2):
			u = e - 0.030 - i * 0.052; q0 = onto(b, P(u, 0, 0), unit(-t * 0.94 + up * 0.35), 0.075); nn = unit(q0 - P(u, 0, 0)); b.add(ball(q0, [0.0056, 0.0056, 0.0021], aim(nn)), "button", 0.0006); b.add(ball(q0 + nn * 0.0030, [0.0036, 0.0036, 0.0018], aim(nn)), "", 0.0008, "-")
	v, fc = b.mesh(); ob = obj("arm_sleeve", v, fc, Paint("cloth", cloth_paint(w)).m)
	q = verts(ob); r = side(q); ang = np.arctan2(r @ u0, r @ t0); attr(ob, "su", along(q) + 1.0); attr(ob, "sv", ang * 0.040 + 1.0); x = along(q) * 1000; hem = 16.0 if polo else 24.0
	attr(ob, "stitch", np.minimum(np.abs(x + hem), np.abs(x + hem + 1.8)) if polo else (np.minimum(np.abs(x + 3.0), np.abs(x + 58.0)) if w["wear"] == "linen" else np.full(len(q), 9.0))); sm = np.angle(np.exp(1j * (ang + 2.75))) * np.linalg.norm(r, axis=1) * 1000
	attr(ob, "seam", np.where(np.abs(x + hem - 1.0) < 1.2, x + hem - 1.0, sm) if polo else (np.where(np.abs(x + 59.5) < 1.2, x + 59.5, sm) if w["wear"] == "linen" else sm))
	if "cuff" in w: attr(ob, "cuff", np.clip(1.4 - np.abs(extra["cuff"].f(q)) * 1000 * 1.0, -30, 30)); fb = b.field(q); attr(ob, "button", np.clip(1.0 - fb["button"] * 1000 * 1.6, -30, 30))
	return ob


def watch(w, b):
	"""Case, bezel, dial with hands, and a bracelet of links. Worn on the left arm only."""
	f, h, a, t, up = axes(); c = h - a * 0.0125; R = np.stack([t, up, np.cross(t, up)], 1); s = np.sign(R[:, 2] @ a); R = np.stack([t, up, a * s], 1) if np.linalg.det(np.stack([t, up, a * s], 1)) > 0 else np.stack([-t, up, a * s], 1)
	lo, hi = w["metal"]; ang = np.linspace(-0.5, 1.5, 48) * math.pi; D = np.cos(ang)[:, None] * R[:, 0] + np.sin(ang)[:, None] * R[:, 1]
	wide = np.max([np.linalg.norm(onto_many(b, np.tile(c + a * x, (48, 1)), D, 0.050) - (c + a * x), axis=1) for x in (-0.0085, 0.0, 0.0085)], 0)[:-1]          # how thick the wrist is there, all around
	f_ = np.fft.rfft(np.maximum(wide, (np.roll(wide, 1) + np.roll(wide, -1)) / 2)); f_[7:] = 0; wide = np.fft.irfft(f_, 47) + 0.0014; wide = np.append(wide, wide[0]); Y = wide[int(np.argmin(np.abs(ang - math.pi / 2)))] - 0.0004
	def metal(p):
		g = p.noise(1.0, 3, 0.6, p.pos((60, 60, 60))); br = p.noise(1.0, 2, 0.5, p.pos((90, 90, 2200))); c_ = p.mix(p.ramp(g, [(0.3, 0.0), (0.7, 1.0)]), lo, hi); r = p.mixf(br, 0.20, 0.34); an = p.attr("ang"); ac = p.math("ABSOLUTE", p.attr("across")); fr = p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", an), 0.5))
		gap = p.math("MAXIMUM", p.step(fr, 0.44, 0.48), p.step(p.math("ABSOLUTE", p.math("SUBTRACT", ac, 0.42)), 0.060, 0.030)); c_ = p.mix(p.mul(gap, 0.75), c_, "1a140c"); return c_, p.mixf(gap, r, 0.6), 1.0, p.mul(gap, -0.0007)
	gold = Paint("links", metal); n, vs, fs, an, ac = 48, [], [], [], []; prof = [(-1.0, 0.0), (-0.96, 0.0016), (-0.45, 0.0025), (0.0, 0.0027), (0.45, 0.0025), (0.96, 0.0016), (1.0, 0.0)]
	for j, (z, e) in enumerate(prof):
		for i in range(n): q = 2 * math.pi * (i / (n - 1)) - math.pi / 2; k = 0.0085 + 0.0014 * max(0, math.sin(q)); vs.append(c + D[i] * (wide[i] + e) + R[:, 2] * (z * k)); an.append(i / (n - 1) * 26); ac.append(z)
	for j in range(len(prof) - 1):
		for i in range(n - 1): fs.append([j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i])
	band = obj("strap", np.array(vs), fs, gold.m); attr(band, "ang", an); attr(band, "across", ac); T = c + up * (Y + 0.0012); Rt = np.stack([R[:, 0], R[:, 2] * np.sign(np.cross(R[:, 0], R[:, 2]) @ up), up], 1); Rt = Rt if np.linalg.det(Rt) > 0 else np.stack([-Rt[:, 0], Rt[:, 1], up], 1)
	shiny = Paint("case", lambda p: (p.mix(p.ramp(p.noise(70, 3), [(0.3, 0.0), (0.7, 1.0)]), lo, hi), p.mixf(p.noise(300, 2), 0.14, 0.26), 1.0, None))
	def face(p):
		x, y = p.attr("dx"), p.attr("dy"); r = p.math("SQRT", p.add(p.mul(x, x), p.mul(y, y))); an_ = p.math("DIVIDE", p.math("ARCTAN2", y, x), 2 * math.pi); near = lambda k_: p.mul(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.add(p.mul(an_, k_), 0.5)), 0.5)), p.math("DIVIDE", p.mul(r, 2 * math.pi), k_))
		c_ = p.mix(p.step(r, 0.0, 0.016), "10151f", "05060a"); mk = p.mul(p.step(near(12.0), 0.00075, 0.00050), p.mul(p.step(r, 0.0098, 0.0102), p.step(r, 0.0134, 0.0130))); mn = p.mul(p.step(near(60.0), 0.00022, 0.00010), p.mul(p.step(r, 0.0126, 0.0128), p.step(r, 0.0136, 0.0134))); c_ = p.mix(p.math("MAXIMUM", mk, mn), c_, "f3f0e4")
		for deg, ln, th in ((128, 0.0078, 0.00085), (10, 0.0115, 0.00060), (236, 0.0120, 0.00020)):
			co, si = math.cos(math.radians(deg)), math.sin(math.radians(deg)); al = p.add(p.mul(x, co), p.mul(y, si)); ax = p.math("ABSOLUTE", p.math("SUBTRACT", p.mul(y, co), p.mul(x, si))); c_ = p.mix(p.mul(p.mul(p.step(ax, th + 0.0001, th - 0.0001), p.step(al, -0.0020, -0.0016)), p.step(al, ln, ln - 0.0004)), c_, "d23a2a" if th < 0.0003 else "f6f4ec")
		return p.mix(p.step(r, 0.0011, 0.0009), c_, hi), 0.10, 0.0, None
	case = revolve("case", [(0.0176, -0.0045), (0.0192, -0.0020), (0.0196, 0.0015), (0.0190, 0.0040), (0.0172, 0.0056), (0.0158, 0.0060), (0.0148, 0.0052)], T, Rt, 36, shiny.m); dial = revolve("dial", [(0.0150, 0.0054), (0.0075, 0.0055), (0.0, 0.0055)], T, Rt, 36, Paint("dial", face).m); q = (verts(dial) - T) @ Rt; attr(dial, "dx", q[:, 0]); attr(dial, "dy", q[:, 1])
	knob = revolve("knob", [(0.0, 0.0225), (0.0026, 0.0222), (0.0028, 0.0190), (0.0020, 0.0185)], T + up * 0.0008, np.stack([up, np.cross(Rt[:, 1], up), Rt[:, 1]], 1) if np.linalg.det(np.stack([up, np.cross(Rt[:, 1], up), Rt[:, 1]], 1)) > 0 else np.eye(3), 12, shiny.m)
	bi, bw = weigh(np.array([c + D[i] * wide[i] for i in range(0, 47, 4)], np.float32), b); W = np.zeros(len(RAW["names"]), np.float32); np.add.at(W, bi.ravel(), bw.ravel()); how = four(W[None])          # as the skin under it does on average
	return [(q_, how) for q_ in (band, case, dial, knob)]


def signet(w):
	lo, hi = w["metal"]; a, c = B["L Finger3"], B["L Finger31"]; d = unit(c - a); up = back_of("L"); up = unit(up - d * (up @ d)); shiny = Paint("ring", lambda p: (p.mix(p.ramp(p.noise(200, 3), [(0.3, 0.0), (0.7, 1.0)]), lo, hi), 0.20, 1.0, None)); at = a * 0.42 + c * 0.58; R = np.stack([np.cross(up, d), up, d], 1)
	return [(revolve("ring", [(0.0106, -0.0030), (0.0118, -0.0026), (0.0124, 0.0), (0.0118, 0.0026), (0.0106, 0.0030)], at, R, 28, shiny.m), "L Finger3"), (revolve("seal", [(0.0060, -0.0030), (0.0064, 0.0010), (0.0056, 0.0020), (0.0, 0.0020)], at + up * 0.0118, aim(up), 18, shiny.m), "L Finger3")]


def build(name, quick):
	w = WHO[name]; b = Body(); f, h, a, t, up = axes(); P = limbs(b, w); hand(b, "L", w["fat"], w["wrist"], bony=0.85)
	root = [B["L Finger%d" % i] for i in range(5)]; d_ = back_of("L"); palm = b.items[-1]
	for i in range(5):          # soft pads on the inner side of the fingers
		q = [root[i]] + [B["L Finger%d%d" % (i, j)] for j in (1, 2)] + [B["L Tip%d" % i]]; fr = [1.12, 1.0, 1.05, 1.0, 0.88][i] * w["fat"]
		for j in range(3):
			e = q[j + 1] - q[j]; ln = np.linalg.norm(e); e = e / ln; n = nail_up("L", i, e, d_); r = [0.0098, 0.0090, 0.0078][j] * fr
			if i == 0 and j == 0: continue
			b.add(ball(q[j] + e * ln * (0.60 if j == 2 else 0.5) - n * r * 0.34, [r * 0.93, ln * (0.44 if j == 2 else 0.40), r * 0.86], np.stack([np.cross(e, n), e, n], 1).astype(np.float32)), "fingerL%d" % i, 0.004)
	vein = veins(b, w, P); lines = []
	for pts in ([(0.86, 1.05), (0.80, 1.6), (0.74, 2.3), (0.76, 3.0), (0.84, 3.6)], [(0.74, 1.0), (0.66, 1.7), (0.54, 2.6), (0.42, 3.4), (0.36, 3.9)], [(0.74, 0.95), (0.62, 1.35), (0.44, 1.75), (0.24, 2.0), (0.06, 2.2)]):          # the lines of the palm
		q = []
		for (v_, s), k_ in zip(*flow(pts)): i = int(np.clip(int(s) - 1, 0, 2)); x = s - 1 - i; g = root[1 + i] * (1 - x) + root[2 + i] * x; q.append(onto(b, h * (1 - v_) + g * v_, -d_, 0.045, 0.0011 * (1 - k_)))
		lines.append(limb(q, [0.0004] * len(q)))
	v, fc = b.mesh(); high = obj("arm_skin", v, fc, Paint("skin", skin_paint(w["skin"])).m); masks(high, b, ["nail"]); creases(high); q = verts(high)
	nrm = np.empty(len(q) * 3, np.float32); high.data.vertices.foreach_get("normal", nrm); nrm = nrm.reshape(-1, 3); attr(high, "palmar", -(nrm @ d_) * np.clip(((q - h) @ unit(root[2] - h)) / 0.05 + 1.2, 0.35, 1)); attr(high, "vein", np.min([c.f(q) for c in vein], 0) * 1000); attr(high, "lines", np.min([c.f(q) for c in lines], 0) * 1000)
	nu = np.full(len(q), 0.0, np.float32); best = np.full(len(q), 1e9)
	for i in range(5):
		p1, p2 = B["L Finger%d2" % i], B["L Tip%d" % i]; d = p2 - p1; ln = np.linalg.norm(d); d /= ln; c = p1 + d * (ln * 0.84); fr = [1.25, 1.0, 1.05, 1.0, 0.88][i] * w["fat"]; r = np.linalg.norm(q - c, axis=1); k = r < best; nu[k] = ((q[k] - c) @ d) / (0.0090 * fr); best = np.minimum(best, r)
	attr(high, "nailu", nu); pieces = []; L = np.linalg.norm(h - f)
	def bend(x): return weigh(x, b)
	sl = sleeve(w); start = 0.0 if w["wear"] == "polo" else w["end"] - 0.12
	pieces.append(dict(high=high, tris=5200, weigh=bend, cut=(None if w["wear"] == "polo" else (f + a * (L * start), a)), fur=(lambda: hairs(b, w, P)) if w["hair"] else None))
	pieces.append(dict(high=sl, tris=2600, weigh=lambda x: arm_only(x), hem=True))
	return dict(high=high, pieces=pieces, arm_extra=(watch(w, b) if w.get("watch") else []) + (signet(w) if w.get("ring") else []))


def arm_only(q):
	"""Cloth follows the upper arm and the forearm, not the hand."""
	W = np.zeros((len(q), len(RAW["names"])), np.float32); idx = {n.replace("Bip01 ", ""): i for i, n in enumerate(RAW["names"])}; c = chain(["L UpperArm", "L Forearm"], q)
	for n, x in c.items(): W[:, idx[n]] += x
	return four(W)


def hairs(b, w, P):
	"""Short dark hair on the back of the forearm."""
	f, h, a, t, up = axes(); g = np.random.default_rng(9); vs, fs = [], []; n = 1500; k = 5; U, G = g.uniform(-0.05, 0.95, n), g.normal(-12, 46, n); O = f + np.outer(U, h - f); R = np.radians(G); D = np.outer(np.cos(R), up) + np.outer(np.sin(R), t); at = onto_many(b, O, D, 0.075, 0.0002)
	for i in range(n):
		deg, d, p = G[i], D[i], at[i]; e = unit(a * 0.72 - np.cross(a, d) * 0.62 * (1 if deg > -10 else 0.4) + g.normal(0, 0.20, 3)); L = g.uniform(0.006, 0.015); r = g.uniform(0.00009, 0.00015); s = unit(np.cross(e, d)); base = len(vs)
		for j in range(k): x = j / (k - 1); c = p + e * (L * x) + d * (0.0011 * math.sin(min(x * 1.4, 1) * 1.7) - 0.0010 * x * x) + s * (0.0010 * x * x * math.sin(i)); z = r * (1 - 0.85 * x); vs += [c - s * z, c + d * z * 0.8, c + s * z]
		for j in range(k - 1): q = base + j * 3; fs += [[q, q + 1, q + 4, q + 3], [q + 1, q + 2, q + 5, q + 4]]
	return obj("arm_hair", np.array(vs), fs, Paint("armhair", lambda p: (p.mix(p.noise(300, 2), "33211a", "6a4630"), 0.6, 0.0, None)).m)
