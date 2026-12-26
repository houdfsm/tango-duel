"""Parts that several fighters share: hands, feet, eyes."""
import math
import numpy as np
from kit import *


def union(ps, k):
	def f(q):
		d = None
		for p in ps: d = p.f(q) if d is None else smin(d, p.f(q), k)
		return d
	return Prim(f, np.min([p.lo for p in ps], 0), np.max([p.hi for p in ps], 0))


def back_of(s):
	"""The direction the back of a hand looks to."""
	d = B[s + " Finger2"] - B[s + " Hand"]; n = np.cross(d, B[s + " Finger4"] - B[s + " Finger1"]) * (1 if s == "L" else -1); return n / np.linalg.norm(n)


def hand(b, s, fat=1.0, wrist=0.024, k=0.012, claws=0.0, bony=1.0, nails=1.0):
	"""A hand around the finger bones, with knuckles, tendons, balls of the thumb and nails. s = "L" or "R"."""
	H = B[s + " Hand"]; root = [B["%s Finger%d" % (s, i)] for i in range(5)]; up = back_of(s); m = 1 if s == "L" else -1
	flat = lambda d: (up - d * (up @ d)) / np.linalg.norm(up - d * (up @ d))
	palm = [limb([H * 0.9 + root[i] * 0.1, root[i] - up * 0.0015], [wrist * 0.90, 0.0138 * fat + (0.002 if i in (2, 3) else 0)]) for i in range(1, 5)]
	t = [root[0], B[s + " Finger01"], B[s + " Finger02"], B[s + " Tip0"]]
	palm.append(limb([H * 0.75 + root[2] * 0.25 - up * 0.003, t[0]], [wrist * 0.86, 0.0160 * fat]))
	palm.append(ball((root[0] + root[1] + H) / 3 - up * 0.006, 0.0205 * fat))                                  # ball of the thumb
	palm.append(ball(H * 0.52 + root[4] * 0.48 - up * 0.008, 0.0165 * fat))                                       # and of the little finger
	palm = union(palm, 0.018)
	b.add(palm, "hand" + s, k)
	for i in range(1, 5):                              # tendons fan out from the wrist to the knuckles
		w0 = H * 0.72 + root[i] * 0.28 + up * (wrist * 0.80); w1 = root[i] + up * 0.0098 * fat
		if bony: b.add(limb([w0, w1], [0.0022, 0.0034]), "hand" + s, 0.007 / max(bony, 0.4))
	b.add(ball(H + (B[s + " Forearm"] - H) * 0.06 + up * wrist * 0.55 + (root[4] - root[1]) * 0.24, 0.0105 * fat), "hand" + s, 0.014)      # the wrist bone
	for i in range(5):
		q = t if i == 0 else [root[i], B["%s Finger%d1" % (s, i)], B["%s Finger%d2" % (s, i)], B["%s Tip%d" % (s, i)]]
		f = [1.25, 1.0, 1.05, 1.0, 0.88][i] * fat; r = [0.0128 if i == 0 else 0.0109, 0.0110 if i == 0 else 0.0101, 0.0098 if i == 0 else 0.0091, (0.0077 if i == 0 else 0.0078) - claws]
		pts, rad = [], []
		for j in range(3):                             # thick at the joints, slim between them
			a, c = q[j], q[j + 1]; pts += [a, a * 0.5 + c * 0.5]; rad += [r[j] * f * (1.0 + 0.035 * bony), (r[j] + r[j + 1]) * 0.5 * f * (1.0 - 0.055 * bony)]
		pts.append(q[3]); rad.append(r[3] * f); tag = "finger%s%d" % (s, i)
		b.add(limb(pts, rad), tag, k * (1.0 if i == 0 else 0.7), base=palm)
		for j in range(1 if i == 0 else 0, 3):             # knuckles
			d = q[j + 1] - q[j]; d /= np.linalg.norm(d); n = flat(d); b.add(ball(q[j] + n * r[j] * f * (0.42 if j else 0.55), r[j] * f * (0.74 if j else 0.80)), tag if j else "hand" + s, 0.006)
		if nails:
			d = q[3] - q[2]; ln = np.linalg.norm(d); d /= ln; n = nail_up(s, i, d, up); w = np.cross(d, n); c = q[2] + d * (ln * 0.84) + n * r[3] * f * 0.80
			b.add(ball(c, [0.0068 * f * nails, 0.0090 * f * nails, 0.0024 * f], np.stack([w, d, n], 1).astype(np.float32)), "nail" + s, 0.0008)
	return palm


