extends SceneTree
## Compiles every script: godot --headless --path . -s tools/check.gd
func _init() -> void:
	await process_frame
	var bad := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			var s: GDScript = load("res://scripts/" + f)
			if s == null or not s.can_instantiate():
				bad += 1
				print("BAD ", f)
	print("CHECK bad=", bad)
	quit(bad)
