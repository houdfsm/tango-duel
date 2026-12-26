extends "res://scripts/match.gd"
## A match with friends, in any mode. Numbers 0-3 are people (their seat in the room), 10 and up are bots.
## The host decides rounds, respawns, scores and bots. Everyone else reports only what their own fighter does.

const BOT := 10
const DELAY := 100.0          # other players are shown this many ms late, so their movement is always smooth
const STRIDE := 30

var act := {}                 # number -> Actor
var versus := true            # against each other (alone or in two teams), not against bots
var squads := false           # two teams
var four := false             # 4 vs 4: bots take every place without a person
var scores := {}              # side -> rounds won
var level := {}               # gun game: number -> kills
var _loaded := {}
var _buf := {}                # number -> received positions
var _clock := {}              # seat -> difference between their clock and ours
var _walls := {}
var _wall_n := 0
var _started := false
var _tick := 0
var _aim_t := 0.0
var _heads := {}              # number -> their stats
var _star := -1
var _ri := -1
var _age := 0.0               # how long this round has been running
var _clock_t := 0.0
var _wait_msg := 0.0
var _shopped := {}            # seats that are done buying
var _fast := false            # hurrying through the rest of a round you are already out of
var _bench := {}              # 4 vs 4: bots whose place was taken by a person, kept for later

func _ready() -> void:
	_world()
	mode = Net.room.mode
	versus = Net.room.sides != Net.COOP and mode != Modes.SURVIVAL
	squads = versus and Net.room.sides == Net.TEAMS
	four = mode == Modes.SQUAD
	var seats: Array = Net.roster.keys()
	seats.sort()
	for s: int in seats:
		_add_person(s)
	if four:
		for id: int in _line_up(people()):
			_add_net_bot(id - BOT)
	elif not versus:
		for i in (3 + seats.size() if mode == Modes.SURVIVAL else seats.size()):
			_add_net_bot(i)
	if squads:
		scores = {0: 0, 1: 0}
	for a: Actor in act.values():
		for b: Actor in act.values():
			if a.team != b.team: a.foes.append(b)
			elif a != b: a.befriend(b)
		scores[a.team] = 0
		level[a.aid] = 0
		_buf[a.aid] = []
	player.mates.assign(act.values().filter(func(a: Actor) -> bool: return a != player))
	player.foe = player.foes[0]
	bot = player.foes[0]
	_open_purse(player)
	player.hurt.connect(_on_hit)
	player.died.connect(_on_died)
	for b in bots: _wake(b)
	for i in arena.pickups.size():
		arena.pickups[i].idx = i
	_tell_pickups()
	if Game.args.has("auto"):
		player.control = false
		brain2 = _brain(player, player.foe, Game.DIFFS[int(Game.args.get("diff2", "2"))])
		for f in player.foes.slice(1):
			brain2.listen(f)
	_on_settings()
	_screen()
	hud.announce("GET READY", "" if Net.solo else "WAITING FOR EVERYONE TO LOAD", Hud.W, 60.0)
	await _warm_up()
	if Game.args.has("block"):     # test hooks: a computer that hangs or loads slowly
		OS.delay_msec(int(float(Game.args.block) * 1000.0))
	if Game.args.has("slow"):       # tests: a computer that needs this many seconds to load
		await get_tree().create_timer(float(Game.args.slow)).timeout
	Net.game = self
	Net.changed.connect(_roster_changed)
	_roster_changed()
	if Net.host:
		_loaded[0] = true
		var until := Time.get_ticks_msec() + 1000 * int(Game.args.get("patience", "45"))
		while (Time.get_ticks_msec() < until and not _waiting().is_empty()) or not _enough():
			await get_tree().physics_frame
			_say_waiting()
		await _wait(0.4)
		_started = true
		match mode:
			Modes.GUN_GAME: _play_gun_game()
			Modes.SURVIVAL: _play_survival()
			_: _play()

func _exit_tree() -> void:
	if Net.game == self:
		Net.game = null

## People whose computer is still loading.
func _waiting() -> Array:
	return Net.roster.keys().filter(func(s: int) -> bool: return not _loaded.has(s))

## A versus game needs somebody ready on both sides; nobody is dragged into a fight half loaded.
func _enough() -> bool:
	var sides := {}
	for a: Actor in people():
		if _loaded.has(a.aid): sides[a.team] = true
	return sides.size() >= (2 if versus and not four else 1)

func _say_waiting() -> void:
	_wait_msg -= 1.0 / 60.0
	var w := _waiting()
	if _wait_msg <= 0.0 and not w.is_empty():
		_wait_msg = 1.0
		Net.cast("waiting", [", ".join(w.map(func(s: int) -> String: return Net.roster[s].name).slice(0, 3))])

func _add_person(s: int) -> void:
	var mine := s == Net.me
	var a: Actor = Player.new() if mine else Actor.new()
	var team: int = Net.roster[s].team if squads else (s if versus else 0)
	var look := Fighter.known(Net.roster[s].wear)
	if mine:
		player = a
		player.look = look
	a.remote = not mine
	a.aid = s
	a.team = team
	a.tint = Net.COLORS[s % Net.COLORS.size()]
	if squads:
		a.tint = Hud.BLUE if team == Net.roster[Net.me].team else Hud.RED
	add_child(a)
	a.display = Net.roster[s].name
	var f := Fighter.new(a, look)
	f.first_person = mine
	a.set_meta("look", look)
	add_child(f)
	if mine:
		f.set_ghost(true)
	else:
		f.hold(a.cur)
	act[s] = a

## Somebody joined a game that is already running.
func _add_late(s: int) -> void:
	_add_person(s)
	var a: Actor = act[s]
	_introduce(a)
	_park(a)
	_on_settings()
	_update_score()
	hud.kill(a.display + " JOINED THE GAME", Hud.W)

## A newcomer gets to know everybody else, and the other way round.
func _introduce(a: Actor) -> void:
	level[a.aid] = 0
	_buf[a.aid] = []
	if not scores.has(a.team): scores[a.team] = 0
	for b: Actor in act.values():
		if b == a:
			continue
		if a.team != b.team:
			a.foes.append(b)
			b.foes.append(a)
			if b.brain: b.brain.listen(a)
			if b == player and brain2: brain2.listen(a)
		else:
			a.befriend(b)
			b.befriend(a)
	player.mates.append(a)

## Bots wear the skins of the other team and carry their names; in survival they are ordinary soldiers.
## In 4 vs 4 a bot's number says who it is: 10-13 are the moggers, 14-17 the brainrots.
func _add_net_bot(i: int) -> void:
	var b := Actor.new()
	b.display = "BOT %d" % (i + 1)
	b.team = 1
	var look := "soldier"
	if mode != Modes.SURVIVAL:
		var side: int = i / Net.SIDE if four else 1 - Fighter.team_of(Net.roster[0].wear)
		look = Fighter.unused(side)[i % Net.SIDE]
		b.display = Fighter.name_of(look) + ("" if i < Net.SIDE or four else " 2")
		if four: b.team = side
	b.aid = BOT + i
	b.tint = Hud.BLUE if b.team == player.team else Hud.RED
	b.remote = not Net.host
	b.set_meta("look", look)
	add_child(b)
	add_child(Fighter.new(b, look))
	b.set_meta("free", true)
	act[b.aid] = b
	bots.append(b)

## The host's bots start to think as soon as they know whom to fight.
func _wake(b: Actor) -> void:
	if b.remote:
		return
	b.brain = _brain(b, b.foes[0], Game.diff())
	for f in b.foes.slice(1): b.brain.listen(f)
	b.died.connect(_on_died)
	if mode in [Modes.DUEL, Modes.SQUAD]: _open_purse(b)

func _tell_pickups() -> void:
	for p: Pickup in arena.pickups:
		p.fighters = act.values().filter(func(a: Actor) -> bool: return not a.remote)

# --- 4 vs 4: filling the teams --------------------------------------------------------

