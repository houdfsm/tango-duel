extends SceneTree
## Writes the shapes of all weapons and the bones of a hand for tools/hands/fit.py:
## godot --headless --path . -s tools/hands/dump.gd -- <folder>

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	for i in Weapons.LIST.size():
		var w := Weapons.build(i, 0)
		var node: Node3D = w.node
		for part: String in ["body", "mag", "bolt"]:
			var list := PackedFloat32Array()
			for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				if (String(m.name) if m.name in ["mag", "bolt"] else "body") == part:
					_add(list, m.mesh, _place(m, node))
			_save("%s/%s_%s.bin" % [out, Weapons.LIST[i].id, part], list)
		node.free()
	for g: String in ["gear_medkit", "shell_shot"]:
		var m := Weapons.gear(g)
		var list := PackedFloat32Array()
		_add(list, m.mesh, Transform3D.IDENTITY)
		_save("%s/%s_body.bin" % [out, g], list)
		m.free()
	var a: Node3D = (load("res://assets/fighters/soldier.scn") as PackedScene).instantiate()
	var sk: Skeleton3D = a.get_node("Skel")
	var bones := {}
	for b in sk.get_bone_count():
		var p := sk.get_bone_global_rest(b).origin
		bones[sk.get_bone_name(b).trim_prefix("Bip01 ")] = [p.x, p.y, p.z]
	var hold := {}
	for id: String in Weapons.HOLD:
		var h: Dictionary = Weapons.HOLD[id]
		hold[id] = {}
		for k: String in h:
			hold[id][k] = [h[k].x, h[k].y, h[k].z] if h[k] is Vector3 else h[k]
	var f := FileAccess.open(out + "/bones.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({bones = bones, hold = hold}))
	f.close()
	a.free()
	quit()

static func _place(m: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY
	var n: Node = m
	while n != root:
		x = (n as Node3D).transform * x
		n = n.get_parent()
	return x

static func _add(list: PackedFloat32Array, m: Mesh, x: Transform3D) -> void:
	for v in m.get_faces():
		var q := x * v
		list.append(q.x)
		list.append(q.y)
		list.append(q.z)

static func _save(f: String, list: PackedFloat32Array) -> void:
	if list.size():
		var o := FileAccess.open(f, FileAccess.WRITE)
		o.store_buffer(list.to_byte_array())
		o.close()
