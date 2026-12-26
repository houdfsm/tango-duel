"""Closes the hands around every weapon and writes scripts/grips.gd.
python tools/hands/fit.py <folder written by dump.gd> <grips.gd> [weapon or weapon.hand ...]
A hand starts near its place. Then a small evolution moves the palm and all finger joints until palm, finger pads and thumb
lie on the real surface of the weapon, nothing goes through it, and the right index finger is on the trigger."""
import json, os, sys, time
os.environ["OMP_NUM_THREADS"] = os.environ["OPENBLAS_NUM_THREADS"] = "1"
from multiprocessing import Pool
import numpy as np
from scipy.ndimage import distance_transform_edt, label, map_coordinates

A = np.asarray; unit = lambda v: A(v, float) / np.linalg.norm(v)
RAD = np.array([0.0109, 0.0101, 0.0091, 0.0078]); FAT = [0, 1.0, 1.05, 1.0, 0.88]; THUMB = np.array([0.0160, 0.0137, 0.0122, 0.0096])
N = 27          # palm: place 3, turn 3. Four fingers: spread, three joints. Thumb: turn 3, two joints


def skew(a):
	return np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])


def turn(a, x):
	"""Rotations about one axis for many angles."""
	k = skew(unit(a)); return np.eye(3) + np.sin(x)[:, None, None] * k + (1 - np.cos(x))[:, None, None] * (k @ k)


def turns(v):
	"""Rotations from many rotation vectors."""
	x = np.linalg.norm(v, axis=1); a = v / np.maximum(x, 1e-9)[:, None]; k = np.zeros((len(v), 3, 3)); k[:, 0, 1], k[:, 0, 2], k[:, 1, 0], k[:, 1, 2], k[:, 2, 0], k[:, 2, 1] = -a[:, 2], a[:, 1], a[:, 2], -a[:, 0], -a[:, 1], a[:, 0]
	return np.eye(3) + np.sin(x)[:, None, None] * k + (1 - np.cos(x))[:, None, None] * (k @ k)


class Hand:
	"""The bones of one hand, seen from its wrist, in the axes of the resting skeleton."""
	def __init__(s, bones, d):
		q = {k[2:]: A(v, float) for k, v in bones.items() if k.startswith(d + " ")}; H = q["Hand"]; s.d = d
		s.x = np.zeros((5, 4, 3))
		for i in range(5):
			for j, n in enumerate(("", "1", "2")): s.x[i, j] = q["Finger%d%s" % (i, n)] - H
			s.x[i, 3] = s.x[i, 2] + (s.x[i, 2] - s.x[i, 1]) * (0.95 if i else 1.0)
		s.f = unit(s.x[2, 0]); t = s.x[1, 0] - s.x[4, 0]; s.t = unit(t - s.f * (t @ s.f)); s.p = np.cross(s.t, s.f) if d == "R" else np.cross(s.f, s.t); s.sg = 1.0 if d == "L" else -1.0
		s.ax = unit(np.cross(s.f, s.p)); s.frame = np.stack([s.f, s.t, np.cross(s.f, s.t)], 1); up = -s.p
		th = unit(s.x[0, 3] - s.x[0, 1]); side = up * 0.55 + s.t * 0.85; s.nail = unit(side - th * (side @ th)); s.tx = unit(np.cross(th, -s.nail))
		c, r = [], []
		for i in range(1, 5):
			a, b = s.x[i, 0] * 0.1, s.x[i, 0] - up * 0.0015
			for k in (0.35, 0.7, 1.0): c.append(a + (b - a) * k); r.append(0.0216 + (0.0138 + (0.002 if i in (2, 3) else 0) - 0.0216) * k)
		c += [s.x[2, 0] * 0.12 + s.x[0, 0] * 0.5, (s.x[0, 0] + s.x[1, 0]) / 3 - up * 0.006, s.x[4, 0] * 0.48 - up * 0.008]; r += [0.0190, 0.0205, 0.0165]
		s.pc, s.pr = A(c), A(r)
		s.pw = A([0, .35, .55, 0, .5, .55, 0, .5, .55, 0, .4, .5, 0, 1.0, .9])          # how much each spot of the palm wants to touch

	def place(s, P, R0, w0):
		"""Joints of all fingers for many settings: positions (n, 5, 4, 3), directions the pads look to (n, 5, 3, 3), turn of the hand."""
		n = len(P); G = turns(P[:, 3:6]) @ (R0 @ s.frame.T); w = w0 + P[:, :3]
		pos = np.empty((n, 5, 4, 3)); pad = np.empty((n, 5, 3, 3))
		for i in range(5):
			pos[:, i, 0] = w + G @ s.x[i, 0]
			if i:
				a = P[:, 6 + (i - 1) * 4:10 + (i - 1) * 4]; R = G @ turn(s.p * s.sg, a[:, 0]) @ turn(s.ax, a[:, 1]); ax, bends, look = s.ax, a[:, 2:4], s.p
			else:
				a = P[:, 22:27]; R = G @ turns((a[:, :1] * s.f + a[:, 1:2] * s.t + a[:, 2:3] * s.p) * s.sg); ax, bends, look = s.tx, a[:, 3:5], -s.nail
			for j in range(3):
				if j: R = R @ turn(ax, bends[:, j - 1])
				v = s.x[i, j + 1] - s.x[i, j]; pos[:, i, j + 1] = pos[:, i, j] + R @ v; u = unit(v); q = look - u * (look @ u); pad[:, i, j] = R @ unit(q)
		return pos, pad, G, w


