extends SceneTree
## Plays through the special rules of each mode: godot --headless --path . -s tools/modes_test.gd
## Faster in four copies at once: add -- --speed=3 --part=1, --part=2 (party, first half), --part=3 (party, second half), --part=4 (4 vs 4)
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
			m.shop._ready_b.pressed.emit()
		await process_frame

func end(m: Node) -> void:
	root.get_node("Fx").clear()
	m.queue_free()
	await ticks(3)

func _init() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.args["shot_none"] = "1"
	Engine.physics_ticks_per_second = 60 * int(game.args.get("speed", "1"))      # quicker, but step by step the same
	var keep: Dictionary = game.cfg.duplicate()
	Engine.time_scale = 1.0
	var part := int(game.args.get("part", "0"))
	if part < 2: await _fights()
	if part not in [1, 4]: await _party(part)
	if part in [0, 4]: await _four()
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
	for i in 3: await process_frame      # the fourth shop opened just now, and _shut_shops counts once a frame
	ok("survival: shop before every wave", shops == 4 and m.purses[p].money > 2500 + 13 * 150, [shops, m.purses[p].money])
	ok("survival: scores kills", m.kills == 3 + 4 + 6 and m.points > 1500, m.kills)
	p.take(99999.0, m.bots[0], "TEST", false, p.eye())
	while not m.over: await physics_frame
	ok("survival: ends when you fall", true)
	await end(m)

## 4 vs 4 with everybody's brain switched off: only the rules act.
func _four() -> void:
	var game: Node = root.get_node("Game")
	var net: Node = root.get_node("Net")
	var cast: Dictionary = load("res://scripts/fighter.gd").cast()
	game.args["patience"] = "1"
	game.cfg.mode = 4
	game.cfg.skin = "triplet"
	net.start_solo()
	while net.game == null: await process_frame
	var m: Node = net.game
	_shut_shops(m)
	var still := func() -> void:
		while not m.live: await physics_frame
		for b in m.bots:
			b.brain.set_physics_process(false)
			b.wish = Vector3.ZERO
		await ticks(2)
	await still.call()
	var p: Node = m.player
	var mine: Array = m.squad(p.team)
	var other: Array = m.squad(1 - p.team)
	ok("4 vs 4: your fighter decides your team", p.team == 1 and mine.size() == 4 and other.size() == 4, [p.team, mine.size(), other.size()])
	var looks := {}
	for a in m.act.values():
		looks[a.get_meta("look")] = true
		if cast[a.get_meta("look")][0] != a.team: ok("4 vs 4: right side", false, a.display)
	ok("4 vs 4: eight different fighters with their own names", looks.size() == 8 and other[0].display == cast[other[0].get_meta("look")][1], looks.keys())
	ok("4 vs 4: everybody has money and a gun", m.purses.size() == 8 and m.bots.all(func(b: Node) -> bool: return b.allowed.size() >= 3))
	# friends: no damage, and bullets pass through them
	var pal: Node = mine[1]
	p._land(pal, 50.0, false, pal.eye())
	ok("4 vs 4: friends cannot hurt each other", pal.hp == 100.0, pal.hp)
	for a in m.act.values(): a.set_physics_process(false)
	p.global_position = Vector3(0, 40, 0)
	pal.global_position = Vector3(0, 40, -3)
	other[0].global_position = Vector3(0, 40, -6)
	for a in [p, pal, other[0]]: a._place_hitboxes()
	await ticks(2)
	var h: Dictionary = p.ray(p.eye(), p.eye() + Vector3(0, -0.4, -6.0).normalized() * 20.0)
	ok("4 vs 4: you can shoot past your friends", h and h.collider.get_meta("actor") == other[0], h.collider.get_meta("actor").display if h and h.collider.has_meta("actor") else "nobody")
	for a in m.act.values(): a.set_physics_process(true)
	# the round lasts until one side is gone
	for i in 3: other[i].take(999.0, p, "TEST", false, p.eye())
	await ticks(3)
	ok("4 vs 4: three down, the round goes on", m.live and p.stats.kills == 3 and other[0].stats.deaths == 1, p.stats.kills)
	other[3].take(999.0, p, "TEST", false, p.eye())
	await ticks(3)
	ok("4 vs 4: the last one decides it", not m.live and m.scores == {0: 0, 1: 1} and m.score == [1, 0], m.scores)
	# you go down first and the others play on
	await still.call()
	ok("4 vs 4: everybody is back", m.round_i == 2 and m.act.values().all(func(a: Node) -> bool: return not a.dead))
	p.take(999.0, other[0], "TEST", false, p.eye())
	await ticks(200)
	ok("4 vs 4: out, but watching a friend", m.live and p.dead and p.watching != null and p.watching.team == p.team, p.watching)
	for a in mine:
		if not a.dead: a.take(999.0, other[0], "TEST", false, a.eye())
	await ticks(3)
	ok("4 vs 4: the other side can win too", not m.live and m.scores == {0: 1, 1: 1}, m.scores)
	# first to seven
	m.scores[1] = 6
	await still.call()
	for a in other: a.take(999.0, p, "TEST", false, p.eye())
	while not m.over: await physics_frame
	await ticks(5)
	ok("4 vs 4: seven rounds win the match", m.scores[1] == 7 and m.round_i == 3, [m.scores, m.round_i])
	ok("4 vs 4: the whole team dances", mine.all(func(a: Node) -> bool: return a.dancing >= 0 and a.body.visible) and other.all(func(a: Node) -> bool: return a.dancing == 6))
	net.leave()
	await ticks(60)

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
