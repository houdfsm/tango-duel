"""CAPPUCCINA: a ballerina with a cup of cappuccino for a head. Arms and shoulders come from a library person."""
import numpy as np
from kit import *
import kit
from parts import *

NAME = "cappuccina"
TEX = "Sports_Female_02"
C = np.array([0.0, -0.026, 0.0])          # middle of the cup
CUP = [(0, 1.558), (0.057, 1.558), (0.064, 1.566), (0.062, 1.580), (0.080, 1.596), (0.104, 1.632), (0.120, 1.685), (0.1285, 1.745), (0.1325, 1.796), (0.1300, 1.800), (0, 1.800)]


def cup_r(z): return float(np.interp(z, [q[1] for q in CUP[2:9]], [q[0] for q in CUP[2:9]]))


def front(x, z, out=0.0):
	r = cup_r(z) + out
	return np.array([x, C[1] - np.sqrt(max(r * r - x * x, 0)), z])


ER = 0.036
EYE = front(0.050, 1.716, -0.022)


def build(quick):
	b = Body()
	b.add(lathe(C, rounded(CUP, 4)), "cup", 0.0)
	b.add(lathe(C, [(0, 1.784), (0.1245, 1.784), (0.1275, 1.83), (0, 1.83)]), "", 0.003, "-")
	b.add(ball(C + [0, 0, 1.779], [0.1255, 0.1255, 0.036]), "foam", 0.0)
	b.add(ball(C + [0.034, 0.030, 1.800], [0.058, 0.052, 0.021]), "foam", 0.02); b.add(ball(C + [-0.045, 0.035, 1.797], [0.050, 0.045, 0.021]), "foam", 0.02); b.add(ball(C + [-0.01, -0.045, 1.795], [0.062, 0.045, 0.019]), "foam", 0.02)
	b.add(curve([C + [0.117, 0.012, 1.762], C + [0.168, 0.018, 1.776], C + [0.196, 0.021, 1.735], C + [0.180, 0.019, 1.672], C + [0.140, 0.014, 1.640], C + [0.098, 0.008, 1.640]], [0.0125, 0.0112, 0.0108, 0.0108, 0.0112, 0.0130]), "cup", 0.012)
	b.add(lathe(C, [(0, 1.544), (0.050, 1.542), (0.095, 1.546), (0.140, 1.561), (0.1445, 1.5655), (0.1405, 1.5685), (0.095, 1.555), (0.050, 1.552), (0, 1.552)]), "saucer", 0.003)
	# coffee that ran over
	for a, z0, z1, rr in ((-158, 1.795, 1.700, 0.0066), (-147, 1.795, 1.742, 0.0052), (30, 1.796, 1.735, 0.0058)):
		d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); at = lambda z, o: C + d * (cup_r(z) + o) + [0, 0, z]
		b.add(limb([at(1.803, -0.006), at(z0, 0.0005), at(z1, 0.0005)], [rr * 1.3, rr, rr * 0.8]), "coffee", 0.004); b.add(ball(at(z1, 0.001), rr * 1.35), "coffee", 0.004)
	# the face
	for m in (1, -1):
		e = EYE * [m, 1, 1]; lid = ball(e, ER + 0.0045); t = np.array([m * 0.16, -0.30, 1.0]); t = (t / np.linalg.norm(t)).astype(np.float32)
		b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=t: smax(l.f(q), -((q - e) @ t - 0.0175), 0.003), lid.lo, lid.hi), "lid", 0.006)
		low = np.array([m * 0.10, 0.10, -1.0]); low = (low / np.linalg.norm(low)).astype(np.float32)
		b.add(Prim(lambda q, l=lid, e=e.astype(np.float32), t=low: smax(l.f(q), -((q - e) @ t - 0.0255), 0.003), lid.lo, lid.hi), "under", 0.006)
	b.add(ball(front(0, 1.688, -0.002), [0.0095, 0.012, 0.0085]), "cup", 0.012)
	z = 1.652
	b.add(curve([front(-0.031, z + 0.002, -0.001), front(-0.012, z + 0.0085, 0.004), front(0, z + 0.0055, 0.004), front(0.012, z + 0.0085, 0.004), front(0.031, z + 0.002, -0.001)], [0.0030, 0.0066, 0.0055, 0.0066, 0.0030]), "lips", 0.003)
	b.add(curve([front(-0.029, z + 0.0005, -0.001), front(-0.012, z - 0.0075, 0.004), front(0.012, z - 0.0075, 0.004), front(0.029, z + 0.0005, -0.001)], [0.0028, 0.0078, 0.0078, 0.0028]), "lips", 0.0012)
	# a satin bow where the handle starts
	k = C + [0.128, -0.012, 1.792]
	for m in (-1, 1):
		d = np.array([0.62, 0.78, 0]) * m; b.add(Prim(lambda q, k=k, d=d.astype(np.float32): (lambda a, u, w: (lambda t: np.sqrt((np.sqrt((a - 0.028) ** 2 * 0.55 + u ** 2) - 0.0165) ** 2 + (np.maximum(np.abs(w) - 0.009, 0)) ** 2) - 0.0034)(0))((q - k) @ d, (q - k) @ V(0, 0, 1) - 0.010 - 0.25 * ((q - k) @ d), (q - k) @ np.array([-d[1], d[0], 0], np.float32)), k + d * 0.028 - 0.045, k + d * 0.028 + 0.045), "bow", 0.004)
	b.add(ball(k, [0.0105, 0.0105, 0.0110]), "bow", 0.004)
	for d in ([-0.012, -0.020, -0.042], [0.022, 0.006, -0.044]): b.add(limb([k, k + np.array(d) * 0.5 + [0.004, 0, 0], k + d], [0.005, 0.0075, 0.0085]), "bow", 0.005)
	# hips, tights and shoes
	b.add(ball((0, 0.016, 0.935), [0.143, 0.100, 0.090]), "pelvis", 0.02)
	for s, m in (("L", 1), ("R", -1)):
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]; x = O[0]
		b.add(curve([T + [0, 0.012, 0.0], T * 0.66 + K * 0.34 + [0, 0.004, 0], K + [0, 0.004, 0.02], K * 0.72 + O * 0.28 + [0, 0.018, 0], K * 0.35 + O * 0.65 + [0, 0.010, 0], O + [0, 0.006, 0.005], O + [0, 0.004, -0.045]], [0.083, 0.0735, 0.0520, 0.0535, 0.0400, 0.0312, 0.0320]), "leg" + s, 0.03)
		b.add(ball(K + [0, -0.024, 0.006], [0.028, 0.026, 0.034]), "leg" + s, 0.035)
		b.add(curve([(x - m * 0.002, 0.052, 0.036), (x + m * 0.004, 0.0, 0.043), (x + m * 0.016, -0.075, 0.037), (x + m * 0.028, -0.130, 0.027), (x + m * 0.034, -0.172, 0.022)], [0.034, 0.035, 0.036, 0.031, 0.021]), "foot" + s, 0.025)
	floor(b)
	v, f = b.mesh(0.0036 if quick else 0.0026)

	def china(p):
		z = p.axis(2); x = p.axis(0); y = p.axis(1); ax = p.math("ABSOLUTE", x)
		# porcelain with a gold rim and a coffee band
		col = p.mix(p.noise(14, 2), "f1ece2", "fbf8f1"); rough = 0.16; h = p.mul(p.noise(40, 2), 0.0002)
		cup = p.math("MAXIMUM", p.step(p.attr("cup"), -1, 1), p.step(p.attr("saucer"), -1, 1))
		blush = p.step(p.dist(tuple(front(0.083, 1.676)), (1.0, 0.6, 1.25)), 0.030, 0.004); blush = p.math("MAXIMUM", blush, p.step(p.dist(tuple(front(-0.083, 1.676)), (1.0, 0.6, 1.25)), 0.030, 0.004)); col = p.mix(p.mul(blush, 0.62), col, "e98d86")
		gold = p.mul(p.step(p.attr("cup"), -1, 1), p.step(z, 1.7905, 1.7925)); r = p.dist((float(C[0]), float(C[1]), 0), (1, 1, 0)); g2 = p.mul(p.step(p.attr("saucer"), -1, 1), p.step(r, 0.1355, 0.1370)); gold = p.math("MAXIMUM", gold, g2); col = p.mix(gold, col, "c08a3a"); rough = p.mixf(gold, rough, 0.28)
		# foam with a heart in it
		fo = p.step(p.attr("foam"), -0.3, 0.3); n = p.noise(24, 4, 0.6); fc = p.mix(p.ramp(n, [(0.35, 0.0), (0.65, 1.0)]), "9b5f33", "b97a48")
		hx = p.math("DIVIDE", p.math("SUBTRACT", x, float(C[0])), 0.052); hy = p.math("DIVIDE", p.math("SUBTRACT", p.math("MULTIPLY", p.math("SUBTRACT", y, float(C[1])), 1.0), 0.002), 0.052)
		a2 = p.math("ABSOLUTE", hx); hh = p.math("SUBTRACT", hy, p.math("SUBTRACT", p.mul(p.math("SQRT", p.math("ADD", a2, 0.0001)), 0.72), 0.12)); heart = p.add(p.mul(hx, hx), p.mul(hh, hh)); wob = p.add(heart, p.mul(p.math("SUBTRACT", p.noise(30, 2), 0.5), 0.35))
		white = p.math("MAXIMUM", p.step(wob, 1.02, 0.92), p.mul(p.step(wob, 1.55, 1.62), p.step(wob, 2.0, 1.92))); white = p.math("MAXIMUM", white, p.step(p.add(r, p.mul(n, 0.016)), 0.118, 0.123)); fc = p.mix(white, fc, "f3e3c8"); dust = p.step(p.cells(190), 0.16, 0.05); fc = p.mix(p.mul(p.mul(dust, p.step(p.noise(16, 2), 0.5, 0.65)), 0.7), fc, "4a2712")
		col = p.mix(fo, col, fc); rough = p.mixf(fo, rough, 0.62); bub = p.cells(150); h = p.mixf(fo, h, p.add(p.mul(p.step(bub, 0.25, 0.0), -0.0009), p.mul(p.noise(60, 3), 0.0018)))
		cf = p.step(p.attr("coffee"), -0.3, 0.3); col = p.mix(cf, col, p.mix(p.noise(40, 2), "4a240f", "6e3a1a")); rough = p.mixf(cf, rough, 0.10)
		lid = p.step(p.attr("lid"), -0.3, 0.3); col = p.mix(lid, col, p.mix(p.noise(90, 3), "a9663f", "d08f61")); rough = p.mixf(lid, rough, 0.30)
		lp = p.step(p.attr("lips"), -0.3, 0.3); mid = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", z, p.math("MULTIPLY_ADD", p.mul(x, x), 2.2, 1.6525))), 0.0016, 0.0004); col = p.mix(lp, col, p.mix(mid, "b3121f", "3b060a")); rough = p.mixf(lp, rough, 0.14)
		bw = p.step(p.attr("bow"), -0.3, 0.3); sat = p.noise(1.0, 3, 0.5, p.pos((160, 160, 30))); col = p.mix(bw, col, p.mix(sat, "d9788c", "f0a5b2")); rough = p.mixf(bw, rough, 0.33); h = p.mixf(bw, h, p.mul(sat, 0.0006))
		# tights: fine knit, paler where they stretch; satin shoes with ribbons wound up to the calf
		leg = p.math("MAXIMUM", p.math("MAXIMUM", p.step(p.attr("legL"), -8, 0), p.step(p.attr("legR"), -8, 0)), p.math("MAXIMUM", p.step(p.attr("pelvis"), -4, 0), p.step(z, 0.9, 0.8)))
		knit = p.mul(p.math("SINE", p.mul(z, 2600)), 0.5); tc = p.mix(p.noise(7, 3), "ecd9cf", "f7ebe4"); tc = p.mix(p.mul(p.math("GREATER_THAN", knit, 0.1), 0.10), tc, "c9a99c"); col = p.mix(leg, col, tc); rough = p.mixf(leg, rough, 0.55); h = p.mixf(leg, h, p.mul(knit, 0.00012))
		edge = p.math("ADD", z, p.mul(p.step(y, -0.09, 0.02), -0.022)); shoe = p.mul(p.step(edge, 0.052, 0.049), p.step(z, 0.2, 0.1)); shoe = p.math("MAXIMUM", shoe, p.mul(p.step(y, 0.040, 0.046), p.step(z, 0.081, 0.078)))
		turn = p.math("ARCTAN2", p.math("SUBTRACT", y, 0.020), p.math("SUBTRACT", ax, 0.116)); wind = p.math("DIVIDE", p.math("SUBTRACT", z, 0.085), 0.052)
		def ribbon(sign): return p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.add(wind, p.mul(turn, sign / (2 * math.pi)))), 0.5)), 0.115, 0.095)
		rb = p.mul(p.math("MAXIMUM", ribbon(1), ribbon(-1)), p.mul(p.step(z, 0.074, 0.078), p.step(z, 0.243, 0.239))); sh = p.math("MAXIMUM", shoe, rb)
		s2 = p.noise(1.0, 4, 0.5, p.pos((220, 60, 220))); col = p.mix(sh, col, p.mix(s2, "d98a94", "f3b9bd")); rough = p.mixf(sh, rough, 0.30); h = p.mixf(sh, h, p.add(0.0011, p.mul(s2, 0.0003))); sole = p.step(z, 0.007, 0.004); col = p.mix(sole, col, "7a5844"); rough = p.mixf(sole, rough, 0.8)
		return col, rough, 0.0, h
	high = obj("cup", v, f, Paint("china", china).m)
	masks(high, b, ["cup", "saucer", "foam", "coffee", "lid", "lips", "bow", "legL", "legR", "pelvis"])
	extra = []
	for m, s in ((1, "L"), (-1, "R")):
		extra.append((eye("eye" + s, EYE * [m, 1, 1], ER, (m * 0.05, -1, 0.0), Paint("eye" + s, eye_paint(tuple(EYE), (0.03, -1, 0.02), "5d8a4a", "1d2c14", 0.52, 0.27)).m), "Head"))
	# lashes and brows
	ink = Paint("ink", lambda p: ("120a08", 0.5, 0.0, None)); br = Paint("brows", lambda p: (p.mix(p.noise(200, 2), "4a2614", "6b3a20"), 0.7, 0.0, None)); fine = []
	for m in (1, -1):
		e = EYE * [m, 1, 1]; rr = ER + 0.0052
		def on(az, el, o=0.0): return e + (rr + o) * np.array([m * math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)])
		edge = [on(a, 0.30 + 0.20 * math.cos(a * 1.1), 0.0005) for a in np.linspace(-0.85, 1.15, 9)]; fine.append(tube("line", edge, [0.0012, 0.0016, 0.002, 0.0022, 0.0024, 0.0025, 0.0026, 0.0026, 0.0016], 6, ink.m))
		for a, l in ((-0.45, 0.010), (-0.05, 0.013), (0.35, 0.016), (0.70, 0.019), (1.0, 0.021)):
			p0 = on(a, 0.30 + 0.20 * math.cos(a * 1.1)); d = np.array([m * (0.30 + a * 0.75), -0.85 + abs(a) * 0.25, 0.45]); d /= np.linalg.norm(d)
			fine.append(tube("lash", [p0 - d * 0.002, p0 + d * l * 0.5 + [0, 0, l * 0.10], p0 + d * l * 0.85 + [0, 0, l * 0.45]], [0.0018, 0.0013, 0.0004], 5, ink.m))
		fine.append(tube("brow", [front(m * x, zz, 0.0015) for x, zz in ((0.020, 1.7635), (0.040, 1.7735), (0.062, 1.7735), (0.086, 1.7615))], [0.0026, 0.0036, 0.0032, 0.0010], 7, br.m))
	extra.append((join("lashes", fine), "Head"))
	# the tutu: three ruffled rings
	def tulle(p):
		r = p.attr("out"); net = p.math("MAXIMUM", p.math("ABSOLUTE", p.math("SINE", p.mul(p.add(p.axis(0), p.axis(1)), 1300))), p.math("ABSOLUTE", p.math("SINE", p.mul(p.math("SUBTRACT", p.axis(0), p.axis(1)), 1300)))); c = p.mix(p.step(net, 0.93, 0.99), "e6d5c4", "fbf3ea"); c = p.mix(p.mul(p.step(r, 0.25, 0.0), 0.6), c, "b98f72")
		lace = p.mul(p.step(r, 0.80, 0.82), p.step(p.cells(70), 0.30, 0.36)); c = p.mix(p.mul(lace, 0.8), c, "a8693f"); c = p.mix(p.step(r, 0.955, 0.965), c, "7a4322")
		return c, 0.7, 0.0, p.mul(net, 0.0003)
	tm = Paint("tulle", tulle); rings = []
	for li, (r1, z0, dz, n, ph, amp) in enumerate(((0.322, 0.992, 0.004, 13, 0.0, 0.017), (0.302, 0.972, -0.030, 12, 0.7, 0.018), (0.272, 0.955, -0.062, 11, 1.9, 0.017))):
		seg, rows = n * 5, 5; vs, fs, u = [], [], []
		for j in range(rows):
			t = j / (rows - 1)
			for i in range(seg):
				a = 2 * math.pi * i / seg; k = t ** 1.2; rx, ry = 0.128 + (r1 - 0.128) * t, 0.092 + (r1 * 0.96 - 0.092) * t; wave = math.sin(a * n + ph) * amp * k; ruff = 1 + 0.02 * k * math.cos(a * n + ph)
				vs.append((math.cos(a) * rx * ruff, 0.012 + math.sin(a) * ry * ruff, z0 + dz * t + 0.012 * math.sin(t * 3.1) + wave)); u.append(t)
		for j in range(rows - 1):
			for i in range(seg): q = (i + 1) % seg; fs.append([j * seg + i, j * seg + q, (j + 1) * seg + q, (j + 1) * seg + i])
		k = len(vs); fs += [[q + k for q in x[::-1]] for x in fs]; vs += [(x, y, zz - 0.0012) for x, y, zz in vs]; o = obj("ring", np.array(vs), fs, tm.m); attr(o, "out", u * 2); rings.append(o)
	tutu = join("tutu", rings); q = verts(tutu); W = np.zeros((len(q), len(RAW["names"])), np.float32); idx = lambda n: RAW["names"].index("Bip01 " + n); rr = np.clip((np.hypot(q[:, 0], q[:, 1]) - 0.13) / 0.18, 0, 1)
	for s, m in (("L", 1), ("R", -1)): W[:, idx(s + " Thigh")] = 0.26 * rr * np.clip(0.5 + m * q[:, 0] / 0.25, 0, 1) * np.where(q[:, 1] < 0.05, 1.0, 0.4)
	W[:, idx("Pelvis")] = 1 - W.sum(1); extra.append((tutu, four(W)))
	# arms and shoulders of the library person, in a satin bodice
	d = avatar(TEX); tex = kit.DATA + "/" + TEX
	def person(part):
		def fn(p):
			c = p.picture(tex + "_%s_c.png" % part); nm = p.node("NormalMap", {"Color": p.picture(tex + "_%s_n.png" % part, True)}, uv_map="UV").outputs[0]; q = p.split(c); warm = p.math("SUBTRACT", q[0], q[2]); lum = p.math("ADD", p.mul(q[0], 0.5), p.mul(q[2], 0.5)); z = p.axis(2); ax = p.math("ABSOLUTE", p.axis(0))
			if part == "head": return c, 0.5, 0.0, ("n", nm)
			cloth = p.step(p.math("DIVIDE", warm, p.add(q[0], 0.02)), 0.30, 0.20); shade = p.ramp(lum, [(0.05, 0.42), (0.42, 1.0)]); sat = p.noise(1.0, 3, 0.5, p.pos((240, 240, 50))); body = p.step(ax, 0.30, 0.28)
			cc = p.mix(sat, "ead2b8", "f8e8d6"); cc = p.mix(1.0, cc, shade, "MULTIPLY"); cc = p.mix(p.mul(p.step(p.math("ABSOLUTE", p.math("SUBTRACT", ax, p.math("MULTIPLY_ADD", p.math("ABSOLUTE", p.math("SUBTRACT", z, 1.12)), 0.22, 0.052))), 0.0040, 0.0028), body), cc, "8a5230")
			fy = p.step(p.axis(1), -0.02, -0.05); t = p.math("FRACT", p.math("DIVIDE", z, 0.040)); zig = p.math("ABSOLUTE", p.math("SUBTRACT", t, 0.5)); lace = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", ax, p.mul(zig, 0.056))), 0.0036, 0.0024); lace = p.mul(p.mul(lace, fy), p.mul(p.step(z, 1.045, 1.05), p.step(z, 1.285, 1.28))); cc = p.mix(lace, cc, "6f3d20"); cc = p.mix(p.step(ax, 0.40, 0.42), cc, "e39aa4")
			return p.mix(cloth, c, cc), p.mixf(cloth, 0.52, 0.34), 0.0, ("n", nm)
		return fn
	people = []
	for s in d["surf"]:
		part = s["name"].split("_")[1]
		if part == "opacity": continue
		vv = rebone(d, s["v"], s["b"], s["w"]); ix = s["ix"]; zc = vv[ix][:, :, 2]
		ok = (zc.min(1) > 0.945) if part == "body" else (zc.max(1) < 1.565) & (vv[ix][:, :, 1].max(1) < 0.098)
		if part == "body": ok |= np.abs(vv[ix][:, :, 0]).min(1) > 0.35
		ix = ix[ok]; use = np.unique(ix); mp = np.zeros(len(vv), int); mp[use] = np.arange(len(use)); uv = s["uv"][use].copy(); uv[:, 1] = 1 - uv[:, 1]
		o = obj("her_" + part, vv[use], mp[ix], Paint("skin_" + part, person(part)).m, uv); bi, bw = place(d, s["b"][use], s["w"][use]); people.append((o, (bi, bw)))
		log(o.name, len(ix), "triangles")
	extra += people
	b2 = Body()
	for it in b.items:
		if it[3] == "+": b2.items.append((it[0], it[1] if it[1][:3] in ("leg", "foo", "pel") else "head", *it[2:]))
	keep = lambda q: np.clip(np.where((q[:, 2] > 1.6) & (q[:, 1] < -0.10), 1.0, 0) + np.where(q[:, 2] > 1.54, 0.45, 0.1), 0, 1)
	def roomy(o):
		q = verts(o)
		if o.name.startswith("her_body"): return np.where(np.abs(q[:, 0]) > 0.33, 1.7, 1.15)
		if o.name.startswith("cup"): return np.where((q[:, 2] > 1.58) & (q[:, 1] < -0.06), 1.5, np.where(q[:, 2] > 1.54, 1.15, 0.75))
		return {"tutu": 0.6, "her_head": 0.8, "lashes": 0.8}.get(o.name, 1.2)
	return dict(high=high, tris=5200, keep=keep, weigh=lambda q: weigh(q, b2, 0.012), extra=extra, roomy=roomy)
