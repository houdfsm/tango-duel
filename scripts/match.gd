extends Node3D
## One game, in any mode: rounds, respawns, waves, scoring and the end screen.

var ROUND_TIME := float(Game.args.get("rt", "150"))
var arena: Arena
var player: Player
var bot: Actor               # the (first) opponent
var brain: Brain
var bots: Array[Actor] = []
var mode := 0
var rule := {}
var bag: Array = []
var wave := 0
var kills := 0
var points := 0
var to_spawn: Array = []
var _spawn_t := 0.0
var _streak := 0
var _last_kill := -99.0
var _style_t := 0.0
var _potato_t := 0.0
var _pace := 1.0             # normal game speed for this round
var brain2: Brain          # only for --auto self-play tests
var hud: Hud
var ui: CanvasLayer
var score := [0, 0]
var history: Array = []
var round_i := 0
var time_left := 120.0
var live := false
var over := false
var show_stats := false
var gpu_ms := 0.0
var _pause: Control
var _dyn_t := 0.0
var _frames: PackedFloat32Array = []
var _shot_t := 0.0
var _shot_n := 0
var _run := 0.0
var _show_cam: Camera3D
var _show_at := Vector3.ZERO
var _show_yaw := 0.0
var purses := {}              # fighter -> their money and guns (wherever there is a shop)
var shop: Armory              # the open weapon screen
var shop_left := 0.0          # seconds it can still be opened
var buying := false           # before a round, while everybody chooses
var is_ready := false         # you are done choosing
var ready_note := ""          # online: how many are ready

func _ready() -> void:
	_world()
	mode = Game.cfg.mode
	player = Player.new()
	player.look = Game.cfg.skin
	add_child(player)
	player.set_meta("look", player.look)
	var pb := Fighter.new(player, player.look)
	pb.first_person = true
	add_child(pb)
	pb.set_ghost(true)
	for i in (4 if mode == Modes.SURVIVAL else 1):
		_add_bot(i)
	bot = bots[0]
	brain = bot.brain
	player.foe = bot
	for p: Pickup in arena.pickups:
		p.fighters = [player] + bots
	_open_purse(player)
	if mode == Modes.DUEL: _open_purse(bot)
	if Game.args.has("auto"):
		player.control = false
		brain2 = _brain(player, bot, Game.DIFFS[int(Game.args.get("diff2", Game.cfg.diff))])
	player.died.connect(_on_died)
	player.hurt.connect(_on_hit)
	_screen()
	await _warm_up()
	match mode:
		Modes.GUN_GAME: _play_gun_game()
		Modes.SURVIVAL: _play_survival()
		_: _play()

func _world() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	arena = Arena.new(Game.cfg.map)
	add_child(arena)
	Fx.setup(self)
	Sfx.music(true, -20.0)
	Sfx.ambience("amb_city" if Game.cfg.map == 2 else "amb_war", -13.0)

func _screen() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	hud.m = self
	hud.p = player
	ui.add_child(hud)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Game.settings_changed.connect(_on_settings)
	if not Game.args.has("auto"):
		Game.grab(true)

func _warm_up() -> void:
	Game.loading = true
	# Build every weapon now so the first switch never stutters.
	for i in Weapons.LIST.size():
		player._show(i)
		for b in bots: b.body.hold(i)
	player._show(player.cur)
	for b in bots: b.body.hold(b.cur)
	Engine.time_scale = float(Game.args.get("speed", "1"))
	# The navigation map syncs in the background; wait until paths resolve.
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
			continue
		arena.find_spots()
		if arena.spots.size() > 10:
			break
	for b: Variant in bots.map(func(q: Actor) -> Brain: return q.brain) + [brain2]:
		if b:
			b.map_rid = get_world_3d().navigation_map
			b.spots = arena.spots
	await _rehearse()
	Game.loading = false
	if Game.args.has("auto"):
		print("SPOTS ", arena.spots.size(), " MESHES ", arena.mesh_total, " POLYS ", arena.nav.navigation_mesh.get_polygon_count())

## Shows every effect once behind the loading screen, so the first shot or explosion never makes the game stutter.
func _rehearse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cm := get_viewport().get_camera_3d()
	if cm == null:
		return
	var at := cm.global_transform * Vector3(0, 0, -4.0)
	var cut := Motion.streak()
	Motion.trail(cut.mesh, Weapons.LIST[Weapons.KATANA], false, 1.0, float(Weapons.LIST[Weapons.KATANA].wait))
	var stun := Grenade.new()
	stun.kind = "stun"
	var props: Array[Node3D] = [Barrier.new(), Grenade.new(), stun, cut, Weapons.gear("gear_medkit"), Weapons.gear("gear_plate")]
	for n in props:
		n.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(n)
		n.global_position = at
	for id: String in ["spark", "dust", "blue", "muzzle", "fire", "smoke", "debris"]:
		Fx.burst(id, at)
	Fx.flash(at, Color.WHITE, 1.0, 5.0)
	Fx.zap(at, false)
	for i in 3:
		Fx.flare(at, Vector3.UP, 0.3)
		Fx.casing(["shell_rifle", "shell_pistol", "shell_shot"][i], at, Basis.IDENTITY, Vector3.ZERO)
	Fx.tracer(at, at + Vector3(0, 0, 3))
	Fx.mark(at, Vector3.UP, Fx._hole, 0.1)
	Fx.mark(at, Vector3.UP, Fx._scorch, 1.0)
	hud.rehearse(true)
	for i in 8:
		Fx.flare(at, Vector3.UP, 0.3)
		await get_tree().process_frame
	hud.rehearse(false)
	for n in props:
		n.queue_free()