def solid(tris, lo, hi, h=0.001):
	"""Distance to the surface on a grid, negative inside."""
	k = (tris.max(1) > lo - 0.03).all(1) & (tris.min(1) < hi + 0.03).all(1); t = tris[k].astype(np.float64); n = np.ceil((hi - lo) / h).astype(int) + 1; occ = np.zeros(n, bool)
	a = 0.5 * np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1); m = np.maximum(3, np.ceil(a / (h * 0.42) ** 2)).astype(int); r = np.random.default_rng(3)
	for part in np.array_split(np.arange(len(t)), max(1, int(m.sum() / 3e6))):
		i = np.repeat(part, m[part]); u = r.random((len(i), 2)); s = np.sqrt(u[:, :1]); p = t[i, 0] * (1 - s) + t[i, 1] * s * (1 - u[:, 1:]) + t[i, 2] * s * u[:, 1:]
		g = np.round((p - lo) / h).astype(int); ok = ((g >= 0) & (g < n)).all(1); occ[tuple(g[ok].T)] = True
	lab, _ = label(~occ); rim = np.unique(np.concatenate([lab[0].ravel(), lab[-1].ravel(), lab[:, 0].ravel(), lab[:, -1].ravel(), lab[:, :, 0].ravel(), lab[:, :, -1].ravel()]))
	out = np.isin(lab, rim[rim > 0]); return ((distance_transform_edt(out) - distance_transform_edt(~out)) * h).astype(np.float32)


class Field:
	def __init__(s, tris, lo, hi, h=0.001):
		s.lo, s.h = A(lo, float), h; s.g = solid(tris, s.lo, A(hi, float), h)

	def __call__(s, q):
		return map_coordinates(s.g, ((q - s.lo) / s.h).reshape(-1, 3).T, order=1, mode="nearest").reshape(q.shape[:-1])

	def add(s, a, b, ra, rb):
		"""Another hand is in the way: a thick line from a to b."""
		lo = np.minimum(a, b) - 0.05; hi = np.maximum(a, b) + 0.05; i0 = np.clip(np.floor((lo - s.lo) / s.h).astype(int), 0, s.g.shape); i1 = np.clip(np.ceil((hi - s.lo) / s.h).astype(int), 0, s.g.shape)
		if (i1 <= i0).any(): return
		ax = [np.arange(i0[k], i1[k]) * s.h + s.lo[k] for k in range(3)]; q = np.stack(np.meshgrid(*ax, indexing="ij"), -1); d = b - a; u = np.clip((q - a) @ d / max(d @ d, 1e-12), 0, 1)
		dist = np.linalg.norm(q - a - u[..., None] * d, axis=-1) - (ra + (rb - ra) * u); w = tuple(slice(i0[k], i1[k]) for k in range(3)); s.g[w] = np.minimum(s.g[w], dist.astype(np.float32))


