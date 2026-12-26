extends SceneTree
## Drives the real player through the real input actions: godot --headless --path . -s tools/input_test.gd
## Faster in three copies at once: add -- --part=1 (shop, rounds; also with --speed=3), --part=2 (every weapon), --part=3 (moving, aiming, damage)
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
	var start: int = rules.START
	ok("shop opens with a lot of money", start >= 10000 and purse.money == start and p.shopping and not m.hud.visible, purse.money)
	ok("only the free weapons at first", p.allowed == [8, 10] and p.weapon().id == "m1911", p.allowed)
	var at := p.global_position
	await key(KEY_3)
	ok("number key buys", 2 in purse.guns and purse.money == start - 1200, purse.money)
	m.shop._act.pressed.emit()
	ok("selling an unused gun gives everything back", 2 not in purse.guns and purse.money == start, purse.money)
	purse.money = 2999
	await key(KEY_8)
	ok("too expensive", 7 not in purse.guns and purse.money == 2999, purse.money)
	purse.money = start
	await key(KEY_4)
	start -= 600
	# everything else is bought and sold the same way
	for g: Dictionary in rules.GEAR:
		var had := [p.shield, p.items.duplicate()]
		ok("buys " + g.name, purse.buy_gear(p, g) and purse.money == start - int(g.price), purse.money)
		ok("sells it again", purse.sell_gear(p, g) and purse.money == start and p.shield == had[0] and p.items == had[1], [purse.money, p.items])
	ok("what everybody gets for free is not for sale", not purse.sell_gear(p, rules.GEAR[2]) and not purse.sell_gear(p, rules.GEAR[3]))
	var light: Dictionary = rules.GEAR[1]
	ok("the same shield is not sold twice", purse.buy_gear(p, light) and not purse.buy_gear(p, light) and p.shield == 50.0)
	ok("the heavy one only costs what is missing", purse.gear_cost(p, rules.GEAR[0]) == 250)
	ok("few grenades, two walls", p.items == {medkit = 1, barrier = 2, grenade = 1, stun = 0}, p.items)
	ok("the katana is for sale", not 11 in purse.guns and load("res://scripts/weapons.gd").LIST[11].price > 0)
	await tap("fwd", 10)
	ok("nobody walks while buying", p.global_position.distance_to(at) < 0.2)
	await key(KEY_B)
	ok("B puts the shop away", m.shop == null and not p.shopping and m.hud.visible and m.buying)
	ok("the new gun is in your hands", p.weapon().id == "mac10", p.weapon().id)
	await key(KEY_B)
	ok("B brings it back", m.shop != null and p.shopping)
	await key(KEY_B)
	ok("the bot went shopping too", m.bot.allowed.size() == 3 and m.purses[m.bot].money < rules.START, m.bot.allowed)
	await key(KEY_SPACE)
	await ticks(3)
	ok("ready: the fight starts at once", not m.buying)

func _init() -> void:
	await process_frame
	rules = load("res://scripts/purse.gd")
	var game: Node = root.get_node("Game")
	Engine.physics_ticks_per_second = 60 * int(game.args.get("speed", "1"))      # quicker, but step by step the same
	game.args["shot"] = "."   # never writes the user's settings
	game.cfg.assist = true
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
	var part := int(game.args.get("part", "0"))
	if part in [0, 3]:
		await _moving(m, p, b)
		await _aiming(m, p, b, game)
		await _hits(m, p, b)
		await _blades(m, p, b)
		await _items(m, p, b)
	if part in [0, 2]:
		await _emotes(p, game)
		await _arms(p)
		await _weapons(m, p)
	if part in [0, 1]: await _rounds(m, p, b, game)
	print("INPUT TEST part=", part, " fails=", fails)
	quit(fails)

func _speed(p: Node) -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

