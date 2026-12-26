extends Node
## Online play. One player hosts, friends join with the room code. The host runs the rules and the bots,
## every player runs their own fighter. Players connect to each other directly (Iroh finds the way
## through home routers); there is no game server.

signal changed                  # somebody came, left, or the host changed the settings

const MAX := 8
const SIDE := 4                 # fighters on each side of 4 vs 4
## What a guest may report. Everything else only the host decides.
const FROM_GUEST := ["shot", "swing", "rocket", "nade", "boom", "zap", "wall", "absorb", "hurt", "died", "grab", "stats", "style", "loaded", "ready"]
const COLORS := [Color("46c3ff"), Color("ffa63d"), Color("6be58f"), Color("e07dff"), Color("ffe14d"), Color("ff7f9c"), Color("5ff0e0"), Color("c9c9d6")]
## Everyone alone, two teams, or all together against the bots.
enum { ALONE, TEAMS, COOP }

var on := false                 # in a room
var host := false
var me := 0                     # my seat, 0 is the host
var code := ""
var roster := {}                # seat -> {name, peer, team, skin: what they chose, wear: what they play as}
var room := {mode = 0, map = 0, diff = 1, sides = 0}
var playing := false
var solo := false               # 4 vs 4 alone with bots: a room nobody else can enter
var game: Node                  # the running online match
var busy := false               # connecting
var notice := ""                # shown in the menu: why the last game ended
var _own := {}
var _wait := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_disconnected.connect(_on_gone)
	# the skin travels with the name, so rooms of other versions still understand the greeting and can say no
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, my_name() + "\n" + Game.cfg.skin, version()))
	multiplayer.connection_failed.connect(func() -> void: leave("COULD NOT JOIN. CHECK THE CODE, AND THAT YOUR FRIEND'S ROOM IS STILL OPEN."))
	multiplayer.server_disconnected.connect(func() -> void: leave("THE HOST CLOSED THE ROOM."))
	_from_args.call_deferred()

## TangoDuel.exe -- --host   or   TangoDuel.exe -- --join=CODE
func _from_args() -> void:
	if Game.args.has("join"):
		join(Game.args.join)
	elif Game.args.has("host"):
		open_room()
		print("ROOM ", code)
		while Game.args.has("auto") and on and not playing:
			await get_tree().create_timer(1.0).timeout
			if roster.size() > 1:
				start()

func version() -> String:
	return ProjectSettings.get_setting("application/config/version")

func available() -> bool:
	return ClassDB.class_exists("IrohServer") or Game.args.has("enet")

static func clean(s: String) -> String:
	var r := ""
	for c in s.strip_edges():
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			r += c
	return r.left(12)

func my_name() -> String:
	if clean(Game.cfg.name) == "":
		Game.cfg.name = "PLAYER%d" % randi_range(10, 99)
	return clean(Game.cfg.name).to_upper()

# --- rooms -----------------------------------------------------------------------

func open_room() -> void:
	leave()
	notice = ""
	var p: MultiplayerPeer
	if Game.args.has("enet"):       # tests on one computer
		p = _test_peer()
		if p.create_server(int(Game.args.enet), 8) != OK:
			p = null
	else:
		p = ClassDB.class_call_static("IrohServer", "start")
	if p == null:
		notice = "COULD NOT OPEN A ROOM. CHECK YOUR INTERNET CONNECTION."
		changed.emit()
		return
	multiplayer.multiplayer_peer = p
	code = "test" if Game.args.has("enet") else str(p.call("connection_string"))
	on = true
	host = true
	me = 0
	_enter_first()
	changed.emit()

func _enter_first() -> void:
	roster = {0: {name = my_name(), peer = 1, team = 0, skin = Game.cfg.skin, wear = Game.cfg.skin}}
	room = {mode = Game.cfg.mode, map = Game.cfg.map, diff = Game.cfg.diff, sides = ALONE}
	_fix_sides()

## Some modes only work one way.
func _fix_sides() -> void:
	if room.mode == Modes.SURVIVAL: room.sides = COOP
	elif room.mode == Modes.SQUAD: room.sides = TEAMS

## 4 vs 4 without friends. It is the same match as online, and bots take all the free places.
func start_solo() -> void:
	leave()
	notice = ""
	on = true
	host = true
	solo = true
	me = 0
	_enter_first()
	start()