AT = np.array([0.15, 0.5, 0.85]); TIP = np.array([0.2, 0.55, 1.0])
far = lambda q, k: np.where(q < k, np.minimum(q, k) ** 0.75, k ** 0.75 + 1.5 * k ** 0.25 * (np.sqrt(q) - np.sqrt(k)))          # grows slower far away, but never stops
touch = lambda x, s: x * x / (x * x + s * s) + 0.02 * np.minimum(np.abs(x) / 0.01, 6.0)


def cost(P, hand, field, job, R0, w0, parts=False, walls=1.0):
	pos, pad, G, w = hand.place(P, R0, w0); n = len(P); E = {}
	# spots along every bone: middle, thickness and the skin on the inner side
	c = np.empty((n, 5, 3, 3, 3)); r = np.empty((5, 3, 3))
	for j in range(3):
		k = TIP if j == 2 else AT; c[:, :, j] = pos[:, :, None, j] * (1 - k)[:, None] + pos[:, :, None, j + 1] * k[:, None]
		for i in range(5): R = THUMB if i == 0 else RAD * FAT[i]; r[i, j] = R[j] + (R[j + 1] - R[j]) * k
	d = field(c); deep = np.maximum(0, r - 0.0012 - d); wall = (np.minimum(deep / 0.001, 12) ** 2); wall[:, 0, 0] *= 0.35
	if job.get("trigger") is not None: wall[:, 1] *= walls; wall[:, 1, 2] *= 0.6
	E["through"] = 0.55 * wall.sum((1, 2, 3))
	skin = field(c[:, :, :, 1] + pad * r[None, :, :, 1, None]); W = np.array([[0, .35, 1.1]] + [[.35, .8, 1.1]] * 4) if "W" not in job else A(job["W"], float)
	if job.get("trigger") is not None: W = W.copy(); W[1] = [.12, 0, 0]
	if "pinch" in job:          # thumb, first and second finger hold something small
		W = np.zeros((5, 3)); W[:3, 2] = 1.1; q = c[:, :3, 2, 1] + pad[:, :3, 2] * r[:3, 2, 1, None]; E["pinch"] = 0.5 * np.minimum((np.maximum(0, np.linalg.norm(q - A(job["pinch"]), axis=2) - 0.010) / 0.005) ** 2, 60).sum(1)
	E["touch"] = (touch(skin, 0.0035) * W).sum((1, 2)) * 1.6
	if job.get("trigger") is not None:
		T = A(job["trigger"]); q = c[:, 1, 2, 1] + pad[:, 1, 2] * r[1, 2, 1]; E["trigger"] = 2.2 * far(((q - T) ** 2).sum(1) / 0.003 ** 2, 60) + 2.0 * (1 - pad[:, 1, 2, 2])
	tip = c[:, 0, 2, 1]
	if "side" in job: s = A(job["side"], float); E["side"] = far((np.maximum(0, s[3] - tip @ s[:3]) / 0.005) ** 2, 40)
	if "thumbtip" in job: E["thumbtip"] = 0.35 * np.minimum(((tip - A(job["thumbtip"])) ** 2).sum(1) / 0.010 ** 2, 60)
	# the palm
	pc = w[:, None] + hand.pc @ G.transpose(0, 2, 1); pd = field(pc); E["through"] += 0.35 * (np.minimum(np.maximum(0, hand.pr - 0.003 - pd) / 0.001, 12) ** 2).sum(1)
	ps = field(pc + (G @ hand.p)[:, None] * hand.pr[:, None]); E["palm"] = (touch(ps, 0.004) * hand.pw).sum(1) * job.get("palm", 0.0 if "pinch" in job else 1.0)
	# the forearm behind it
	fa = w - A(job["elbow"]); fa /= np.linalg.norm(fa, axis=1)[:, None]; bend = np.arccos(np.clip(((G @ hand.f) * fa).sum(1), -1, 1)); E["wrist"] = 4.0 * np.maximum(0, bend - job.get("bend", 0.5)) ** 2 + 0.15 * bend ** 2
	k = np.array([0.04, 0.08, 0.13]); arm = field(w[:, None] - fa[:, None] * k[:, None]); E["through"] += 0.1 * (np.minimum(np.maximum(0, np.array([0.026, 0.031, 0.036]) - arm) / 0.001, 15) ** 2).sum(1)
	# thumb and fingers don't go through each other
	a, b = c[:, 0, 1:].reshape(n, 6, 1, 3), c[:, 1:].reshape(n, 1, 36, 3); near = np.linalg.norm(a - b, axis=-1) - (r[0, 1:].reshape(6, 1) + r[1:].reshape(1, 36)) + 0.002; E["self"] = 0.35 * (np.minimum(np.maximum(0, -near) / 0.001, 10) ** 2).max(2).sum(1)
	# what a hand likes
	F = P[:, 6:22].reshape(n, 4, 4); first = 1 if job.get("trigger") is not None else 0; own = job.get("ease", 1.0)
	e = 0.35 * (np.diff(F[:, first:, 1:3], axis=1) ** 2).sum((1, 2)) + 0.5 * ((F[:, :, 3] - 0.62 * F[:, :, 2]) ** 2).sum(1) + 1.6 * ((F[:, :, 0] - A(job.get("spread", [0.06, 0.0, -0.03, -0.08]))) ** 2).sum(1)
	if "pinch" in job: e += 0.3 * ((F[:, 2:, 1:3] - A([0.75, 0.85])) ** 2).sum((1, 2))
	th = P[:, 22:27]; e += 0.5 * ((th[:, :3] - A(job.get("thumb", [0.0, 0.0, 0.0]))) ** 2).sum(1) + 0.3 * ((th[:, 3:] - 0.25) ** 2).sum(1)
	e += 0.12 * ((P[:, :3] / 0.02) ** 2).sum(1) + 0.8 * (P[:, 3:6] ** 2).sum(1)
	E["ease"] = e * own
	lo = A([-0.35, -0.25, -0.05, -0.05]); hi = A([0.35, 1.65, 1.85, 1.25]); E["limits"] = 30 * ((np.maximum(0, lo - F) + np.maximum(0, F - hi)) ** 2).sum((1, 2)) + 30 * ((np.maximum(0, A([-0.3, -0.25]) - th[:, 3:]) + np.maximum(0, th[:, 3:] - A([1.0, 1.2]))) ** 2).sum(1) + 30 * (np.maximum(0, np.abs(th[:, :3]) - 0.9) ** 2).sum(1)
	return E if parts else sum(E.values())


