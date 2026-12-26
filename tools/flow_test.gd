extends SceneTree
## Clicks through the menus like a player: godot --headless --path . -s tools/flow_test.gd
var fails := 0

func ok(name: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("PASS " if cond else "FAIL ", name)

func press(text: String) -> bool:
	for b in root.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false

func wait(t: float) -> void:
	await create_timer(t, true, false, true).timeout

func until(f: Callable, t := 12.0) -> bool:
	while t > 0.0:
		if f.call():
			return true
		await wait(0.1)
		t -= 0.1
	return false

func _init() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	var keep: Dictionary = game.cfg.duplicate()
	game.args["auto_none"] = "1"
	change_scene_to_file("res://scenes/menu.tscn")
	await wait(1.0)
	ok("menu: WEAPONS", press("WEAPONS") and root.find_children("*", "Control", true, false).any(func(c: Control) -> bool: return c.get("purse") == null and c.has_method("_favourite")))
	await wait(0.3)
	ok("weapons: favourite", press("MAKE IT") or press("THIS IS"))
	ok("weapons: back", press("BACK"))
	await wait(0.2)
	for t in ["CONTROLS", "BACK", "SETTINGS", "BACK", "CREDITS", "BACK"]:
		ok("menu: " + t, press(t))
		await wait(0.1)
	for i in 5:
		ok("arena %d" % i, press(["SUNSTONE", "NEON", "FROSTLINE", "BLACKGATE", "RUST"][i]))
		await wait(0.3)
	for i in 4:
		ok("mode %d" % i, press(["GUN GAME", "SURVIVAL", "PARTY", "DUEL"][i]) and game.cfg.mode == [1, 2, 3, 0][i])
	ok("maker's name on the main screen", root.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "TANGO" and l.is_visible_in_tree()))
	press("SETTINGS")
	for i in 3:
		press(["Low", "Normal", "High"][i])
		ok("graphics %d" % (i + 1), game.level() == i + 1)
	press("BACK")
	ok("difficulty", press("HARD") and game.cfg.diff == 2)
	ok("fight", press("FIGHT"))
	ok("shop opens", await until(func() -> bool: return current_scene != null and current_scene.get("shop") != null))
	current_scene._open_pause()
	await wait(0.2)
	var left: float = current_scene.shop.left
	await wait(0.3)
	ok("pause stops the shop clock", is_equal_approx(left, current_scene.shop.left))
	ok("back to the shop", press("RESUME") and current_scene.shop != null)
	await wait(0.2)
	ok("ready", press("READY"))
	ok("match goes live", await until(func() -> bool: return current_scene != null and current_scene.get("live") == true))
	var m: Node = current_scene
	m._open_pause()
	await wait(0.2)
	var t0: float = m.time_left
	await wait(0.5)
	ok("pause stops the clock", paused and is_equal_approx(t0, m.time_left))
	ok("pause: settings", press("SETTINGS"))
	await wait(0.1)
	ok("pause: back", press("BACK"))
	await wait(0.1)
	ok("resume", press("RESUME") and not paused)
	await wait(0.3)
	ok("clock runs again", m.time_left < t0)
	m._open_pause()
	ok("quit to menu", press("QUIT TO MENU"))
	ok("menu is back", await until(func() -> bool: return current_scene != null and current_scene.name == "Menu" and not paused))
	for k in keep:
		game.cfg[k] = keep[k]
	game.save_cfg()
	print("FLOW TEST fails=", fails)
	quit(fails)
