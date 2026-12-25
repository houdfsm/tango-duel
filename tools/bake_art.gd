extends SceneTree
## Turns the raw downloaded models into the game-ready files in assets/guns and assets/fighters.
## Only needed when changing models: godot --headless --path . -s tools/bake_art.gd -- --art=<folder with the raw packs>
var A := ""

# id: file, turn around (the barrel must face -Z), scale, where the palm holds the grip (becomes the origin)
const GUNS := {
	"ak47": ["p1/x/WeaponsPack/AK47/SKM_AK47.fbx", true, 0.9, Vector3(0, -0.013, -0.006)],
	"mp5": ["p1/x/WeaponsPack/MP5/SKM_MP5.fbx", true, 0.95, Vector3(0, 0.0, 0.0)],
	"mac10": ["p1/x/WeaponsPack/Mac10/SKM_Mac10.fbx", false, 1.0, Vector3(0, -0.005, 0.0)],
	"m14": ["p1/x/WeaponsPack/M14/SKM_M14.fbx", true, 0.95, Vector3(0, -0.024, 0.04)],
	"m700": ["p1/x/WeaponsPack/M700/SKM_M700_01.fbx", true, 0.95, Vector3(0, -0.034, 0.07)],
	"m1911": ["p1/x/WeaponsPack/1911/SM_1911_01.FBX", true, 1.0, Vector3(0, -0.012, 0.01)],
	"m4a1": ["p2/x/Guns&Explosives/M4A1/M4A1.fbx", false, 0.95, Vector3(0, -0.082, 0.084)],
	"shotgun": ["p2/x/Guns&Explosives/Shotgun/Shotgun.fbx", false, 0.84, Vector3(0, -0.035, 0.49)],
	"frag": ["p2/x/Guns&Explosives/FragGrenade/FragGrenadeModel.fbx", false, 1.0, Vector3(0, 0.045, 0)],
	"rpg7": ["p3/x/RPG7.fbx", true, 0.45, Vector3(-0.024, -0.06, -0.207)],
}
const MOVES := {
	"idle": "static/m_idle_neutral_01", "walk": "xy/m_walk_neutral", "run": "xy/m_run_neutral", "sprint": "xy/m_run_fast_01", "funny_run": "xy/m_run_funny_02",
	"cheer": "static/m_cheer_04", "clap": "static/m_claphands_01", "wave": "static/m_wave_01",
	"dance_wild": "static/m_dancing_aggressive", "dance_cool": "static/m_dancing_cool", "dance_groove": "static/m_dancing_neutral",
	"dance_silly": "static/m_dancing_silly", "dance_smooth": "xyz/m_dancing_sexy",
}

func gen(f: String) -> Node:
	var d := FBXDocument.new()
	var st := FBXState.new()
	d.append_from_file(A + "/" + f, st)
	return d.generate_scene(st)

func rel(n: Node3D, top: Node) -> Transform3D:
	var x := Transform3D.IDENTITY
	var c: Node = n
	while c and c != top:
		if c is Node3D: x = c.transform * x
		c = c.get_parent()
	return x

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--art="): A = a.substr(6)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
	if only in ["", "guns"]:
		for id: String in GUNS: gun(id)
	if only in ["", "fighters"]:
		fighter("soldier", "Military_Male_03")
		fighter("swat", "Police_Male_02")
		moves()
	quit()

# --- guns ----------------------------------------------------------------------
func group_of_bone(n: String) -> String:
	if "MAGA" in n and not "RELEASE" in n: return "mag"
	if "BULLET" in n: return "mag"
	if n in ["SLIDE", "BOLT", "BOLT_02", "OPERATING_HANDLE", "INNER_PART"]: return "bolt"
	return "body"

