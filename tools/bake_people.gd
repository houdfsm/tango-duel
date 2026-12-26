extends SceneTree
## Turns the characters that tools/people/make.py built into fighters for the game:
## godot --headless --path . -s tools/bake_people.gd -- --from=<folder> who...
## Everybody shares the skeleton of the soldiers, so all animations fit.
## With <who>_arms.json next to it (tools/people/make_arms.py) the own view gets those finer arms; --arms changes only them.

func _init() -> void:
	var from := ""
	var who: Array[String] = []
	var only := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="): from = a.trim_prefix("--from=")
		elif a == "--arms": only = true
		elif not a.begins_with("--"): who.append(a)
	for w in who:
		var p := w.split("=")
		if only: new_arms(p[0], "%s/%s_arms.json" % [from, p[-1]])
		else: fighter(p[0], "%s/%s.json" % [from, p[-1]])
	quit()

func new_arms(id: String, file: String) -> void:
	var root: Node3D = (load("res://assets/fighters/%s.scn" % id) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.get_node("Skel/Arms")
	var m := ImporterMesh.new()
	var n := surfaces(JSON.parse_string(FileAccess.get_file_as_string(file)), root.get_node("Skel"), m, null)
	mi.mesh = m.get_mesh()
	var ps := PackedScene.new()
	ps.pack(root)
	print(id, " arms ", n[0], " triangles, save ", ResourceSaver.save(ps, "res://assets/fighters/%s.scn" % id, ResourceSaver.FLAG_COMPRESS))
	root.free()

func fighter(id: String, file: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var base: Node3D = (load("res://assets/fighters/swat.scn") as PackedScene).instantiate()
	var old: Skeleton3D = base.get_node("Skel")
	var root := Node3D.new()
	root.name = id
	var sk := Skeleton3D.new()
	sk.name = "Skel"
	var skin := Skin.new()
	for b in old.get_bone_count(): sk.add_bone(old.get_bone_name(b))
	for b in old.get_bone_count():
		sk.set_bone_parent(b, old.get_bone_parent(b))
		sk.set_bone_rest(b, old.get_bone_rest(b))
	# bones that only this one has: a tail, a peel, a third leg
	for e: Array in d.get("bones", []):
		var b := sk.get_bone_count()
		sk.add_bone(e[0])
		sk.set_bone_parent(b, sk.find_bone(e[1]))
		sk.set_bone_rest(b, sk.get_bone_global_rest(sk.find_bone(e[1])).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(e[2][0], e[2][1], e[2][2])))
	for b in sk.get_bone_count(): skin.add_named_bind(sk.get_bone_name(b), sk.get_bone_global_rest(b).affine_inverse())
	sk.reset_bone_poses()
	root.add_child(sk)
	sk.owner = root
	var full := ImporterMesh.new()
	var arms := ImporterMesh.new()
	var fine := file.replace(".json", "_arms.json")
	var count := surfaces(d, sk, full, null if FileAccess.file_exists(fine) else arms)
	if FileAccess.file_exists(fine): count[1] = surfaces(JSON.parse_string(FileAccess.get_file_as_string(fine)), sk, arms, null)[0]
	full.generate_lods(60.0, 25.0, [])
	for e: Array in [["Body", full], ["Arms", arms]]:
		var mi := MeshInstance3D.new()
		mi.name = e[0]
		mi.mesh = (e[1] as ImporterMesh).get_mesh()
		mi.skin = skin
		sk.add_child(mi)
		mi.owner = root
		mi.skeleton = NodePath("..")
	var ps := PackedScene.new()
	ps.pack(root)
	print(id, " triangles ", count[0], ", arms ", count[1], ", save ", ResourceSaver.save(ps, "res://assets/fighters/%s.scn" % id, ResourceSaver.FLAG_COMPRESS))
	root.free()
	base.free()

## Puts everything a file holds into a mesh, and what belongs to the arms into another one. Returns the triangles of both.
func surfaces(d: Dictionary, sk: Skeleton3D, full: ImporterMesh, arms: ImporterMesh) -> Array[int]:
	var arm: Array[bool] = []
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		arm.append("UpperArm" in n or "Forearm" in n or "Hand" in n or "Finger" in n)
	# parts with the same surface name share one texture and become one surface
	var groups := {}
	for s: Dictionary in d.surf:
		if not groups.has(s.name): groups[s.name] = []
		groups[s.name].append(s)
	var count: Array[int] = [0, 0]
	for name: String in groups:
		for only_arms: bool in ([false, true] if arms else [false]):
			var v := PackedVector3Array()
			var nr := PackedVector3Array()
			var uv := PackedVector2Array()
			var bo := PackedInt32Array()
			var we := PackedFloat32Array()
			var ix := PackedInt32Array()
			for s: Dictionary in groups[name]:
				var sv := Marshalls.base64_to_raw(s.v).to_float32_array()
				var sn := Marshalls.base64_to_raw(s.n).to_float32_array()
				var su := Marshalls.base64_to_raw(s.uv).to_float32_array()
				var si := Marshalls.base64_to_raw(s.ix).to_int32_array()
				var sb := Marshalls.base64_to_raw(s.b).to_int32_array()
				var sw := Marshalls.base64_to_raw(s.w).to_float32_array()
				var n: int = s.nv
				var ok := PackedByteArray()
				ok.resize(n)
				ok.fill(1)
				if only_arms:
					for i in n:
						var w := 0.0
						for j in 4: if arm[sb[i * 4 + j]]: w += sw[i * 4 + j]
						ok[i] = 1 if w > 0.6 else 0
				var map := PackedInt32Array()
				map.resize(n)
				map.fill(-1)
				for t in range(0, si.size(), 3):
					if not (ok[si[t]] and ok[si[t + 1]] and ok[si[t + 2]]): continue
					for j in 3:
						var i := si[t + j]
						if map[i] < 0:
							map[i] = v.size()
							v.append(Vector3(sv[i * 3], sv[i * 3 + 2], -sv[i * 3 + 1]))
							nr.append(Vector3(sn[i * 3], sn[i * 3 + 2], -sn[i * 3 + 1]).normalized())
							uv.append(Vector2(su[i * 2], su[i * 2 + 1]))
							for k in 4:
								bo.append(sb[i * 4 + k])
								we.append(sw[i * 4 + k])
						ix.append(map[i])
			if ix.size() < 180 and only_arms: continue
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nr
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_BONES] = bo
			a[Mesh.ARRAY_WEIGHTS] = we
			a[Mesh.ARRAY_INDEX] = ix
			var st := SurfaceTool.new()
			st.create_from_arrays(a)
			st.generate_tangents()
			(arms if only_arms else full).add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, name)
			count[1 if only_arms else 0] += ix.size() / 3
	return count