func _moving(m: Node, p: Node, _b: Node) -> void:
	var a: Vector3 = p.global_position
	var home: Transform3D = p.global_transform
	await tap("fwd", 40)
	ok("move", p.global_position.distance_to(a) > 1.5, p.global_position.distance_to(a))
	# the lighter the weapon, the faster the legs
	for i in 12:
		if i not in m.purses[p].guns: m.purses[p].guns.append(i)
	var sp := {}
	for i in [10, 11, 8, 2, 0, 7]:
		p.global_transform = home
		p.select(i)
		await ticks(4)
		Input.action_press("fwd")
		await ticks(28)
		sp[p.weapon().id] = snappedf(_speed(p), 0.01)
		Input.action_release("fwd")
		await ticks(6)
	ok("knife > katana > pistol > MP5 > AK > RPG", sp.knife > sp.katana and sp.katana > sp.m1911 and sp.m1911 > sp.mp5 and sp.mp5 > sp.ak47 and sp.ak47 > sp.rpg7, sp)
	p.global_transform = home
	Input.action_press("fwd")
	await ticks(30)
	ok("running makes noise", p.noise() > 0.9, p.noise())
	Input.action_press("walk")
	await ticks(70)
	ok("silent walk is slow and makes none", p.noise() == 0.0 and _speed(p) > 2.0 and _speed(p) < 3.2, [p.noise(), _speed(p)])
	Input.action_release("walk")
	p.global_transform = home
	await ticks(30)
	Input.action_press("crouch")
	await ticks(8)
	ok("slide", p.slide_t > 0.0)
	for k in ["crouch", "fwd"]: Input.action_release(k)
	await ticks(60)
	var y: float = p.global_position.y
	await tap("jump", 8)
	ok("jump", p.global_position.y > y + 0.3, p.global_position.y - y)
	await ticks(60)
	# a chest-high box: jump at it and you stand on it
	var box := StaticBody3D.new()
	box.collision_layer = 1
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(3, 1.5, 3)
	box.add_child(c)
	m.add_child(box)
	p.global_transform = home
	box.global_position = home.origin + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.75, -3.0)
	await ticks(5)
	Input.action_press("fwd")
	await ticks(16)
	await tap("jump", 3)
	await ticks(45)
	Input.action_release("fwd")
	ok("climbs a chest-high box", p.global_position.y > home.origin.y + 1.3, p.global_position.y - home.origin.y)
	box.queue_free()
	p.global_transform = home
	await ticks(20)
	await key(KEY_M)
	ok("M opens the big map", m.hud.map.big and m.hud.map.size.x > 400.0)
	await key(KEY_M)
	await tap("dance", 2)
	ok("dance starts", p.dancing >= 0 and p.body.visible and p.body.emote != "", p.body.emote)
	await tap("w3", 2)
	ok("number key changes the move", p.dancing == 2)
	await ticks(60)
	await tap("fwd", 10)
	ok("walking stops the dance", p.dancing < 0)

func _aiming(_m: Node, p: Node, b: Node, game: Node) -> void:
	p.select(0)
	await ticks(40)
	game.cfg.aim_toggle = true
	await tap("ads", 2)
	await ticks(10)
	ok("one click aims and stays", p.ads)
	await tap("ads", 2)
	ok("the next click lets go", not p.ads)
	game.cfg.aim_toggle = false
	Input.action_press("ads")
	await ticks(5)
	var held: bool = p.ads
	Input.action_release("ads")
	await ticks(3)
	ok("or aim while holding", held and not p.ads)
	game.cfg.aim_toggle = true
	# a slight help: a bullet that passes a few centimetres beside the body still hits it, nothing more
	b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0.45, 0.05, -5)
	await ticks(3)
	var yaw: float = p.yaw
	var pitch: float = p.pitch
	await ticks(30)
	ok("the view never turns by itself", p.yaw == yaw and p.pitch == pitch)
	var turn := Basis(Vector3.UP, p.yaw)
	b.global_position = p.global_position + turn * Vector3(0, 0.0, -9)
	b.velocity = Vector3.ZERO
	await ticks(2)
	var side := func(cm: float, up: float) -> bool:      # does a shot this far beside the body get help?
		var d: Vector3 = (b.global_position + turn * Vector3(0.29 + cm * 0.01, up, 0) - p.eye()).normalized()
		return p.bend(p.eye(), d) != Vector3.ZERO
	ok("aim assist: 6 cm beside the body still hits", side.call(6.0, 1.0))
	ok("aim assist: 30 cm beside is a miss", not side.call(30.0, 1.0))
	ok("aim assist: no help above the head", not side.call(-29.0, 2.0))
	game.cfg.assist = false
	ok("aim assist can be switched off", not side.call(6.0, 1.0))
	game.cfg.assist = true
	# the wheel: quick notches run through the weapons without starting the raise again
	p.select(0)
	await ticks(60)
	p._cycle(1)
	await ticks(8)
	var left: float = p.equip_t
	p._cycle(1)
	var s: Array = p.slots()
	ok("wheel goes on, no new start", p.cur == s[posmod(s.find(0) + 2, s.size())] and p.equip_t <= maxf(left, 0.15), [left, p.equip_t])
	await ticks(30)
	# own controls
	var was: int = game.bound("jump")
	var other: int = game.bound("reload")
	game.rebind("jump", other, false)
	ok("a taken key trades places", game.bound("jump") == other and game.bound("reload") == was)
	await ticks(30)
	var y: float = p.global_position.y
	var e := InputEventKey.new()
	e.physical_keycode = other
	e.pressed = true
	Input.parse_input_event(e)
	await ticks(8)
	ok("the new key works", p.global_position.y > y + 0.3, p.global_position.y - y)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	game.reset_controls()
	ok("controls can be reset", game.bound("jump") == was)
	await ticks(60)