func gun(id: String) -> void:
	var top := gen(GUNS[id][0])
	var turn := Transform3D(Basis(Vector3.UP, PI) if GUNS[id][1] else Basis.IDENTITY, Vector3.ZERO)
	if id == "rpg7": turn = Transform3D(Basis(Vector3.UP, -0.032) * Basis(Vector3.RIGHT, -0.379) * Basis(Vector3.UP, PI / 2), Vector3.ZERO)
	turn = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * GUNS[id][2]), -GUNS[id][3] * GUNS[id][2]) * turn
	var out := {}     # group|material -> arrays
	for m: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		var skinned := m.skin != null and m.get_parent() is Skeleton3D
		if m.name == "FRAME_LOD0" and id != "m700": continue     # optional scope rail
		var x := turn * rel(m, top)
		var sk: Skeleton3D = m.get_parent() if skinned else null
		for s in m.mesh.get_surface_count():
			var ar: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var mn: String = m.mesh.surface_get_material(s).resource_name if m.mesh.surface_get_material(s) else ""
			var tex := "bullet" if "BULLET" in mn or mn == "sm_4" or mn.ends_with("Mat_1") else id
			var grp := PackedStringArray()
			grp.resize(v.size())
			var nm := String(m.name)
			var fixed := ""
			if nm == "Magazine": fixed = "mag"
			elif nm == "Fore_Stock": fixed = "mag"
			elif nm in ["Charging_Handle", "Ejection_Port"]: fixed = "bolt"
			elif tex == "bullet": fixed = "mag"
			if skinned:
				var k: int = ar[Mesh.ARRAY_BONES].size() / v.size()
				var bw: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
				var bb: PackedInt32Array = ar[Mesh.ARRAY_BONES]
				var mats: Array[Transform3D] = []
				for b in m.skin.get_bind_count():
					var bi := m.skin.get_bind_bone(b)
					if bi < 0: bi = sk.find_bone(m.skin.get_bind_name(b))
					mats.append(turn * rel(sk, top) * sk.get_bone_global_rest(bi) * m.skin.get_bind_pose(b))
				for i in v.size():
					var best := 0
					var p := Vector3.ZERO
					var q := Vector3.ZERO
					for j in k:
						var w := bw[i * k + j]
						if w > bw[i * k + best]: best = j
						if w > 0.0:
							p += mats[bb[i * k + j]] * v[i] * w
							q += mats[bb[i * k + j]].basis * nr[i] * w
					var dom := bb[i * k + best]
					var bi := m.skin.get_bind_bone(dom)
					grp[i] = group_of_bone(sk.get_bone_name(bi) if bi >= 0 else m.skin.get_bind_name(dom))
					v[i] = p
					nr[i] = q.normalized()
			else:
				for i in v.size():
					v[i] = x * v[i]
					nr[i] = (x.basis * nr[i]).normalized()
				grp.fill(fixed if fixed != "" else "body")
				if fixed == "" and id in ["mac10", "m1911", "rpg7"]:
					split(id, v, ix, grp)
			if fixed != "": grp.fill(fixed)
			for t in range(0, ix.size(), 3):
				var g := grp[ix[t]] + "|" + tex
				if not out.has(g): out[g] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), {}, PackedInt32Array()]
				var o: Array = out[g]
				for j in 3:
					var i := ix[t + j]
					var key := "%d_%d_%s" % [s, i, nm]
					if not o[3].has(key):
						o[3][key] = o[0].size()
						o[0].append(v[i]); o[1].append(nr[i]); o[2].append(uv[i])
					o[4].append(o[3][key])
	# one mesh per moving part, one surface per material
	var parts := {}
	for g: String in out:
		var p := g.split("|")
		if not parts.has(p[0]): parts[p[0]] = []
		parts[p[0]].append([p[1], out[g]])
	for p: String in parts:
		var im := ImporterMesh.new()
		for e: Array in parts[p]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var o: Array = e[1]
			for i in o[0].size():
				st.set_normal(o[1][i]); st.set_uv(o[2][i]); st.add_vertex(o[0][i])
			for i: int in o[4]: st.add_index(i)
			st.generate_tangents()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, e[0])
		im.generate_lods(60.0, 25.0, [])
		var am := im.get_mesh()
		ResourceSaver.save(am, "res://assets/guns/%s_%s.res" % [id, p], ResourceSaver.FLAG_COMPRESS)
		var ab := am.get_aabb()
		print("%s %s surf=%d tris=%d  %s .. %s" % [id, p, am.get_surface_count(), am.surface_get_array_index_len(0) / 3, ab.position.snapped(Vector3.ONE * 0.001), ab.end.snapped(Vector3.ONE * 0.001)])
	top.free()