## The bots that are needed next to these people: characters nobody plays, until both teams are four.
func _line_up(who: Array) -> Array:
	var ids := []
	for t in 2:
		var n: int = Net.SIDE
		var used := []
		for a: Actor in who:
			if a.team == t:
				n -= 1
				used.append(a.get_meta("look"))
		var all := Fighter.unused(t)
		for look: String in Fighter.unused(t, used).slice(0, maxi(0, n)):
			ids.append(BOT + t * Net.SIDE + all.find(look))
	return ids

## Exactly these bots play from now on.
func _fill(ids: Array) -> void:
	var changed := false
	for b in bots.duplicate():
		if b.aid not in ids:
			_drop(b)
			_bench[b.aid] = b
			bots.erase(b)
			changed = true
	for id: int in ids:
		if act.has(id):
			continue
		changed = true
		if _bench.has(id):
			var b: Actor = _bench[id]
			_bench.erase(id)
			b.remove_meta("left")
			b.foes.clear()
			act[id] = b
			bots.append(b)
			_introduce(b)
			if b.brain:
				for f in b.foes: b.brain.listen(f)
			if Net.host and mode in [Modes.DUEL, Modes.SQUAD]: _open_purse(b)
		else:
			_add_net_bot(id - BOT)
			var b: Actor = act[id]
			_introduce(b)
			_wake(b)
			if b.brain:
				b.brain.map_rid = get_world_3d().navigation_map
				b.brain.spots = arena.spots
		_park(act[id])
	if changed:
		_tell_pickups()
		_on_settings()

## Somebody left or finished loading while the others are still buying: the teams are made up again at once.
func _patch_teams() -> void:
	var who := _ready_people()
	var ids := _line_up(who)
	var fresh := ids.filter(func(id: int) -> bool: return not act.has(id)) + who.filter(func(a: Actor) -> bool: return a.dead).map(func(a: Actor) -> int: return a.aid)
	_fill(ids)
	var spots := {}
	for id: int in fresh:
		var a: Actor = act[id]
		for p: Vector3 in _places(10, [], arena.spawns[(round_i + a.team) % 2].origin):
			spots[id] = _place(a, p, Vector3.ZERO)
			if act.values().all(func(f: Actor) -> bool: return f.dead or f.global_position.distance_to(p) > 1.3): break
	Net.cast("patch", [ids, spots, shop_left])

func _on_patch(ids: Array, spots: Dictionary, left: float) -> void:
	_fill(ids)
	for id: int in spots:
		if not act.has(id):
			continue
		var a: Actor = act[id]
		_put(a, spots[id])
		a.frozen = true
		if a.brain:
			purses[a].auto_buy(a)
			_hand(a, purses[a].best())
			a.brain.new_round()
		if a == player: _start_buying(clampf(left, 0.0, 60.0))
	_count_ready()

## Out of this match: nobody aims at them, counts them or waits for them any more.
func _drop(a: Actor) -> void:
	_park(a)
	a.set_meta("left", true)
	act.erase(a.aid)
	purses.erase(a)
	for o: Actor in act.values():
		o.foes.erase(a)
	player.mates.erase(a)

func _everyone() -> Array:
	return act.values()

func owner_of(id: int) -> int:
	return 1 if id >= BOT else Net.peer_of(id)

func people() -> Array:
	return act.values().filter(func(a: Actor) -> bool: return a.aid < BOT)

# --- what the screen shows ------------------------------------------------------------

func _side(a: Actor) -> int:
	return a.team

func _value(a: Actor) -> int:
	if mode == Modes.GUN_GAME: return level[a.aid]
	return scores.get(a.team, 0) if versus and not squads else a.stats.kills

func _update_score() -> void:
	var best := 0
	if mode == Modes.GUN_GAME:
		for f in player.foes: best = maxi(best, level[f.aid])
		score = [level[player.aid], best]
	else:
		for s: int in scores:
			if s != player.team: best = maxi(best, scores[s])
		score = [scores.get(player.team, 0), best]

func labels() -> Array:
	if four:
		return [Fighter.TEAMS[player.team], Fighter.TEAMS[1 - player.team]]
	if not versus:
		return ["YOU" if mode == Modes.GUN_GAME else "TEAM", "BOTS"]
	if squads and mode != Modes.GUN_GAME:
		return ["TEAM", "ENEMY"]
	if player.foes.size() == 1:
		return ["YOU", player.foes[0].display.left(9)]
	return ["YOU", "BEST"]

func subtitle() -> String:
	if Net.solo: return super.subtitle()
	return "ONLINE  /  %s  /  %s" % [Modes.LIST[mode].name, Arena.MAPS[Game.cfg.map].name]

func board() -> Array:
	if four: return []        # their faces are at the top
	var ps := people()
	if squads:
		ps.sort_custom(func(a: Actor, b: Actor) -> bool: return a.team == player.team and b.team != player.team)
	return ps.map(func(a: Actor) -> Array: return [a.display, _value(a), a.tint, not a.dead])

func _on_settings() -> void:
	for a: Actor in act.values():
		if a != player:
			var enemy: bool = a.team != player.team
			a.body.outline(Color(1.0, 0.16, 0.08) if enemy else a.tint, (0.55 if Game.cfg.outline else 0.0) if enemy else 0.3)
	if player.body.ghost:
		player.body.set_ghost(true)
	Game.apply_graphics(arena.env, arena.sun)

# --- places ------------------------------------------------------------------------------

## Good ground far from the given points (or near `by`, when a team starts together).
func _places(n: int, avoid: Array, by := Vector3.INF) -> Array:
	var out: Array = []
	var pool: Array = Array(arena.spots)
	for t in arena.spawns:
		pool.append(t.origin)
	if by != Vector3.INF:
		out.append(by)
		pool = pool.filter(func(p: Vector3) -> bool: return absf(p.y - by.y) < 0.7)
	while out.size() < n:
		var best: Vector3 = arena.spawns[out.size() % arena.spawns.size()].origin
		var bs := -1e9
		for p: Vector3 in pool:
			var s := 0.0
			if by != Vector3.INF:
				var gap := 99.0
				for q: Vector3 in out: gap = minf(gap, p.distance_to(q))
				s = -p.distance_to(by) - (100.0 if gap < 1.6 else 0.0)
			else:
				s = 60.0
				for q: Vector3 in avoid + out: s = minf(s, p.distance_to(q))
				s += randf() * 5.0
			if s > bs:
				bs = s
				best = p
		out.append(best)
	return out

## Where somebody starts and which way they look: towards look_at, or past the wall that stands in between.
func _place(a: Actor, at: Vector3, look_at: Vector3) -> Array:
	var to := look_at - at
	var straight := atan2(-to.x, -to.z)
	var best := straight
	var most := -1e9
	var eye := at + Vector3.UP * 1.5
	for i: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var far := 16.0
		for side: float in [-0.12, 0.12]:
			var hit := a.ray(eye, eye + Basis(Vector3.UP, straight + i * 0.35 + side) * Vector3(0, 0, -16), Actor.L_WORLD)
			if hit: far = minf(far, eye.distance_to(hit.position))
		far -= absi(i) * 1.6
		if far > most:
			most = far
			best = straight + i * 0.35
	return [at + Vector3.UP * 0.05, best, a.life + 1]

func _ready_people() -> Array:
	return people().filter(func(a: Actor) -> bool: return _loaded.has(a.aid))

func _start_places() -> Dictionary:
	var r := {}
	if four: _fill(_line_up(_ready_people()))      # somebody left, came, or is still loading
	if versus and not squads:
		var ps := _ready_people()
		var spots: Array = [arena.spawns[round_i % 2].origin, arena.spawns[1 - round_i % 2].origin] if ps.size() == 2 else _places(ps.size(), [])
		if ps.size() > 2: spots.shuffle()
		for i in ps.size():
			r[ps[i].aid] = _place(ps[i], spots[i], Vector3.ZERO)
	else:
		for side in 2:
			if side == 1 and mode == Modes.SURVIVAL:
				break
			var group: Array = _ready_people() if side == 0 else bots
			if squads:
				group = (_ready_people() + bots).filter(func(a: Actor) -> bool: return a.team == side)
				group.shuffle()
			var base: Vector3 = arena.spawns[(round_i + side) % 2].origin
			var spots := _places(group.size(), [], base)
			for i in group.size():
				r[group[i].aid] = _place(group[i], spots[i], Vector3.ZERO)
	return r

