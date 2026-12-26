"""Baked pictures -> textures of the game with their import settings.
python tools/people/pack.py <folder with the pictures> id=name... (from the project folder)"""
import os, re, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

A = "assets/fighters/"
like = open(A + "swat_body_c.jpg.import").read()


def imported(f, normal):
	t = like.replace("swat_body_c.jpg", os.path.basename(f))
	for k in ("uid=", "path", "dest_files"): t = re.sub(r"^%s.*\n" % k, "", t, flags=re.M)
	if not os.path.exists(f + ".import"): open(f + ".import", "w", newline="\n").write(re.sub(r"compress/normal_map=\d", "compress/normal_map=%d" % (1 if normal else 2), t))


def one(job):
	src, f, kind = job; im = Image.open(src).convert("RGB")
	im.save(f, quality={"c": 91, "n": 91, "orm": 88}[kind], subsampling=0 if kind == "n" else 2); imported(f, kind == "n"); return "%s %d KB" % (f, os.path.getsize(f) // 1024)


jobs = []
for w in sys.argv[2:]:
	i, src = (w.split("=") + [w])[:2]; base = sys.argv[1] + "/" + src; person = os.path.exists(base + "_body_c.png")
	for part in ("body", "head", "gear") if person else ("body",):
		for k in ("c", "n", "orm"):
			f = base + ("_" if part == "gear" or not person else "_%s_" % part) + k + ".png"
			if os.path.exists(f): jobs.append((f, A + "%s_%s_%s.jpg" % (i, part, k), k))
with ThreadPoolExecutor(6) as ex:
	for x in ex.map(one, jobs): print(x)