## Guns without a skeleton: find loose parts and sort them by where they sit.
func split(id: String, v: PackedVector3Array, ix: PackedInt32Array, grp: PackedStringArray) -> void:
	var par := PackedInt32Array()
	par.resize(v.size())
	var first := {}
	for i in v.size():
		var k := v[i].snapped(Vector3.ONE * 0.0001)
		if not first.has(k): first[k] = i
		par[i] = first[k]
	var find := func(i: int) -> int:
		while par[i] != i: i = par[i]
		return i
	for t in range(0, ix.size(), 3):
		var a: int = find.call(ix[t])
		for j in [1, 2]:
			var b: int = find.call(ix[t + j])
			if a != b: par[b] = a
	var box := {}
	for i in v.size():
		var r: int = find.call(i)
		box[r] = (box[r] as AABB).expand(v[i]) if box.has(r) else AABB(v[i], Vector3.ZERO)
	for i in v.size():
		var b: AABB = box[find.call(i)]
		var c := b.get_center()
		if id == "rpg7":
			grp[i] = "mag" if c.z < -0.15 else "body"
		elif id == "mac10":
			grp[i] = "mag" if b.position.y < -0.1 and b.size.y > 0.03 and b.size.z < 0.06 else "body"
		else:
			grp[i] = "bolt" if b.position.y > 0.05 and b.size.z > 0.1 else ("mag" if b.position.y < -0.043 and c.y < -0.008 and b.size.x < 0.024 and b.size.x > 0.016 and b.size.z < 0.08 else "body")
	var seen := {}
	for r in box:
		var b: AABB = box[r]
		if b.size.length() > 0.05: seen[b.size.snapped(Vector3.ONE * 0.001)] = b.position.snapped(Vector3.ONE * 0.001)
	print("  parts ", id, " ", seen)

