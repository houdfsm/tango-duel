extends Node3D
## Main menu over a live view of the selected arena.

var arena: Arena
var cam: Camera3D
var ui: CanvasLayer
var main: Control
var _t := 0.0
var _maps: Array[Button] = []
var _diffs: Array[Button] = []
var _modes: Array[Button] = []
var _desc: Label
var _mode_desc: Label
var _show_t := 5.0
var _dummy: Actor
var _robot: Fighter
var _who: Button              # the name of your fighter beside him

func _ready() -> void:
	Game.grab(false)
	if (Game.args.has("auto") and not Game.args.has("host") and not Game.args.has("join")) or (Game.args.has("shot") and Game.args.get("scene", "") != "menu"):
		if Game.cfg.mode == Modes.SQUAD: Net.start_solo.call_deferred()
		else: get_tree().change_scene_to_file.call_deferred("res://scenes/match.tscn")
		return
	Sfx.music(true, -8.0)
	Sfx.ambience("")
	cam = Camera3D.new()
	cam.fov = 60
	cam.far = 260
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	ui = CanvasLayer.new()
	add_child(ui)
	_load_map()
	_build()
	Game.settings_changed.connect(func() -> void:
		Game.apply_graphics(arena.env, arena.sun)
		if _robot.look != Game.cfg.skin: _dress(true))
	if Game.args.has("shot"):
		await get_tree().create_timer(2.5).timeout
		get_viewport().get_texture().get_image().save_jpg("%s/menu.jpg" % Game.args.shot, 0.9)
		_credits()
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_jpg("%s/credits.jpg" % Game.args.shot, 0.9)
		main.get_child(-1).queue_free()
		ui.add_child(UI.settings(func() -> void: pass))
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_jpg("%s/settings.jpg" % Game.args.shot, 0.9)
		Game.quit()

func _load_map() -> void:
	if arena:
		arena.queue_free()
		_robot.queue_free()
		_robot = null
		_dummy.queue_free()
		Fx.clear()
	arena = Arena.new(Game.cfg.map)
	add_child(arena)
	Fx.setup(self)
	_dummy = Actor.new()
	add_child(_dummy)
	var at: Transform3D = arena.spawns[0]
	_dummy.spawn(at)
	_dummy.cur = maxi(0, Weapons.index_of(Game.cfg.fav))
	_studio()
	_dress()
	_t = 0.0

## Studio light that touches nothing but the fighter: warm from the front, cool along the edge from behind.
const STUDIO := 1 << 18
func _studio() -> void:
	for l: Array in [[Vector3(-1.3, 2.3, 2.3), Color("ffe9d2"), 1.5], [Vector3(1.5, 1.2, 1.9), Color("cfe0ff"), 0.45], [Vector3(1.4, 2.4, -1.6), Color("a9cfff"), 2.6], [Vector3(-1.7, 1.9, -1.5), Color("ffb879"), 1.6]]:
		var o := OmniLight3D.new()
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 5.0
		o.light_cull_mask = STUDIO
		o.position = Basis(Vector3.UP, _dummy.yaw + PI) * (l[0] as Vector3)
		_dummy.add_child(o)

## The chosen fighter, with the favourite weapon. A new one introduces himself.
func _dress(new := false) -> void:
	if _robot: _robot.queue_free()
	_dummy.stop_dance()
	_robot = Fighter.new(_dummy, Game.cfg.skin)
	add_child(_robot)
	_robot.hold(_dummy.cur)
	for m: VisualInstance3D in _robot.find_children("*", "VisualInstance3D", true, false): m.layers |= STUDIO
	if new:
		_dummy.dance(Fighter.show_off(_dummy))
		_show_t = 6.0
	if _who: _plate()

func _process(delta: float) -> void:
	if cam == null or _dummy == null:
		return
	_t += delta
	# the fighter shows off a dance now and then
	_show_t -= delta
	if _show_t <= 0.0:
		if _dummy.dancing >= 0:
			_dummy.stop_dance()
			_show_t = randf_range(4.0, 7.0)
		else:
			_dummy.dance(Fighter.show_off(_dummy))
			_show_t = randf_range(7.0, 11.0)
	var o := _dummy.global_position
	var a := _dummy.yaw + PI + 0.42 + sin(_t * 0.22) * 0.32
	cam.position = o + Vector3(sin(a) * 2.7, 1.25 + sin(_t * 0.17) * 0.12, cos(a) * 2.7)
	# Aim to the left of the robot so it stands on the right of the screen.
	var to := (o + Vector3.UP * 1.12 - cam.position).normalized()
	cam.basis = Basis.looking_at(to.rotated(Vector3.UP, 0.4), Vector3.UP)