## Finds the code in whatever was pasted, even a whole message.
static func find_code(s: String) -> String:
	var r := RegEx.create_from_string("(?<![A-Za-z0-9_-])[A-Za-z0-9_-]{43}(?![A-Za-z0-9_-])").search(s)
	return r.get_string() if r else ""

func join(text: String) -> void:
	leave()
	notice = ""
	var p: MultiplayerPeer
	if Game.args.has("enet"):
		p = _test_peer()
		p.create_client("127.0.0.1", int(Game.args.enet))
	else:
		code = find_code(text)
		if code == "":
			notice = "THAT IS NOT A ROOM CODE. ASK YOUR FRIEND TO PRESS COPY AND SEND IT AGAIN."
			changed.emit()
			return
		p = ClassDB.class_call_static("IrohClient", "network_connect", code)
	busy = true
	_wait = 30.0
	multiplayer.multiplayer_peer = p
	changed.emit()

func leave(why := "") -> void:
	var was := playing
	busy = false
	on = false
	host = false
	playing = false
	solo = false
	roster = {}
	code = ""
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_give_back()
	if why != "":
		notice = why
	if was:
		Game.go("res://scenes/menu.tscn")
	changed.emit()

func _process(delta: float) -> void:
	if busy:
		_wait -= delta
		if _wait <= 0.0:
			leave("NO ANSWER. CHECK THE CODE, AND THAT YOUR FRIEND'S ROOM IS STILL OPEN.")

@rpc("any_peer", "reliable")
func _hello(who: String, ver: String) -> void:
	if not host:
		return
	var peer := multiplayer.get_remote_sender_id()
	var no := ""
	if ver.left(16) != version():
		no = "YOU HAVE DIFFERENT VERSIONS OF THE GAME. CLOSE IT AND OPEN IT AGAIN: IT UPDATES BY ITSELF."
	elif roster.size() >= MAX:
		no = "THE ROOM IS FULL (%d PLAYERS)." % MAX
	for q in roster.values():
		if q.peer == peer:
			return
	if no != "":
		_sorry.rpc_id(peer, no)
		return
	var seat := 1
	while roster.has(seat):
		seat += 1
	var said := who.left(80).split("\n")
	var n := clean(said[0]).to_upper()
	var skin := Fighter.known(said[1] if said.size() > 1 else "")
	roster[seat] = {name = n if n != "" else "PLAYER%d" % (seat + 1), peer = peer, team = 0, skin = skin, wear = skin}
	_seat_in(seat, roster.keys())
	_welcome.rpc_id(peer, seat)
	_share()
	if playing and not (game and game.over):      # straight into the game that is running
		_start.rpc_id(peer, room)

@rpc("authority", "reliable")
func _welcome(seat: int) -> void:
	me = seat
	on = true
	busy = false

@rpc("authority", "reliable")
func _sorry(why: String) -> void:
	leave(why.left(120))

@rpc("authority", "reliable")
func _lobby(r: Dictionary, s: Dictionary) -> void:
	roster = r
	_take_room(s)
	changed.emit()

func _take_room(s: Dictionary) -> void:
	room = {mode = clampi(s.mode, 0, Modes.LIST.size() - 1), map = clampi(s.map, 0, Arena.MAPS.size() - 1), diff = clampi(s.diff, 0, 3), sides = clampi(s.sides, 0, 2)}

func _share() -> void:
	if not playing: _line_up()
	_lobby.rpc(roster, room)
	changed.emit()

func set_room(k: String, v: Variant) -> void:
	room[k] = v
	_fix_sides()
	_share()

# --- who plays as whom ----------------------------------------------------------------

## Another fighter for yourself, while everybody is still in the room.
func set_skin(id: String) -> void:
	if host:
		_wear_skin(0, id)
	elif on:
		_will_wear.rpc_id(1, id)

@rpc("any_peer", "reliable")
func _will_wear(id: String) -> void:
	if not host:
		return
	for s: int in roster:
		if roster[s].peer == multiplayer.get_remote_sender_id():
			_wear_skin(s, id)

func _wear_skin(s: int, id: String) -> void:
	roster[s].skin = Fighter.known(id)
	_share()

## Gives everybody their side, in the order they came in.
func _line_up() -> void:
	var seats: Array = roster.keys()
	seats.sort()
	for i in seats.size():
		_seat_in(seats[i], seats.slice(0, i))

