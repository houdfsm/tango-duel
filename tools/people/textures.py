"""Skin, hair and clothes of the four library people in their own colours.
python tools/people/textures.py <avatar library> <folder with the exported skeletons> <output folder> [who... or who/head, who/body]
Paints by position on the body: every pixel knows which point of the person it belongs to."""
import base64, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

# body, head
WHO = {
	"marlo": (("Adults/Male_Adult_01", "m002"), ("Adults/Male_Adult_01", "m002")),
	"elchico": (("Professions/Business_Male_06", "m025"), ("Professions/Business_Male_06", "m025")),
	"clavicle": (("Adults/Male_Adult_03", "m004"), ("Adults/Male_Adult_11", "m001")),
	"mewtiful": (("Professions/Business_Male_05", "m016"), ("Professions/Business_Male_05", "m016")),
}
LIB, DATA, OUT = sys.argv[1:4]
arr = lambda s, kind: np.frombuffer(base64.b64decode(s), kind)


def where(name, part, size):
	"""For every pixel the point of the body it paints, as (size, size, 3). Kept in the output folder: it takes a while."""
	keep = "%s/where_%s_%s_%d.npz" % (OUT, name, part, size)
	if os.path.exists(keep): z = np.load(keep); return z["at"], z["hit"]
	s = [x for x in json.load(open("%s/%s.json" % (DATA, name)))["surf"] if x["name"].split("_")[1] == part][0]
	v = arr(s["v"], "<f4").reshape(-1, 3); uv = arr(s["uv"], "<f4").reshape(-1, 2) * size - 0.5; ix = arr(s["ix"], "<i4").reshape(-1, 3)
	at = np.zeros((size, size, 3), np.float32); hit = np.zeros((size, size), bool)
	for t in ix:
		a, b, c = uv[t]; x0, y0 = np.maximum(np.floor(uv[t].min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(uv[t].max(0)).astype(int) + 1, size)
		k = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
		if x1 <= x0 or y1 <= y0 or abs(k) < 1e-6: continue
		y, x = np.mgrid[y0:y1, x0:x1]; q = ((b[0] - x) * (c[1] - y) - (c[0] - x) * (b[1] - y)) / k; r = ((c[0] - x) * (a[1] - y) - (a[0] - x) * (c[1] - y)) / k; s_ = 1 - q - r
		ok = (q > -0.02) & (r > -0.02) & (s_ > -0.02); p = q[..., None] * v[t[0]] + r[..., None] * v[t[1]] + s_[..., None] * v[t[2]]
		at[y0:y1, x0:x1][ok] = p[ok]; hit[y0:y1, x0:x1] |= ok
	near = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
	at = at[near[0], near[1]]; np.savez(keep, at=at, hit=hit); return at, hit


def blob(p, at, r):
	"""1 in the middle of a spot on both halves of the face, 0 outside."""
	at = np.array(at, np.float32); q = p.copy(); q[..., 0] = np.abs(q[..., 0])
	return np.exp(-(((q - at) / np.array(r, np.float32)) ** 2).sum(-1))


def step(x, a, b):
	t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def grain(size, blur, seed):
	n = np.random.default_rng(seed).normal(size=(size, size)).astype(np.float32); n = ndimage.gaussian_filter(n, blur, mode="wrap"); return n / n.std()


def tint(img, mask, colour, about):
	"""New colour, old folds and shadows. about = brightness of the old cloth."""
	v = img.max(-1, keepdims=True) / about; new = np.array(colour, np.float32) * v
	return img + (np.clip(new, 0, 1) - img) * mask[..., None]


def hue(img):
	mx, mn = img.max(-1), img.min(-1); d = np.maximum(mx - mn, 1e-5); r, g, b = img[..., 0], img[..., 1], img[..., 2]
	h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
	return h, d / np.maximum(mx, 1e-5), mx


def face(img, p, k):
	"""Light and shade of a sharp face: hollow cheeks, bright cheekbones, a clean line under the jaw."""
	skin = step(img.mean(-1), 0.20, 0.34)
	dark = sum(k_ * blob(p, at, (0.015, 0.019, 0.0095)) for k_, at in ((0.10, (0.068, -0.050, 1.6455)), (0.13, (0.064, -0.068, 1.6395)), (0.13, (0.058, -0.086, 1.6330)), (0.07, (0.050, -0.102, 1.6255)))) + 0.30 * step(-p[..., 2], -1.580, -1.560) * step(p[..., 2], 1.52, 1.545)
	dark += 0.16 * blob(p, (0.013, -0.140, 1.672), (0.004, 0.012, 0.016)) + 0.14 * blob(p, (0.050, -0.105, 1.725), (0.016, 0.02, 0.015))
	light = 0.22 * blob(p, (0.054, -0.103, 1.6620), (0.016, 0.022, 0.0065)) + 0.13 * blob(p, (0.0, -0.150, 1.668), (0.0035, 0.02, 0.020)) + 0.16 * blob(p, (0.052, -0.060, 1.5985), (0.022, 0.034, 0.0050)) + 0.10 * blob(p, (0.0, -0.130, 1.585), (0.014, 0.02, 0.008))
	warm = np.array([0.78, 1.0, 1.10], np.float32)      # shadows of skin stay warm
	img = img * (1 - (dark * skin * k)[..., None] * warm)
	return img + (light * skin * k)[..., None] * (np.array([1.0, 0.90, 0.80], np.float32) - img) * 0.75


def stubble(img, p, seed, k):
	"""Three days without a razor."""
	z, y, x = p[..., 2], p[..., 1], np.abs(p[..., 0])
	jaw = step(-z, -1.632 , -1.612) * step(z, 1.548, 1.566) * step(-y, 0.012, 0.040) + 0.95 * blob(p, (0.018, -0.137, 1.6235), (0.020, 0.018, 0.0055)) + 0.7 * blob(p, (0.064, -0.028, 1.635), (0.014, 0.018, 0.022))
	lips = blob(p, (0.0, -0.138, 1.6075), (0.026, 0.020, 0.0085)); skin = step(img.mean(-1), 0.20, 0.32); m = np.clip(jaw, 0, 1) * (1 - np.clip(lips * 1.5, 0, 1)) * skin
	hair = step(grain(img.shape[0], 0.55, seed) + 0.25 * grain(img.shape[0], 9, seed + 1), -0.4, 1.9)
	return img * (1 - (m * k * (0.20 + 0.40 * hair))[..., None] * np.array([0.92, 1.0, 1.0], np.float32))


def soft(img, mask, s):
	"""Blurs a picture, but only with what lies inside the mask."""
	m = mask.astype(np.float32); w = ndimage.gaussian_filter(m, s) + 1e-5; q = img if img.ndim == 3 else img[..., None]
	return np.stack([ndimage.gaussian_filter(q[..., i] * m, s) / w for i in range(q.shape[2])], -1).reshape(img.shape)


def shape(size, points, line=0):
	"""A filled outline (or only its line) in pixels of a 2048 picture."""
	k = 3; im = Image.new("L", (size * k, size * k)); d = ImageDraw.Draw(im); q = [(x * size / 2048 * k, y * size / 2048 * k) for x, y in points]
	if line: d.line(q, fill=255, width=int(line * k * size / 2048), joint="curve")
	else: d.polygon(q, fill=255)
	return np.asarray(im.resize((size, size), Image.BOX), np.float32) / 255


def raised(nm, h):
	"""Relief on top of a normal map (green points up)."""
	n = nm.astype(np.float32) / 127.5 - 1; n[..., 0] -= ndimage.sobel(h, 1) / 8; n[..., 1] += ndimage.sobel(h, 0) / 8; n /= np.linalg.norm(n, axis=-1, keepdims=True); return ((n + 1) * 127.5).clip(0, 255)


def tuxedo(img, nm, ro, p, size):
	"""A checked jacket and a red shirt become a black tie outfit: wool, satin lapels, a black shirt with small buttons."""
	h, s, v = hue(img); lum = img.mean(-1); z = p[..., 2]; g = grain(size, 0.8, 21) * 0.5 + grain(size, 1.6, 22) * 0.5
	skin = step(np.abs(p[..., 0]), 0.560, 0.566) * step(v, 0.46, 0.56); shirt = step(s, 0.42, 0.52) * (step(h, 318, 330) + step(-h, -12, -6)) * step(-v, -0.62, -0.50) * step(v, 0.04, 0.07) * (1 - skin); shirt = np.clip(ndimage.gaussian_filter(np.clip(shirt, 0, 1), 1.5) * 1.6, 0, 1)
	fold = soft(lum, (skin < 0.5) & (shirt < 0.5), 15); fold = fold / np.median(fold[z > 0.9]); cloth = np.array([0.178, 0.178, 0.190], np.float32) * (0.72 + 0.28 * np.clip(fold, 0.2, 1.6))[..., None] + (g * 0.010)[..., None]
	trouser = step(-z, -0.80, -0.78); cloth = cloth * (1 - 0.10 * trouser)[..., None]
	sh = soft(lum, shirt > 0.5, 2.0); sh = sh / np.median(sh[shirt > 0.9]); under = np.array([0.150, 0.150, 0.160], np.float32) * np.clip(0.45 + 0.62 * sh, 0.35, 1.7)[..., None] + (g * 0.006)[..., None]
	out = cloth + (under - cloth) * shirt[..., None]; rough = np.full(lum.shape, 214.0, np.float32) + g * 6; rough += (150 - rough) * shirt; rel = np.zeros_like(lum); nm = nm.astype(np.float32)
	flat = np.zeros_like(lum); both = np.zeros_like(lum); lines = np.zeros_like(lum)
	for m in (1, -1):
		at = lambda pts: [(760 + (264 + m * (x - 264)), 900 + y) for x, y in pts]
		lapel = [(262, 392), (251, 368), (227, 302), (206, 240), (187, 172), (170, 112), (150, 104), (112, 136), (56, 118), (66, 168), (104, 232), (152, 292), (206, 346), (240, 380)]; collar = [(170, 112), (163, 86), (164, 60), (150, 20), (118, 34), (104, 62), (92, 96), (112, 132), (150, 104)]
		both = np.maximum(both, np.maximum(shape(size, at(lapel)), shape(size, at(collar)))); lines = np.maximum(lines, np.maximum(shape(size, at(lapel[7:] + lapel[:1]), 2.2), shape(size, at(collar[3:] + collar[:1])[0:6], 2.0)))
		lines = np.maximum(lines, shape(size, at([(170, 112), (150, 104), (112, 136)]), 2.0))
	nape = shape(size, [(760 + x, 900 + y) for x, y in [(118, 34), (150, 20), (164, 60), (215, 5), (264, -8), (313, 5), (364, 60), (378, 20), (410, 34), (380, -20), (320, -52), (264, -62), (208, -52), (148, -20)]]); both = np.clip(np.maximum(both, nape), 0, 1) * (1 - shirt)
	sheen = np.array([0.225, 0.225, 0.238], np.float32) * (0.95 + 0.10 * np.clip(fold - 1, -1, 1))[..., None]; out += (sheen - out) * both[..., None]; rough += (74 - rough) * both; out *= (1 - 0.62 * np.clip(lines, 0, 1) * (1 - shirt * 0.9))[..., None]
	plain = both[..., None] * 0.85; nm = nm + (np.array([128, 128, 255], np.float32) - nm) * plain; rel += ndimage.gaussian_filter(both, 1.4) * 5.5
	for x, y in ((1016, 1218), (1018, 1160), (1019, 1102), (1020, 1052)):      # small buttons down the shirt
		yy, xx = np.mgrid[0:size, 0:size] * (2048 / size); d = np.hypot(xx - x, yy - y); b = step(-d, -8.5, -7.0); out += (np.array([0.20, 0.20, 0.215], np.float32) - out) * (b * 0.9)[..., None]; out *= (1 - 0.7 * step(-d, -11.5, -8.5) * (1 - b))[..., None]; rough += (60 - rough) * b; rel += b * 2.0
	shoe = step(-z, -0.105, -0.095); out += (np.array([0.075, 0.073, 0.075], np.float32) * (0.8 + 0.5 * np.clip(lum / 0.25, 0, 1.6))[..., None] - out) * shoe[..., None]; rough += (70 - rough) * shoe
	tone = np.array([0.95, 0.915, 0.865], np.float32); out += (np.clip(img * tone, 0, 1) - out) * skin[..., None]; rough += (150 - rough) * skin
	return np.clip(out, 0, 1), raised(nm, rel), rough


def polo(img, nm, ro, p, size):
	"""A striped polo shirt without the stripes, in navy blue."""
	h, s, v = hue(img); z = p[..., 2]; k = size / 2048; yy, xx = np.mgrid[0:size, 0:size] / size; shorts = (yy < 0.262) & ((xx < 0.31) | (xx > 0.69)); g = grain(size, 0.7, 31)
	cloth = ((z > 0.865) & (np.abs(p[..., 0]) < 0.40) & ~shorts & ((s < 0.26) | (v < 0.47))).astype(np.float32); cloth = np.clip(ndimage.gaussian_filter(ndimage.binary_closing(cloth > 0.5, iterations=2).astype(np.float32), 1.0), 0, 1)
	light = v * (cloth > 0.5); n = int(23 * k); shade = ndimage.grey_erosion(ndimage.grey_dilation(light, (n, 5)), (n, 5)); shade = soft(shade, cloth > 0.5, 3.5); trim = step(-shade, -0.50, -0.42); shade = shade * (1 - trim) / 0.80 + trim * (0.72 + 0.9 * soft(v, cloth > 0.5, 1.5))
	knit = np.sin((xx * size + (np.floor(yy * size / 3) % 2) * 1.5) * 2 * np.pi / 3) * 0.5; navy = np.array([0.098, 0.150, 0.385], np.float32) * np.clip(shade, 0.25, 1.25)[..., None] ** 1.5 * (1 + 0.05 * knit + 0.05 * g)[..., None]; navy *= (1 - 0.10 * trim)[..., None]
	out = img + (navy - img) * cloth[..., None]; skin = step(s, 0.27, 0.32) * step(v, 0.47, 0.55) * (1 - cloth) * (~shorts) * (z > 0.13); out = out + (np.clip(out * np.array([1.01, 0.975, 0.925], np.float32), 0, 1) - out) * skin[..., None]
	rough = ro + (222 - ro) * cloth; rough += (158 - rough) * skin; blur = np.stack([ndimage.gaussian_filter(nm[..., i].astype(np.float32), 1.2) for i in range(3)], -1); nm = nm + (blur - nm) * cloth[..., None]
	return np.clip(out, 0, 1), nm, rough


def under(img, away, size):
	"""The picture without what lies in the mask: skin flows in from all sides, the closest counts most."""
	fill = None; good = (away < 0.02).astype(np.float32); four = np.concatenate([img * good[..., None], good[..., None]], -1).astype(np.float32); k = size / 2048
	for s, n in ((220, 16), (110, 16), (55, 8), (28, 4), (14, 2), (7, 1)):       # wide ones on a small copy
		q = four.reshape(size // n, n, size // n, n, 4).mean((1, 3)) if n > 1 else four; q = np.stack([ndimage.gaussian_filter(q[..., i], s * k / n) for i in range(4)], -1)
		if n > 1: q = np.stack([ndimage.zoom(q[..., i], n, order=1, grid_mode=True, mode="nearest") for i in range(4)], -1)
		c = q[..., :3] / (q[..., 3:] + 1e-6); fill = c if fill is None else fill + (c - fill) * np.clip(q[..., 3:] * 3.0, 0, 1)
	return fill * (1 + 0.020 * grain(size, 0.9, 40) + 0.014 * grain(size, 5, 41))[..., None]


EAR = [(212, 474), (219, 446), (237, 428), (264, 418), (298, 421), (327, 441), (349, 472), (356, 520), (354, 590), (350, 632), (330, 654), (304, 664), (268, 645), (236, 596), (214, 535)]      # in a picture of 2048, 204 from the corner


def buzz(img, nm, ro, p, size, raw):
	"""Hair of three millimetres with a line as sharp as a razor at the front, faded out towards the ears and the neck."""
	x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; a = np.degrees(np.arctan2(x, -(y + 0.010))); lum = raw.mean(-1); near = z > 1.52
	ear = np.maximum(shape(size, [(204 + u, 204 + v) for u, v in EAR]), shape(size, [(2048 - 204 - u, 204 + v) for u, v in EAR])); ear = np.clip(ndimage.gaussian_filter(ear, 2.5), 0, 1)
	low = ndimage.gaussian_filter(lum, 2.0); wisp = low < ndimage.gaussian_filter(lum, 26.0) - 0.022      # thin strands on bright skin
	old = ((low < 0.50) | (wisp & (z > 1.585) & ((y > 0.0) | ((z > 1.665) & (x > 0.058))))) & near & ((y > -0.076) | (z > 1.735) | ((x > 0.058) & (z > 1.690))) & ((z > 1.640) | (y > 0.0)); old = ndimage.binary_closing(old, iterations=9) & (ear < 0.5); size_of, n = ndimage.label(old); many = np.bincount(size_of.ravel()); many[0] = 0; old = many[size_of] > 900
	was = np.clip(ndimage.gaussian_filter(ndimage.binary_dilation(old, iterations=11).astype(np.float32), 4.0) * 1.5, 0, 1) * (1 - ear); off = np.maximum(was, ear * (y > -0.045)); skin = under(img, np.maximum(off, (~near).astype(np.float32)), size); out = img + (skin - img) * was[..., None]
	edge = np.interp(a, [0, 30, 40, 45, 49, 54, 60, 66, 72, 92, 104, 118, 135, 180], [1.7560, 1.7575, 1.7545, 1.7440, 1.7260, 1.7040, 1.6840, 1.6600, 1.6500, 1.6920, 1.6780, 1.6350, 1.6040, 1.5920]).astype(np.float32)
	fine = grain(size, 0.62, 42); rough_line = 0.0007 * grain(size, 0.8, 46) + 0.0005 * grain(size, 3.0, 47); sharp = np.interp(a, [0, 50, 66, 80, 130, 180], [0.0018, 0.0022, 0.006, 0.008, 0.016, 0.020]); on = np.clip((z - edge + rough_line) / sharp, 0, 1) * (1 - ear) * (z > 1.55)
	side = np.interp(z, [1.640, 1.668, 1.690, 1.712, 1.735, 1.755], [0.02, 0.10, 0.30, 0.58, 0.82, 0.93]); front = step(-a, -56, -38); fade = side + (0.92 - side) * front; back = step(a, 118, 150); fade += (np.interp(z, [1.590, 1.630, 1.680, 1.730], [0.06, 0.26, 0.62, 0.92]) - fade) * back
	fade *= 0.80 + 0.20 * step(z - edge, 0.0, 0.007); dot = step(fine + 0.35 * grain(size, 2.4, 43), -0.9, 1.1); thin = step(fine + 0.8 * fade, 0.2, 1.2); cover = on * fade * (0.42 + 0.36 * dot + 0.22 * thin)
	hair = np.array([0.285, 0.200, 0.138], np.float32) * (0.80 + 0.40 * step(grain(size, 0.8, 44), -1.2, 1.4))[..., None]; out = out + (hair - out) * cover[..., None]; area = np.maximum(was, on); rough = ro + (172 - ro) * area
	flat = nm + (np.array([128, 128, 255], np.float32) - nm) * (area * 0.92)[..., None]; return np.clip(out, 0, 1), raised(flat, grain(size, 0.7, 45) * on * fade * 0.9), rough


def locks(name, size=512):
	"""Strands along a curl: across = around it, down = from the root to the tip."""
	r = np.random.default_rng(8); rows = np.arange(size) / size; out = np.zeros((size, size), np.float32)
	for sigma, k in ((0.9, 0.50), (2.4, 0.75), (7.0, 0.55)):
		a, b = [ndimage.gaussian_filter1d(r.normal(size=size), sigma, mode="wrap") for _ in "ab"]; a /= a.std(); b /= b.std()
		for i, t in enumerate(rows): sh = int(7 * np.sin(t * 5.0) + 4 * np.sin(t * 13)); out[i] += k * np.roll(a * np.cos(t * 1.57) + b * np.sin(t * 1.57), sh)
	n = np.clip(0.5 + 0.30 * out, 0, 1)[..., None]; dark, mid, high = [np.array(c, np.float32) for c in ((0.085, 0.054, 0.040), (0.200, 0.128, 0.086), (0.390, 0.262, 0.175))]; c = np.where(n < 0.6, dark + (mid - dark) * (n / 0.6), mid + (high - mid) * ((n - 0.6) / 0.4)); root = (0.34 + 0.66 * step(rows, 0.0, 0.42))[:, None, None]
	Image.fromarray((np.clip(c * root, 0, 1) * 255).astype(np.uint8)).save("%s/%s_hair_c.png" % (OUT, name)); Image.fromarray(raised(np.full((size, size, 3), (128, 128, 255), np.uint8), out * 1.1).astype(np.uint8)).save("%s/%s_hair_n.png" % (OUT, name))
	Image.fromarray(np.stack([np.broadcast_to(root[..., 0] * 255, (size, size)), 150 - 36 * n[..., 0], np.zeros((size, size))], -1).astype(np.uint8)).save("%s/%s_hair_orm.png" % (OUT, name))


def scalp(name, lib, img):
	"""How much hair the library person has at every point of the head, for the curls that replace it."""
	s = [x for x in json.load(open("%s/%s.json" % (DATA, lib)))["surf"] if x["name"].split("_")[1] == "head"][0]; v = arr(s["v"], "<f4").reshape(-1, 3); uv = arr(s["uv"], "<f4").reshape(-1, 2); size = img.shape[0]
	lum = ndimage.uniform_filter(img.mean(-1), 9); q = np.clip((uv * size).astype(int), 0, size - 1); l = lum[q[:, 1], q[:, 0]]; h = (l < 0.30) & (v[:, 2] > 1.585) & ~((v[:, 1] < -0.074) & (v[:, 2] < 1.726)) & ~((v[:, 2] < 1.640) & (v[:, 1] < -0.012)) & (uv[:, 1] < 0.60)
	json.dump(h.astype(int).tolist(), open("%s/%s_scalp.json" % (OUT, name), "w"))


def paint(name, only=""):
	for part in ("body", "head"):
		if only and part != only: continue
		src, pre = WHO[name][part == "head"]; lib = src.split("/")[1]
		f = "%s/Assets/Avatars/%s/Textures/%s_%s_" % (LIB, src, pre, part); img = np.asarray(Image.open(f + "color.tga").convert("RGB"), np.float32) / 255; size = img.shape[0]
		p, hit = where(lib, part, size); h, s, v = hue(img); nm = np.asarray(Image.open(f + "normal.tga").convert("RGB")); sp = np.asarray(Image.open(f + "specular.tga").convert("L"), np.float32); ro = 235 - sp * 0.55
		if part == "head":
			raw = img; img = face(img, p, {"marlo": 0.8, "elchico": 1.0, "clavicle": 0.9, "mewtiful": 1.0}[name])
			if name == "elchico": img = stubble(img, p, 3, 0.95)
			if name == "clavicle":
				img, nm, ro = buzz(stubble(img, p, 5, 0.22), nm, ro, p, size, raw); own = step(hue(img)[2], 0.42, 0.52); img = img + (img * np.array([0.925, 0.885, 0.850], np.float32) - img) * own[..., None]
			if name == "marlo":
				scalp(name, lib, img); locks(name); img = stubble(img, p, 7, 0.16); lum = img.mean(-1); hairy = ndimage.gaussian_filter(step(-lum, -0.40, -0.28) * np.clip((p[..., 2] > 1.728) + (p[..., 1] > -0.074), 0, 1) * (p[..., 2] > 1.58), 1.0); img = img * (1 - hairy[..., None] * 0.30)
		else:
			if name == "marlo": img, nm, ro = polo(img, nm, ro, p, size)
			if name == "elchico": white = step(-s, -0.16, -0.10) * step(v, 0.40, 0.55); img = img + (img * np.array([0.90, 0.885, 0.86], np.float32) - img) * white[..., None]
			if name == "clavicle": img, nm, ro = tuxedo(img, nm, ro, p, size)
			if name == "mewtiful": suit = step(-s, -0.32, -0.22) * step(-v, -0.42, -0.34); img = img * (1 - suit[..., None] * np.array([0.30, 0.27, 0.10], np.float32))
		Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save("%s/%s_%s_c.png" % (OUT, name, part)); Image.fromarray(nm.astype(np.uint8)).save("%s/%s_%s_n.png" % (OUT, name, part))
		ro = np.asarray(Image.fromarray(ro.astype(np.float32)).resize((size // 2, size // 2), Image.LANCZOS)).clip(0, 255)
		if part == "body" and name == "elchico": ro = np.where(np.asarray(Image.fromarray((v * 255).astype(np.uint8)).resize((size // 2, size // 2))) > 120, ro * 0.82, ro)      # a silk shirt
		Image.fromarray(np.stack([np.full_like(ro, 255), ro, np.zeros_like(ro)], -1).astype(np.uint8)).save("%s/%s_%s_orm.png" % (OUT, name, part)); print(name, part, size)


for who in sys.argv[4:] or WHO: paint(*who.split("/"))
