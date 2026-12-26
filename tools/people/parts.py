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


def hand(b, s, fat=1.0, wrist=0.024, k=0.012, claws=0.0):
	"""A hand around the finger bones. s = "L" or "R"."""
	H = B[s + " Hand"]; root = [B["%s Finger%d" % (s, i)] for i in range(5)]
	palm = [limb([H * 0.9 + root[i] * 0.1, root[i]], [wrist * 0.92, 0.0145 * fat + (0.002 if i in (2, 3) else 0)]) for i in range(1, 5)]
	t = [root[0], B[s + " Finger01"], B[s + " Finger02"], B[s + " Tip0"]]
	palm.append(limb([H * 0.75 + root[2] * 0.25, t[0]], [wrist * 0.9, 0.0165 * fat]))
	palm.append(ball((root[0] + root[1] + H) / 3, 0.021 * fat))
	palm = union(palm, 0.02)
	b.add(palm, "hand" + s, k)
	b.add(limb(t, [0.0160 * fat, 0.0138 * fat, 0.0122 * fat, (0.0095 - claws) * fat]), "finger%s0" % s, k, base=palm)
	for i in range(1, 5):
		f = [1.0, 1.05, 1.0, 0.88][i - 1] * fat
		b.add(limb([root[i], B["%s Finger%d1" % (s, i)], B["%s Finger%d2" % (s, i)], B["%s Tip%d" % (s, i)]], [0.0110 * f, 0.0102 * f, 0.0094 * f, (0.0080 - claws) * f]), "finger%s%d" % (s, i), k * 0.8, base=palm)
	return palm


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
			a = i * 2 * n2 + j; c = a + 2 * n2; fs.append([a, c, c + 1, a + 1]); a += n2; c += n2; fs.append([a, a + 1, c + 1, c])
	o = obj(name, np.array(vs), fs, mat); attr(o, "side", np.tile(np.repeat([1.0, 0.0], n2), n1)); attr(o, "across", np.tile(np.linspace(-1, 1, n2), n1 * 2)); attr(o, "along", np.repeat(np.linspace(0, 1, n1), n2 * 2))
	return o


def floor(b):
	"""Cuts everything off at the ground."""
	b.add(Prim(lambda q: -q[..., 2], (-1, -1, -0.2), (1, 1, 0.012)), "", 0.004, "&")


def eye(name, c, r, look, mat, n=20, wide=1.0):
	"""Front half of an eyeball looking along `look`."""
	prof = [(math.sin(a) * r, math.cos(a) * r) for a in np.linspace(math.radians(112), 0, 11)]
	return revolve(name, prof, c, aim(look), n, mat)


def eye_paint(centre, look, iris, dark, size=0.5, pupil=0.24, white="f4f1ea", vein=0.3):
	"""Iris and pupil by the angle to the direction of sight; centre and look for the left eye, mirrored for the right one."""
	look = np.array(look, float) / np.linalg.norm(look)
	def fn(p):
		q = p.pos(); ax = p.node("SeparateXYZ", {0: q}); side = p.math("ABSOLUTE", ax.outputs[0])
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
		col = p.mix(p.step(g, 0.13, 0.10), col, "ffffff")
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
