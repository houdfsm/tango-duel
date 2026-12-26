"""The arms you see from your own eyes, much finer than the ones of the whole body. The left one is built and painted, the right one is its mirror image.
blender -b --python tools/people/make_arms.py -- <who> <folder with the exported skeletons> <output folder> [--quick]"""
import importlib, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
a = sys.argv[sys.argv.index("--") + 1:]
import bpy, numpy as np, kit
kit.setup(a[1])
opt = lambda k, d: next((x.split("=")[1] for x in a if x.startswith("--" + k + "=")), d)
who = a[0]; quick = "--quick" in a; out = a[2] + "/" + who + "_arms"
bpy.context.scene.render.threads_mode = "FIXED"; bpy.context.scene.render.threads = int(opt("threads", 12))
kit.CROP = ((0.275, -0.215, 0.835), (0.735, 0.105, 1.395), float(opt("cell", 0.0019 if quick else 0.0012)))


def fan():
	"""The fingers are modelled and painted a bit apart, so that nothing melts together or shines through between them. Returns how to put them back."""
	B = kit.B; up = np.cross(B["L Finger2"] - B["L Hand"], B["L Finger4"] - B["L Finger1"]); up /= np.linalg.norm(up); turn = {}
	for i, deg in ((1, 7.0), (3, 6.0), (4, 12.0)):
		o = B["L Finger%d" % i].copy(); names = ["L Finger%d1" % i, "L Finger%d2" % i, "L Tip%d" % i]; best = None
		for s in (1, -1):
			t = np.radians(deg * s); K = np.array([[0, -up[2], up[1]], [up[2], 0, -up[0]], [-up[1], up[0], 0]]); R = np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K; far = (o + R @ (B[names[2]] - o) - B["L Tip2"]) @ (o - B["L Finger2"])
			if best is None or far > best[0]: best = (far, R)
		for n in names: B[n] = o + best[1] @ (B[n] - o)
		turn[i] = (best[1], o)
	return turn


def home(o, w):
	"""Moves a finished light mesh back to the pose of the skeleton."""
	bi, bw = w; q = kit.verts(o).astype(np.float64); M = np.tile(np.eye(3), (len(q), 1, 1)); t = np.zeros((len(q), 3)); names = kit.RAW["names"]
	for i, (R, c) in turn.items():
		mine = np.array(["L Finger%d" % i in n for n in names]); k = (bw * mine[bi]).sum(1); M += k[:, None, None] * (R - np.eye(3)); t += np.outer(k, c - R @ c)
	o.data.vertices.foreach_set("co", np.linalg.solve(M, (q - t)[:, :, None])[:, :, 0].astype(np.float32).ravel()); o.data.update()


turn = fan()
own = who in ("triple_t", "cappuccina", "tralalero", "chimpanzini")
m = importlib.import_module(who).build(quick) if own else importlib.import_module("arms").build(who, quick)
kit.log("built")
if own:          # no hand has wrinkles like rings
	from kit import noise
	q = kit.verts(m["high"]); at = m["high"].data.attributes; get = lambda n: (lambda x: (at[n].data.foreach_get("value", x), x)[1])(np.empty(len(q), np.float32)); soft = {"cappuccina": 0.45, "tralalero": 0.8}.get(who, 0.9)
	at["ring"].data.foreach_set("value", (get("ring") + 1.1 * noise(q, 210, 9) + 0.8 * noise(q, 90, 5)).astype(np.float32)); at["fold"].data.foreach_set("value", (get("fold") * soft * np.clip(0.72 + 0.75 * noise(q, 150, 7), 0, 1)).astype(np.float32))
pieces = m.get("pieces") or [dict(high=m["high"], tris=6500, weigh=m["weigh"], fur=m.get("fur"))]; extra = m.get("arm_extra", [])


def trim(o, at, n):
	"""Cuts off what nobody sees under a sleeve."""
	import bmesh
	b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=tuple(at), plane_no=tuple(n), clear_inner=True); b.to_mesh(o.data); b.free(); return o


for p in pieces:
	if p.get("cut"): trim(p["high"], *p["cut"])
view = lambda f, o=(): kit.look(f, [(-60, 25), (60, 20), (150, 30)], (640, 760), (0.500, -0.055, 1.105), 0.60, 10, o)
near = lambda f, o=(): kit.look(f, [(-50, 25), (70, 0), (150, 40)], (760, 760), (0.612, -0.105, 0.985), 0.27, 12, o)
if quick:
	for p in pieces:
		if p.get("fur"): p["fur"]()
	hide = [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in [p["high"] for p in pieces] + [o for o, _ in extra] and not o.name.startswith("arm")]
	if "v" in opt("show", "vn"): view(out, hide)
	if "n" in opt("show", "vn"): near(out + "_near", hide)
	sys.exit()
axis = kit.B["L Finger2"] - kit.B["L Hand"]; hand = lambda q: np.clip((q - kit.B["L Hand"]) @ axis / np.linalg.norm(axis) / 0.05 + 0.6, 0, 1); lows = []
for p in pieces:
	p["low"] = kit.lighter(p["high"], p["tris"], lambda q: 0.2 + 0.7 * hand(q)); lows.append(p["low"])
	if p.get("fur"): p["high"] = kit.join(p["high"].name, [p["high"], p["fur"]()])
hems = [p["low"] for p in pieces if p.get("hem")]          # cloth is thin: the rays must not start behind it
kit.unwrap(lows + [o for o, _ in extra], lambda o: 0.85 + 0.55 * hand(kit.verts(o)) if o in lows else 0.8, 0.004)
if "--nobake" not in a: kit.bake([(p["low"], p["high"]) for p in pieces] + [(o, None) for o, _ in extra], int(opt("size", 2048)), out, int(opt("ao", 8)), 0.0045, lambda o, q: np.full(len(q), 0.0018) if o in hems else 0.0014 + 0.0030 * (1 - hand(q)))
parts = [("arms+", p["low"], p["weigh"](kit.verts(p["low"]))) for p in pieces] + [("arms", o, kit.fixed(len(o.data.vertices), b) if isinstance(b, str) else tuple(np.repeat(x, len(o.data.vertices), 0) for x in b)) for o, b in extra]
for _, o, w in parts: home(o, w)
kit.export(out + ".json", parts, True)
if "--pic" in a:
	t = bpy.data.materials.new("t"); t.use_nodes = True; n = t.node_tree; b = n.nodes["Principled BSDF"]
	for k, s in (("c", "Base Color"), ("n", "Normal"), ("orm", "Roughness")):
		x = n.nodes.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(out + "_%s.png" % k)
		if k != "c": x.image.colorspace_settings.name = "Non-Color"
		if k == "n": y = n.nodes.new("ShaderNodeNormalMap"); n.links.new(x.outputs[0], y.inputs[1]); x = y
		if k == "orm": y = n.nodes.new("ShaderNodeSeparateColor"); n.links.new(x.outputs[0], y.inputs[0]); n.links.new(y.outputs[1], b.inputs[s]); n.links.new(y.outputs[2], b.inputs["Metallic"])
		else: n.links.new(x.outputs[0], b.inputs[s])
	keep = lows + [o for o, _ in extra]
	for o in keep: o.data.materials.clear(); o.data.materials.append(t)
	near(out + "_low", [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in keep])
kit.log("done")