def nail_up(s, i, d, up):
	"""Where the nail of a finger looks to: the back of the hand, for the thumb half way to the side."""
	if i == 0: up = up * 0.55 + (B[s + " Finger1"] - B[s + " Finger4"]) / np.linalg.norm(B[s + " Finger1"] - B[s + " Finger4"]) * 0.85
	n = up - d * (up @ d); return n / np.linalg.norm(n)


def creases(o):
	"""Paint helpers for hands: "fold" = close to a finger joint on the back side, "inner" = on the palm side, "ring" = millimetres along the finger there, "tips" = close to a finger tip."""
	q = verts(o); n0 = np.zeros(len(q), np.float32); fold, inner, tips, along, sure = n0.copy(), n0.copy(), n0.copy(), n0.copy(), n0 + 1e-4
	for s in "LR":
		up = back_of(s)
		for i in range(5):
			p = [B["%s Finger%d%s" % (s, i, j)] for j in ("", "1", "2")] + [B["%s Tip%d" % (s, i)]]
			for j in range(3):
				d = p[j + 1] - p[j]; d /= np.linalg.norm(d); a = (q - p[j]) @ d; side = q - p[j] - np.outer(a, d); r = np.linalg.norm(side, axis=1); near = np.clip(((0.0195 if j else 0.0175) - r) / 0.004, 0, 1); n = nail_up(s, i, d, up) if i == 0 else up - d * (up @ d); n = n / np.linalg.norm(n)
				w = near * np.exp(-(a / (0.0052 if j else 0.0070)) ** 2); g = np.clip((side @ n) / np.maximum(r, 1e-6), -1, 1); fold = np.maximum(fold, w * np.clip(g * 1.4, 0, 1)); inner = np.maximum(inner, w * np.clip(-g * 1.4, 0, 1)); w = w * w; along += w * a * 1000; sure += w
			tips = np.maximum(tips, np.exp(-(np.linalg.norm(q - p[3], axis=1) / 0.013) ** 2))
	attr(o, "fold", fold); attr(o, "ring", along / sure); attr(o, "tips", tips); attr(o, "inner", inner)


def foot(b, s, k=0.02, nails=1.0, long=1.0, big=1.0):
	"""A bare human foot with toes."""
	m = 1 if s == "L" else -1; O = B[s + " Foot"]; x = O[0]; f = np.array([m * 0.16, -1.0, 0]); f /= np.linalg.norm(f); w = np.array([m, 0.16, 0]); w /= np.linalg.norm(w); tag = "foot" + s
	at = lambda a, c, z: np.array([x, 0.0, z * (big * 0.5 + 0.5)]) + f * (a * big + (big - 1) * 0.02) + w * c * big; B_ = b; b = Body(); G = big * 0.5 + 0.5
	b.add(limb([O + [0, 0.004, 0.035], O + [0, 0.012, -0.012], at(-0.028, -0.002, 0.036)], [0.029, 0.031, 0.033]), tag, k)          # ankle and heel
	b.add(ball(at(-0.040, 0.0, 0.026), [0.030, 0.032, 0.027]), tag, 0.012)
	b.add(limb([at(-0.010, 0.002, 0.056), at(0.045, 0.004, 0.044), at(0.100, 0.006, 0.027)], [0.031, 0.029, 0.021]), tag, 0.018)          # instep
	b.add(limb([at(-0.015, 0.018, 0.021), at(0.080, 0.032, 0.018)], [0.022, 0.020]), tag, 0.014); b.add(ball(at(0.098, -0.026, 0.021), [0.024, 0.030, 0.020]), tag, 0.014); b.add(ball(at(0.092, 0.018, 0.019), [0.033, 0.026, 0.017]), tag, 0.014)
	for e in (-1, 1): b.add(ball(O + [e * 0.026, 0.004, 0.006 + 0.004 * e * -m], [0.011, 0.014, 0.014]), tag, 0.012)          # ankle bones
	for i in range(5):
		c = [-0.030, -0.0065, 0.0125, 0.0300, 0.0455][i]; r = [0.0158, 0.0118, 0.0110, 0.0104, 0.0098][i]; a0 = [0.112, 0.114, 0.108, 0.098, 0.084][i]; ln = [0.050, 0.046, 0.041, 0.036, 0.030][i] * long
		p = [at(a0, c, 0.022), at(a0 + ln * 0.5, c * 1.03, 0.0245 if i else 0.022), at(a0 + ln, c * 1.05, r * 1.02)]
		b.add(limb(p, [r * 0.95, r * 0.90, r]), tag, 0.0045)
		if i: b.add(ball(p[1] + [0, 0, 0.003], r * 0.86), tag, 0.004)
		if nails:
			d = p[2] - p[1]; d /= np.linalg.norm(d); n = np.array([0, 0, 1.0]) - d * d[2]; n /= np.linalg.norm(n); b.add(ball(p[2] + n * r * 0.86 + d * r * 0.18, [r * 0.62, r * 0.66, 0.0022], np.stack([np.cross(d, n), d, n], 1).astype(np.float32)), "nail" + s, 0.0008)
	B_.items += b.items