# --- money and weapons ------------------------------------------------------------

func shops() -> bool:
	return mode in [Modes.DUEL, Modes.SURVIVAL, Modes.SQUAD] and not Game.args.has("allguns")

func _open_purse(a: Actor) -> void:
	if shops():
		var q := Purse.new()
		purses[a] = q
		if mode == Modes.SURVIVAL: q.money = 6000
		a.fired.connect(func(_w: Dictionary) -> void: q.fresh.erase(a.cur))      # a used gun sells for less

## The weapons a fighter may use now. Empty means all of them.
func _loadout(a: Actor) -> Array:
	if rule.has("only"):
		return Modes.ids(rule.only)
	return purses[a].guns if purses.has(a) else []

## Puts a weapon in somebody's hands without the switching animation.
func _hand(a: Actor, i: int) -> void:
	a.cur = i
	a.pause_reload()
	if a == player: player._show(i)
	a.body.hold(i)

func _pay(a: Actor, n: int) -> void:
	if purses.has(a):
		purses[a].earn(n)

func _bots_buy() -> void:
	for a: Actor in purses:
		if a.brain:
			purses[a].auto_buy(a)
			_hand(a, purses[a].best())
			a.brain.new_round()

## The shop opens and closes as often as you like while there is time: before the round and in its first seconds.
func can_shop() -> bool:
	return shop == null and shop_left > 0.0 and purses.has(player) and not player.dead and not over and _pause == null

func _open_shop() -> void:
	if not can_shop():
		return
	if buying and is_ready: _set_ready(false)
	shop = Armory.new(purses[player], player, shop_left, live)
	shop.note = ready_note
	player.shopping = true
	hud.visible = false
	var had: Array = purses[player].guns.duplicate()
	shop.done.connect(_shop_closed.bind(had))
	ui.add_child(shop)
	if not Game.args.has("auto"):
		Game.grab(false)

func _shop_closed(had: Array) -> void:
	var done := shop.is_ready
	shop = null
	hud.visible = not over
	player.shopping = false
	if not Game.args.has("auto") and _pause == null and not over:
		Game.grab(true)
	if player.dead or over:
		return
	# the newest gun goes straight into your hands
	var got: Array = purses[player].guns.filter(func(i: int) -> bool: return i not in had)
	var i: int = got[-1] if not got.is_empty() else (player.cur if player.can_use(player.cur) else purses[player].best())
	if live and i != player.cur: player.select(i)
	else: _hand(player, i)
	if live: purses[player].remember(player, true)
	if buying and done: _set_ready(true)

func _set_ready(on: bool) -> void:
	is_ready = on

func _start_buying(secs: float) -> void:
	buying = true
	is_ready = false
	shop_left = secs
	if Game.args.has("auto") and not Game.args.has("shop"):
		if purses.has(player) and not player.dead:
			purses[player].auto_buy(player)
			_hand(player, purses[player].best())
			if brain2: brain2.new_round()
		_set_ready(true)
	else:
		_open_shop()

func _stop_buying() -> void:
	buying = false
	if shop: shop.close()
	if purses.has(player): purses[player].remember(player)
	shop_left = Purse.LATE

## Counts down the shop: before the round, and again from the moment the fight begins.
func _shop_tick(delta: float) -> void:
	if shop_left <= 0.0 or not (buying or live):
		return
	shop_left = maxf(0.0, shop_left - delta)
	if shop:
		shop.left = shop_left
		if shop_left <= 0.0 or player.dead: shop.close()

## Somebody shoots at you while you are shopping: you can see again, and the shop is one key away.
func _on_hit(_a: float, _from: Vector3, _b: bool) -> void:
	if shop and live: shop.close()

## Buying time before a round, alone against bots. READY ends it at once.
func _buy_time() -> void:
	if not shops():
		return
	_bots_buy()
	_start_buying(Purse.SHOP_TIME)
	while shop_left > 0.0 and not is_ready:
		await get_tree().physics_frame
	_stop_buying()

## Names over the two scores, and the line in the corner.
func labels() -> Array:
	return ["YOU", "BOT"]

