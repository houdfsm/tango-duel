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
	for i in 5:
		ok("mode %d" % i, press(["GUN GAME", "SURVIVAL", "PARTY", "4 VS 4", "DUEL"][i]) and game.cfg.mode == [1, 2, 3, 4, 0][i])
	# another fighter: he stands in the menu at once
	ok("menu: FIGHTERS", press("FIGHTERS") and not current_scene.main.visible)
	await wait(0.3)
	var list: Node = current_scene.ui.get_child(current_scene.ui.get_child_count() - 1)
	for id: String in ["tralalero", "clavicle"]:
		list._cards[id].pressed.emit()
		await wait(0.2)
		ok("fighter " + id, game.cfg.skin == id and current_scene._robot.look == id)
	ok("fighters: done", press("DONE"))
	await wait(0.2)
	ok("back in the menu", current_scene.main.visible and press("CONTROLS") and press("BACK"))
	await wait(0.1)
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
	await _four()
	for k in keep:
		game.cfg[k] = keep[k]
	game.save_cfg()
	print("FLOW TEST fails=", fails)
	quit(fails)

## 4 vs 4 alone: it uses the online match, but must feel like any other game against bots.
func _four() -> void:
	var net: Node = root.get_node("Net")
	await wait(0.6)
	press("4 VS 4")
	ok("4 vs 4: fight", press("FIGHT"))
	ok("4 vs 4: shop opens", await until(func() -> bool: return net.game != null and net.game.shop != null, 20.0))
	var m: Node = net.game
	var first := m.get_instance_id()
	ok("4 vs 4: four against four", m.squad(0).size() == 4 and m.squad(1).size() == 4 and m.player.team == 0 and m.player.get_meta("look") == "clavicle")
	ok("4 vs 4: ready", press("READY"))
	ok("4 vs 4: goes live", await until(func() -> bool: return m.live))
	m._open_pause()
	await wait(0.2)
	var t: float = m.time_left
	await wait(0.4)
	ok("4 vs 4: pause really stops it", paused and is_equal_approx(t, m.time_left))
	ok("4 vs 4: restart", press("RESTART MATCH"))
	ok("4 vs 4: a new match", await until(func() -> bool: return is_instance_valid(net.game) and net.game.get_instance_id() != first and net.game.shop != null and not paused, 20.0))
	net.game._open_pause()
	await wait(0.2)
	ok("4 vs 4: quit to menu", press("QUIT TO MENU"))
	ok("4 vs 4: menu without a room", await until(func() -> bool: return current_scene != null and current_scene.name == "Menu" and not paused and not net.on))
	await wait(0.3)
	ok("4 vs 4: nothing left open", get_nodes_in_group("popup").filter(func(c: Node) -> bool: return c.is_visible_in_tree()).is_empty())
