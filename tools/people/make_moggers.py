"""blender -b --python tools/people/make_moggers.py -- <data folder> <output folder> [--quick] [who...]"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
a = sys.argv[sys.argv.index("--") + 1:]
import bpy, numpy as np, kit, moggers
names = [x for x in a[2:] if not x.startswith("--")] or list(moggers.WHO)
for name in names:
	kit.setup(a[0]); kit.Paint.made.clear(); bpy.context.scene.render.threads_mode = "FIXED"; bpy.context.scene.render.threads = 6
	parts, gear = moggers.build(name); out = a[1] + "/" + name
	lows = [o for o, _ in gear]
	if "--quick" not in a:
		for _, o, _ in parts: o.hide_render = True
		if lows: kit.unwrap(lows, None, 0.012); kit.bake([(o, None) for o in lows], 512, out, 16)
		kit.export(out + ".json", parts + [("gear", o, kit.fixed(len(o.data.vertices), b)) for o, b in gear])
	for part, o, _ in parts:
		t = o.data.materials[0].node_tree; x = t.nodes.new("ShaderNodeTexImage"); f = a[0] + "/%s_%s_c.png" % (name, part); x.image = bpy.data.images.load(f) if os.path.exists(f) else None
		if x.image: t.links.new(x.outputs[0], t.nodes["Principled BSDF"].inputs[0])
		t.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6; o.hide_render = False
	kit.look(out, [(0, 0), (35, 5)], size=(400, 640), spp=6); kit.look(out + "_f", [(0, 0), (50, 5)], (420, 420), (0, -0.02, 1.62), 0.62, spp=8)