func subtitle() -> String:
	return "%s  /  %s  /  %s" % [Modes.LIST[mode].name, Arena.MAPS[Game.cfg.map].name, Game.diff().name]

## Rows of [name, points, colour, alive] beside the fight; only used online.
func board() -> Array:
	return []

## The scoreboard: [fighter, colour, name, kills, deaths, damage], your own side first and the best on top.
func table() -> Array:
	var l := _everyone().filter(func(a: Actor) -> bool: return mode != Modes.SURVIVAL or a == player or a in player.mates and a.team == player.team)
	l.sort_custom(func(a: Actor, b: Actor) -> bool: return a.team == player.team if a.team != b.team and mode == Modes.SQUAD else a.stats.kills > b.stats.kills)
	return l.map(func(a: Actor) -> Array: return [a, Hud.BLUE if a.team == player.team else (a.tint if a.aid >= 0 else Hud.RED), "YOU" if a == player and a.aid < 0 else a.display, a.stats.kills, a.stats.deaths, roundi(a.stats.dmg)])

## 4 vs 4: everybody on one side.
func squad(team: int) -> Array:
	return _everyone().filter(func(a: Actor) -> bool: return a.team == team)

func watch_hint() -> String:
	return ""

func _everyone() -> Array:
	return [player] + bots

func _add_bot(i: int) -> void:
	var b := Actor.new()
	# a rival from the other team; the waves of survival are ordinary soldiers
	var look: String = "soldier" if mode == Modes.SURVIVAL else Game.args.get("rival", Fighter.some(1 - Fighter.team_of(Game.cfg.skin))[0])
	b.display = "BOT" if mode == Modes.SURVIVAL else Fighter.name_of(look)
	b.team = 1
	b.set_meta("look", look)
	add_child(b)
	var f := Fighter.new(b, look)
	add_child(f)
	f.outline(Color(1.0, 0.16, 0.08), 0.55 if Game.cfg.outline else 0.0)
	b.foe = player
	b.foes = [player]
	player.foes.append(b)
	bots.append(b)
	b.brain = _brain(b, player, Game.diff())
	b.died.connect(_on_died)

func rounds() -> int:
	return {Modes.PARTY: Modes.PARTY_ROUNDS, Modes.SQUAD: Modes.FIRST_TO * 2 - 1}.get(mode, Game.ROUNDS)

func _brain(a: Actor, f: Actor, d: Dictionary) -> Brain:
	var b := Brain.new()
	b.pickups = arena.pickups
	add_child(b)
	b.setup(a, f, d)
	return b

