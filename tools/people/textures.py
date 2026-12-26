"""Skin, hair and clothes of the four library people in their own colours.
python tools/people/textures.py <avatar library> <folder with the exported skeletons> <output folder> [who...]
Paints by position on the body: every pixel knows which point of the person it belongs to."""
import base64, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage

WHO = {
	"marlo": ("Adults/Male_Adult_17", "m022"),
	"elchico": ("Professions/Business_Male_06", "m025"),
	"clavicle": ("Professions/Sports_Male_04", "m026"),
	"mewtiful": ("Professions/Business_Male_05", "m016"),
}
LIB, DATA, OUT = sys.argv[1:4]
arr = lambda s, kind: np.frombuffer(base64.b64decode(s), kind)


def where(name, part, size):
	"""For every pixel the point of the body it paints, as (size, size, 3)."""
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
	return at[near[0], near[1]], hit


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
	dark = 0.30 * blob(p, (0.054, -0.094, 1.630), (0.011, 0.030, 0.0085)) + 0.16 * blob(p, (0.066, -0.060, 1.640), (0.012, 0.024, 0.010)) + 0.30 * step(-p[..., 2], -1.580, -1.560) * step(p[..., 2], 1.52, 1.545)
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


def paint(name):
	src, pre = WHO[name]; lib = src.split("/")[1]; got = {}
	for part in ("body", "head"):
		f = "%s/Assets/Avatars/%s/Textures/%s_%s_" % (LIB, src, pre, part); img = np.asarray(Image.open(f + "color.tga").convert("RGB"), np.float32) / 255; size = img.shape[0]
		p, hit = where(lib, part, size); h, s, v = hue(img)
		if part == "head":
			img = face(img, p, {"marlo": 0.9, "elchico": 1.0, "clavicle": 1.0, "mewtiful": 1.0}[name])
			if name == "elchico": img = stubble(img, p, 3, 0.95)
			if name == "clavicle":
				img = stubble(img, p, 5, 0.35)
				hairy = step(-v, -0.60, -0.44) * np.clip(step(p[..., 2], 1.712, 1.732) + step(p[..., 1], -0.060, -0.040) * step(p[..., 2], 1.60, 1.625) + step(np.abs(p[..., 0]), 0.058, 0.066) * step(p[..., 2], 1.628, 1.640) * step(p[..., 1], -0.095, -0.080) + blob(p, (0.036, -0.120, 1.7005), (0.030, 0.03, 0.0085)) * 1.4, 0, 1) * step(np.arange(size)[:, None] * -1.0, -size * 0.62, -size * 0.60)
				hairy = ndimage.gaussian_filter(hairy, 1.0); lum = img.mean(-1); blond = np.clip(np.stack([lum * 2.35 + 0.075, lum * 1.80 + 0.045, lum * 1.08 + 0.018], -1), 0, 1); img = img + (blond - img) * hairy[..., None]
				yy, xx = np.mgrid[0:size, 0:size]; eye = np.array([538.6, 1909.0]) * size / 2048; ring = np.hypot(xx - eye[0], yy - eye[1]) / (size / 2048); iris = step(-ring, -36, -31) * step(ring, 11, 14); img = img + (np.clip(img.mean(-1, keepdims=True) * np.array([0.62, 1.12, 1.75], np.float32) + 0.03, 0, 1) - img) * (iris * 0.85)[..., None]
		else:
			if name == "marlo":
				blue = step(s, 0.62, 0.78) * step(h, 200, 208) * step(-h, -238, -230) * step(v, 0.12, 0.20); blue = ndimage.gaussian_filter(blue, 0.7); img = tint(img, blue, (0.30, 0.075, 0.62), 0.60)
				img = label(img, size)
			if name == "elchico": white = step(-s, -0.16, -0.10) * step(v, 0.40, 0.55); img = img + (img * np.array([0.90, 0.885, 0.86], np.float32) - img) * white[..., None]
			if name == "clavicle":
				blue = ndimage.gaussian_filter(step(s, 0.50, 0.62) * step(h, 196, 206) * step(-h, -236, -226), 0.8); inner = step(-v, -0.40, -0.33)
				img = tint(tint(img, blue * (1 - inner), (0.60, 0.045, 0.060), 0.54), blue * inner, (0.055, 0.055, 0.062), 0.27)
			if name == "mewtiful": suit = step(-s, -0.32, -0.22) * step(-v, -0.42, -0.34); img = img * (1 - suit[..., None] * np.array([0.30, 0.27, 0.10], np.float32))
		Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save("%s/%s_%s_c.png" % (OUT, name, part)); Image.open(f + "normal.tga").convert("RGB").save("%s/%s_%s_n.png" % (OUT, name, part))
		sp = np.asarray(Image.open(f + "specular.tga").convert("L").resize((size // 2, size // 2), Image.LANCZOS), np.float32); ro = 235 - sp * 0.55
		if part == "body" and name == "elchico": ro = np.where(np.asarray(Image.fromarray((v * 255).astype(np.uint8)).resize((size // 2, size // 2))) > 120, ro * 0.82, ro)      # a silk shirt
		Image.fromarray(np.stack([np.full_like(ro, 255), ro, np.zeros_like(ro)], -1).astype(np.uint8)).save("%s/%s_%s_orm.png" % (OUT, name, part)); print(name, part, size)


def label(img, size):
	"""The maker's name on the chest makes room for ours."""
	k = size / 2048; x0, y0, x1, y1 = [int(q * k) for q in BRAND]; a = img[y0:y1, x0:x1]; pale = a.min(-1); cloth = np.median(a.reshape(-1, 3)[a.reshape(-1, 3).max(-1) < 0.16], 0)
	m = ndimage.gaussian_filter(ndimage.binary_dilation(pale > 0.13, iterations=3).astype(np.float32), 1.0); n = grain(2048, 1.0, 9)[: y1 - y0, : x1 - x0, None] * 0.006; img = img.copy(); img[y0:y1, x0:x1] = a + (cloth + n - a) * np.clip(m * 1.4, 0, 1)[..., None]
	big = Image.new("L", (640, 640), 0); ImageDraw.Draw(big).text((320, 320), "TANGO", font=ImageFont.truetype(FONT, 150), fill=255, anchor="mm"); big = big.rotate(14, Image.BICUBIC); w = int(112 * k); t = np.asarray(big.resize((w, w), Image.LANCZOS), np.float32)[..., None] / 255
	cx, cy = int(1107 * k) - w // 2, int(1041 * k) - w // 2; q = img[cy:cy + w, cx:cx + w]; img[cy:cy + w, cx:cx + w] = q + (0.88 - q) * t
	return img


BRAND = (1066, 1018, 1150, 1064)
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/fonts/Rajdhani-Bold.ttf")
for who in sys.argv[4:] or WHO: paint(who)