func _build() -> void:
	main = Control.new()
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(main)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.94), Color(0.02, 0.03, 0.05, 0.72), Color(0.02, 0.03, 0.05, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.75])
	gt.gradient = g
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	main.add_child(grad)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 56
	v.offset_right = 640
	v.offset_top = 30
	v.offset_bottom = -26
	v.add_theme_constant_override("separation", 8)
	main.add_child(v)
	var title := UI.label("TANGO DUEL", 86, Color.WHITE)
	title.add_theme_constant_override("line_spacing", -10)
	v.add_child(title)
	v.add_child(UI.label("SOLO OR ONLINE   /   5 GAME MODES   /   5 WAR ZONES   /   v" + str(ProjectSettings.get_setting("application/config/version")), 20, UI.ACC))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var line := func(title: String, names: Array, pick: Callable, into: Array[Button]) -> void:
		v.add_child(UI.label(title, 18, Color(1, 1, 1, 0.6)))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		v.add_child(r)
		for i in names.size():
			var b := UI.button(names[i], func() -> void: pick.call(i), false, 17 if names.size() < 5 else 14)
			b.custom_minimum_size = Vector2(138 if names.size() < 5 else 109, 44)
			for st in ["normal", "hover", "pressed"]:
				b.get_theme_stylebox(st).content_margin_left = 4
				b.get_theme_stylebox(st).content_margin_right = 4
			into.append(b)
			r.add_child(b)
	line.call("GAME MODE", Modes.LIST.map(func(q: Dictionary) -> String: return q.name), _pick_mode, _modes)
	_mode_desc = UI.label("", 18, Color(0.85, 0.88, 0.93), false)
	v.add_child(_mode_desc)
	line.call("ARENA", Arena.MAPS.map(func(q: Dictionary) -> String: return q.name), _pick_map, _maps)
	v.add_child(UI.label("BOT DIFFICULTY", 18, Color(1, 1, 1, 0.6)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for i in Game.DIFFS.size():
		var b := UI.button(Game.DIFFS[i].name, func() -> void: _pick_diff(i), false, 21)
		b.custom_minimum_size = Vector2(138, 44)
		_diffs.append(b)
		h.add_child(b)
	_desc = UI.label("", 18, Color(0.85, 0.88, 0.93), false)
	v.add_child(_desc)
	var play := UI.button("FIGHT", _fight, true, 38)
	play.custom_minimum_size = Vector2(284, 66)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 8)
	v.add_child(two)
	two.add_child(play)
	var friends := UI.button("PLAY WITH FRIENDS", func() -> void: main.add_child(Lobby.new()), false, 25)
	friends.custom_minimum_size = Vector2(284, 66)
	two.add_child(friends)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	v.add_child(r)
	for t: Array in [["FIGHTERS", fighters], ["WEAPONS", _weapons], ["CONTROLS", func() -> void: main.add_child(Controls.new())], ["SETTINGS", func() -> void: main.add_child(UI.settings(func() -> void: pass))], ["CREDITS", _credits], ["QUIT", func() -> void: Game.quit()]]:
		var b := UI.button(t[0], t[1], false, 18)
		b.custom_minimum_size = Vector2(89, 42)
		for st in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(st).content_margin_left = 4
			b.get_theme_stylebox(st).content_margin_right = 4
		r.add_child(b)
	_credit_card()
	_who = UI.button("", fighters, false, 22)
	_who.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_who.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_who.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_who.offset_right = -40
	_who.offset_bottom = -196
	main.add_child(_who)
	_plate()
	main.add_child(Updater.card())
	if Game.cfg.update and Updater.version == "" and Updater._dir != "":
		Updater.check()
	_mark()
	play.grab_focus()
	if Net.on or Net.notice != "":
		main.add_child(Lobby.new())

func _fight() -> void:
	if Game.cfg.mode == Modes.SQUAD: Net.start_solo()
	else: Game.go("res://scenes/match.tscn", Arena.MAPS[Game.cfg.map].name)

func _plate() -> void:
	var c: Color = Fighter.TEAM_COL[Fighter.team_of(Game.cfg.skin)]
	_who.text = "%s   /   CHANGE FIGHTER" % Fighter.name_of(Game.cfg.skin)
	_who.add_theme_color_override("font_color", c.lightened(0.3))
	var box := UI.sb(Color(UI.INK, 0.82), c, 0, 6, 22)
	box.border_width_left = 6
	_who.add_theme_stylebox_override("normal", box)

## The choice of fighters. Everything else makes room, so you see who you pick; also opened from the room with your friends.
func fighters() -> void:
	var s := Skins.new()
	main.visible = false
	s.tree_exited.connect(func() -> void: if is_instance_valid(main): main.visible = true)
	ui.add_child(s)

## The maker's name, big, in the corner of the main screen.
func _credit_card() -> void:
	var p := PanelContainer.new()
	var sb := UI.sb(Color(UI.INK, 0.82), UI.ACC, 0, 6, 22)
	sb.border_width_left = 6
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -40
	p.offset_bottom = -34
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -14)
	p.add_child(v)
	v.add_child(UI.label("THIS GAME WAS CREATED BY", 20, Color(1, 1, 1, 0.75)))
	v.add_child(UI.label("TANGO", 88, UI.ACC))
	main.add_child(p)