## Test hook: --diag reports growth and invalid transforms during self-play.
var _diag_t := 0.0
var _nan_seen := false
func _diag(delta: float) -> void:
	for a: Actor in [player, bot]:
		if not _nan_seen and not (is_finite(a.yaw) and is_finite(a.pitch) and a.velocity.is_finite()):
			_nan_seen = true
			print("NAN ", a.display, " weapon=", a.weapon().name, " last_pos=", (brain if a == bot else brain2).last_pos, " lost_t=", (brain if a == bot else brain2).lost_t)
	_diag_t -= delta
	if _diag_t > 0.0:
		return
	_diag_t = 8.0
	print("DIAG r%d nodes=%d objs=%d active=%d pairs=%d phys=%.1fms proc=%.1fms" % [round_i, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	for n in find_children("*", "PhysicsBody3D", true, false):
		var q: Vector3 = n.global_position
		if not q.is_finite() or q.length() > 80.0 or (n is RigidBody3D and not n.linear_velocity.is_finite()):
			print("DIAG BAD ", n.get_script(), " ", n.get_class(), " ", q, " ", n.get_child_count())

## How fast the world runs: the party rules can change it, and tests run it quicker.
func _rate() -> float:
	return float(Game.args.get("speed", "1")) * _pace

func _wait(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout

func _play() -> void:
	while round_i < int(Game.args.get("rounds", str(rounds()))):
		round_i += 1
		_begin_round()
		await _buy_time()
		var last := round_i == rounds()
		for n in [3, 2, 1]:
			if rule.has("name"):
				hud.announce(rule.name, rule.desc, Color("c77dff"), 1.0)
			else:
				hud.announce(str(n), "FINAL ROUND" if last else "ROUND %d OF %d" % [round_i, rounds()], Hud.W, 1.0)
			Sfx.play("beep", -6.0)
			await _wait(0.85 if rule.is_empty() else 1.1)
		hud.announce("FIGHT!", "", Hud.ORG, 0.8)
		Sfx.play("go", -4.0)
		live = true
		player.frozen = false
		bot.frozen = false
		while live:
			await get_tree().physics_frame
		await _wait(3.8)
	_finish()

func _begin_round() -> void:
	time_left = ROUND_TIME
	if mode == Modes.PARTY:
		if bag.is_empty():
			bag = Modes.RULES.duplicate()
			bag.shuffle()
		rule = bag.pop_back()
		if Game.args.has("rule"):
			rule = Modes.RULES[int(Game.args.rule)]
	for a: Actor in purses: purses[a].pack(a)
	_apply_rule()
	var flip := round_i % 2
	for b in get_tree().get_nodes_in_group("barrier"):
		b.queue_free()
	for c in Fx.root.get_children():
		if c is Projectile or c is Grenade:
			c.queue_free()
	var pool := arena.spawns
	player.spawn(pool[flip])
	bot.spawn(pool[1 - flip])
	for a: Actor in purses: purses[a].unpack(a)
	player.frozen = true
	bot.frozen = true
	player.body.revive()
	bot.body.revive()
	for p: Pickup in arena.pickups:
		p.reset()
	brain.new_round()
	if brain2:
		brain2.new_round()

## Puts the current party rule on both fighters (an empty rule means a normal fight).
func _apply_rule() -> void:
	_pace = rule.get("time", 1.0)
	for a: Actor in [player, bot]:
		a.grav_k = rule.get("grav", 1.0)
		a.jump_k = rule.get("jump", 1.0)
		a.dance_heal = rule.get("heal", 0.0)
		a.allowed = _loadout(a)
		a.start_shield = 0.0 if shops() else 50.0      # with a shop, a shield is something you buy
		a.inf_ammo = rule.has("only")
		a.body.silly = rule.has("silly")
		a.speed_k = rule.get("speed", 1.0)
	bot.speed_k *= float(Game.diff().speed) * float(rule.get("bot_speed", 1.0))
	bot.max_hp = rule.get("bot_hp", 100.0)
	bot.dmg_mult = Game.diff().dmg * float(rule.get("dmg", 1.0))
	player.dmg_mult = rule.get("dmg", 1.0)
	bot.resize(rule.get("bot_size", 1.0), rule.get("head", 1.0))
	if not player.can_use(player.cur) and not Game.args.has("auto"):
		_hand(player, purses[player].best() if purses.has(player) and not rule.has("only") else player.allowed[0])
	Engine.time_scale = _rate()

# --- gun game ------------------------------------------------------------------

func _countdown(title: String) -> void:
	for n in [3, 2, 1]:
		hud.announce(str(n), title, Hud.W, 1.0)
		Sfx.play("beep", -6.0)
		await _wait(0.85)
	hud.announce("FIGHT!", "", Hud.ORG, 0.8)
	Sfx.play("go", -4.0)
	live = true

func _arm(a: Actor, level: int) -> void:
	a.allowed = Modes.ids([Modes.LADDER[clampi(level, 0, Modes.LADDER.size() - 1)]])
	a.pause_reload()
	if a.cur != a.allowed[0]:
		a.select(a.allowed[0])

func _play_gun_game() -> void:
	round_i = 1
	time_left = 600.0
	_begin_round()
	time_left = 600.0
	for a: Actor in [player, bot]:
		a.inf_ammo = true
		_arm(a, 0)
	await _countdown("FIRST TO 10 KILLS, ONE WEAPON EACH")
	player.frozen = false
	bot.frozen = false
	while live:
		await get_tree().physics_frame
	await _wait(2.5)
	_finish()

func _gun_game_kill(v: Actor, killer: Actor) -> void:
	var side := 0 if v == bot else 1
	if killer == null or killer == v:
		var me := 1 - side
		score[me] = maxi(0, score[me] - 1)
		if me == 0: hud.say("OOPS, ONE WEAPON BACK", Hud.RED)
	else:
		score[side] += 1
		if score[side] >= Modes.LADDER.size():
			live = false
			hud.announce("KATANA FINISH!" if side == 0 else "THE BOT GOT THERE FIRST", "%d  -  %d" % score, Hud.BLUE if side == 0 else Hud.RED, 2.6)
			Sfx.play("win" if side == 0 else "lose", -6.0)
			return
		_arm(killer, score[side])
		if side == 0:
			hud.say("LEVEL UP: " + killer.weapon().name, Hud.ORG)
			Sfx.play("pickup", -2.0)
	await _wait(2.4)
	if live:
		_respawn(v)
		v.inf_ammo = true
		_arm(v, score[0 if v == player else 1])

## Brings a fighter back at the spot farthest from the enemy.
func _respawn(v: Actor) -> void:
	var foe := v.foe
	var best: Transform3D = arena.spawns[0]
	var bd := -1.0
	for t: Transform3D in arena.spawns:
		var d := t.origin.distance_to(foe.global_position)
		if d > bd:
			bd = d
			best = t
	for i in 12:
		if arena.spots.is_empty(): break
		var p: Vector3 = arena.spots[randi() % arena.spots.size()]
		var d := p.distance_to(foe.global_position) + randf() * 8.0
		if d > bd:
			bd = d
			var to := foe.global_position - p
			best = Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z)), p + Vector3.UP * 0.05)
	v.spawn(best)
	v.body.revive()
	v.frozen = false
	if v.brain:
		v.brain.new_round()

