class_name Props extends RefCounted
## Small items fighters hold and pickups show.

static func bottle(kind: String) -> MeshInstance3D:
	var k := MeshKit.new()
	if kind == "drink":
		var liq := Mats.glow(Color(0.12, 0.6, 1.0), 2.6)
		k.lathe(liq, [Vector2(0, -0.055), Vector2(0.036, -0.055), Vector2(0.041, -0.045), Vector2(0.041, 0.03), Vector2(0, 0.03)], MeshKit.at(0, 0, 0, -PI / 2), 18)
		k.lathe(Mats.glass(Color(0.7, 0.9, 1.0), 0.25), [Vector2(0, -0.062), Vector2(0.042, -0.062), Vector2(0.047, -0.05), Vector2(0.047, 0.04), Vector2(0.02, 0.075), Vector2(0.018, 0.1)], MeshKit.at(0, 0, 0, -PI / 2), 20)
		k.lathe(Mats.flat(Color(0.75, 0.77, 0.8), 1.0, 0.25), [Vector2(0.02, 0.096), Vector2(0.024, 0.098), Vector2(0.024, 0.122), Vector2(0, 0.122)], MeshKit.at(0, 0, 0, -PI / 2), 16)
		k.lathe(Mats.flat(Color(0.1, 0.11, 0.14), 0.7, 0.35), [Vector2(0.0475, -0.02), Vector2(0.0495, -0.02), Vector2(0.0495, 0.004), Vector2(0.0475, 0.004)], MeshKit.at(0, 0, 0, -PI / 2), 20)
	else:
		var wh := Mats.flat(Color(0.85, 0.86, 0.86), 0.0, 0.45, 0.2)
		var rd := Mats.glow(Color(1.0, 0.12, 0.1), 1.6)
		k.box(wh, Vector3(0.15, 0.1, 0.055), Transform3D.IDENTITY, 0.014)
		k.box(rd, Vector3(0.016, 0.056, 0.004), MeshKit.at(0, 0, 0.0285), 0.0).box(rd, Vector3(0.056, 0.016, 0.004), MeshKit.at(0, 0, 0.0285), 0.0)
		k.box(Mats.flat(Color(0.1, 0.1, 0.12), 0.5, 0.4), Vector3(0.06, 0.018, 0.018), MeshKit.at(0, 0.058, 0), 0.005)
	return k.node()
