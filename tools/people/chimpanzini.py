"""CHIMPANZINI: a stern green ape who grew out of a peeled banana. Nobody dares to ask."""
import numpy as np
from kit import *
from parts import *

NAME = "chimpanzini"
ER = 0.0175
EYE = np.array([0.0350, -0.1040, 1.7215]); LOOK = np.array([0.10, -1.0, -0.02])
# the banana: from the split at the chest down to the hips, then its end curls up behind him
PATH = np.array([(0, 0.004, 1.235), (0, -0.008, 1.120), (0, -0.006, 1.000), (0, 0.010, 0.905), (0, 0.055, 0.835), (0, 0.150, 0.788), (0, 0.262, 0.796), (0, 0.352, 0.856), (0, 0.402, 0.940), (0, 0.424, 1.012), (0, 0.430, 1.060)], float)
FAT = [0.146, 0.162, 0.166, 0.160, 0.138, 0.092, 0.0600, 0.0425, 0.0270, 0.0195, 0.0220]
CORE = curve(PATH, FAT, 8)


def five(q):
	"""The banana with its edges."""
	t, a = along(q); return CORE.f(q) * 0.94 - 0.050 * np.interp(t, range(11), FAT).astype(np.float32) * np.cos(5 * a + math.pi / 2) * np.clip(8.6 - t, 0, 1)


PEELS = [(-57, 1.0), (-123, 1.0), (30, 0.92), (90, 0.96), (150, 0.92)]          # direction, size


def along(q):
	"""How far a point is along the banana (0..10) and the angle around it."""
	n = len(PATH) - 1; best = np.full(q.shape[:-1], 1e9, np.float32); t_ = np.zeros_like(best); a_ = np.zeros_like(best)
	for i in range(n):
		a, d = PATH[i].astype(np.float32), (PATH[i + 1] - PATH[i]).astype(np.float32); t = np.clip((q - a) @ d / float(d @ d), 0, 1); w = q - a - t[..., None] * d; r = norm(w); hit = r < best; f = d / np.linalg.norm(d); up = np.cross(V(1, 0, 0), f)
		best = np.where(hit, r, best); t_ = np.where(hit, i + t, t_); a_ = np.where(hit, np.arctan2(w @ up.astype(np.float32), w[..., 0]), a_)
	return t_, a_


def hairy(q):
	"""1 where fur grows: head without the face, neck, chest, arms to the wrist, legs to the ankle."""
	x, y, z = np.abs(q[..., 0]), q[..., 1], q[..., 2]; e = np.where(z > 1.70, 4.0, 2.0); face = ((x / np.where(z > 1.70, 0.0850, 0.0790)) ** e + (np.abs(z - 1.674) / 0.111) ** e < 1) & (y < -0.035); ear = (x > 0.0985) & (z > 1.655)
	head = (z > 1.52) & ~face & ~ear; H = B["L Hand"]; F = B["L Forearm"]; d = (H - F) / np.linalg.norm(H - F); far = (np.stack([x, y, z], -1) - H) @ d
	arm = (x > 0.17) & (z < 1.56) & (z > 0.9) & (far < -0.020); chest = (x <= 0.17) & (z <= 1.52) & (z > 1.372 - 1.0 * np.maximum(x - 0.060, 0) - 0.9 * np.clip(y, 0, 0.1)); leg = (z < 0.86) & (z > 0.088) & (y < 0.10) & (five(np.asarray(q, np.float32)) > 0.0040)
	return (head | arm | chest | leg).astype(np.float32)