def almond(e, look, wide, top, low, roll=0.0):
	"""Distance (in metres, negative inside) to an eye opening around the direction `look`: half width, height above and below in degrees."""
	e = np.array(e, np.float32); a = np.array(look, float); a /= np.linalg.norm(a); u = np.array([0, 0, 1.0]); u -= a * (u @ a); u /= np.linalg.norm(u); s = np.cross(a, u); c, d = math.cos(math.radians(roll)), math.sin(math.radians(roll)); u = u * c + s * d
	cone = []
	for h, sg in ((top, -1), (low, 1)):
		h = math.radians(h); t = math.atan((math.cos(h) - math.cos(math.radians(wide))) / math.sin(h)); cone.append(((a * math.cos(t) + u * sg * math.sin(t)).astype(np.float32), h + t))
	def f(q):
		l = q - e; r = norm(l) + 1e-9
		return np.maximum(np.arccos(np.clip(l @ cone[0][0] / r, -1, 1)) - cone[0][1], np.arccos(np.clip(l @ cone[1][0] / r, -1, 1)) - cone[1][1]) * r
	return f


def lids(b, e, r, open_, thick=0.0055, tag="lid", k=0.006, reach=0.05, lift=0.0):
	"""Eyelids: a shell around an eyeball with an opening in it (see almond). Nothing else covers the eye afterwards."""
	e = np.array(e, np.float32); R = r + thick
	b.add(Prim(lambda q: smax(np.abs(norm(q - e) - (r + thick * 0.5 - 0.0005)) - thick * 0.5, -open_(q), 0.0025), e - R, e + R), tag, k)
	b.add(Prim(lambda q: np.maximum(np.maximum(open_(q), r - 0.0015 - norm(q - e)), norm(q - e) - r - reach), e - r - reach, e + r + reach), "", 0.0012, "-")


def rounded(prof, n=5):
	"""A smooth outline through the given points; the two ends on the axis stay sharp."""
	p = np.array(prof[1:-1], float); P = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = [prof[0]]
	for i in range(len(p) - 1):
		a, b, c, d = P[i:i + 4]
		for t in np.linspace(0, 1, n, endpoint=False): out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
	return out + [tuple(p[-1]), prof[-1]]


def smile(d, w, half=0.088, up=0.028, deep=0.052):
	"""Outline of a grin, across and up."""
	return [(x, up * (x / half) ** 2 + 0.004 * abs(x) / half - d) for x in np.linspace(-w, w, 15)] + [(x, up * (x / half) ** 2 - deep * (1 - (x / half) ** 2) + d) for x in np.linspace(w, -w, 15)]


FACING = np.stack([V(1, 0, 0), V(0, 0, 1), V(0, -1, 0)], 1)       # local x, y -> across, up


