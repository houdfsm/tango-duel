extends SceneTree
## Covers the bare wrists of the first-person arms with glove cloth, after tools/bake_art.gd:
## godot --headless --path . -s tools/dress_arms.gd
func _init() -> void:
	var path := "res://assets/fighters/swat.scn"
	var root: Node3D = (load(path) as PackedScene).instantiate()
	var sk: Skeleton3D = root.get_node("Skel")
	var a: MeshInstance3D = sk.get_node("Arms")
	var names := {}
	for b in a.skin.get_bind_count():
		var bi := a.skin.get_bind_bone(b)
		names[b] = sk.get_bone_name(bi) if bi >= 0 else String(a.skin.get_bind_name(b))
	var im: Image = (load("res://assets/fighters/swat_body_c.jpg") as Texture2D).get_image()
	im.decompress()
	var at := func(u: Vector2) -> Color:
		return im.get_pixel(clampi(int(fposmod(u.x, 1.0) * im.get_width()), 0, im.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * im.get_height()), 0, im.get_height() - 1))
	var ar := a.mesh.surface_get_arrays(0)
	var n: int = ar[Mesh.ARRAY_VERTEX].size()
	var k: int = ar[Mesh.ARRAY_BONES].size() / n
	var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	var cloth := Vector2.INF
	var bare := []
	for t in range(0, ix.size(), 3):
		var tri := [ix[t], ix[t + 1], ix[t + 2]]
		var best := 0
		for j in k:
			if ar[Mesh.ARRAY_WEIGHTS][tri[0] * k + j] > ar[Mesh.ARRAY_WEIGHTS][tri[0] * k + best]: best = j
		var bone: String = names[ar[Mesh.ARRAY_BONES][tri[0] * k + best]]
		if not (bone.ends_with("Hand") or bone.ends_with("Forearm")): continue
		var lum := 0.0
		var skin := false
		for w: Vector3 in [Vector3(1, 1, 1) / 3.0, Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]:
			var c: Color = at.call(uv[tri[0]] * w.x + uv[tri[1]] * w.y + uv[tri[2]] * w.z)
			lum += c.get_luminance() * 0.25
			if c.r > 0.3 and c.r > c.b * 1.25: skin = true
		if skin: bare.append(t)
		elif bone.ends_with("Hand") and cloth == Vector2.INF and lum < 0.12: cloth = (uv[tri[0]] + uv[tri[1]] + uv[tri[2]]) / 3.0
	print("bare triangles ", bare.size(), " cloth ", cloth, " ", at.call(cloth))
	for t: int in bare:
		for j in 3:
			var o := ix[t + j]
			for c in Mesh.ARRAY_MAX:
				if c == Mesh.ARRAY_INDEX or ar[c] == null or ar[c].size() == 0: continue
				var per: int = ar[c].size() / n
				var arr = ar[c]
				for q in per: arr.append(arr[o * per + q])
				ar[c] = arr
			ar[Mesh.ARRAY_TEX_UV][n] = cloth + (uv[o] - uv[ix[t]]) * 0.02
			ix[t + j] = n
			n += 1
	ar[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, (a.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	m.surface_set_name(0, a.mesh.surface_get_name(0))
	a.mesh = m
	var ps := PackedScene.new()
	ps.pack(root)
	print("save ", ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS))
	root.free()
	quit()