# --- survival --------------------------------------------------------------------

const KINDS := {
	grunt = {name = "SOLDIER", size = 1.0, hp = 60.0, speed = 1.0, only = [], dmg = 0.35, pts = 100},
	tiny = {name = "TINY SAMURAI", size = 0.55, hp = 30.0, speed = 1.05, only = ["katana"], dmg = 0.28, pts = 150},
	giant = {name = "GIANT", size = 1.45, hp = 320.0, speed = 0.75, only = ["shotgun", "m14", "mac10"], dmg = 0.4, pts = 400},
	rocketeer = {name = "ROCKET GUY", size = 1.0, hp = 60.0, speed = 0.85, only = ["rpg7"], dmg = 0.25, pts = 250},
}

func _play_survival() -> void:
	_begin_round()
	for b in bots:
		_park(b)
	while not player.dead:
		wave += 1
		round_i = wave
		to_spawn.clear()
		for i in mini(2 + wave, 16):
			var k := "grunt"
			if wave >= 2 and i % 3 == 2: k = "tiny"
			if wave >= 4 and i % 5 == 4: k = "rocketeer"
			to_spawn.append(k)
		if wave >= 3: to_spawn.append("giant")
		if wave >= 7: to_spawn.append("giant")
		await _buy_time()
		await _countdown("WAVE %d   /   %d ENEMIES" % [wave, to_spawn.size()])
		player.frozen = false
		_spawn_t = 0.0
		while not player.dead and (not to_spawn.is_empty() or alive() > 0):
			await get_tree().physics_frame
		if player.dead:
			break
		points += wave * 250
		_pay(player, Purse.WAVE + wave * 150)
		player.hp = minf(player.max_hp, player.hp + 50.0)
		_refill(player)
		hud.announce("WAVE %d CLEARED" % wave, "+%d POINTS   /   TIME FOR A DANCE?  PRESS %s" % [wave * 250, Game.key_label("dance")], Hud.GRN, 3.4)
		Sfx.play("win", -8.0)
		await _wait(4.5)
	live = false
	hud.announce("WASTED", "YOU REACHED WAVE %d" % wave, Hud.RED, 3.0)
	Sfx.play("lose", -8.0)
	await _wait(3.4)
	_finish()

## A little something after every wave: ammunition, a medkit, a wall, and a grenade if you have none left.
func _refill(a: Actor) -> void:
	for k: String in ["medkit", "barrier"]:
		a.items[k] = mini(Actor.MAX_ITEMS[k], a.items[k] + 1)
	a.items.grenade = maxi(1, a.items.grenade)
	for i in a.ammo.size():
		a.ammo[i].res = Weapons.LIST[i].res

func alive() -> int:
	return bots.filter(func(b: Actor) -> bool: return not b.dead).size()

func _park(b: Actor) -> void:
	b.dead = true
	b.frozen = true
	b.collision_layer = 0
	b._hit_head.collision_layer = 0
	b._hit_body.collision_layer = 0
	b.body.visible = false
	b.velocity = Vector3.ZERO