## The side of one player, looking at the ones who already have theirs. In 4 vs 4 your fighter decides it;
## when that side is full, you play as somebody from the other one for this match.
func _seat_in(s: int, others: Array) -> void:
	var q: Dictionary = roster[s]
	q.wear = q.skin
	var n := [0, 0]
	var used := []
	for o: int in others:
		if o == s: continue
		n[roster[o].team] += 1
		used.append(roster[o].wear)
	if room.mode != Modes.SQUAD:
		q.team = 0 if n[0] <= n[1] else 1
		return
	q.team = Fighter.team_of(q.skin)
	if n[q.team] >= SIDE:
		q.team = 1 - q.team
		q.wear = Fighter.unused(q.team, used)[0]

func _on_gone(peer: int) -> void:
	if not host:
		return
	for seat: int in roster.keys():
		if roster[seat].peer == peer:
			roster.erase(seat)
			_share()

func _test_peer() -> ENetMultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	p.peer_connected.connect(func(id: int) -> void: p.get_peer(id).set_timeout(0, 90000, 90000))
	return p

func can_start() -> bool:
	return host and (roster.size() > 1 or room.sides == COOP or room.mode == Modes.SQUAD)

func start() -> void:
	if can_start():
		_line_up()
		_share()
		_start.rpc(room)
		_start(room)

@rpc("authority", "reliable")
func _start(s: Dictionary) -> void:
	_take_room(s)
	playing = true
	if _own.is_empty():
		_own = {mode = Game.cfg.mode, map = Game.cfg.map, diff = Game.cfg.diff}
	for k: String in ["mode", "map", "diff"]:
		Game.cfg[k] = room[k]
	Game.go("res://scenes/online.tscn", Arena.MAPS[room.map].name)

func to_lobby() -> void:
	if host and playing:
		_back.rpc()
		_back()

@rpc("authority", "reliable")
func _back() -> void:
	playing = false
	_give_back()
	Game.go("res://scenes/menu.tscn")

## The room's choices are only borrowed: your own menu settings come back afterwards.
func _give_back() -> void:
	for k: String in _own:
		Game.cfg[k] = _own[k]
	_own = {}

# --- during a match -----------------------------------------------------------------

func peer_of(seat: int) -> int:
	return roster[seat].peer if roster.has(seat) else 0

## The host decides something: it happens everywhere, here included.
func cast(ev: String, a: Array) -> void:
	_down.rpc(ev, a)
	if game:
		game.on_event(ev, a)

## Something one of my fighters did: everybody else sees it.
func tell(ev: String, a: Array) -> void:
	if host:
		_down.rpc(ev, a)
	elif on:
		_up.rpc_id(1, ev, a)

@rpc("any_peer", "reliable")
func _up(ev: String, a: Array) -> void:
	if not host or game == null or ev not in FROM_GUEST:
		return
	var peer := multiplayer.get_remote_sender_id()
	if not game.allowed(peer, ev, a):
		return
	if ev in ["hurt", "grab", "style", "loaded"]:      # only the host, or one other player, needs these
		if ev == "hurt" and game.owner_of(a[0]) != 1:
			_down.rpc_id(game.owner_of(a[0]), ev, a)
			return
	else:
		for q in roster.values():
			if q.peer != peer and q.peer != 1:
				_down.rpc_id(q.peer, ev, a)
	game.on_event(ev, a)

@rpc("authority", "reliable")
func _down(ev: String, a: Array) -> void:
	if game:
		game.on_event(ev, a)

func to_peer(peer: int, ev: String, a: Array) -> void:
	_down.rpc_id(peer, ev, a)

func send_state(d: PackedByteArray) -> void:
	if host:
		_state_down.rpc(d)
	elif on:
		_state_up.rpc_id(1, d)

@rpc("any_peer", "unreliable", "call_remote", 1)
func _state_up(d: PackedByteArray) -> void:
	if not host or game == null:
		return
	var peer := multiplayer.get_remote_sender_id()
	if game.on_state(d, peer):
		for q in roster.values():
			if q.peer != peer and q.peer != 1:
				_state_down.rpc_id(q.peer, d)

@rpc("authority", "unreliable", "call_remote", 1)
func _state_down(d: PackedByteArray) -> void:
	if game:
		game.on_state(d, 0)
