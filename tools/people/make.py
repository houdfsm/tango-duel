"""Builds a fighter in Blender:
blender -b --python tools/people/make.py -- <who> <folder with the exported skeletons> <output folder> [--quick]
--quick only makes pictures of the fine model. Without it: light model with weights (json) and textures (png).
--nobake keeps the textures of the last time (the layout comes out the same). --reweigh only gives a finished light model new bone weights."""
import importlib, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
a = sys.argv[sys.argv.index("--") + 1:]
import kit
kit.setup(a[1])
who = importlib.import_module(a[0]); quick = "--quick" in a; out = a[2] + "/" + a[0]
opt = lambda k, d: next((x.split("=")[1] for x in a if x.startswith("--" + k + "=")), d)
import base64, json
import bpy, numpy as np
bpy.context.scene.render.threads_mode = "FIXED"; bpy.context.scene.render.threads = int(opt("threads", 12))
m = who.build(quick or "--reweigh" in a)
kit.log("built")
if "--reweigh" in a:
	d = json.load(open(out + ".json")); s = d["surf"][0]; v = np.frombuffer(base64.b64decode(s["v"]), "<f4").reshape(-1, 3)
	bi, bw = m["weigh"](v); s["b"] = kit.b64(bi, "<i4"); s["w"] = kit.b64(bw, "<f4"); json.dump(d, open(out + ".json", "w")); kit.log("new weights for", len(v)); sys.exit()
if quick:
	if m.get("fur"): kit.join(m["high"].name, [m["high"], m["fur"]()])
	kit.look(out, [tuple(map(float, v.split(","))) for v in opt("views", "0,0:35,10:180,0").split(":")])
	if opt("face", "") != "": kit.look(out + "_face", [(0, 0), (40, 5)], (400, 400), tuple(map(float, opt("face", "0,0,1.66").split(","))), 0.55)
	if opt("hand", "") != "": kit.look(out + "_hand", [(-40, 0), (120, 0)], (400, 400), (0.60, -0.09, 0.98), 0.36)
	sys.exit()
fine = m["high"]; light = kit.lighter(fine, m["tris"], m["keep"])
if m.get("fur"): fine = kit.join(fine.name, [fine, m["fur"]()])
extra = m["extra"]; lows = [light] + [o for o, _ in extra]
kit.unwrap(lows, m["roomy"])
size = int(opt("size", 2048))
if "--nobake" not in a: kit.bake([(light, fine)] + [(o, None) for o, _ in extra], size, out, int(opt("ao", 8)), m.get("reach", 0.015))
parts = [("body", light, m["weigh"](kit.verts(light)))]
for o, w in extra:         # a loose part hangs on one bone (its name) or has weights of its own
	n = len(o.data.vertices); parts.append(("body", o, kit.fixed(n, w) if isinstance(w, str) else (w[0][:n], w[1][:n])))
kit.export(out + ".json", parts)
if "--pic" in a:          # the light model with its textures, to compare
	im = {k: bpy.data.images.load(out + "_%s.png" % k) for k in ("c", "n", "orm")}
	t = bpy.data.materials.new("t"); t.use_nodes = True; n = t.node_tree; b = n.nodes["Principled BSDF"]
	for k, s in (("c", "Base Color"), ("n", "Normal"), ("orm", "Roughness")):
		x = n.nodes.new("ShaderNodeTexImage"); x.image = im[k]
		if k != "c": im[k].colorspace_settings.name = "Non-Color"
		if k == "n": y = n.nodes.new("ShaderNodeNormalMap"); n.links.new(x.outputs[0], y.inputs[1]); x = y
		if k == "orm": y = n.nodes.new("ShaderNodeSeparateColor"); n.links.new(x.outputs[0], y.inputs[0]); n.links.new(y.outputs[1], b.inputs[s])
		else: n.links.new(x.outputs[0], b.inputs[s])
	for o in lows: o.data.materials.clear(); o.data.materials.append(t)
	kit.look(out + "_low", [(0, 0), (35, 10), (180, 0)], hide=[fine])
kit.log("done")
