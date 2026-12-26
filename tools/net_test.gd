extends SceneTree
## Several copies on one computer play a match by themselves.
## Host:  godot --headless --path . -s tools/net_test.gd -- --enet=7801 --auto --quit --people=2 --mode=0 --sides=0 --rounds=2
## Guest: the same with --guest
## With --shop everybody really opens the shop, buys something and presses READY.
## With --late=SECONDS the last guest joins that much later, with --quitter=SECONDS the first guest leaves then.
## With --mix everybody picks another fighter (4 vs 4, --mode=4).
## With --code=FILE instead of --enet they meet over the internet, using a real room code.
var t0 := 0

func _init() -> void:
	await process_frame
	var Net: Node = root.get_node("Net")
	var args: Dictionary = root.get_node("Game").args
	var tag := "GUEST" if args.has("guest") else "HOST"
	t0 = Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless": Engine.max_fps = 30      # many copies share one computer
	var ppl := int(args.get("people", "2"))
	var seat := int(args.get("guest", "0"))
	if args.has("mix"):
		root.get_node("Game").cfg.skin = ["tralalero", "marlo", "triplet", "clavicle", "marlo", "elchico", "cappuccina", "mewtiful"][seat]
	if args.has("guest"):
		await create_timer(2.5 + seat * 0.4 + (float(args.late) if args.has("late") and seat == ppl - 1 else 0.0)).timeout
		if args.has("code"):
			while not FileAccess.file_exists(args.code): await create_timer(0.2).timeout
			await create_timer(2.0).timeout
			Net.join(FileAccess.get_file_as_string(args.code))
		else:
			Net.join("")
	else:
		Net.open_room()
		if args.has("code"):
			var w := FileAccess.open(args.code, FileAccess.WRITE)
			w.store_string("Join me: " + Net.code)
			w.close()
		if args.has("sides"): Net.set_room("sides", int(args.sides))
		while Net.roster.size() < ppl - int(args.has("late")) and _s() < 25: await process_frame
		await create_timer(0.5).timeout
		Net.start()
	while Net.game == null and _s() < 80: await process_frame
	if Net.game == null:
		print(tag, " FAIL no game started: ", Net.notice)
		quit(1)
		return
	var g: Node = Net.game
	print(tag, " seat=", Net.me, " in game after ", _s(), "s, fighters=", g.act.size())
	var stop := float(args.get("time", "75"))
	var jumps := 0
	var shops := 0
	var worst := 0.0
	var walked := 0.0
	var was: Vector3 = g.player.global_position
	var last := {}
	var leave_at := float(args.get("leave", "999"))
	if args.has("quitter") and seat == 1: leave_at = float(args.quitter)
	var sizes := []       # fighters on each side whenever a round goes live
	var was_live := false
	if args.has("lv") and Net.host:      # gun game: start near the end
		while not g.live: await physics_frame
		for id: int in g.level: g.level[id] = int(args.lv)
		Net.cast("levels", [g.level, -1, 0])
	while _s() < stop and is_instance_valid(g) and not g.over:
		await physics_frame
		if not is_instance_valid(g): break
		if g.live and not was_live and g.mode == 4: sizes.append("%d:%d" % [g.squad(0).filter(func(a: Node) -> bool: return not a.dead).size(), g.squad(1).filter(func(a: Node) -> bool: return not a.dead).size()])
		was_live = g.live
		if g.shop and g.shop.left < 29.0 - Net.me:       # one after the other
			for i in [0, 1, 2, 9, 4, 3]:
				if g.shop.purse.buy_gun(i): break
			shops += 1
			g.shop.close()
		if not Net.playing:
			args.erase("auto")
			break
		for a: Node in g.act.values():
			if a.remote and not a.dead and g.live:
				var k := [a.life, a.global_position]
				if last.has(a.aid) and last[a.aid][0] == a.life:
					var d: float = last[a.aid][1].distance_to(a.global_position)
					worst = maxf(worst, d)
					if d > 1.0: jumps += 1
				last[a.aid] = k
			else:
				last.erase(a.aid)
		var step: float = g.player.global_position.distance_to(was)
		if step < 1.0: walked += step
		was = g.player.global_position
		if _s() > leave_at:
			print(tag, " leaves now")
			args.erase("auto")
			Net.leave("BYE")
			break
	if is_instance_valid(g):
		print(tag, " t=%.0f over=%s round=%d wave=%d scores=%s level=%s kills=%s jumps=%d worst=%.2fm me: frozen=%s dead=%s walked=%.0fm shops=%d money=%s guns=%s sides=%s people=%s" % [_s(), g.over, g.round_i, g.wave, g.scores, g.level, g.people().map(func(a: Node) -> int: return a.stats.kills), jumps, worst, g.player.frozen, g.player.dead, walked, shops, g.purses[g.player].money if g.purses.has(g.player) else -1, g.player.allowed, sizes, g.people().map(func(a: Node) -> String: return "%s/%s/%d" % [a.display, a.get_meta("look"), a.team])])
	else:
		print(tag, " match closed: on=", Net.on, " notice=", Net.notice)
	if args.has("pics"):
		await create_timer(2.5).timeout
		_next = 0.0
		_shots = 7
		await _pics()
	if args.has("again") and Net.on:      # back to the room, then a second game
		if Net.host:
			await create_timer(2.0).timeout
			Net.to_lobby()
			await create_timer(4.0).timeout
			print(tag, " room again: people=", Net.roster.size())
			Net.set_room("mode", 1)
			Net.start()
		await create_timer(12.0).timeout
		print(tag, " second game: ", Net.game != null, " mode=", Net.game.mode if Net.game else -1, " live=", Net.game.live if Net.game else false)
	await create_timer(6.0).timeout
	root.get_node("Game").quit()

func _s() -> float:
	if root.get_node("Game").args.has("pics") and is_instance_valid(root.get_node("Net").game):
		_pics()
	return (Time.get_ticks_msec() - t0) / 1000.0

var _shots := 0
var _next := 14.0
func _pics() -> void:
	var t := (Time.get_ticks_msec() - t0) / 1000.0
	if t < _next or _shots > 7: return
	_next = t + 5.0
	_shots += 1
	var n := _shots
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s%d.jpg" % [root.get_node("Game").args.pics, n], 0.9)