## The wheel of emotes: hold the button, push the mouse towards one, let go.
func _emotes(p: Node, game: Node) -> void:
	game.args["ghost"] = "1"      # nobody moves a real mouse here
	var sound: Node = root.get_node("Sfx")
	var push := func(x: float, y: float) -> void:
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(x, y)
		Input.parse_input_event(e)
		await ticks(3)
	p.select(0)
	await ticks(40)
	var yaw: float = p.yaw
	var full: int = p.ammo[p.cur].mag
	Input.action_press("dance")
	await ticks(18)
	ok("holding the button opens the wheel", p.wheel and p.dancing < 0 and p.pick < 0)
	await push.call(-60.0, -85.0)
	ok("the mouse picks an emote and the view stays", p.pick == p.body.MEW and p.yaw == yaw, p.pick)
	Input.action_release("dance")
	await ticks(4)
	ok("letting go starts it: mewing", not p.wheel and p.dancing == p.body.MEW)
	await ticks(20)
	ok("mewing has a beat of its own", sound._track == "mewing!" and sound._dance.stream != sound.lib["dance"], sound._track)
	Input.action_press("dance")
	await ticks(18)
	await push.call(90.0, 30.0)
	var other: int = p.pick
	await tap("ads", 3)
	Input.action_release("dance")
	await ticks(4)
	ok("right click closes the wheel, nothing changes", not p.wheel and other >= 0 and other != p.body.MEW and p.dancing == p.body.MEW, [other, p.dancing])
	await tap("dance", 2)
	ok("a short press stops", p.dancing < 0)
	await tap("dance", 2)
	ok("another one brings the last emote back", p.dancing == p.body.MEW)
	Input.action_press("dance")
	await ticks(18)
	await push.call(0.0, -95.0)
	await tap("fire", 3)
	ok("a click takes the emote and fires no shot", p.dancing == 0 and p.ammo[p.cur].mag == full, [p.dancing, p.ammo[p.cur].mag])
	Input.action_release("dance")
	await ticks(30)
	await tap("fwd", 10)
	ok("walking stops it", p.dancing < 0)
	game.args.erase("ghost")

## What you see of your own arms: no broken wrists and no open sleeves in the picture.
func _arms(p: Node) -> void:
	var worst := 0.0
	var near := 9.0
	var which := ""
	for i in 12:
		p.select(i)
		for n in 75:
			if n == 40 and p.weapon().kind == "melee": p.try_fire(true, false)
			await physics_frame
			if n < 30: continue
			for d: String in ["L", "R"]:
				var a: float = rad_to_deg(p.arm_rig.bent[d])
				if a > worst:
					worst = a
					which = p.weapon().name
				near = minf(near, (p.arm_rig.shoulder(d) - p.arm_rig.eye.origin).dot(p.arm_rig.eye.basis * Vector3(0, -cos(p.arm_rig.low), sin(p.arm_rig.low))))
	ok("no wrist bends more than a real one", worst < 85.0, [roundi(worst), which])
	ok("shoulders stay out of the picture", near > 0.08, near)