def evolve(fun, x0, sig, rounds, pop, seed, free=0):
	"""CMA-ES: a cloud of tries that learns which way is downhill."""
	r = np.random.default_rng(seed); n = len(x0); mu = pop // 2; w = np.log(mu + 0.5) - np.log(np.arange(1, mu + 1)); w /= w.sum(); me = 1 / (w ** 2).sum()
	cs = (me + 2) / (n + me + 5); ds = 1 + cs + 2 * max(0, np.sqrt((me - 1) / (n + 1)) - 1); cc = (4 + me / n) / (n + 4 + 2 * me / n); c1 = 2 / ((n + 1.3) ** 2 + me); cm = min(1 - c1, 2 * (me - 2 + 1 / me) / ((n + 2) ** 2 + me)); chi = np.sqrt(n) * (1 - 1 / (4 * n) + 1 / (21 * n * n))
	m = x0.copy(); s = 1.0; C = np.diag(sig ** 2); D0 = sig; ps = pc = np.zeros(n); best = (1e9, m); B = np.eye(n); D = sig.copy()
	for g in range(rounds):
		if g % 4 == 0: L, B = np.linalg.eigh((C + C.T) / 2); D = np.sqrt(np.maximum(L, 1e-16))
		z = r.standard_normal((pop, n)); y = z * D @ B.T; x = m + s * y; f = fun(x, g); o = np.argsort(f)
		if g < free: best = (1e9, m)
		if f[o[0]] < best[0]: best = (f[o[0]], x[o[0]].copy())
		yw = w @ y[o[:mu]]; m = m + s * yw; ps = (1 - cs) * ps + np.sqrt(cs * (2 - cs) * me) * (B @ ((B.T @ yw) / D)); h = np.linalg.norm(ps) / np.sqrt(1 - (1 - cs) ** (2 * (g + 1))) < (1.4 + 2 / (n + 1)) * chi
		pc = (1 - cc) * pc + h * np.sqrt(cc * (2 - cc) * me) * yw; C = (1 - c1 - cm) * C + c1 * (np.outer(pc, pc) + (1 - h) * cc * (2 - cc) * C) + cm * (y[o[:mu]].T * w) @ y[o[:mu]]; s *= np.exp(min(1.0, cs / ds * (np.linalg.norm(ps) / chi - 1)))
		if s * D.max() < 2e-4 and g > free: break
	return best


