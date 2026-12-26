extends SceneTree
## Drives the real player through the real input actions: godot --headless --path . -s tools/input_test.gd
var fails := 0
var rules: GDScript           # the shop's prices; loaded late, because it needs the running game

func ok(name: String, cond: bool, info: Variant = "") -> void:
	if not cond:
		fails += 1
	print("PASS " if cond else "FAIL ", name, "  ", info)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func tap(a: String, n := 3) -> void:
	Input.action_press(a)
	await ticks(n)
	Input.action_release(a)
	await ticks(2)

func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await process_frame

## Buying time before the first round.
func _shop(m: Node) -> void:
	var p: CharacterBody3D = m.player
	var purse: RefCounted = m.purses[p]
	while not m.shop: await process_frame
	await ticks(3)
	ok("shop opens with money", purse.money == rules.START and p.shopping and not m.hud.visible, purse.money)
	ok("only the free weapons at first", p.allowed == [8, 9] and p.weapon().id == "m1911", p.allowed)
	var at := p.global_position
	await key(KEY_3)
	ok("number key buys", 2 in purse.guns and purse.money == rules.START - 1500, purse.money)
	await key(KEY_3)
	ok("pressing it again gives it back", 2 not in purse.guns and purse.money == rules.START, purse.money)
	await key(KEY_8)
	ok("too expensive", 7 not in purse.guns and purse.money == rules.START, purse.money)
	await key(KEY_4)
	var potion: Dictionary = rules.GEAR[1]
	ok("buys a potion", purse.buy_gear(p, potion) and p.items.drink == 3 and purse.money == rules.START - 1200, purse.money)
	ok("three potions are the most", not purse.buy_gear(p, potion))
	await tap("fwd", 10)
	ok("nobody walks while buying", p.global_position.distance_to(at) < 0.2)
	await key(KEY_B)
	ok("B closes the shop", m.shop == null and not p.shopping and m.hud.visible)
	ok("the new gun is in your hands", p.weapon().id == "mac10", p.weapon().id)
	ok("the bot went shopping too", m.bot.allowed.size() == 3 and m.purses[m.bot].money < rules.START, m.bot.allowed)
	p.items.drink = 2