func _survival_tick(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t > 0.0 or to_spawn.is_empty() or player.dead:
		return
	if alive() >= clampi(1 + wave / 2, 1, 4):
		return
	for b in bots:
		if not b.dead or not b.get_meta("free", true):
			continue
		_spawn_t = 1.2
		var kind: String = to_spawn.pop_front()
		var k: Dictionary = KINDS[kind]
		b.set_meta("kind", kind)
		b.display = k.name
		b.max_hp = k.hp
		b.start_shield = 0.0
		b.allowed = Modes.ids(k.only)
		b.inf_ammo = true
		b.resize(k.size, 1.0)
		_respawn(b)
		b.items = {medkit = 0, barrier = 0, grenade = 1 if wave > 2 and kind == "grunt" and randf() < 0.5 else 0, stun = 0}
		b.dmg_mult = Game.diff().dmg * k.dmg
		b.speed_k = Game.diff().speed * k.speed
		# they know roughly where you are, so the action never dries up
		b.brain.last_pos = player.global_position
		b.brain.lost_t = 1.0
		Fx.burst("blue", b.global_position + Vector3.UP)
		return

func _survival_kill(v: Actor, killer: Actor, head: bool) -> void:
	if v == player:
		return
	if killer == player:
		kills += 1
		points += int(KINDS[v.get_meta("kind", "grunt")].pts) + (50 if head else 0)
		_pay(player, KINDS[v.get_meta("kind", "grunt")].pts)
	v.set_meta("free", false)
	await _wait(3.0)
	if is_instance_valid(v):
		v.body.visible = false
		v.set_meta("free", true)

func _physics_process(delta: float) -> void:
	_shop_tick(delta)
	if Game.args.has("diag"):
		_diag(delta)
	if Game.args.has("look"):
		_look()
	if not live:
		return
	if mode == Modes.SURVIVAL:
		time_left = 0.0
		_survival_tick(delta)
		var near := 1e9
		for b in bots:
			if not b.dead and b.global_position.distance_to(player.global_position) < near:
				near = b.global_position.distance_to(player.global_position)
				player.foe = b
				if brain2: brain2.foe = b
	else:
		time_left -= delta
		if time_left <= 0.0:
			if mode == Modes.GUN_GAME:
				live = false
			else:
				var a := player.hp + player.shield
				var b := bot.hp + bot.shield
				_end_round(0 if a > b else (1 if b > a else 2), "TIME UP")
	if rule.has("potato"):
		_potato_t -= delta
		if _potato_t <= 0.0:
			_potato_t = 3.0
			for a: Actor in [player, bot]:
				a.items.grenade = mini(Actor.MAX_ITEMS.grenade, a.items.grenade + 1)
			bot.brain.nade_t = minf(bot.brain.nade_t, 1.0)
	# dancing right after a kill is worth points
	if _style_t > 0.0:
		_style_t -= delta
		if player.dancing >= 0:
			_style_t = 0.0
			points += 100
			hud.say("STYLE POINTS +100", Color("c77dff"))
			Sfx.play("pickup", -4.0)

func _on_died(v: Actor, killer: Actor, w: String, head: bool) -> void:
	var from := killer.global_position if killer and killer != v else v.global_position - v.velocity
	var push := (v.global_position - from).normalized()
	var force := Weapons.punch(w, head)
	v.body.die((push if push.is_finite() and push.length() > 0.1 else Vector3.UP) * force[0], head, force[1])
	if v == player and shop: shop.close()
	v.stats.deaths += 1
	var self_k := killer == null or killer == v
	var jokes: Array = Modes.JOKES_HEAD if head else Modes.JOKES
	var col := Hud.RED if v == player else Hud.BLUE
	var who := "YOU" if v == player else v.display
	if self_k:
		hud.kill("%s  X  %s" % [who, w], col)
	else:
		hud.kill("%s   [%s]   %s%s" % [killer.display, w, who, "  (HEADSHOT)" if head else ""], col)
	if v != player:
		hud.say((jokes[randi() % jokes.size()] as String % v.display).to_upper(), Hud.W)
	if mode == Modes.DUEL and killer and killer != v:
		_pay(killer, Purse.KILL)
	if killer == player and v != player:
		var now := Time.get_ticks_msec() * 0.001
		_streak = _streak + 1 if now - _last_kill < 6.0 else 1
		_last_kill = now
		_style_t = 4.0
		if _streak >= 2:
			hud.say(["", "", "DOUBLE KILL", "TRIPLE KILL", "ABSOLUTE MENACE"][mini(_streak, 4)], Hud.ORG)
			Sfx.play("airhorn", -9.0)
	elif killer and killer != v and killer.brain and randf() < 0.75:
		_gloat(killer)
	if not live:
		return
	match mode:
		Modes.GUN_GAME: _gun_game_kill(v, killer)
		Modes.SURVIVAL: _survival_kill(v, killer, head)
		_: _end_round(1 if v == player else 0, w)

## The winner dances over you.
func _gloat(b: Actor) -> void:
	await _wait(0.9)
	if is_instance_valid(b) and not b.dead and player.dead:
		b.wish = Vector3.ZERO
		b.velocity = Vector3.ZERO
		b.dance(Fighter.show_off(b))

func _end_round(winner: int, how: String) -> void:
	if not live:
		return
	live = false
	shop_left = 0.0
	if shop: shop.close()
	history.append(winner)
	if winner < 2:
		score[winner] += 1
	if purses.has(bot):
		purses[player].round_over(winner == 0, winner == 2)
		purses[bot].round_over(winner == 1, winner == 2)
	if Game.args.has("auto"):
		print("ROUND %d winner=%s by=%s t=%.1f hp=%d/%d fps=%d" % [round_i, ["P", "B", "draw"][winner], how, ROUND_TIME - time_left, player.hp, bot.hp, Engine.get_frames_per_second()])
	else:
		Engine.time_scale = 0.35
		create_tween().set_ignore_time_scale(true).tween_property(Engine, "time_scale", _rate(), 0.9).set_delay(0.35)
	hud.announce(["ROUND WON", "ROUND LOST", "ROUND DRAWN"][winner], "%d  -  %d" % score, [Hud.BLUE, Hud.RED, Hud.W][winner], 2.8)
	Sfx.play(["win", "lose", "beep"][winner], -8.0)
	await _wait(1.0)
	if not live:
		player.frozen = true
		bot.frozen = true

func _finish() -> void:
	over = true
	shop_left = 0.0
	if shop: shop.close()
	if Game.args.has("auto"):
		print("MATCH ", score, " player ", player.stats, " bot ", bot.stats)
		if Game.args.has("quit"):
			Game.quit()
			return
	Game.grab(false)
	hud.visible = false
	Engine.time_scale = float(Game.args.get("speed", "1"))
	var win: bool = score[0] > score[1]
	var draw: bool = score[0] == score[1]
	var surv := mode == Modes.SURVIVAL
	var record := false
	if surv:
		win = wave > 3
		draw = false
		record = wave > int(Game.cfg.best_wave)
		if record:
			Game.set_opt("best_wave", wave)
	_party(win or draw)
	Sfx.play("win" if win else "lose", -4.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var p := UI.panel(34)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(500, 0)
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var add := func(t: String, sz: int, c: Color, b := true) -> void:
		var l := UI.label(t, sz, c, b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	if surv:
		add.call("WAVE %d" % wave, 84, Hud.BLUE if win else Hud.RED)
		add.call("%d POINTS" % points, 50, Hud.W)
		add.call("NEW RECORD!" if record else "Best: wave %d" % Game.cfg.best_wave, 24, Hud.ORG if record else Color(1, 1, 1, 0.6))
	else:
		add.call("DRAW" if draw else ("VICTORY" if win else "DEFEAT"), 84, Hud.W if draw else (Hud.BLUE if win else Hud.RED))
		add.call("%d  -  %d" % score, 54, Hud.W)
	add.call("%s   /   %s   /   %s" % [Modes.title(mode), Arena.MAPS[Game.cfg.map].name.capitalize(), Game.diff().name.capitalize()], 19, Color(1, 1, 1, 0.6), false)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 40)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var a: Dictionary = player.stats
	var b := {shots = 0, hits = 0, heads = 0, dmg = 0.0, kills = 0}
	for q in bots:
		for k: String in b: b[k] += q.stats[k]
	var acc := func(q: Dictionary) -> String: return "%d%%" % roundi(100.0 * q.hits / maxi(1, q.shots))
	for r: Array in [["", "YOU", "BOTS" if surv else "BOT"], ["Kills", a.kills, b.kills], ["Damage", roundi(a.dmg), roundi(b.dmg)], ["Accuracy", acc.call(a), acc.call(b)], ["Headshots", a.heads, b.heads]]:
		for i in 3:
			var l := UI.label(str(r[i]), 22, [Color(0.75, 0.8, 0.86), Hud.BLUE, Hud.RED][i], i > 0)
			l.custom_minimum_size.x = 110
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
			g.add_child(l)
	v.add_child(g)
	v.add_child(HSeparator.new())
	add.call(Game.CREDIT, 24, UI.ACC)
	v.add_child(UI.button("REMATCH", func() -> void: Game.go("res://scenes/match.tscn", "REMATCH"), true))
	v.add_child(UI.button("MAIN MENU", func() -> void: Game.go("res://scenes/menu.tscn")))
	var c := UI.centered(p)
	c.anchor_right = 0.5
	root.add_child(c)
	ui.add_child(root)

## End of the game: the winner dances, the loser has to clap.
func _party(you_won: bool) -> void:
	var at: Transform3D = arena.spawns[0]
	for a: Actor in [player, bot]:
		a.resize(1.0)
		a.max_hp = 100.0
	var side := at.basis * Vector3(-1.3, 0, 0.6)
	var star: Actor = player if you_won else bot
	var other: Actor = bot if you_won else player
	for b in bots:
		if b != bot: _park(b)
	star.spawn(at)
	other.spawn(Transform3D(at.basis.rotated(Vector3.UP, -0.5), at.origin + side))
	player.control = false
	for a: Actor in [player, bot]:
		a.frozen = true
		a.body.first_person = false
		a.body.revive()
		if a.brain: a.brain.set_physics_process(false)
	if brain2: brain2.set_physics_process(false)
	star.dance(Fighter.show_off(star))
	other.dance(6)
	_show_cam = Camera3D.new()
	_show_cam.fov = 48.0
	_show_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_show_cam)
	_show_cam.make_current()
	_show_at = at.origin
	_show_yaw = at.basis.get_euler().y

func _on_settings() -> void:
	for b in bots:
		b.body.outline(Color(1.0, 0.16, 0.08), 0.55 if Game.cfg.outline else 0.0)
	if player.body.ghost:
		player.body.set_ghost(true)
	Game.apply_graphics(arena.env, arena.sun)

func _input(e: InputEvent) -> void:
	if over:
		return
	if e.is_action_pressed("pause") and _pause == null:
		_open_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("shop") and can_shop():
		_open_shop()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("jump") and buying and not is_ready and shop == null and _pause == null:
		_set_ready(true)
	elif e.is_action_pressed("map") and hud.visible:
		hud.map.toggle()
	elif e.is_action_pressed("stats"):
		show_stats = not show_stats

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not Net.on and hud and not over and _pause == null and not Game.args.has("auto") and not Game.args.has("shot") and not Game.args.has("nosave"):
		_open_pause()

func _open_pause() -> void:
	get_tree().paused = true
	_pause_panel([["RESTART MATCH", func() -> void: Game.go("res://scenes/match.tscn", "RESTARTING")], ["QUIT TO MENU", func() -> void: Game.go("res://scenes/menu.tscn")]])

func _pause_panel(more: Array, title := "PAUSED") -> void:
	Game.grab(false)
	_pause = Control.new()
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(UI.dim())
	var p := UI.panel(34)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(340, 0)
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UI.label(title, 48, UI.ACC))
	v.add_child(UI.button("RESUME", _resume, true))
	v.add_child(UI.button("SETTINGS", func() -> void:
		var s := UI.settings(func() -> void: pass)
		_pause.add_child(s)))
	for e: Array in more:
		v.add_child(UI.button(e[0], e[1]))
	var c := UI.label(Game.CREDIT, 17, Color(1, 1, 1, 0.5))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	_pause.add_child(UI.centered(p))
	ui.add_child(_pause)