func _respawn_net(a: Actor, kind := "") -> void:
	var foes: Array = a.foes.filter(func(f: Actor) -> bool: return not f.dead).map(func(f: Actor) -> Vector3: return f.global_position)
	var at: Vector3 = _places(1, foes)[0]
	var friends: Array = people().filter(func(f: Actor) -> bool: return not f.dead and f != a)
	if squads:
		friends = friends.filter(func(f: Actor) -> bool: return f.team == a.team)
	if (mode == Modes.SURVIVAL or squads) and a.aid < BOT and not friends.is_empty():
		at = _places(2, [], friends[0].global_position)[1]
	Net.cast("spawn", [a.aid, _place(a, at, foes[0] if not foes.is_empty() else Vector3.ZERO), kind])

func _put(a: Actor, p: Array) -> void:
	a.life = p[2]
	_buf[a.aid] = []
	a.net_floor = true
	a.slide_f = 0.0
	a.crouch_f = 0.0
	a.spawn(Transform3D(Basis(Vector3.UP, p[1]), p[0]))
	a.body.revive()
	a._place_hitboxes()

# --- the host runs the game ------------------------------------------------------------------

func _play() -> void:
	while round_i < int(Game.args.get("rounds", str(rounds()))) and not (four and scores.values().max() >= Modes.FIRST_TO):
		while not _enough():          # the other side is still loading
			await get_tree().physics_frame
			_say_waiting()
		round_i += 1
		var ri := -1
		var star := -1
		if mode == Modes.PARTY:
			if bag.is_empty():
				bag = range(Modes.RULES.size())
				bag.shuffle()
			ri = bag.pop_back()
			if Game.args.has("rule"):
				ri = int(Game.args.rule)
			if versus:
				star = _ready_people().pick_random().aid
		Net.cast("round", [round_i, ri, star, _start_places()])
		await _buy_time()
		for n in [3, 2, 1]:
			if ri >= 0:
				Net.cast("count", ["", "", n])
			else:
				Net.cast("count", [str(n), _round_name(), n])
			await _wait(0.85 if ri < 0 else 1.1)
		Net.cast("go", [ROUND_TIME])
		_check_round("")
		while live:
			await get_tree().physics_frame
		await _wait(3.8)
	Net.cast("finish", [_leader()])

func _round_name() -> String:
	if four:
		return "MATCH POINT" if scores.values().max() == Modes.FIRST_TO - 1 else "ROUND %d   /   FIRST TO %d" % [round_i, Modes.FIRST_TO]
	return "FINAL ROUND" if round_i == rounds() else "ROUND %d OF %d" % [round_i, rounds()]

## Everybody buys at the same time. The fight begins as soon as all are ready.
func _buy_time() -> void:
	if not shops():
		return
	Net.cast("shop", [Purse.SHOP_TIME])
	var t := Purse.SHOP_TIME + 0.5
	while t > 0.0 and _ready_people().any(func(a: Actor) -> bool: return not a.dead and not _shopped.has(a.aid)):
		await get_tree().physics_frame
		if not get_tree().paused: t -= get_physics_process_delta_time()
	Net.cast("shut", [])

## Ready, or not any more: opening the shop again takes it back.
func _set_ready(on: bool) -> void:
	super._set_ready(on)
	if Net.host:
		Net.cast("ready", [Net.me, on])
	else:
		Net.tell("ready", [Net.me, on])
		on_event("ready", [Net.me, on])

func _count_ready() -> void:
	ready_note = "" if Net.solo else "%d / %d READY" % [_shopped.size(), people().filter(func(f: Actor) -> bool: return not f.dead).size()]
	if shop: shop.note = ready_note

func _leader() -> int:
	var best := -1
	var top := -1
	for s: int in scores:
		if scores[s] > top:
			top = scores[s]
			best = s
		elif scores[s] == top:
			best = -1
	return best

func _check_round(how: String) -> void:
	if not live or mode in [Modes.GUN_GAME, Modes.SURVIVAL]:
		return
	var sides := {}
	for a: Actor in act.values():
		if not a.dead: sides[a.team] = true
	if sides.size() < 2:
		_win_round(sides.keys()[0] if sides.size() == 1 else -1, how)

func _win_round(side: int, how: String) -> void:
	live = false
	if side >= 0:
		scores[side] += 1
	Net.cast("over", [side, how, scores])

func _time_up() -> void:
	if mode == Modes.GUN_GAME:
		var top := -1
		var side := -1
		for a: Actor in act.values():
			if level[a.aid] > top:
				top = level[a.aid]
				side = a.team
		Net.cast("over", [side, "TIME UP", scores])
		return
	var sum := {}
	for a: Actor in act.values():      # in teams, first of all who has more people left
		if not a.dead: sum[a.team] = sum.get(a.team, 0.0) + a.hp + a.shield + (1000.0 if squads else 0.0)
	var best := -1
	var top := -1.0
	for s: int in sum:
		if absf(sum[s] - top) < 0.5: best = -1
		elif sum[s] > top:
			top = sum[s]
			best = s
	_win_round(best, "TIME UP")

func _play_gun_game() -> void:
	round_i = 1
	Net.cast("round", [1, -1, -1, _start_places()])
	Net.cast("levels", [level, -1, 0])
	for n in [3, 2, 1]:
		Net.cast("count", [str(n), "FIRST TO 10 KILLS, ONE WEAPON EACH", n])
		await _wait(0.85)
	Net.cast("go", [600.0])
	while live:
		await get_tree().physics_frame
	await _wait(3.2)
	var side := -1
	var top := -1
	for a: Actor in act.values():
		if level[a.aid] > top:
			top = level[a.aid]
			side = a.team
	Net.cast("finish", [side])

func _judge_gun(v: Actor, killer: Actor) -> void:
	if killer == null or killer == v:
		level[v.aid] = maxi(0, level[v.aid] - 1)
		Net.cast("levels", [level, v.aid, -1])
	else:
		level[killer.aid] += 1
		Net.cast("levels", [level, killer.aid, 1])
		if level[killer.aid] >= Modes.LADDER.size():
			live = false
			Net.cast("over", [killer.team, "KATANA FINISH", scores])
			return
	await _wait(2.4)
	if live and act.has(v.aid) and v.dead:
		_respawn_net(v)

func _play_survival() -> void:
	Net.cast("round", [0, -1, -1, _start_places()])
	while people().any(func(a: Actor) -> bool: return not a.dead):
		wave += 1
		var n := people().size()
		to_spawn.clear()
		for i in mini(roundi((2 + wave) * (1.0 + 0.6 * (n - 1))), 26):
			var k := "grunt"
			if wave >= 2 and i % 3 == 2: k = "tiny"
			if wave >= 4 and i % 5 == 4: k = "rocketeer"
			to_spawn.append(k)
		if wave >= 3: to_spawn.append("giant")
		if wave >= 7: to_spawn.append("giant")
		if wave >= 5 and n > 2: to_spawn.append("giant")
		Net.cast("wave", [wave, to_spawn.size()])
		await _buy_time()
		for c in [3, 2, 1]:
			Net.cast("count", [str(c), "WAVE %d   /   %d ENEMIES" % [wave, to_spawn.size()], c])
			await _wait(0.85)
		Net.cast("go", [0.0])
		_spawn_t = 0.0
		while people().any(func(a: Actor) -> bool: return not a.dead) and (not to_spawn.is_empty() or alive() > 0):
			await get_tree().physics_frame
		if not people().any(func(a: Actor) -> bool: return not a.dead):
			break
		points += wave * 250
		_share_points()
		Net.cast("cleared", [wave])
		await _wait(2.0)
		for a in people():
			if a.dead: _respawn_net(a)
		await _wait(2.5)
	live = false
	Net.cast("wasted", [wave])
	await _wait(3.4)
	Net.cast("finish", [0 if wave > 3 else 1])

func _share_points() -> void:
	Net.cast("points", [points, kills])