func _mark() -> void:
	for i in _modes.size():
		_sel(_modes[i], i == Game.cfg.mode, Modes.LIST[i].col)
	_mode_desc.text = Modes.LIST[Game.cfg.mode].desc
	if Game.cfg.mode == Modes.SURVIVAL and Game.cfg.best_wave > 0:
		_mode_desc.text += "  Best: wave %d." % Game.cfg.best_wave
	for i in _maps.size():
		_sel(_maps[i], i == Game.cfg.map, Arena.MAPS[i].col)
	for i in _diffs.size():
		_sel(_diffs[i], i == Game.cfg.diff, Game.DIFFS[i].color)
	_desc.text = Game.diff().desc

func _sel(b: Button, on: bool, c: Color) -> void:
	b.add_theme_stylebox_override("normal", UI.sb(Color(c.darkened(0.68), 0.95) if on else Color(0.1, 0.125, 0.17, 0.85), c if on else Color(1, 1, 1, 0.1), 2 if on else 1, 4, 4))
	b.add_theme_color_override("font_color", c.lightened(0.45) if on else Color(0.78, 0.82, 0.88))

func _pick_map(i: int) -> void:
	if i == Game.cfg.map:
		return
	Game.cfg.map = i
	Game.save_cfg()
	_mark()
	_load_map()

func _pick_mode(i: int) -> void:
	Game.cfg.mode = i
	Game.save_cfg()
	_mark()

func _pick_diff(i: int) -> void:
	Game.cfg.diff = i
	Game.save_cfg()
	_mark()

func _popup(title: String) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(UI.dim())
	var p := UI.panel(36)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(600, 0)
	v.add_theme_constant_override("separation", 7)
	p.add_child(v)
	v.add_child(UI.label(title, 42, UI.ACC))
	root.add_child(UI.centered(p))
	main.add_child(root)
	v.set_meta("root", root)
	return v

func _close(v: VBoxContainer) -> void:
	v.add_child(UI.button("BACK", func() -> void: (v.get_meta("root") as Node).queue_free(), true))

func _weapons() -> void:
	var a := Armory.new()
	a.done.connect(func() -> void:
		_dummy.cur = maxi(0, Weapons.index_of(Game.cfg.fav))
		_robot.hold(_dummy.cur))
	main.add_child(a)

func _credits() -> void:
	var v := _popup("CREDITS")
	var add := func(t: String, s: int, c: Color, b := true) -> void:
		var l := UI.label(t, s, c, b)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	add.call("GAME CREATED BY", 22, Color(1, 1, 1, 0.65))
	add.call("TANGO", 104, Color.WHITE)
	add.call("Made with Godot Engine 4.8", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Fighters: Tango, with bodies and dances from Microsoft Rocketbox (MIT)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Weapons: Tango Arms, Stein Indie, 3dmodelscc0, OpenGameArt (CC0)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Textures, skies and props: Poly Haven (CC0)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Footsteps: Fantozzi, Corsica_S (CC0)   /   Online: Godot Iroh (MIT)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Guns: The Free Firearm Sound Library   /   Voices: owstu, Alivvie (CC0)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Typeface: Rajdhani, Indian Type Foundry (OFL)", 20, Color(0.85, 0.88, 0.93), false)
	add.call("Thanks for playing.", 20, UI.ACC)
	_close(v)
