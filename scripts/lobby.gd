class_name Lobby extends Control
## "Play with friends": open a room, share its code, choose the game together.

var _box: VBoxContainer
var _name: LineEdit
var _code: LineEdit
var on_close := Callable()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	var p := UI.panel(32)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(640, 0)
	_box.add_theme_constant_override("separation", 9)
	p.add_child(_box)
	add_child(UI.centered(p))
	Net.changed.connect(_draw_all)
	_draw_all()

func _edit(text: String, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.add_theme_font_override("font", Game.font_bold)
	e.add_theme_font_size_override("font_size", 22)
	e.add_theme_stylebox_override("normal", UI.sb(Color(0.1, 0.125, 0.17, 0.95), Color(1, 1, 1, 0.2), 1, 4, 12))
	e.add_theme_stylebox_override("focus", UI.sb(Color(0.1, 0.125, 0.17, 0.0), UI.ACC2, 2, 4, 12))
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return e

func _text(t: String, size := 18, c := Color(0.82, 0.86, 0.92), bold := false) -> Label:
	var l := UI.label(t, size, c, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 640
	_box.add_child(l)
	return l

func _row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_box.add_child(h)
	return h

func _draw_all() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)
	_box.add_child(UI.label("PLAY WITH FRIENDS", 42, UI.ACC))
	if Net.on:
		_room()
	elif Net.busy:
		_text("LOOKING FOR YOUR FRIEND'S ROOM...", 26, Color.WHITE, true)
		_text("This can take a few seconds.")
		_box.add_child(UI.button("CANCEL", func() -> void: Net.leave()))
	else:
		_front()

func _front() -> void:
	if Net.notice != "":
		_text(Net.notice, 20, Color("ff8a7f"), true)
	if not Net.available():
		_text("Online play needs the file godot_iroh.dll next to TangoDuel.exe. Extract the whole zip again.", 20, Color("ff8a7f"), true)
	_text("YOUR NAME", 17, Color(1, 1, 1, 0.6), true)
	_name = _edit(Net.my_name(), "Name")
	_name.max_length = 12
	_name.text_changed.connect(func(t: String) -> void: Game.cfg.name = t)
	_box.add_child(_name)
	_box.add_child(HSeparator.new())
	_text("START A ROOM and send the code to up to 7 friends.")
	var h := UI.button("OPEN A ROOM", func() -> void:
		Game.save_cfg()
		Net.open_room(), true, 28)
	h.disabled = not Net.available()
	_box.add_child(h)
	_box.add_child(HSeparator.new())
	_text("OR JOIN A FRIEND: copy the message they sent you, then press Paste and join.")
	var r := _row()
	_code = _edit("", "Room code")
	_code.text_submitted.connect(_join)
	r.add_child(_code)
	var j := UI.button("PASTE AND JOIN", func() -> void:
		if _code.text.strip_edges() == "":
			_code.text = DisplayServer.clipboard_get().left(400)
		_join(_code.text))
	j.disabled = not Net.available()
	r.add_child(j)
	_text("Players connect directly to each other, so people in your room could see your internet address. Only play with people you trust.", 15, Color(1, 1, 1, 0.5))
	_box.add_child(UI.button("BACK", func() -> void:
		Net.notice = ""
		queue_free()))

func _join(t: String) -> void:
	Game.save_cfg()
	Net.join(t)

func _room() -> void:
	var r := _row()
	var l := UI.label("ROOM CODE   " + Net.code.left(10) + "...", 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	var copy: Button
	copy = UI.button("COPY INVITATION", func() -> void:
		DisplayServer.clipboard_set("Play Tango Duel with me! Open the game, choose PLAY WITH FRIENDS, copy this whole message and press PASTE AND JOIN: " + Net.code)
		copy.text = "COPIED! SEND IT", Net.roster.size() < 2, 20)
	r.add_child(copy)
	var seats: Array = Net.roster.keys()
	seats.sort()
	var q: Dictionary = Net.room
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 3)
	_box.add_child(g)
	if q.mode == Modes.SQUAD:        # the moggers on the left, the brainrots on the right
		var side := [[], []]
		for s: int in seats: side[Net.roster[s].team].append(s)
		for t in 2: g.add_child(UI.label("TEAM " + Fighter.TEAMS[t], 20, Fighter.TEAM_COL[t]))
		for i in Net.SIDE:
			for t in 2: g.add_child(_seat(side[t][i] if i < side[t].size() else -1, Fighter.TEAM_COL[t], "bot"))
	else:
		for i in Net.MAX:
			g.add_child(_seat(seats[i] if i < seats.size() else -1, Net.COLORS[seats[i]] if i < seats.size() else Color.WHITE, "free place"))
	_box.add_child(HSeparator.new())
	var pick := func(title: String, names: Array, cur: int, cb: Callable) -> void:
		var h := _row()
		var t := UI.label(title, 18, Color(1, 1, 1, 0.6))
		t.custom_minimum_size.x = 92
		h.add_child(t)
		if Net.host:
			var ch := UI.choice(names, cur, cb)
			ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for b: Button in ch.get_children():
				b.add_theme_font_size_override("font_size", 16)
			h.add_child(ch)
		else:
			h.add_child(UI.label(names[cur], 21))
	pick.call("GAME", Modes.LIST.map(func(m: Dictionary) -> String: return m.name), q.mode, func(i: int) -> void: Net.set_room("mode", i))
	pick.call("ARENA", Arena.MAPS.map(func(m: Dictionary) -> String: return m.name), q.map, func(i: int) -> void: Net.set_room("map", i))
	if q.mode not in [Modes.SURVIVAL, Modes.SQUAD]:
		pick.call("SIDES", ["EVERYONE ALONE", "TWO TEAMS", "TOGETHER VS BOTS"], q.sides, func(i: int) -> void: Net.set_room("sides", i))
	if q.sides == Net.COOP or q.mode == Modes.SQUAD:
		pick.call("BOTS", Game.DIFFS.map(func(m: Dictionary) -> String: return m.name), q.diff, func(i: int) -> void: Net.set_room("diff", i))
	if Net.host:
		var go := UI.button(("START" if Net.roster.size() > 1 else "START WITH BOTS") if Net.can_start() else "WAITING FOR A FRIEND TO JOIN", Net.start, true, 30)
		go.disabled = not Net.can_start()
		_box.add_child(go)
	else:
		_text("The host starts the game. If one is already running, you drop straight into it.", 20, UI.ACC2, true)
	var end := _row()
	for b: Button in [UI.button("CHANGE FIGHTER", func() -> void: get_tree().current_scene.fighters()), UI.button("CLOSE THE ROOM" if Net.host else "LEAVE", func() -> void: Net.leave())]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end.add_child(b)

## One place in the room: colour, face and name of whoever sits there.
func _seat(s: int, col: Color, empty: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.custom_minimum_size = Vector2(308, 30)
	var c := ColorRect.new()
	c.custom_minimum_size = Vector2(6, 28)
	c.color = col if s >= 0 else Color(1, 1, 1, 0.12)
	h.add_child(c)
	if s < 0:
		h.add_child(UI.label(empty, 18, Color(1, 1, 1, 0.35), false))
		return h
	var who: Dictionary = Net.roster[s]
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/face_%s.png" % Fighter.known(who.wear))
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(30, 30)
	h.add_child(pic)
	h.add_child(UI.label(str(who.name) + ("   (HOST)" if s == 0 else "") + ("   YOU" if s == Net.me else ""), 20))
	return h