func _spawn_wave(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t > 0.0 or to_spawn.is_empty() or alive() >= clampi(1 + wave / 2, 1, 4) + people().size() - 1:
		return
	for b in bots:
		if b.dead and b.get_meta("free", true):
			_spawn_t = 1.0
			var kind: String = to_spawn.pop_front()
			_respawn_net(b, kind)
			var near := _nearest_foe(b)
			if near:
				b.brain.last_pos = near.global_position
				b.brain.lost_t = 1.0
			return

## Bots fight whoever is closest, and prefer someone they can see.
func _nearest_foe(b: Actor) -> Actor:
	var best: Actor = null
	var bd := 1e9
	for f in b.foes:
		if f.dead or f.has_meta("left"):
			continue
		var d := b.global_position.distance_to(f.global_position)
		if b.ray(b.eye(), f.eye(), Actor.L_WORLD): d = d * 1.8 + 6.0
		if f == b.foe: d *= 0.75
		if d < bd:
			bd = d
			best = f
	return best

## The bots of 4 vs 4 do not wait for each other: some stay close to a person of their team, most go to meet the other side.
func _charge() -> void:
	for b in bots:
		if b.brain == null or b.dead:
			continue
		var pals := people().filter(func(a: Actor) -> bool: return a.team == b.team and not a.dead)
		b.brain.pal = pals.pick_random() if not pals.is_empty() and randf() < 0.5 else null
		if randf() < (0.3 if b.brain.pal else 0.8):
			b.brain.push(arena.spawns[(round_i + 1 - b.team) % 2].origin)

## While you watch the others: how to see somebody else, and alone against bots also how to make it quicker.
func watch_hint() -> String:
	if not squads or not live: return ""
	var more := squad(player.team).filter(func(a: Actor) -> bool: return not a.dead).size() > 1
	var l := PackedStringArray()
	if more: l.append("%s   NEXT PLAYER" % Game.key_label("fire"))
	if Net.solo: l.append("HOLD %s   FASTER" % Game.key_label("jump"))
	return "          ".join(l)

func _process(delta: float) -> void:
	super._process(delta)
	if not Net.solo:
		return
	var fast := live and player.dead and player.watching != null and _pause == null and Input.is_action_pressed("jump")
	if fast != _fast:
		_fast = fast
		if live: Engine.time_scale = _rate() * (3.0 if fast else 1.0)

func _pick_targets() -> void:
	for a: Actor in act.values():
		var br: Brain = a.brain if a != player else brain2
		if br == null or a.dead:
			continue
		var f := _nearest_foe(a)
		if f and f != br.foe:
			br.foe = f
			a.foe = f
			br.seen = false

# --- messages ------------------------------------------------------------------------------------

## Only the owner of a fighter may speak for it.
func allowed(peer: int, ev: String, a: Array) -> bool:
	var who := 0
	match ev:
		"hurt": who = 3
		"grab": who = 1
		"absorb", "style": return true
	return a.size() > who and a[who] is int and act.has(a[who]) and owner_of(a[who]) == peer

func on_event(ev: String, a: Array) -> void:
	if not _started and not Net.host and ev not in ["round", "sync", "waiting"]:
		return          # still catching up: the host sends the whole picture first
	match ev:
		"loaded": _on_loaded(a[0])
		"sync": _on_sync(a)
		"waiting":
			hud.announce("GET READY", "WAITING FOR " + a[0], Hud.W, 1.6)
		"clock":
			# once a second the host repeats where the game is, so nobody can stay frozen
			if _started and a[0] == round_i:
				time_left = a[2]
				if a[1] and not live:
					live = true
					for f: Actor in act.values():
						f.frozen = false
		"round": _on_round(a[0], a[1], a[2], a[3])
		"shop":
			_shopped.clear()
			hud.big_t = 0.0
			_count_ready()
			_bots_buy()
			_start_buying(clampf(a[0], 0.0, 60.0))
			if player.dead: hud.announce("BUYING TIME", "THE OTHERS ARE CHOOSING THEIR WEAPONS", Hud.W, 4.0)
		"shut": _stop_buying()
		"patch": _on_patch(a[0], a[1], a[2])
		"ready":
			if a[1]: _shopped[a[0]] = true
			else: _shopped.erase(a[0])
			_count_ready()
		"count":
			if rule.has("name"):
				hud.announce(_rule_text()[0], _rule_text()[1], Color("c77dff"), 1.2)
			else:
				hud.announce(a[0], a[1], Hud.W, 1.0)
			Sfx.play("beep", -6.0)
		"go":
			time_left = a[0]
			live = true
			_age = 0.0
			for f: Actor in act.values():
				f.frozen = false
			if not player.control and _pause == null and not Game.args.has("auto"):
				_take_controls()
			if four: _charge()
			hud.announce("FIGHT!", "", Hud.ORG, 0.8)
			Sfx.play("go", -4.0)
		"over": _on_over(a[0], a[1], a[2])
		"finish": _end_screen(a[0])
		"spawn": _on_spawn(a[0], a[1], a[2])
		"levels": _on_levels(a[0], a[1], a[2])
		"wave":
			wave = a[0]
			round_i = wave
			if not Net.host: to_spawn.resize(a[1])
		"points":
			points = a[0]
			kills = a[1]
		"style":
			points += 100
			_share_points()
		"cleared":
			_pay(player, Purse.WAVE + a[0] * 150)
			hud.announce("WAVE %d CLEARED" % a[0], "+%d POINTS   /   TIME FOR A DANCE?  PRESS %s" % [a[0] * 250, Game.key_label("dance")], Hud.GRN, 3.4)
			Sfx.play("win", -8.0)
			if not player.dead:
				player.hp = minf(player.max_hp, player.hp + 50.0)
				_refill(player)
		"wasted":
			live = false
			hud.announce("WASTED", "YOUR TEAM REACHED WAVE %d" % a[0], Hud.RED, 3.0)
			Sfx.play("lose", -8.0)
		"hurt": _on_hurt(a)
		"died": _on_net_died(a)
		"shot", "swing", "rocket", "nade", "boom", "zap", "wall": _on_action(ev, a)
		"absorb":
			if _walls.has(a[0]) and is_instance_valid(_walls[a[0]]):
				_walls[a[0]].absorb(a[1], true)
		"grab":
			var p: Pickup = arena.pickups[a[0]] if a[0] in range(arena.pickups.size()) else null
			if p and p.ready_now and act[a[1]].global_position.distance_to(p.global_position) < 6.0:
				Net.cast("taken", a)
		"taken":
			arena.pickups[a[0]].gone()
			if act.has(a[1]) and not act[a[1]].remote and not act[a[1]].dead:
				act[a[1]].give(arena.pickups[a[0]].kind)
		"stats":
			if act.has(a[0]) and act[a[0]].remote:
				var k: int = act[a[0]].stats.kills
				act[a[0]].stats = {shots = int(a[1]), hits = int(a[2]), heads = int(a[3]), dmg = float(a[4]), kills = k, deaths = act[a[0]].stats.deaths}

func _on_round(i: int, ri: int, star: int, places: Dictionary) -> void:
	_started = true
	if four: _fill(places.keys().filter(func(id: int) -> bool: return id >= BOT))
	round_i = i
	live = false
	time_left = ROUND_TIME if mode != Modes.GUN_GAME else 600.0
	rule = Modes.RULES[ri] if ri >= 0 else {}
	_ri = ri
	_star = star
	for w in get_tree().get_nodes_in_group("barrier"):
		w.queue_free()
	_walls.clear()
	for c in Fx.root.get_children():
		if c is Projectile or c is Grenade:
			c.queue_free()
	shop_left = 0.0
	for f: Actor in purses: purses[f].pack(f)
	_net_rule()
	for id: int in places:
		if act.has(id):
			_put(act[id], places[id])
	for f: Actor in purses: purses[f].unpack(f)
	for a: Actor in act.values():
		if not places.has(a.aid):
			_park(a)
		a.frozen = true
		if a.brain: a.brain.new_round()
	if brain2: brain2.new_round()
	if not player.can_use(player.cur) and not Game.args.has("auto"):
		_hand(player, purses[player].best() if purses.has(player) and not rule.has("only") else player.allowed[0])
	for p: Pickup in arena.pickups:
		p.reset()
	_update_score()

## A computer finished loading. If the game already runs, it gets the whole picture and joins as soon as it is fair.
func _on_loaded(s: int) -> void:
	var fresh := not _loaded.has(s)
	_loaded[s] = true
	if not _started or not act.has(s):
		return
	var who := {}
	for a: Actor in act.values():
		who[a.aid] = [a.global_position, a.yaw, a.life, a.dead or (a.aid == s and fresh), a.get_meta("kind", "") if a.aid >= BOT and mode == Modes.SURVIVAL else ""]
	Net.to_peer(Net.peer_of(s), "sync", [round_i, _ri, _star, live, time_left, scores, level, wave, points, kills, who])
	if not fresh:
		return
	_park(act[s])
	await _wait(1.2)
	if four and buying and act.has(s): _patch_teams()
	if live and act.has(s) and act[s].dead and not four and (mode in [Modes.GUN_GAME, Modes.SURVIVAL] or _age < 20.0):
		_respawn_net(act[s])

func _on_sync(a: Array) -> void:
	if _started:
		return
	_started = true
	round_i = a[0]
	_ri = a[1]
	rule = Modes.RULES[_ri] if _ri >= 0 else {}
	_star = a[2]
	live = a[3]
	time_left = a[4]
	scores = a[5]
	for id: int in a[6]: level[id] = a[6][id]
	wave = a[7]
	points = a[8]
	kills = a[9]
	if four: _fill(a[10].keys().filter(func(id: int) -> bool: return id >= BOT))
	_net_rule()
	if not player.can_use(player.cur): _hand(player, player.allowed[0])
	for id: int in a[10]:
		if not act.has(id):
			continue
		var q: Array = a[10][id]
		var f: Actor = act[id]
		if q[4] != "": _dress(f, q[4])
		_put(f, q)
		f.frozen = not live
		if q[3]: _park(f)
	if player.dead:
		hud.announce("WELCOME", "YOU JOIN IN A MOMENT" if mode in [Modes.GUN_GAME, Modes.SURVIVAL] else "YOU JOIN IN THE NEXT ROUND", Hud.BLUE, 3.0)
	_update_score()

## Party rules, for any number of fighters. In a free-for-all one random player is the giant or the tiny one.
func _net_rule() -> void:
	_pace = rule.get("time", 1.0)
	for a: Actor in act.values():
		var is_star: bool = a.aid == _star if versus else a.aid >= BOT
		a.grav_k = rule.get("grav", 1.0)
		a.jump_k = rule.get("jump", 1.0)
		a.dance_heal = rule.get("heal", 0.0)
		a.allowed = Modes.ids(rule.get("only", [])) if a.remote else _loadout(a)
		a.inf_ammo = rule.has("only") or mode == Modes.GUN_GAME
		a.body.silly = rule.has("silly")
		a.speed_k = rule.get("speed", 1.0) * (rule.get("bot_speed", 1.0) if is_star else 1.0)
		a.dmg_mult = rule.get("dmg", 1.0)
		if a.aid >= BOT:
			a.speed_k *= float(Game.diff().speed)
			a.dmg_mult *= float(Game.diff().dmg)
		a.max_hp = rule.get("bot_hp", 100.0) if is_star else 100.0
		a.resize(rule.get("bot_size", 1.0) if is_star else 1.0, rule.get("head", 1.0))
	Engine.time_scale = _rate()

func _rule_text() -> Array:
	if rule.has("bot_size"):
		var who: String = ("YOU ARE" if _star == player.aid else act[_star].display + " IS") if versus and act.has(_star) else "THE BOTS ARE"
		return ["%s HUGE" % who, "Large, slow and hard to miss."] if rule.bot_size > 1.0 else ["%s TINY" % who, "Small, quick and very easy to step on."]
	return [rule.name, rule.desc]

func _on_spawn(id: int, p: Array, kind: String) -> void:
	if not act.has(id):
		return
	var a: Actor = act[id]
	if kind != "":
		_dress(a, kind)
		if not Net.host: to_spawn.pop_back()
	_put(a, p)
	a.frozen = false
	if kind != "":
		a.items = {medkit = 0, barrier = 0, grenade = 1 if wave > 2 and kind == "grunt" and randf() < 0.5 else 0, stun = 0}
		a.dmg_mult = Game.diff().dmg * KINDS[kind].dmg
		a.speed_k = Game.diff().speed * KINDS[kind].speed
		Fx.burst("blue", a.global_position + Vector3.UP)
	if a.brain:
		a.brain.new_round()
	if a == player and brain2:
		brain2.new_round()
	if mode == Modes.GUN_GAME:
		a.inf_ammo = true
		_arm(a, level[id])

func _dress(a: Actor, kind: String) -> void:
	var k: Dictionary = KINDS[kind]
	a.set_meta("kind", kind)
	a.display = k.name
	a.max_hp = k.hp
	a.start_shield = 0.0
	a.allowed = Modes.ids(k.only)
	a.inf_ammo = true
	a.resize(k.size, 1.0)

func _arm(a: Actor, lv: int) -> void:
	if a.remote:
		a.allowed = []
	else:
		super._arm(a, lv)

func _on_levels(lv: Dictionary, who: int, d: int) -> void:
	for id: int in lv:
		level[id] = lv[id]
	_update_score()
	for a: Actor in act.values():
		if a.aid == who or who < 0:
			if level[a.aid] < 10 and not a.dead:
				_arm(a, level[a.aid])
	if who == player.aid and d < 0:
		hud.say("OOPS, ONE WEAPON BACK", Hud.RED)
	elif who == player.aid and level[who] < 10:
		hud.say("LEVEL UP: " + player.weapon().name, Hud.ORG)
		Sfx.play("pickup", -2.0)
	elif act.has(who) and level[who] == 9:
		hud.say(act[who].display + " HAS THE KATANA!", Hud.RED if act[who].team != player.team else Hud.BLUE)

func _on_over(side: int, how: String, sc: Dictionary) -> void:
	live = false
	shop_left = 0.0
	if shop: shop.close()
	scores = sc
	_update_score()
	_send_stats(four)
	var mine := side == player.team
	history.append(2 if side < 0 else (0 if mine else 1))
	for f: Actor in purses: purses[f].round_over(f.team == side, side < 0)
	if Game.args.has("auto"):
		print("ROUND %d side=%d how=%s scores=%s t=%.0f" % [round_i, side, how, scores, _age])
	else:
		Engine.time_scale = 0.35
		create_tween().set_ignore_time_scale(true).tween_property(Engine, "time_scale", _rate(), 0.9).set_delay(0.35)
	var who: String = Fighter.TEAMS[side] if four and side >= 0 else "YOUR TEAM" if mine and (squads or not versus) else ("YOU" if mine else ("THE BOTS" if not versus else "THE OTHER TEAM" if squads else (act[side].display if act.has(side) else "NOBODY")))
	var gg := mode == Modes.GUN_GAME
	hud.announce("DRAW" if side < 0 else ("%s WIN%s" % [who, "" if who in ["YOU", "THE BOTS", "MOGGERS"] else "S"] + (" THE ROUND" if not gg else "")), how if gg or how == "TIME UP" else "%d  -  %d" % score, Hud.W if side < 0 else (Hud.BLUE if mine else Hud.RED), 2.8)
	Sfx.play("beep" if side < 0 else ("win" if mine else "lose"), -8.0)
	await _wait(1.0)
	if not live:
		for a: Actor in act.values():
			a.frozen = true

# --- hits and deaths -------------------------------------------------------------------------------

func send_hurt(v: Actor, amount: float, from: Actor, wname: String, head: bool, src: Vector3, push: Vector3) -> void:
	if from == null or from.remote:
		return
	var a := [v.aid, v.life, amount, from.aid, wname, head, src, push]
	if Net.host:
		Net.to_peer(owner_of(v.aid), "hurt", a)
	else:
		Net.tell("hurt", a)

func _on_hurt(a: Array) -> void:
	if not act.has(a[0]) or a[1] != act[a[0]].life or act[a[0]].remote:
		return
	act[a[0]].take(clampf(a[2], 0.0, 2000.0), act.get(a[3]), a[4], a[5], a[6], (a[7] as Vector3).limit_length(20.0))

## One of my own fighters (or a bot, on the host) went down.
func _on_died(v: Actor, killer: Actor, w: String, head: bool) -> void:
	var from := killer.global_position if killer and killer != v else v.global_position - v.velocity
	var push := (v.global_position - from).normalized()
	if not push.is_finite() or push.length() < 0.1:
		push = Vector3.UP
	var a := [v.aid, v.life, killer.aid if killer else -1, w, head, push]
	Net.tell("died", a)
	_fall(a)

func _on_net_died(a: Array) -> void:
	if not act.has(a[0]) or act[a[0]].life != a[1] or act[a[0]].dead:
		return
	var v: Actor = act[a[0]]
	v.dead = true
	v.hp = 0.0
	v.collision_layer = 0
	v._hit_head.collision_layer = 0
	v._hit_body.collision_layer = 0
	v.stop_dance()
	_fall(a)

func _fall(a: Array) -> void:
	var v: Actor = act[a[0]]
	var killer: Actor = act.get(a[2])
	var head: bool = a[4]
	var force := Weapons.punch(a[3], head)
	v.body.die((a[5] as Vector3).limit_length(1.0) * force[0], head, force[1])
	var self_k := killer == null or killer == v
	var col := Hud.RED if v.team == player.team else Hud.BLUE
	if self_k: v.stats.deaths += 1
	if self_k:
		hud.kill("%s  X  %s" % [v.display, a[3]], col)
	else:
		killer.stats.kills += 1
		v.stats.deaths += 1
		if v.team != killer.team:
			_pay(killer, KINDS[v.get_meta("kind", "grunt")].pts if mode == Modes.SURVIVAL else Purse.KILL)
		hud.kill("%s   [%s]   %s%s" % [killer.display, a[3], v.display, "  (HEADSHOT)" if head else ""], col)
	if v == player:
		if shop: shop.close()
		player.foe = killer if killer else player.foe
	elif v.aid < BOT or killer == player:
		var jokes: Array = Modes.JOKES_HEAD if head else Modes.JOKES
		hud.say((jokes[randi() % jokes.size()] as String % v.display).to_upper(), Hud.W)
	if killer == player and v != player:
		hud.hit_t = 0.5
		hud.hit_col = Hud.RED
		var now := Time.get_ticks_msec() * 0.001
		_streak = _streak + 1 if now - _last_kill < 6.0 else 1
		_last_kill = now
		_style_t = 4.0
		if _streak >= 2:
			hud.say(["", "", "DOUBLE KILL", "TRIPLE KILL", "ABSOLUTE MENACE"][mini(_streak, 4)], Hud.ORG)
			Sfx.play("airhorn", -9.0)
	if mode == Modes.SURVIVAL and v.aid >= BOT:
		_clear_body(v, v.life)
	if not Net.host:
		return
	if killer and killer != v and killer.brain and randf() < 0.75:
		_gloat(killer)
	if not live:
		return
	match mode:
		Modes.GUN_GAME: _judge_gun(v, killer)
		Modes.SURVIVAL:
			if v.aid >= BOT and killer and killer.aid < BOT:
				kills += 1
				points += int(KINDS[v.get_meta("kind", "grunt")].pts) + (50 if head else 0)
				_share_points()
		_: _check_round(a[3])

func _clear_body(v: Actor, life: int) -> void:
	v.set_meta("free", false)
	await _wait(3.0)
	if is_instance_valid(v) and v.life == life:
		v.body.visible = false
		v.set_meta("free", true)

func _gloat(b: Actor) -> void:
	await _wait(0.9)
	if is_instance_valid(b) and not b.dead and b.foes.all(func(f: Actor) -> bool: return f.dead):
		b.wish = Vector3.ZERO
		b.velocity = Vector3.ZERO
		b.dance(Fighter.show_off(b))

# --- what other fighters do -------------------------------------------------------------------------

func _on_action(ev: String, a: Array) -> void:
	if not act.has(a[0]):
		return
	var f: Actor = act[a[0]]
	match ev:
		"shot", "swing":
			var w: Dictionary = Weapons.LIST[clampi(a[1], 0, Weapons.LIST.size() - 1)]
			if ev == "swing":
				f.heavy = bool(a[2])
				Sfx.blade(w.id, f.heavy, false, f.eye())
				f.fired.emit(w)
				return
			f.last_shot = Time.get_ticks_msec() / 1000.0
			var mz: Vector3 = f.body.muzzle() if f.body.visible else f.eye()
			Sfx.shot(w.id, false, mz)
			f.fired.emit(w)
			Fx.burst("muzzle", mz, f.aim())
			Fx.flare(mz, f.aim(), clampf(0.16 + w.kick * 0.05, 0.16, 0.42))
			Fx.flash(mz, Color(1, 0.72, 0.4), 2.6, 7.0)
			var i := 0
			for end: Vector3 in (a[3] as PackedVector3Array).slice(0, 12):
				if not end.is_finite():
					continue
				if i % 3 == 0:
					Fx.tracer(mz, end)
				var d := (end - (a[2] as Vector3)).normalized()
				var h := f.ray(end - d * 0.4, end + d * 0.3, Actor.L_WORLD)
				if h and not h.collider is Barrier:
					Fx.impact(h.position, h.normal, i < 6)
				i += 1
		"rocket":
			var w: Dictionary = Weapons.LIST[clampi(a[1], 0, Weapons.LIST.size() - 1)]
			if not w.has("speed"):
				return
			f.last_shot = Time.get_ticks_msec() / 1000.0
			Sfx.shot(w.id, false, a[2])
			f.fired.emit(w)
			var pr := Projectile.new()
			pr.launch(f, w, a[2], (a[3] as Vector3).normalized())
			Fx.root.add_child(pr)
		"nade":
			Sfx.play_at("pin", a[1], -4.0)
			var g := Grenade.new()
			g.thrower = f
			if a[3]: g.kind = "stun"
			Fx.root.add_child(g)
			g.global_position = a[1]
			g.reset_physics_interpolation()
			g.linear_velocity = (a[2] as Vector3).limit_length(40.0)
		"boom":
			for c in Fx.root.get_children():
				if (c is Projectile and c.owner_actor == f or c is Grenade and c.thrower == f and c.fuse < 0.5) and c.global_position.distance_to(a[1]) < 9.0:
					c.queue_free()
			Fx.boom(a[1])
		"zap":
			for c in Fx.root.get_children():
				if c is Grenade and c.kind == "stun" and c.thrower == f and c.fuse < 0.5: c.queue_free()
			Projectile.zap(a[1], f, true)
		"wall":
			var b := Barrier.new()
			b.wid = a[3]
			Fx.root.add_child(b)
			b.global_transform = Transform3D(Basis(Vector3.UP, a[2]), a[1])
			b.pop()
			_walls[a[3]] = b

func add_wall(b: Barrier, by: Actor) -> void:
	_wall_n += 1
	b.wid = (by.aid + 1) * 100000 + _wall_n
	_walls[b.wid] = b
	Net.tell("wall", [by.aid, b.global_position, b.global_rotation.y, b.wid])

func ask_pickup(i: int, a: Actor) -> void:
	if Net.host:
		on_event("grab", [i, a.aid])
	else:
		Net.tell("grab", [i, a.aid])

# --- positions, 30 times a second ----------------------------------------------------------------------

func _send_state() -> void:
	var mine: Array = act.values().filter(func(a: Actor) -> bool: return not a.remote and not a.dead)
	if mine.is_empty():
		return
	var s := StreamPeerBuffer.new()
	s.put_u32(Time.get_ticks_msec())
	s.put_u8(mine.size())
	for a: Actor in mine:
		s.put_u8(a.aid)
		s.put_u8(a.life & 255)
		for k in 3: s.put_float(a.global_position[k])
		s.put_half(a.yaw)
		s.put_half(a.pitch)
		for k in 3: s.put_half(clampf(a.velocity[k], -90.0, 90.0))
		var f := 0
		for b: bool in [a.is_on_floor(), a.want_walk, a.ads, a.reload_t > 0.0, a.stun_t > 0.0, a.use_t > 0.0 and a.use_kind == "medkit", a.slide_t > 0.12, a.alert or a == player and Input.is_action_pressed("fire")]:
			f = f << 1 | int(b)
		s.put_u8(f)
		s.put_u8(roundi(a.crouch_f * 15.0) << 4 | (a.dancing + 1))
		s.put_u8(a.cur << 4 | a.sight_i(a.cur))
		s.put_u16(clampi(ceili(a.hp), 0, 60000))
		s.put_u8(clampi(roundi(a.shield), 0, 255))
	Net.send_state(s.data_array)

## Returns false when the packet is not valid for that player.
func on_state(d: PackedByteArray, peer: int) -> bool:
	if d.size() < 5 or d.size() != 5 + d[4] * STRIDE:
		return false
	var s := StreamPeerBuffer.new()
	s.data_array = d
	var t := float(s.get_u32())
	var now := float(Time.get_ticks_msec())
	for i in s.get_u8():
		var id := s.get_u8()
		if not act.has(id) or not act[id].remote or (peer != 0 and owner_of(id) != peer):
			return false
		if i == 0:
			# their clock against ours, trusting the fastest packets
			var o := now - t
			var c: float = _clock.get(0 if id >= BOT else id, o)
			c = o if o < c or o > c + 2000.0 else c + (o - c) * 0.004
			_clock[0 if id >= BOT else id] = c
		var q := {t = t, life = s.get_u8(), p = Vector3(s.get_float(), s.get_float(), s.get_float())}
		q.yaw = s.get_half()
		q.pitch = s.get_half()
		q.v = Vector3(s.get_half(), s.get_half(), s.get_half())
		q.f = s.get_u8()
		var cd := s.get_u8()
		q.crouch = (cd >> 4) / 15.0
		q.dance = (cd & 15) - 1
		q.cur = s.get_u8()
		q.hp = float(s.get_u16())
		q.sh = float(s.get_u8())
		if not (q.p as Vector3).is_finite() or not (q.v as Vector3).is_finite() or not is_finite(q.yaw) or not is_finite(q.pitch):
			return false
		var b: Array = _buf[id]
		if q.life != act[id].life & 255 or (not b.is_empty() and b[-1].t >= t):
			continue
		b.append(q)
		if b.size() > 24:
			b.pop_front()
	return true

func _move_remote(a: Actor) -> void:
	var b: Array = _buf[a.aid]
	if a.dead or b.is_empty():
		return
	var seat := 0 if a.aid >= BOT else a.aid
	var at: float = float(Time.get_ticks_msec()) - _clock.get(seat, 0.0) - DELAY
	while b.size() > 2 and b[1].t <= at:
		b.pop_front()
	var x: Dictionary = b[0]
	var y: Dictionary = b[mini(1, b.size() - 1)]
	var k := clampf((at - x.t) / (y.t - x.t), 0.0, 1.0) if y.t > x.t else 1.0
	var p: Vector3 = (x.p as Vector3).lerp(y.p, k)
	if at > y.t:      # nothing new arrived yet: keep going the same way for a moment
		p = y.p + (y.v as Vector3) * minf(at - y.t, 120.0) * 0.001
	var jump := a.global_position.distance_to(p) > 4.0
	a.global_position = p
	if jump:
		a.reset_physics_interpolation()
	a.velocity = (x.v as Vector3).lerp(y.v, k)
	a.yaw = lerp_angle(x.yaw, y.yaw, k)
	a.pitch = lerpf(x.pitch, y.pitch, k)
	a.crouch_f = lerpf(x.crouch, y.crouch, k)
	var q := y if k > 0.5 else x
	a.net_floor = q.f & 128 != 0
	a.want_walk = q.f & 64 != 0
	a.ads = q.f & 32 != 0
	a.alert = q.f & 1 != 0
	a.stun_t = 1.0 if q.f & 8 else 0.0
	var sl: bool = q.f & 2 != 0
	if sl and a.slide_f == 0.0:
		Sfx.play_at("slide%d" % (randi() % 2), p, -5.0)
	a.slide_f = move_toward(a.slide_f, 1.0 if sl else 0.0, 0.1)
	if sl: a.last_noise = Time.get_ticks_msec() / 1000.0
	if sl and _tick % 5 == 0:
		Fx.burst("dust", p + Vector3.UP * 0.08)
	a.hp = q.hp
	a.shield = q.sh
	var cur := clampi(q.cur >> 4, 0, Weapons.LIST.size() - 1)
	var o := int(q.cur) & 15
	if a.cur != cur or a.sight_i(cur) != o:
		a.optics[Weapons.LIST[cur].id] = o
		a.cur = cur
		a.reload_t = 0.0
		a.equip_t = Actor.EQUIP
		a.switched.emit(cur)
	if q.f & 16:
		if a.reload_t <= 0.0:
			a.reload_t = maxf(0.1, a.weapon().reload)
			Sfx.play_at("mag_out", a.eye(), -6.0)
	else:
		a.reload_t = 0.0
	var kind := "medkit" if q.f & 4 else ""
	if kind != "":
		if a.use_kind != kind:
			a.use_kind = kind
			a.use_t = Actor.USE_TIME[kind]
			Sfx.play_at("deploy", a.eye(), -12.0, 1.5)
	else:
		a.use_kind = ""
		a.use_t = 0.0
	if q.dance != a.dancing:
		if q.dance >= 0 and q.dance < Fighter.DANCES.size():
			a.use_t = 0.0
			a.dance(q.dance)
		else:
			a.stop_dance()

## `all`: also the ones of the host's bots, which only matter at the end of a round.
func _send_stats(all := false) -> void:
	for a: Actor in act.values():
		if not a.remote and (a == player or all):
			var s: Dictionary = a.stats
			Net.tell("stats", [a.aid, s.shots, s.hits, s.heads, s.dmg])

func _physics_process(delta: float) -> void:
	_tick += 1
	if over or Net.game != self:
		return
	_shop_tick(delta)
	for a: Actor in act.values():
		if a.remote: _move_remote(a)
	if _tick % (2 if act.size() <= 5 else 3) == 0:
		_send_state()
	if _tick % 120 == 0:
		_send_stats()
	if not _started and not Net.host and _tick % 30 == 0:
		Net.tell("loaded", [Net.me])
	_aim_t -= delta
	if _aim_t <= 0.0:
		_aim_t = 0.35
		_pick_targets()
	_clock_t -= delta
	if Net.host and _started and _clock_t <= 0.0:
		_clock_t = 1.0
		Net.tell("clock", [round_i, live, time_left])
	if not live:
		return
	_age += delta
	if mode == Modes.SURVIVAL:
		time_left = 0.0
		if Net.host: _spawn_wave(delta)
	else:
		time_left -= delta
		if time_left <= 0.0 and Net.host:
			_time_up()
	if rule.has("potato"):
		_potato_t -= delta
		if _potato_t <= 0.0:
			_potato_t = 3.0
			for a: Actor in act.values():
				if not a.remote:
					a.items.grenade = mini(Actor.MAX_ITEMS.grenade, a.items.grenade + 1)
					if a.brain: a.brain.nade_t = minf(a.brain.nade_t, 1.0)
	if _style_t > 0.0:
		_style_t -= delta
		if player.dancing >= 0:
			_style_t = 0.0
			hud.say("STYLE POINTS +100", Color("c77dff"))
			Sfx.play("pickup", -4.0)
			if mode == Modes.SURVIVAL:
				if Net.host: on_event("style", [])
				else: Net.tell("style", [])

# --- people leaving, menus, the end ------------------------------------------------------------------------

func _roster_changed() -> void:
	if not Net.on or not Net.playing:
		return
	for s: int in Net.roster:
		if not act.has(s) and not over:
			_add_late(s)
	for a: Actor in people():
		if Net.roster.has(a.aid) or a == player:
			continue
		hud.kill(a.display + " LEFT THE GAME", Hud.W)
		_drop(a)
		_loaded.erase(a.aid)
		_shopped.erase(a.aid)
		if versus and not squads:
			scores.erase(a.team)
	_update_score()
	if not Net.host or over:
		return
	var sides := {}
	for a: Actor in people(): sides[a.team] = true
	if four and buying: _patch_teams()
	if versus and sides.size() < 2 and not four:
		Net.notice = "THE OTHER TEAM LEFT." if squads and people().size() > 1 else "EVERYONE ELSE LEFT."
		Net.to_lobby()
	else:
		_check_round("")

func _open_pause() -> void:
	if Net.solo:        # nobody else is here: the game really stops
		get_tree().paused = true
		_pause_panel([["RESTART MATCH", Net.start], ["QUIT TO MENU", func() -> void: Net.leave()]])
		return
	player.control = false
	for k in ["want_walk", "want_crouch", "want_jump", "ads"]: player.set(k, false)
	player.wish = Vector3.ZERO
	var more: Array = [["LEAVE GAME", func() -> void: Net.leave("YOU LEFT THE GAME.")]]
	if Net.host:
		more = [["BACK TO THE ROOM (EVERYONE)", Net.to_lobby], ["CLOSE THE ROOM", func() -> void: Net.leave("YOU CLOSED THE ROOM.")]]
	_pause_panel(more, "MENU")

func _resume() -> void:
	super._resume()
	player.control = not Game.args.has("auto")

func _take_controls() -> void:
	player.control = true
	Game.grab(not shop)

## Looking at another window (to send the code, say) stops you, and coming back gives you the controls again.
func _notification(what: int) -> void:
	if player == null or over or _pause or Game.args.has("auto") or Game.args.has("nosave"):
		return
	if Net.solo:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT and hud: _open_pause()
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		player.control = false
		player.wish = Vector3.ZERO
		for k in ["want_walk", "want_crouch", "want_jump", "ads"]: player.set(k, false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_take_controls()

func _end_screen(side: int) -> void:
	over = true
	live = false
	shop_left = 0.0
	if shop: shop.close()
	if _pause:
		_pause.queue_free()
		_pause = null
	if Game.args.has("auto"):
		print("ONLINE END mode=%d side=%d scores=%s level=%s wave=%d kills=%s" % [mode, side, scores, level, wave, people().map(func(a: Actor) -> int: return a.stats.kills)])
	Game.grab(false)
	hud.visible = false
	Engine.time_scale = float(Game.args.get("speed", "1"))
	var win := side == player.team
	var surv := mode == Modes.SURVIVAL
	var record := false
	if surv:
		record = wave > int(Game.cfg.best_wave)
		if record: Game.set_opt("best_wave", wave)
	_net_party(side)
	Sfx.play("win" if win else "lose", -4.0)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var p := UI.panel(30)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	var add := func(t: String, sz: int, c: Color, b := true) -> void:
		var l := UI.label(t, sz, c, b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	if surv:
		add.call("WAVE %d" % wave, 78, Hud.BLUE if win else Hud.RED)
		add.call("%d POINTS TOGETHER" % points, 36, Hud.W)
		add.call("NEW RECORD!" if record else "Your best: wave %d" % Game.cfg.best_wave, 22, Hud.ORG if record else Color(1, 1, 1, 0.6))
	else:
		add.call("DRAW" if side < 0 else ("VICTORY" if win else "DEFEAT"), 78, Hud.W if side < 0 else (Hud.BLUE if win else Hud.RED))
		var who: String = "%s WIN%s   %d  -  %d" % [Fighter.TEAMS[side], "S" if side else "", scores[side], scores[1 - side]] if four and side >= 0 else ("YOUR TEAM WINS" if win else "THE OTHER TEAM WINS") if squads and side >= 0 else act[side].display + " WINS" if versus and act.has(side) else ("%d  -  %d" % score if not versus else "")
		if who != "": add.call(who, 34, Hud.W)
	add.call("%s   /   %s" % [Modes.title(mode), Arena.MAPS[Game.cfg.map].name.capitalize()] + ("   /   " + Game.diff().name.capitalize() if Net.solo else ""), 18, Color(1, 1, 1, 0.6), false)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 22)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rows: Array = [["", "Kills", "Damage", "Accuracy", "Level" if mode == Modes.GUN_GAME else "Rounds" if versus and not squads else "Heads"]]
	var ps := act.values() if four else people()
	ps.sort_custom(func(a: Actor, b: Actor) -> bool: return a.team == player.team if four and a.team != b.team else _value(a) > _value(b))
	for a: Actor in ps:
		var s: Dictionary = a.stats
		rows.append([a.display, s.kills, roundi(s.dmg), "%d%%" % roundi(100.0 * s.hits / maxi(1, s.shots)), _value(a) if mode == Modes.GUN_GAME or (versus and not squads) else s.heads, a.tint])
	for r: Array in rows:
		for i in 5:
			var l := UI.label(str(r[i]), 18 if four else 20, r[5] if r.size() > 5 and i == 0 else Color(0.75, 0.8, 0.86) if r.size() < 6 else Color.WHITE, r.size() > 5)
			l.custom_minimum_size.x = 130 if i == 0 else 66
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER
			g.add_child(l)
	v.add_child(g)
	v.add_child(HSeparator.new())
	add.call(Game.CREDIT, 22, UI.ACC)
	if Net.solo:
		v.add_child(UI.button("REMATCH", Net.start, true))
		v.add_child(UI.button("MAIN MENU", func() -> void: Net.leave()))
	elif Net.host:
		v.add_child(UI.button("PLAY AGAIN", func() -> void:
			if Net.can_start(): Net.start()
			else: Net.to_lobby(), true))
		v.add_child(UI.button("BACK TO THE ROOM", Net.to_lobby))
	else:
		add.call("The host picks what comes next.", 18, Color(1, 1, 1, 0.7), false)
		v.add_child(UI.button("LEAVE", func() -> void: Net.leave("YOU LEFT THE GAME.")))
	var c := UI.centered(p)
	c.anchor_right = 0.5
	root.add_child(c)
	ui.add_child(root)
	if Game.args.has("auto") and Game.args.has("quit"):
		await get_tree().create_timer(1.5, true, false, true).timeout
		Game.quit()

## Winners dance in front, everyone else claps.
func _net_party(side: int) -> void:
	var at: Transform3D = arena.spawns[0]
	var stars: Array = act.values().filter(func(a: Actor) -> bool: return a.team == side and (a.aid < BOT or a.aid == BOT or four))
	var rest: Array = (act.values() if four else people()).filter(func(a: Actor) -> bool: return a not in stars)
	for b in bots:
		if b not in stars + rest: _park(b)
	player.control = false
	if brain2: brain2.set_physics_process(false)
	var i := 0
	for a: Actor in stars + rest:
		if a.brain: a.brain.set_physics_process(false)
		a.resize(1.0)
		a.max_hp = 100.0
		var off: Vector3 = [Vector3.ZERO, Vector3(-1.3, 0, 0.6), Vector3(1.2, 0, 0.7), Vector3(-0.3, 0, 1.5), Vector3(1.0, 0, 1.9), Vector3(-1.6, 0, 2.0), Vector3(2.1, 0, 1.6), Vector3(-2.4, 0, 1.3)][mini(i, 7)]
		_put(a, [at.origin + at.basis * off, at.basis.get_euler().y, a.life + 1])
		a.velocity = Vector3.ZERO
		a.frozen = true
		a.body.first_person = false
		a.body.revive()
		a.dance(Fighter.show_off(a) if a in stars else 6)
		if i > 0: a.body.lights_off()      # one disco light is enough for everybody
		i += 1
	_show_cam = Camera3D.new()
	_show_cam.fov = 48.0
	_show_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_show_cam)
	_show_cam.make_current()
	_show_at = at.origin
	_show_yaw = at.basis.get_euler().y