## One bullet into the body or the head of a standing enemy without a shield; returns the damage.
func _shoot(p: Node, b: Node, i: int, head: bool, shield := 0.0) -> float:
	p.select(i)
	b.revive() if b.has_method("revive") and b.dead else null
	b.hp = 100.0
	b.shield = shield
	b.velocity = Vector3.ZERO
	p.ads = false
	await ticks(40)
	p.ammo[i].mag = maxi(1, p.ammo[i].mag)
	p.fire_cd = 0.0
	p.bloom = 0.0
	b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.02, -3.2)
	await ticks(2)
	var at: Vector3 = b.head_pos() if head else b.global_position + Vector3.UP * 1.05
	var d: Vector3 = at - p.eye()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = asin(d.normalized().y)
	Input.action_press("fire")
	await ticks(1)
	Input.action_release("fire")
	await ticks(2)
	return 100.0 + shield - b.hp - b.shield

func _hits(_m: Node, p: Node, b: Node) -> void:
	p.pitch = 0.0
	for i in [0, 1, 2]:
		var body := await _shoot(p, b, i, false)
		var head := await _shoot(p, b, i, true)
		ok("%s: 20 body, 35 head" % load("res://scripts/weapons.gd").LIST[i].name, absf(body - 20.0) < 1.0 and absf(head - 35.0) < 1.5, [body, head])
	# one shot: these end the fight even through a full shield
	for i in [9, 5]:
		b.max_hp = 100.0
		var got := await _shoot(p, b, i, true, 100.0)
		ok("%s: one shot to the head kills" % load("res://scripts/weapons.gd").LIST[i].name, b.dead, got)
		await _again(_m, b)

## The round starts over after a kill.
func _again(m: Node, b: Node) -> void:
	while not m.shop and b.dead: await process_frame
	if m.shop: await key(KEY_B)
	await key(KEY_SPACE)
	while b.dead or not m.live: await physics_frame
	m.brain.set_physics_process(false)
	b.wish = Vector3.ZERO
	for i in 12:
		if i not in m.purses[m.player].guns: m.purses[m.player].guns.append(i)
	await ticks(5)

func _blades(m: Node, p: Node, b: Node) -> void:
	p.pitch = -0.05
	for i in [11, 10]:
		p.select(i)
		await ticks(40)
		b.hp = 100.0
		b.shield = 0.0
		b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.02, -1.6)
		b.yaw = p.yaw + PI
		await tap("fire", 2)
		await ticks(14)
		ok("%s: left click, quick cut" % p.weapon().name, absf(100.0 - b.hp - float(p.weapon().dmg)) < 1.0, 100.0 - b.hp)
		await ticks(50)
		b.hp = 100.0
		b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.02, -1.6)
		await tap("ads", 2)
		await ticks(8)
		var early: float = b.hp
		await ticks(32)
		if i == 11: ok("KATANA: right click, slow and fatal", early == 100.0 and b.dead, [early, b.hp])
		else: ok("KNIFE: right click, slow and heavy", early == 100.0 and absf(100.0 - b.hp - float(p.weapon().hdmg)) < 1.0, [early, b.hp])
		if b.dead: await _again(m, b)

func _items(_m: Node, p: Node, b: Node) -> void:
	b.global_position = p.global_position + Vector3(0, 0, 14)
	p.items = {medkit = 1, barrier = 2, grenade = 2, stun = 1}
	p.hp = 20.0
	await tap("medkit", 2)
	await ticks(150)
	ok("medkit +65", p.hp >= 84.0 and p.items.medkit == 0, p.hp)
	await tap("barrier", 2)
	p.yaw += PI * 0.5
	await ticks(2)
	await tap("barrier", 2)
	ok("two walls placed", get_nodes_in_group("barrier").size() == 2 and p.items.barrier == 0)
	await tap("grenade", 2)
	ok("grenade thrown", p.items.grenade == 1)
	await ticks(210)
	# the paralyzer: 6 seconds without moving or shooting
	for w in get_nodes_in_group("barrier"): w.queue_free()
	p.stun_t = 0.0
	await tap("stun", 2)
	var g: Node = get_nodes_in_group("frag")[0]
	ok("paralyzer thrown", p.items.stun == 0 and g.kind == "stun")
	b.hp = 100.0
	b.stun_safe = 0.0
	g.global_position = b.global_position + Vector3(0.8, 0.4, 0)
	g.linear_velocity = Vector3.ZERO
	while is_instance_valid(g): await physics_frame
	await ticks(2)
	ok("it catches the bot for 6 seconds, without damage", b.stun_t > 5.8 and b.hp == 100.0, [b.stun_t, b.hp])
	var at: Vector3 = b.global_position
	b.wish = Vector3.FORWARD
	await ticks(60)
	ok("a paralyzed fighter cannot walk or shoot", b.global_position.distance_to(at) < 0.3 and not b.try_fire(true), b.global_position.distance_to(at))
	await ticks(310)
	ok("and is free again afterwards", b.stun_t <= 0.0 and b.global_position.distance_to(at) > 0.3, b.global_position.distance_to(at))
	b.wish = Vector3.ZERO