def flow(q):
	"""The way the hair lies."""
	x, y, z = q[:, 0], q[:, 1], q[:, 2]; d = np.zeros_like(q); s = np.sign(x)
	d[:] = [0, 0.12, -1]; k = np.clip((z - 1.60) / 0.10, 0, 1)[:, None]; d = d * (1 - k) + k * np.stack([x * 1.5, np.full_like(x, 1.0), np.full_like(x, -0.45)], 1)
	a = np.abs(x) > 0.17; arm = (B["L Hand"] - B["L UpperArm"]) / np.linalg.norm(B["L Hand"] - B["L UpperArm"]); m = a & (z < 1.52) & (z > 0.9); d[m] = np.stack([s[m] * arm[0], np.full(m.sum(), arm[1] + 0.10), np.full(m.sum(), arm[2] - 0.25)], 1)
	return d


def strands(o, count, seed=3):
	"""Thousands of blades of hair on the fine model. They only exist while the textures are made."""
	v = verts(o); n = np.empty(len(v) * 3, np.float32); o.data.vertices.foreach_get("normal", n); n = n.reshape(-1, 3); nf = len(o.data.polygons); f = np.empty(nf * 4, np.int32); o.data.loops.foreach_get("vertex_index", f); f = f.reshape(-1, 4)
	h = hairy(v); own = h[f].min(1) > 0.5; f = f[own]; ar = np.linalg.norm(np.cross(v[f[:, 2]] - v[f[:, 0]], v[f[:, 3]] - v[f[:, 1]]), axis=1); g = np.random.default_rng(seed)
	big = 1 + 1.3 * (v[f[:, 0], 2] > 1.50); pr = ar * big; k = g.choice(len(f), count, p=pr / pr.sum()); u, w = g.random((2, count, 1)); p = (v[f[k, 0]] * (1 - u) + v[f[k, 1]] * u) * (1 - w) + (v[f[k, 3]] * (1 - u) + v[f[k, 2]] * u) * w; nn = n[f[k, 0]]
	bend_ = np.stack([noise(p, 30, 20 + i) for i in range(3)], 1) * 0.42 + g.normal(0, 0.13, (count, 3)); d = flow(p); d /= np.linalg.norm(d, axis=1, keepdims=True); d = d + bend_; d -= nn * (d * nn).sum(1, keepdims=True); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
	z = p[:, 2]; ln = np.where(z > 1.66, 0.017, np.where(z > 1.36, 0.030, 0.022)) * g.uniform(0.65, 1.25, count); wd = g.uniform(0.00055, 0.0010, count); side = np.cross(d, nn); lift = g.uniform(0.08, 0.28, count)
	pts = []
	for t, ww, up in ((0.0, 1.0, -0.0006), (0.5, 0.9, 0.70), (1.0, 0.10, 0.62)):
		c = p + d * (ln * t)[:, None] + nn * ((lift * ln * up) if t else np.full(count, up))[:, None]
		for sg in (-1, 1): pts.append(c + side * (wd * ww * sg)[:, None])
	P = np.stack(pts, 1).reshape(-1, 3); b0 = np.arange(count)[:, None] * 6; F = np.concatenate([b0 + np.array([[0, 1, 3, 2]]), b0 + np.array([[2, 3, 5, 4]])])
	q = obj("strands", P, F, o.data.materials[0]); attr(q, "strand", np.tile([0.02, 0.02, 0.5, 0.5, 1.0, 1.0], count)); attr(q, "tone", np.repeat(np.clip(0.48 + 0.24 * noise(p, 14, 9) + g.normal(0, 0.17, count), 0, 1), 6)); attr(q, "hair", np.ones(len(P)))
	for no in ("banana", "flesh", "lips", "lid", "ear", "nail", "mouth"): attr(q, no, np.full(len(P), -30.0))
	# every blade is lit like the body below it
	q.data.normals_split_custom_set_from_vertices(np.repeat((nn + d * 0.25) / np.linalg.norm(nn + d * 0.25, axis=1, keepdims=True), 6, 0).tolist())
	return q


