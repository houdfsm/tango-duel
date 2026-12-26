extends SceneTree
## Plays through the special rules of each mode: godot --headless --path . -s tools/modes_test.gd
## Faster in three copies at once: add -- --part=1, --part=2 (party, first half), --part=3 (party, second half)
var fails := 0
var shops := 0

func ok(name: String, cond: bool, info: Variant = "") -> void:
	if not cond:
		fails += 1
	print("PASS " if cond else "FAIL ", name, "  ", info)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func start(mode: int, extra := {}) -> Node:
	var game: Node = root.get_node("Game")
	game.cfg.mode = mode
	for k: String in extra: game.args[k] = extra[k]
	var m: Node = load("res://scenes/match.tscn").instantiate()
	root.add_child(m)
	_shut_shops(m)
	while not m.live:
		await physics_frame
	for b in m.bots:
		b.brain.set_physics_process(false)
		b.wish = Vector3.ZERO
	return m

## Nobody is there to press READY.
func _shut_shops(m: Node) -> void:
	while is_instance_valid(m) and not m.is_queued_for_deletion():
		if m.shop:
			shops += 1
			m.shop.close()
		await process_frame

func end(m: Node) -> void:
	root.get_node("Fx").clear()
	m.queue_free()
	await ticks(3)

func _init() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.args["shot_none"] = "1"
	var keep: Dictionary = game.cfg.duplicate()
	Engine.time_scale = 1.0
	var part := int(game.args.get("part", "0"))
	if part < 2: await _fights()
	if part != 1: await _party(part)
	for k in keep: game.cfg[k] = keep[k]
	game.save_cfg()
	print("MODES TEST fails=", fails)
	quit(fails)

func _fights() -> void:
	# --- gun game
	var m: Node = await start(1)
	var p: CharacterBody3D = m.player
	ok("gun game: first weapon", p.weapon().id == "mp5", p.weapon().id)
	p.select(11)
	ok("gun game: cannot pick another", p.weapon().id == "mp5")
	for i in 9:
		m.bot.take(999.0, p, "TEST", false, p.eye())
		await ticks(2)
		if i < 8:
			while m.bot.dead: await physics_frame
			m.bot.brain.set_physics_process(false)
	ok("gun game: nine kills reach the katana", p.weapon().id == "katana" and m.score[0] == 9, m.score)
	while m.bot.dead: await physics_frame
	p.take(999.0, null, "THE VOID", false, p.eye())
	await ticks(3)
	ok("gun game: falling off costs a weapon", m.score[0] == 8, m.score)
	while p.dead: await physics_frame
	for i in 2:
		m.bot.take(999.0, p, "TEST", false, p.eye())
		await ticks(3)
		while m.live and m.bot.dead: await physics_frame
	ok("gun game: tenth kill wins", m.score[0] == 10 and not m.live, m.score)
	while not m.over: await physics_frame
	ok("winner dances on the end screen", p.dancing >= 0 and p.body.visible and m.bot.dancing >= 0)
	await end(m)
	ok("gun game: no shop", shops == 0)
	# --- survival
	m = await start(2)
	p = m.player
	p.max_hp = 9999.0
	p.hp = 9999.0
	ok("survival: wave 1", m.wave == 1 and m.to_spawn.size() + m.alive() == 3, m.to_spawn)
	var guard := 0
	while m.wave < 4 and guard < 6000:
		guard += 1
		for b in m.bots:
			if not b.dead and not b.frozen: b.take(999.0, p, "TEST", false, p.eye())
		await physics_frame
	ok("survival: reaches wave 4", m.wave == 4, "kills %d points %d" % [m.kills, m.points])
	ok("survival: shop before every wave", shops == 4 and m.purses[p].money > 2500 + 13 * 150, [shops, m.purses[p].money])
	ok("survival: scores kills", m.kills == 3 + 4 + 6 and m.points > 1500, m.kills)
	p.take(99999.0, m.bots[0], "TEST", false, p.eye())
	while not m.over: await physics_frame
	ok("survival: ends when you fall", true)
	await end(m)

func _party(part: int) -> void:
	var half: int = Modes.RULES.size() / 2
	# --- party rules
	for i in Modes.RULES.size():
		if part == 2 and i >= half or part == 3 and i < half: continue
		var m: Node = await start(3, {rule = str(i)})
		var p: CharacterBody3D = m.player
		var r: Dictionary = Modes.RULES[i]
		await ticks(5)
		var good: bool = is_equal_approx(p.grav_k, r.get("grav", 1.0)) and is_equal_approx(m.bot.size, r.get("bot_size", 1.0)) and is_equal_approx(m.bot.big_head, r.get("head", 1.0)) and m.bot.hp <= r.get("bot_hp", 100.0)
		if r.has("only"): good = good and p.weapon().id == r.only[0]
		var h: float = m.bot.head_pos().y - m.bot.global_position.y
		good = good and h > 1.25 * m.bot.size and h < 2.1 * m.bot.size
		ok("party: " + r.name, good, "head at %.2f" % h)
		await end(m)