func _resume() -> void:
	_pause.queue_free()
	_pause = null
	get_tree().paused = false
	Game.grab(not shop)

## The closest dancer decides what you hear.
func _tune() -> void:
	var who: Actor = null
	var best := 1e9
	var cam := get_viewport().get_camera_3d()
	for a: Actor in _everyone():
		if a.dancing < 0: continue
		var far := 0.0 if a == player or cam == null else cam.global_position.distance_to(a.global_position)
		if far < best:
			best = far
			who = a
	if who: Sfx.dance("mewing" if who.dancing == Fighter.MEW else "dance", who == player, best)
	else: Sfx.dance("")

func _process(delta: float) -> void:
	_tune()
	if _show_cam:
		var a := _show_yaw + PI + sin(Time.get_ticks_msec() * 0.0004) * 0.5
		_show_cam.position = _show_at + Vector3(sin(a) * 3.9, 1.3, cos(a) * 3.9)
		_show_cam.basis = Basis.looking_at((_show_at + Vector3.UP * 1.0 - _show_cam.position).normalized().rotated(Vector3.UP, 0.3), Vector3.UP)
	gpu_ms = lerpf(gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.1)
	_dynamic_res(delta)
	if Game.args.has("shot"):
		_capture(delta)
	if Game.args.has("look") and player.control:
		player.control = false
		brain.set_physics_process(false)