SIG = np.array([0.008] * 3 + [0.12] * 3 + [0.08, 0.3, 0.35, 0.25] * 4 + [0.25] * 3 + [0.2, 0.2])
START = np.array([0.0] * 6 + [0.0, 0.7, 0.8, 0.45] * 4 + [0.0] * 3 + [0.2, 0.25])


def fit(hand, field, job):
	f = unit(job["f"]); t = A(job["t"], float); t = unit(t - f * (t @ f)); R0 = np.stack([f, t, np.cross(f, t)], 1); p = R0 @ hand.frame.T @ hand.p; w0 = A(job["at"], float) - f * job.get("back", 0.07) - p * job.get("thick", 0.028)
	# first the trigger finger may pass through the trigger guard, then the metal gets harder and harder
	free = 120 if job.get("trigger") is not None else 0; fun = lambda P, g: cost(P, hand, field, job, R0, w0, walls=1.0 if g >= free else 0.003 * 330 ** (g / free)); runs = []; r = np.random.default_rng(5)
	for k in range(10):
		x = START.copy(); x[6:22] *= [0.6, 1.0, 1.3, 0.8, 1.15, 0.3][k % 6] * job.get("fold", 1.0); x[:6] += r.normal(size=6) * [0.006, 0.006, 0.006, 0.12, 0.12, 0.12] * (k > 0)
		if job.get("trigger") is not None: x[6:10] = [0.0, 0.35, 0.7, 0.4]
		x[22:25] = job.get("thumb", [0, 0, 0]); runs.append(evolve(fun, x, SIG, 130 + free, 40, k + 11, free))
	hard = lambda P, g: cost(P, hand, field, job, R0, w0); runs.sort(key=lambda q: q[0]); runs = [evolve(hard, q[1], SIG * 0.4, 260, 44, 77 + k) for k, q in enumerate(runs[:3])] + runs[:3]
	e, x = min(runs, key=lambda q: q[0]); E = {k: round(float(v[0]), 2) for k, v in cost(x[None], hand, field, job, R0, w0, True).items()}
	pos, pad, G, w = hand.place(x[None], R0, w0); G = G[0] @ hand.frame; return dict(e=float(e), parts=E, wrist=w[0] + A(job.get("shift", [0, 0, 0])), f=G[:, 0], t=G[:, 1], a=x[6:], pos=pos[0], spots=(w[0] + hand.pc @ (G @ hand.frame.T).T), all=[round(float(q[0]), 2) for q in runs])