func _weapons(m: Node, p: Node) -> void:
	p.select(0)
	ok("a gun you did not buy stays out of reach", p.cur != 0)
	for i in 12:
		if i not in m.purses[p].guns: m.purses[p].guns.append(i)
	for k in 12:
		var i: int = p.slots()[k]
		if k < 10: await tap("w%d" % (k + 1), 2)
		else: p.select(i)
		await ticks(28)
		var mag: int = p.ammo[i].mag
		await tap("fire", 3)
		var w: Dictionary = p.weapon()
		ok("weapon %s" % w.name, p.cur == i and (w.kind == "melee" or p.ammo[i].mag < mag))
		if w.id == "ak47":
			await tap("reload", 2)
			ok("reload starts", p.reload_t > 0.0)
			await ticks(60)
			var rest: float = p.reload_t
			p.select(8)
			await ticks(30)
			p.select(0)
			await ticks(30)
			ok("a reload goes on where it stopped", p.reload_t > 0.0 and p.reload_t < rest, [rest, p.reload_t])
			await ticks(90)
			ok("reload fills", p.ammo[i].mag == w.mag, p.ammo[i])
		if w.id in ["mp5", "m1911", "shotgun", "rpg7"]:      # empty: reloads by itself
			var res: int = p.ammo[i].res
			p.ammo[i].mag = 0
			await ticks(20)
			ok("%s reloads by itself" % w.name, p.reload_t > 0.0)
			while p.reload_t > 0.0: await physics_frame
			ok("%s: %s" % [w.name, "never runs out" if w.has("endless") else "takes from the reserve"], p.ammo[i].mag == w.mag and (p.ammo[i].res == res) == w.has("endless"), p.ammo[i])
		await ticks(26)

func _rounds(m: Node, p: Node, b: Node, game: Node) -> void:
	p.shield = 0.0
	b.shield = 0.0
	b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.05, -4)
	await ticks(5)
	p.select(3)
	p.hp = 100.0
	await ticks(40)
	ok("low spread", p.spread_deg() < 1.6, p.spread_deg())
	Input.action_press("fire")
	for i in 300:
		p.pitch = -0.08
		b.global_position = p.global_position + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.05, -4)
		await physics_frame
		if b.dead: break
	Input.action_release("fire")
	ok("damage and kill", b.dead)
	await ticks(5)
	ok("round scored", m.score[0] == 1 and m.history.size() == 1, m.score)
	var purse: RefCounted = m.purses[p]
	ok("kill and round are paid", purse.money == rules.START - 850 + rules.KILL + rules.WIN, purse.money)
	while not m.shop: await process_frame
	ok("the winner keeps the guns", purse.guns.size() == 3, purse.guns)
	ok("the loser gets money but not the guns", m.purses[b].lost == 1 and m.purses[b].guns.size() >= 2, m.purses[b].money)
	await key(KEY_B)
	await key(KEY_SPACE)
	while m.round_i < 2 or not m.live:
		await physics_frame
	ok("round 2 resets both", not b.dead and b.hp == 100.0 and p.hp == 100.0 and p.items == {medkit = 1, barrier = 2, grenade = 1, stun = 0}, p.items)
	ok("rounds per match", game.ROUNDS == 12)
	m.brain.set_physics_process(false)
	var before: int = purse.money
	p.take(999.0, b, "TEST", false, p.eye())
	while not m.shop: await process_frame
	ok("dying costs the guns, losing still pays", p.allowed == [8, 10] and purse.money == before + rules.LOSS[0], [p.allowed, purse.money - before])