func _init() -> void:
	await process_frame
	rules = load("res://scripts/purse.gd")
	var game: Node = root.get_node("Game")
	game.args["shot"] = "."   # never writes the user's settings
	game.args.erase("shot_go")
	game.cfg.mode = 0
	var m: Node = load("res://scenes/match.tscn").instantiate()
	game.args.erase("shot")
	root.add_child(m)
	await _shop(m)
	while not m.live:
		await physics_frame
	var p: CharacterBody3D = m.player
	var b: CharacterBody3D = m.bot
	m.brain.set_physics_process(false)
	b.wish = Vector3.ZERO
	var a := p.global_position
	await tap("fwd", 40)
	ok("move", p.global_position.distance_to(a) > 1.5, p.global_position.distance_to(a))
	Input.action_press("sprint")
	Input.action_press("fwd")
	await ticks(30)
	var sp: float = Vector2(p.velocity.x, p.velocity.z).length()
	ok("sprint faster than walk", sp > 6.0, sp)
	Input.action_press("crouch")
	await ticks(8)
	ok("slide", p.slide_t > 0.0)
	for k in ["crouch", "sprint", "fwd"]: Input.action_release(k)
	await ticks(60)
	var y := p.global_position.y
	await tap("jump", 8)
	ok("jump", p.global_position.y > y + 0.3, p.global_position.y - y)
	await ticks(60)
	p.select(0)
	ok("a gun you did not buy stays out of reach", p.cur != 0)
	await key(KEY_M)
	ok("M opens the big map", m.hud.map.big and m.hud.map.size.x > 400.0)
	await key(KEY_M)
	for i in 10:
		if i not in m.purses[p].guns: m.purses[p].guns.append(i)
	for i in 10:
		await tap("w%d" % (i + 1), 2)
		await ticks(30)
		var mag: int = p.ammo[i].mag
		await tap("fire", 3)
		var w: Dictionary = p.weapon()
		ok("weapon %s" % w.name, p.cur == i and (w.kind == "melee" or p.ammo[i].mag < mag))
		if w.id == "ak47":
			await tap("reload", 2)
			ok("reload starts", p.reload_t > 0.0)
			await ticks(140)
			ok("reload fills", p.ammo[i].mag == w.mag, p.ammo[i])
		await ticks(40)
	await ticks(40)
	await tap("dance", 2)
	ok("dance starts", p.dancing >= 0 and p.body.visible and p.body.emote != "", p.body.emote)
	await tap("w3", 2)
	ok("number key changes the move", p.dancing == 2)
	await ticks(60)
	await tap("fwd", 10)
	ok("walking stops the dance", p.dancing < 0)
	await ticks(30)
	p.shield = 10.0
	await tap("drink", 2)
	await ticks(110)
	ok("shield potion +50", p.shield >= 59.0 and p.items.drink == 1, p.shield)
	p.hp = 20.0
	await tap("medkit", 2)
	await ticks(150)
	ok("medkit +65", p.hp >= 84.0 and p.items.medkit == 0, p.hp)
	await tap("barrier", 2)
	ok("shield wall placed", get_nodes_in_group("barrier").size() == 1)
	await tap("grenade", 2)
	ok("grenade thrown", p.items.grenade == 1)
	await ticks(150)
	await ticks(60)   # land after the grenade blast
	# aim assist: a near miss bends onto the body, a clear miss does not
	for x in get_nodes_in_group("barrier"): x.queue_free()
	p.select(0)
	b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.05, -4)
	await ticks(3)
	p.pitch = -0.1
	var y0: float = p.yaw
	p.yaw = y0 + 0.09
	game.cfg.assist = 1
	var near: float = p.shot_dir(p.weapon()).angle_to(p.aim())
	game.cfg.assist = 0
	var off: float = p.shot_dir(p.weapon()).angle_to(p.aim())
	game.cfg.assist = 1
	p.yaw = y0 + 0.4
	var far: float = p.shot_dir(p.weapon()).angle_to(p.aim())
	p.yaw = y0
	ok("aim assist", near > 0.002 and off < 0.0001 and far < 0.0001, [near, off, far])
	ok("low spread", p.spread_deg() < 1.0, p.spread_deg())
	# line the bot up and shoot it
	for x in get_nodes_in_group("barrier"): x.queue_free()
	b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.05, -4)
	p.pitch = -0.05
	await ticks(5)
	p.select(0)
	p.hp = 100.0
	await ticks(40)
	var hp0: float = b.hp + b.shield
	Input.action_press("fire")
	for i in 240:
		p.pitch = -0.08
		await physics_frame
		if b.dead: break
	Input.action_release("fire")
	ok("damage and kill", b.dead, "from %s" % hp0)
	await ticks(5)
	ok("round scored", m.score[0] == 1 and m.history.size() == 1, m.score)
	var purse: RefCounted = m.purses[p]
	ok("kill and round are paid", purse.money == rules.START - 1200 + rules.KILL + rules.WIN, purse.money)
	while not m.shop: await process_frame
	ok("the winner keeps the guns", purse.guns.size() == 10)
	ok("the loser gets money but not the guns", m.purses[b].lost == 1 and m.purses[b].guns.size() >= 2, m.purses[b].money)
	await key(KEY_B)
	while m.round_i < 2 or not m.live:
		await physics_frame
	ok("round 2 resets both", not b.dead and b.hp == 100.0 and p.shield == m.player.start_shield and p.items.drink == 2)
	ok("rounds per match", game.ROUNDS == 12)
	m.brain.set_physics_process(false)
	var before: int = purse.money
	p.take(999.0, b, "TEST", false, p.eye())
	while not m.shop: await process_frame
	ok("dying costs the guns, losing still pays", p.allowed == [8, 9] and purse.money == before + rules.LOSS[0], [p.allowed, purse.money - before])
	print("INPUT TEST fails=", fails)
	quit(fails)