def block(field, hand, r):
	"""Makes a finished hand solid for the other one."""
	for i in range(5):
		R = THUMB if i == 0 else RAD * FAT[i]
		for j in range(3): field.add(r["pos"][i, j], r["pos"][i, j + 1], R[j], R[j + 1])
	for c, q in zip(r["spots"], hand.pr): field.add(c, c + 1e-5, q, q)


from places import jobs          # what each hand does on each weapon


def work(a):
	folder, id, want = a; t0 = time.time(); d = json.load(open(folder + "/bones.json")); hands = {s: Hand(d["bones"], s) for s in "RL"}; out = {}
	load = lambda n, *parts: np.concatenate([np.fromfile("%s/%s_%s.bin" % (folder, n, p), "<f4").reshape(-1, 3, 3) for p in parts if os.path.exists("%s/%s_%s.bin" % (folder, n, p))])
	for name, job in jobs(id, d["hold"].get(id, {})).items():
		if want and name not in want: continue
		hand = hands[job.get("hand", name[0])]; at = A(job["at"], float); tris = load(job.get("shape", id), *job.get("of", ("body", "mag", "bolt")))
		field = Field(tris, at - [0.10, 0.15, 0.17], at + [0.10, 0.15, 0.17])
		for other in job.get("after", []): block(field, hands[other[0]], out[other])
		out[name] = fit(hand, field, job)
		if "flat" in job: out[name]["a"] = A(job["flat"], float)          # an open hand that only slaps
	return id, out, time.time() - t0


if __name__ == "__main__":
	folder, target = sys.argv[1:3]; ids = sys.argv[3:] or ["ak47", "m4a1", "mp5", "mac10", "shotgun", "m700", "m14", "rpg7", "m1911", "deagle", "knife", "katana", "gear"]; only = [q for q in ids if "." in q]; ids = list(dict.fromkeys(q.split(".")[0] for q in ids))
	keep = folder + "/fits.json"; done = json.load(open(keep)) if os.path.exists(keep) else {}
	with Pool(min(len(ids), 9)) as pool:
		for id, out, t in pool.imap_unordered(work, [(folder, i, [q.split(".")[1] for q in only if q.startswith(i + ".")]) for i in ids]):
			done.setdefault(id, {}).update({k: [float(x) for x in np.concatenate([r["wrist"], r["f"], r["t"], r["a"]])] for k, r in out.items()})
			for k, r in out.items(): print("%-8s %s  %6.2f  %s  %s  %.0f s" % (id, k, r["e"], r["parts"], r["all"], t), flush=True)
	json.dump(done, open(keep, "w"))
	s = open(target).read() if os.path.exists(target) else ""; head = s[:s.index("const HOLD := {")] if "const HOLD := {" in s else "class_name Grips extends RefCounted\n## How the hands close around every weapon. Made by tools/hands/fit.py, don't edit the numbers.\n## [wrist, where the knuckles point, thumb side, four fingers: spread and three joints, thumb: turn (3) and two joints], seen from the weapon.\n\n"; tail = s[s.index("\n}\n", s.index("const HOLD := {")) + 3:] if "const HOLD := {" in s else ""
	body = "const HOLD := {\n" + "".join("\t%s = {\n%s\t},\n" % (i, "".join("\t\t%s = [%s],\n" % (k, ", ".join("%g" % round(x, 4) for x in v)) for k, v in done[i].items())) for i in done) + "}\n"
	open(target, "w", newline="\n").write(head + body + tail)