## Lowers the 3D resolution when the GPU cannot hold 60 FPS, raises it again when it can.
func _dynamic_res(delta: float) -> void:
	if not Game.cfg.dynres:
		return
	_dyn_t += delta
	if _dyn_t < 0.6 or gpu_ms <= 0.01:
		return
	_dyn_t = 0.0
	var vp := get_viewport()
	var s := vp.scaling_3d_scale
	var top := Game.base_scale()
	# too slow by itself, or slow because other programs use the graphics card as well
	var slow := gpu_ms > 14.0 or (gpu_ms > 8.0 and Engine.get_frames_per_second() < 50.0)
	if slow and s > Game.min_scale():
		vp.scaling_3d_scale = maxf(Game.min_scale(), s - 0.06)
	elif gpu_ms < 9.5 and Engine.get_frames_per_second() >= 57.0 and s < top:
		vp.scaling_3d_scale = minf(top, s + 0.02)

## Test hook: --look freezes both fighters face to face and cycles the arsenal.
func _look() -> void:
	bot.global_position = player.global_position + Basis(Vector3.UP, player.yaw) * Vector3(-0.9, 0, -3.0)
	bot.yaw = player.yaw + PI - 0.35
	var n := int(_run + 0.45)
	player.select(n % Weapons.LIST.size())
	bot.select(n % Weapons.LIST.size())
	player.ads = n >= Weapons.LIST.size()

## Test hook: --shot=<folder> saves frames and a frame-time report.
func _capture(delta: float) -> void:
	_run += delta / Engine.time_scale
	_shot_t += delta / Engine.time_scale
	if _run > 4.0:
		_frames.append(delta / Engine.time_scale)
	if _shot_t > float(Game.args.get("every", "3")):
		_shot_t = 0.0
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [Game.args.shot, Game.args.get("tag", "s"), _shot_n], 0.85)
		_shot_n += 1
	if _run > float(Game.args.get("secs", "20")):
		_frames.sort()
		var n := _frames.size()
		var sum := 0.0
		for f in _frames: sum += f
		print("BENCH map=%d q=%d avg_fps=%.1f p99_ms=%.1f gpu_ms=%.1f scale=%.2f objs=%d draws=%d tris=%dk" % [Game.cfg.map, Game.level(), n / sum, _frames[int(n * 0.99)] * 1000.0, gpu_ms, get_viewport().scaling_3d_scale,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		Game.quit()