def strip(name, line, wide, up, mat, thick=0.004, n2=5, cup=0.0):
	"""A leaf-like shell along a line: `wide` at every point, `up` = the direction it bulges to. Attribute "side" is 1 on that side."""
	p = np.array(line, float); vs, fs = [], []; n1 = len(p)
	for i in range(n1):
		d = p[min(i + 1, n1 - 1)] - p[max(i - 1, 0)]; d /= np.linalg.norm(d); u = np.array(up(i), float); s = np.cross(d, u); s /= np.linalg.norm(s); u = np.cross(s, d)
		for j in range(n2):
			k = j / (n2 - 1) * 2 - 1; vs.append(p[i] + s * wide[i] * k + u * (thick * 0.5 * (1 - abs(k) ** 3) + cup * wide[i] * (1 - k * k)))
		for j in range(n2):
			k = j / (n2 - 1) * 2 - 1; vs.append(p[i] + s * wide[i] * k + u * (-thick * 0.5 * (1 - abs(k) ** 3) + cup * wide[i] * (1 - k * k)))
	for i in range(n1 - 1):
		for j in range(n2 - 1):
			a = i * 2 * n2 + j; c = a + 2 * n2; fs.append([a, a + 1, c + 1, c]); a += n2; c += n2; fs.append([a, c, c + 1, a + 1])
	o = obj(name, np.array(vs), fs, mat); attr(o, "side", np.tile(np.repeat([1.0, 0.0], n2), n1)); attr(o, "across", np.tile(np.linspace(-1, 1, n2), n1 * 2)); attr(o, "along", np.repeat(np.linspace(0, 1, n1), n2 * 2))
	return o


def floor(b):
	"""Cuts everything off at the ground."""
	b.add(Prim(lambda q: -q[..., 2], (-1, -1, -0.2), (1, 1, 0.012)), "", 0.004, "&")


def eye(name, c, r, look, mat, n=20, wide=1.0):
	"""Front half of an eyeball looking along `look`."""
	prof = [(math.sin(a) * r, math.cos(a) * r) for a in np.linspace(math.radians(112), 0, 11)]
	return revolve(name, prof, c, aim(look), n, mat)


def eye_paint(centre, look, iris, dark, size=0.5, pupil=0.24, white="f4f1ea", vein=0.3, mirror=True, shine=0.13):
	"""Iris and pupil by the angle to the direction of sight; centre and look for the left eye, mirrored for the right one."""
	look = np.array(look, float) / np.linalg.norm(look)
	def fn(p):
		q = p.pos(); ax = p.node("SeparateXYZ", {0: q}); side = p.math("ABSOLUTE", ax.outputs[0]) if mirror else ax.outputs[0]
		m = p.node("CombineXYZ", {0: side, 1: ax.outputs[1], 2: ax.outputs[2]}).outputs[0]
		d = p.node("VectorMath", {0: m, 1: tuple(centre)}, operation="SUBTRACT").outputs[0]
		d = p.node("VectorMath", {0: d}, operation="NORMALIZE").outputs[0]
		c = p.node("VectorMath", {0: d, 1: tuple(look)}, operation="DOT_PRODUCT").outputs["Value"]
		a = p.math("ARCCOSINE", c)                     # radians from the middle of the iris
		streak = p.noise(1.0, 3, 0.6, p.node("VectorMath", {0: d, 1: (60, 60, 60)}, operation="MULTIPLY").outputs[0])
		ir = p.mix(p.ramp(streak, [(0.35, 0.0), (0.65, 1.0)]), dark, iris)
		ir = p.mix(p.step(a, size * 0.78, size * 0.98), ir, dark)
		w = p.mix(p.mul(p.step(a, 0.8, 1.7), vein), white, "c98a78")
		col = p.mix(p.step(a, size + 0.02, size - 0.02), w, ir)
		col = p.mix(p.step(a, pupil + 0.02, pupil - 0.02), col, "050404")
		# the little window in the eye
		h = np.array(look) + np.array([0.12, 0, 0.28]); h /= np.linalg.norm(h)
		g = p.math("ARCCOSINE", p.node("VectorMath", {0: d, 1: tuple(h)}, operation="DOT_PRODUCT").outputs["Value"])
		col = p.mix(p.step(g, shine, shine * 0.8), col, "ffffff")
		return col, 0.12, 0.0, None
	return fn


def masks(o, b, tags, skins=None):
	"""How far inside a part each point is, in millimetres: positive = belongs to it.
	skins = {name: shape}: positive where the surface is exactly the surface of that shape, also inside something else."""
	q = verts(o); f = b.field(q); keys = list(f)
	for t, p in (skins or {}).items(): attr(o, t, np.clip(1.2 - np.abs(p.f(q)) * 1000, -30, 30))
	for t in tags:
		mine = np.min([f[k] for k in keys if k.startswith(t)], 0); rest = [f[k] for k in keys if not k.startswith(t)]
		attr(o, t, np.clip((np.min(rest, 0) - mine) * 1000, -30, 30) if rest else np.full(len(q), 30.0))