def build(quick):
	bone("XTail0", "Pelvis", (0, 0.090, 0.835)); bone("XTail1", "XTail0", (0, 0.290, 0.805)); B["XTail2"] = np.array([0, 0.425, 1.00]); CHAINS["tail"] = ["Pelvis", "XTail0", "XTail1"]
	for i, (a, k) in enumerate(PEELS): r = math.radians(a); bone("XPeel%d" % i, "Spine1", (math.cos(r) * 0.250, 0.004 + math.sin(r) * 0.250, 1.312))
	b = Body(); core = CORE
	b.add(Prim(five, core.lo - 0.012, core.hi + 0.012), "banana", 0.0)
	b.add(lathe((0, 0.004, 0), [(0, 1.17), (0.128, 1.17), (0.131, 1.26), (0.129, 1.34), (0.112, 1.395), (0.08, 1.42), (0, 1.42)]), "flesh", 0.004)
	# chest, neck and head
	b.add(ball((0, 0.018, 1.425), [0.150, 0.098, 0.072]), "fur", 0.010); b.add(limb([(-0.150, 0.022, 1.432), (0.150, 0.022, 1.432)], [0.068, 0.068]), "fur", 0.04)
	b.add(curve([(0, 0.024, 1.43), (0, 0.020, 1.52), (0, 0.016, 1.625)], [0.132, 0.112, 0.101]), "fur", 0.04)
	b.add(ball((0, 0.018, 1.738), [0.0980, 0.114, 0.108]), "fur", 0.02); b.add(ball((0, 0.022, 1.662), [0.0960, 0.098, 0.085]), "fur", 0.03)
	for m in (1, -1):
		b.add(ball((m * 0.078, -0.022, 1.632), [0.030, 0.044, 0.062], rot(0, m * 10, 0)), "fur", 0.025)       # whiskers on the cheeks
		R = rot(0, m * 12, m * 30); c = np.array([m * 0.1160, 0.016, 1.712])
		b.add(ball(c, [0.0400, 0.0140, 0.0520], R), "ear", 0.012); b.add(ball(c + R @ np.array([m * 0.006, -0.0125, 0.002]), [0.0270, 0.0105, 0.0370], R), "", 0.008, "-"); b.add(ball(c + R @ np.array([-m * 0.020, -0.006, -0.012]), [0.010, 0.010, 0.013], R), "ear", 0.006)
	b.add(ball((0, -0.066, 1.706), [0.0720, 0.044, 0.062]), "face", 0.016)
	b.add(ball((0, -0.094, 1.640), [0.0730, 0.074, 0.058]), "face", 0.022); b.add(ball((0, -0.092, 1.598), [0.0500, 0.052, 0.030]), "face", 0.022)
	for m in (1, -1):      # hollow eye sockets under a frowning brow
		b.add(ball((m * 0.0355, -0.118, 1.722), [0.0245, 0.017, 0.0185]), "", 0.012, "-"); b.add(ball((m * 0.052, -0.088, 1.688), [0.024, 0.022, 0.018]), "face", 0.016)
	b.add(curve([(-0.0750, -0.066, 1.7500), (-0.054, -0.106, 1.7590), (-0.024, -0.1240, 1.7430), (0, -0.1215, 1.7360), (0.024, -0.1240, 1.7430), (0.054, -0.106, 1.7590), (0.0750, -0.066, 1.7500)], [0.0115, 0.0165, 0.0160, 0.0140, 0.0160, 0.0165, 0.0115]), "face", 0.010)
	for x in (-0.0060, 0.0060): b.add(curve([(x, -0.1330, 1.7560), (x * 0.8, -0.1365, 1.7420), (x * 1.2, -0.1330, 1.7280)], [0.0008, 0.0018, 0.0008]), "", 0.005, "-")
	for m in (1, -1): lids(b, EYE * [m, 1, 1], ER, almond(EYE * [m, 1, 1], LOOK * [m, 1, 1], 60, 13, 27, m * 13), 0.0042, "lid", 0.006)
	b.add(curve([(0, -0.112, 1.728), (0, -0.126, 1.706), (0, -0.140, 1.692)], [0.0110, 0.0125, 0.0150]), "face", 0.012); b.add(ball((0, -0.1460, 1.6900), [0.0250, 0.0200, 0.0165]), "face", 0.010)
	for m in (1, -1): b.add(ball((m * 0.0205, -0.1450, 1.6865), [0.0145, 0.0175, 0.0140]), "face", 0.008)
	for m in (1, -1): b.add(ball((m * 0.0135, -0.1650, 1.6845), [0.0074, 0.0170, 0.0108], rot(0, m * -28, m * 10)), "", 0.004, "-")
	for m in (1, -1): b.add(curve([b.skin(m * x, z, 0.0025) for x, z in ((0.030, 1.692), (0.050, 1.676), (0.063, 1.652), (0.066, 1.628))], [0.0012, 0.0030, 0.0032, 0.0012]), "", 0.010, "-")
	down = lambda x: -0.0150 * (abs(x) / 0.055) ** 2.2; line = lambda xs, z, o: [b.skin(x, z + down(x), o) for x in xs]
	hi, lo = line(np.linspace(-0.050, 0.050, 9), 1.6305, -0.0030), line(np.linspace(-0.044, 0.044, 9), 1.6125, -0.0030); mouth = curve(line(np.linspace(-0.0600, 0.0600, 13), 1.6215, 0.0016), [0.0014, 0.0024] + [0.0030] * 9 + [0.0024, 0.0014])
	b.add(curve(hi, [0.0030, 0.0055, 0.0064, 0.0066, 0.0064, 0.0066, 0.0064, 0.0055, 0.0030]), "lips", 0.008); b.add(curve(lo, [0.0030, 0.0060, 0.0072, 0.0076, 0.0078, 0.0076, 0.0072, 0.0060, 0.0030]), "lips", 0.008); b.add(mouth, "", 0.0025, "-")
	# arms and legs
	for s, m in (("L", 1), ("R", -1)):
		A, F, H = B[s + " UpperArm"], B[s + " Forearm"], B[s + " Hand"]
		b.add(curve([A - [m * 0.050, 0, -0.004], A, A * 0.5 + F * 0.5, F, F * 0.65 + H * 0.35, H], [0.056, 0.060, 0.052, 0.043, 0.045, 0.030]), "arm" + s, 0.03)
		hand(b, s, 1.08, 0.0275, bony=1.0)
		T, K, O = B[s + " Thigh"], B[s + " Calf"], B[s + " Foot"]; x = O[0]
		b.add(curve([T + [-m * 0.006, 0.004, -0.02], T * 0.6 + K * 0.4, K, K * 0.7 + O * 0.3 + [0, 0.014, 0], O + [0, 0.004, 0.02], O + [0, 0.004, -0.04]], [0.069, 0.068, 0.054, 0.056, 0.038, 0.036]), "leg" + s, 0.022)
		b.add(curve([(x - m * 0.003, 0.050, 0.034), (x + m * 0.004, -0.010, 0.040), (x + m * 0.016, -0.080, 0.032)], [0.036, 0.040, 0.038]), "foot" + s, 0.025); sole = b.items[-1][0]
		for i, (dx, l) in enumerate(((-0.030, 0.050), (-0.010, 0.062), (0.011, 0.060), (0.031, 0.050))): x0 = x + m * (0.020 + dx); b.add(curve([(x0, -0.090, 0.028), (x0 + m * dx * 0.12, -0.115 - l * 0.35, 0.026), (x0 + m * dx * 0.2, -0.115 - l, 0.014)], [0.0145, 0.0125, 0.0105]), "foot" + s, 0.012, base=sole)
		b.add(curve([(x - m * 0.026, -0.030, 0.024), (x - m * 0.054, -0.070, 0.024), (x - m * 0.062, -0.108, 0.016)], [0.018, 0.0155, 0.0125]), "foot" + s, 0.014, base=sole)
	b.add(Prim(lambda q: hairy(q) * (noise(q * np.array([1, 1, 0.4], np.float32), 44, 6) * 0.0030 - 0.0012), (-0.60, -0.15, 0.08), (0.60, 0.15, 1.88)), "", 0, "~")
	floor(b)
	v, f = b.mesh(0.0042 if quick else 0.0028)

	def ape(p):
		x, y, z = p.axis(0), p.axis(1), p.axis(2); n = p.noise(26, 4)
		# red-pink skin: face, ears, hands and feet
		sk = p.mix(p.ramp(n, [(0.3, 0.0), (0.7, 1.0)]), "cb4a37", "e98069"); wr = p.noise(1.0, 4, 0.6, p.pos((70, 70, 170))); sk = p.mix(p.mul(p.step(wr, 0.52, 0.30), 0.35), sk, "8f2f28"); sk = p.mix(p.mul(p.step(p.noise(12, 3), 0.55, 0.75), 0.35), sk, "f2a48c"); h = p.add(p.mul(wr, 0.0010), p.mul(p.noise(300, 2), 0.00022)); rough = 0.46
		eyes = p.math("MINIMUM", p.dist((0.0345, -0.112, 1.724), (1, 0.7, 1.15)), p.dist((-0.0345, -0.112, 1.724), (1, 0.7, 1.15))); sk = p.mix(p.mul(p.step(eyes, 0.036, 0.016), 0.72), sk, "6b221f"); sk = p.mix(p.mul(p.step(p.dist((0, -0.10, 1.785), (0.55, 1, 1)), 0.055, 0.02), 0.4), sk, "a83c30")
		lp = p.step(p.attr("lips"), -1.0, 1.0); sk = p.mix(p.mul(lp, 0.45), sk, "c8574a"); mo = p.step(p.attr("mouth"), -0.6, 0.6); sk = p.mix(mo, sk, "3a100e"); nose = p.math("MINIMUM", p.dist((0.0135, -0.1630, 1.6845), (1.15, 0.7, 0.88)), p.dist((-0.0135, -0.1630, 1.6845), (1.15, 0.7, 0.88))); sk = p.mix(p.step(nose, 0.0100, 0.0060), sk, "2a0c0b"); ear = p.step(p.attr("ear"), -2, 2); sk = p.mix(p.mul(ear, p.mul(p.step(p.dist((0.121, 0.004, 1.712), (1, 1, 0.75)), 0.032, 0.010), 0.55)), sk, "8c2f27"); sk = p.mix(p.mul(ear, p.mul(p.step(p.dist((-0.121, 0.004, 1.712), (1, 1, 0.75)), 0.032, 0.010), 0.55)), sk, "8c2f27")
		fold = p.attr("fold"); sk = p.mix(p.mul(fold, 0.45), sk, "8c342b"); h = p.add(h, p.mul(p.mul(fold, p.math("SINE", p.mul(p.attr("ring"), 3.0))), 0.00025)); nail = p.step(p.attr("nail"), -0.3, 0.3); sk = p.mix(nail, sk, "7a4a3e"); rough = p.mixf(nail, rough, 0.25); lid = p.step(p.attr("lid"), -0.5, 0.5); sk = p.mix(p.mul(lid, p.step(p.attr("open"), 2.4, 0.6)), sk, "240c0a"); col = sk
		# fur: dark at the roots, bright at the tips
		fu = p.step(p.attr("furry"), 0.35, 0.65); s = p.attr("strand"); tone = p.attr("tone"); hr = p.attr("hair")
		blade = p.ramp(p.add(s, p.mul(p.math("SUBTRACT", tone, 0.5), 0.95)), [(0.0, "263606"), (0.35, "50690d"), (0.70, "7d961a"), (1.0, "abc038")]); root = p.mix(p.noise(60, 3), "263606", "50690d"); fc = p.mix(p.step(hr, 0.4, 0.6), root, blade); col = p.mix(p.math("MAXIMUM", fu, p.step(hr, 0.4, 0.6)), col, fc); rough = p.mixf(p.math("MAXIMUM", fu, p.step(hr, 0.4, 0.6)), rough, 0.82); h = p.mixf(fu, h, 0.0)
		# banana
		bn = p.step(p.attr("banana"), -1.0, 1.0); m1 = p.noise(6, 4); yel = p.mix(p.ramp(m1, [(0.3, 0.0), (0.7, 1.0)]), "e8ae0e", "fbd02c"); lon = p.noise(1.0, 4, 0.6, p.pos((60, 60, 3.5))); yel = p.mix(p.mul(p.ramp(lon, [(0.55, 0.0), (0.75, 1.0)]), 0.28), yel, "b87a12"); t = p.attr("t"); yel = p.mix(p.mul(p.step(t, 6.3, 8.2), 0.55), yel, "b4a428")
		freck = p.mul(p.step(p.add(p.cells(62), p.mul(p.noise(40, 2), 0.25)), 0.28, 0.20), p.step(p.noise(5.5, 2), 0.50, 0.62)); yel = p.mix(p.mul(freck, 0.55), yel, "6b4316"); yel = p.mix(p.mul(p.step(p.attr("edge"), 0.955, 0.995), 0.40), yel, "a8700f"); cap = p.step(p.add(t, p.mul(p.noise(90, 2), 0.25)), 9.72, 9.85); yel = p.mix(cap, yel, p.mix(p.noise(120, 3), "4a2c14", "8a5a30"))
		col = p.mix(bn, col, yel); rough = p.mixf(bn, rough, p.mixf(cap, 0.38, 0.85)); h = p.mixf(bn, h, p.add(p.mul(lon, 0.0009), p.mul(p.mul(cap, p.noise(160, 3)), 0.003)))
		fl = p.step(p.attr("flesh"), -0.6, 0.6); pulp = p.noise(1.0, 4, 0.6, p.pos((110, 110, 7))); cr = p.noise(1.0, 2, 0.5, p.pos((20, 20, 260))); col = p.mix(p.mul(fl, p.math("SUBTRACT", 1.0, p.step(hr, 0.4, 0.6))), col, p.mix(p.mul(cr, 0.35), p.mix(pulp, "dcbc72", "f6e3ae"), "c9a45a")); rough = p.mixf(fl, rough, 0.55); h = p.mixf(fl, h, p.mul(pulp, 0.0018))
		return col, rough, 0.0, h
	high = obj("chimp", v, f, Paint("ape", ape).m); masks(high, b, ["banana", "flesh", "lips", "lid", "ear", "nail"], {"mouth": mouth}); creases(high); t, a = along(v)
	attr(high, "furry", hairy(v)); attr(high, "t", t); attr(high, "edge", np.cos(5 * a + math.pi / 2)); o = [almond(EYE * [m, 1, 1], LOOK * [m, 1, 1], 60, 13, 27, m * 13)(v) for m in (1, -1)]; attr(high, "open", np.clip(np.minimum(o[0], o[1]) * 1000, -30, 30))
	extra = []
	for m, s in ((1, "L"), (-1, "R")): c = EYE * [m, 1, 1]; extra.append((eye("eye" + s, c, ER, LOOK * [m, 1, 1], Paint("eye" + s, eye_paint(tuple(c), (0.0, -1, -0.03), "4a2410", "140805", 0.78, 0.40, "d9cbb8", 0.6, False, 0.16)).m, 16), "Head"))
	b2 = Body()
	for it in b.items:
		if it[3] == "+": b2.items.append((it[0], {"banana": "tail", "flesh": "torso", "fur": "torso", "ear": "head", "face": "head", "lips": "head", "lid": "head"}.get(it[1], it[1]), *it[2:]))
	def bend(q):
		"""The banana goes with the hips and the back; its curled end swings on its own bones."""
		w = weigh(q, b2, 0.012); t = along(q)[0]; f_ = b.field(q); mine = (f_["banana"] < 0.004) & (t < 5.2) & (np.abs(q[:, 0]) < 0.19); body = Body(); body.items = [(p, "torso", *r) for p, tag, *r in b2.items if tag == "tail"]; w2 = weigh(q, body, 0.012); return np.where(mine[:, None], w2[0], w[0]), np.where(mine[:, None], w2[1], w[1])
	# the peel hangs open around him, every flap on its own bone
	def peel(p):
		sd = p.step(p.attr("side"), 0.4, 0.6); ac = p.attr("across"); aa = p.math("ABSOLUTE", ac); al = p.attr("along"); n = p.noise(1.0, 4, 0.6, p.pos((70, 70, 12))); fib = p.noise(1.0, 3, 0.55, p.node("CombineXYZ", {0: p.mul(ac, 11), 1: p.mul(al, 2.2), 2: p.attr("no")}).outputs[0]); weave = p.math("SINE", p.mul(al, 420))
		inn = p.mix(p.ramp(fib, [(0.3, 0.0), (0.7, 1.0)]), "e3c67c", "fbeeb8"); lines = p.step(p.math("ABSOLUTE", p.math("SUBTRACT", p.math("FRACT", p.math("MULTIPLY_ADD", ac, 1.9, 0.5)), 0.5)), 0.13, 0.04); inn = p.mix(p.mul(lines, 0.55), inn, "c08c2e"); inn = p.mix(p.mul(p.step(weave, 0.3, 1.0), 0.05), inn, "c79f4a"); inn = p.mix(p.mul(p.step(al, 0.78, 1.0), 0.6), inn, "c4982f")
		out = p.mix(p.noise(9, 4), "e5aa0c", "fbd12e"); c = p.mix(sd, out, inn); c = p.mix(p.step(aa, 0.88, 0.96), c, "dba413"); c = p.mix(p.mul(p.step(al, 0.955, 0.995), 0.85), c, "5a3a14"); return c, p.mixf(sd, 0.38, 0.55), 0.0, p.add(p.mul(fib, 0.0016), p.add(p.mul(lines, -0.0010), p.mul(weave, 0.00005)))
	pm = Paint("peel", peel); prof = [(0.134, 1.200), (0.150, 1.256), (0.180, 1.306), (0.224, 1.326), (0.266, 1.308), (0.296, 1.258), (0.311, 1.186), (0.314, 1.096), (0.303, 1.004), (0.280, 0.926), (0.248, 0.872)]; wide = [0.080, 0.082, 0.083, 0.083, 0.082, 0.080, 0.075, 0.065, 0.049, 0.027, 0.004]
	for i, (a, size) in enumerate(PEELS):
		r = math.radians(a); d = np.array([math.cos(r), math.sin(r), 0]); line = [np.array([0, 0.004, 0]) + d * (0.134 + (q - 0.134) * size) + [0, 0, 1.326 + (z - 1.326) * (size if q > 0.2 else 1.0)] for q, z in prof]
		ups = [np.array(line[min(j + 1, 10)]) - np.array(line[max(j - 1, 0)]) for j in range(11)]; s_ = np.cross([0, 0, 1.0], d); o = strip("flap", line, [w * (0.92 + 0.08 * size) for w in wide], lambda j, u=ups, s_=s_: np.cross(s_, u[j]) * -1, pm.m, 0.0105, 7, -0.16); attr(o, "no", np.full(len(o.data.vertices), i * 7.3))
		q = verts(o); hang = np.repeat(np.clip((np.linspace(0, 10, 11) - 1.6) / 2.6, 0, 1), 14); hang = hang * hang * (3 - 2 * hang); W = np.zeros((len(q), len(RAW["names"])), np.float32); W[:, RAW["names"].index("Bip01 XPeel%d" % i)] = hang; W[:, RAW["names"].index("Bip01 Spine1")] = (1 - hang) * 0.6; W[:, RAW["names"].index("Bip01 Spine")] = (1 - hang) * 0.4; extra.append((o, four(W)))
	# tufts that break up the outline
	def tuft(p): t = p.attr("strand"); c = p.ramp(p.add(p.mul(t, 0.8), p.mul(p.math("SUBTRACT", p.noise(50, 3), 0.4), 0.8)), [(0.0, "2e4708"), (0.45, "5f8415"), (1.0, "98ba35")]); return c, 0.82, 0.0, p.mul(p.noise(1.0, 3, 0.5, p.pos((260, 260, 60))), 0.0010)
	g = np.random.default_rng(5); nv = np.empty(len(v) * 3, np.float32); high.data.vertices.foreach_get("normal", nv); nv = nv.reshape(-1, 3); hv = hairy(v) > 0.5; z = v[:, 2]; ax_ = np.abs(v[:, 0]); vs, fs, st = [], [], []
	for where, count, ln in ((hv & (z > 1.60) & (nv[:, 1] > -0.5), 30, 0.024), (hv & (z > 1.50) & (z < 1.66) & (nv[:, 1] < 0.4), 26, 0.032), (hv & (z > 1.36) & (z < 1.44) & (ax_ < 0.15), 60, 0.056), (hv & (ax_ > 0.24) & (z > 0.95) & (nv[:, 2] < 0.5), 60, 0.034), (hv & (z < 0.86) & (nv[:, 1] > -0.6), 50, 0.034)):
		idx = np.nonzero(where)[0]
		for i in g.choice(idx, min(count, len(idx)), replace=False):
			nn = nv[i]; d = flow(v[i:i + 1])[0] + g.normal(0, 0.20, 3); d -= nn * (d @ nn); d /= np.linalg.norm(d); s_ = np.cross(d, nn); l = ln * g.uniform(0.75, 1.25); w = l * 0.105; k = len(vs)
			for t, ww, up in ((0.0, 1.0, -0.005), (0.55, 0.85, l * 0.20)):
				c = v[i] + d * l * t + nn * up; vs += [c + s_ * w * ww, c + nn * w * ww * 0.8, c - s_ * w * ww]; st += [t] * 3
			vs.append(v[i] + d * l + nn * l * 0.22); st.append(1.0); fs += [[k + 1, k, k + 3, k + 4], [k + 2, k + 1, k + 4, k + 5], [k + 4, k + 3, k + 6, k + 6], [k + 5, k + 4, k + 6, k + 6]]
	me = bpy.data.meshes.new("tufts"); me.from_pydata([tuple(x_) for x_ in vs], [], [list(dict.fromkeys(q)) for q in fs]); me.update(); me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), True)); o = bpy.data.objects.new("tufts", me); bpy.context.scene.collection.objects.link(o); me.materials.append(Paint("tuft", tuft).m); attr(o, "strand", st); root = np.repeat(np.array(vs)[::7], 7, 0); extra.append((o, bend(root.astype(np.float32))))
	face = lambda q: (q[:, 2] > 1.57) & (q[:, 1] < -0.03); keep = lambda q: np.clip(np.where(face(q), 1.0, 0) + np.where(np.abs(q[:, 0]) > 0.52, 0.75, 0) + np.where(q[:, 2] < 0.10, 0.4, 0) + 0.12, 0, 1)
	roomy = lambda o: np.where(np.abs(verts(o)[:, 0]) > 0.38, 1.4, np.where(face(verts(o)), 1.6, np.where(verts(o)[:, 2] > 1.5, 1.2, 0.9))) if o.name.startswith("chimp") else {"tufts": 0.28, "flap": 0.7}.get(o.name.split(".")[0], 1.0)
	return dict(high=high, tris=9000, keep=keep, weigh=bend, extra=extra, roomy=roomy, reach=0.010, fur=lambda: strands(high, 90000 if quick else 260000))