# --- fighters --------------------------------------------------------------------
func fighter(id: String, src: String) -> void:
	var top := gen("rb/Avatars/Professions/%s/Export/%s.fbx" % [src, src])
	var sk: Skeleton3D = top.find_children("*", "Skeleton3D", true, false)[0]
	var m: MeshInstance3D = top.find_children("*", "MeshInstance3D", true, false)[0]
	var arm := {}
	for b in m.skin.get_bind_count():
		var bi := m.skin.get_bind_bone(b)
		var n := sk.get_bone_name(bi) if bi >= 0 else String(m.skin.get_bind_name(b))
		arm[b] = "UpperArm" in n or "Forearm" in n or "Hand" in n or "Finger" in n
	var full := ImporterMesh.new()
	var arms := ImporterMesh.new()
	for s in m.mesh.get_surface_count():
		var name := m.mesh.surface_get_material(s).resource_name.get_slice("_", 1)
		if name == "opacity": continue
		var ar: Array = m.mesh.surface_get_arrays(s)
		var fl: int = (m.mesh as ArrayMesh).surface_get_format(s)
		full.add_surface(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, null, name, fl & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var k: int = ar[Mesh.ARRAY_BONES].size() / v.size()
		var ok := PackedByteArray()
		ok.resize(v.size())
		for i in v.size():
			var w := 0.0
			for j in k:
				if arm[ar[Mesh.ARRAY_BONES][i * k + j]]: w += ar[Mesh.ARRAY_WEIGHTS][i * k + j]
			ok[i] = 1 if w > 0.6 else 0
		var ix := PackedInt32Array()
		var old: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
		for t in range(0, old.size(), 3):
			if ok[old[t]] and ok[old[t + 1]] and ok[old[t + 2]]:
				ix.append_array([old[t], old[t + 1], old[t + 2]])
		if ix.size() > 60:
			# keep only the vertices that are used
			var map := {}
			var na := []
			na.resize(Mesh.ARRAY_MAX)
			var keep := PackedInt32Array()
			for i in ix.size():
				if not map.has(ix[i]):
					map[ix[i]] = keep.size()
					keep.append(ix[i])
				ix[i] = map[ix[i]]
			for c in Mesh.ARRAY_MAX:
				if c == Mesh.ARRAY_INDEX: na[c] = ix
				elif ar[c] != null and ar[c].size() > 0:
					var n: int = ar[c].size() / v.size()
					var arr = ar[c].duplicate()
					arr.resize(keep.size() * n)
					for i in keep.size():
						for j in n: arr[i * n + j] = ar[c][keep[i] * n + j]
					na[c] = arr
			arms.add_surface(Mesh.PRIMITIVE_TRIANGLES, na, [], {}, null, name, fl & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			print(id, " arms: ", name, " tris ", ix.size() / 3)
	full.generate_lods(60.0, 25.0, [])
	var root := Node3D.new()
	root.name = id
	var ns := Skeleton3D.new()
	ns.name = "Skel"
	for b in sk.get_bone_count():
		ns.add_bone(sk.get_bone_name(b))
	for b in sk.get_bone_count():
		ns.set_bone_parent(b, sk.get_bone_parent(b))
		ns.set_bone_rest(b, sk.get_bone_rest(b))
	ns.reset_bone_poses()
	root.add_child(ns)
	ns.owner = root
	for e: Array in [["Body", full], ["Arms", arms]]:
		var mi := MeshInstance3D.new()
		mi.name = e[0]
		mi.mesh = (e[1] as ImporterMesh).get_mesh()
		mi.skin = m.skin
		ns.add_child(mi)
		mi.owner = root
		mi.skeleton = NodePath("..")
	var ps := PackedScene.new()
	ps.pack(root)
	print(id, " save ", ResourceSaver.save(ps, "res://assets/fighters/%s.scn" % id, ResourceSaver.FLAG_COMPRESS))
	root.free()
	top.free()

func moves() -> void:
	var lib := AnimationLibrary.new()
	for id: String in MOVES:
		var top := gen("rb/Animations/all_animations_max_motextr_%s.max.fbx" % MOVES[id])
		var ap: AnimationPlayer = top.find_children("*", "AnimationPlayer", true, false)[0]
		var a := ap.get_animation(ap.get_animation_list()[0])
		var o := Animation.new()
		o.length = a.length
		o.loop_mode = Animation.LOOP_LINEAR
		for t in a.get_track_count():
			var p := String(a.track_get_path(t))
			if not p.begins_with("Skeleton3D:Bip01"): continue
			var bone := p.get_slice(":", 1)
			var ty := a.track_get_type(t)
			if ty == Animation.TYPE_POSITION_3D and not bone in ["Bip01", "Bip01 Pelvis"]: continue
			if ty != Animation.TYPE_POSITION_3D and ty != Animation.TYPE_ROTATION_3D: continue
			var face := false
			for f in ["Eye", "Mouth", "Lip", "Jaw", "Tongue", "Masseter", "Caninus", "Cheek", "Nose", "lip", "Footsteps"]:
				if f in bone: face = true
			if face: continue
			var n := o.add_track(ty)
			o.track_set_path(n, NodePath("Skel:" + bone))
			var last := a.track_get_key_count(t) - 1
			for k in a.track_get_key_count(t):
				if ty == Animation.TYPE_POSITION_3D:
					# walking and running must stay on the spot: take out the steady forward drift
					var q: Vector3 = a.track_get_key_value(t, k)
					if bone == "Bip01": q -= (a.track_get_key_value(t, last) - a.track_get_key_value(t, 0)) * (float(k) / last)
					o.position_track_insert_key(n, a.track_get_key_time(t, k), q)
				else: o.rotation_track_insert_key(n, a.track_get_key_time(t, k), a.track_get_key_value(t, k))
			if bone == "Bip01" and ty == Animation.TYPE_POSITION_3D:
				print(id, " len ", snappedf(a.length, 0.01), " root ", a.track_get_key_value(t, 0), " -> ", a.track_get_key_value(t, a.track_get_key_count(t) - 1))
		o.optimize(0.004, 0.006, 3)
		lib.add_animation(id, o)
		top.free()
	print("moves save ", ResourceSaver.save(lib, "res://assets/fighters/moves.res", ResourceSaver.FLAG_COMPRESS))
