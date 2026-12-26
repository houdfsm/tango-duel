class_name Armory extends Control
## The weapon screen. From the main menu: look at every gun, choose its sight and your favourite.
## Before a round (with a purse): spend your money.

signal done
var purse: Purse
var who: Actor
var left := 0.0               # seconds of buying time
var note := ""                # online: how many are ready
var _sel := 0
var _cards: Array[Button] = []
var _money: Label
var _clock: Label
var _name: Label
var _info: Label
var _bars := {}
var _kill: Label
var _sights: HBoxContainer
var _act: Button
var _gear: Array[Button] = []
var _ready_b: Button
var _view: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _gun: Node3D
var _turn := 0.0
var _tilt := 0.0
var _hold := 0.0
var _over := false
static var _pics := {}

func _init(p: Purse = null, a: Actor = null, secs := 0.0) -> void:
	purse = p
	who = a
	left = secs

static func release() -> void:
	_pics.clear()

static func picture(i: int) -> Texture2D:
	var id: String = Weapons.LIST[i].id
	if not _pics.has(id):
		_pics[id] = load("res://assets/ui/%s.png" % id)
	return _pics[id]

func _optics() -> Dictionary:
	return who.optics if who else Game.cfg.optics

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if purse: purse.fresh.clear()
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.02, 0.03, 0.9 if purse else 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]: m.add_theme_constant_override("margin_" + s, 40)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	_head(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	h.add_child(g)
	for i in Weapons.LIST.size():
		g.add_child(_card(i))
	_detail(h)
	_foot(v)
	_sel = Weapons.index_of(Game.cfg.fav) if Weapons.index_of(Game.cfg.fav) >= 0 else 0
	_pick(_sel)

func _head(v: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	var t := UI.label("BUY YOUR WEAPONS" if purse else "WEAPONS", 44, UI.ACC)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_clock = UI.label("", 26, Color(1, 1, 1, 0.75))
	h.add_child(_clock)
	_money = UI.label("", 44, Hud.GRN)
	_money.visible = purse != null
	h.add_child(_money)

func _card(i: int) -> Button:
	var w: Dictionary = Weapons.LIST[i]
	var b := UI.button("", func() -> void:
		if _sel == i and purse: _buy(i)
		else: _pick(i))
	b.custom_minimum_size = Vector2(172, 110)
	var pic := TextureRect.new()
	pic.texture = picture(i)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 12
	pic.offset_right = -12
	pic.offset_top = 16
	pic.offset_bottom = -26
	b.add_child(pic)
	var n := UI.label(w.name, 17, Color.WHITE)
	n.position = Vector2(10, 84)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(n)
	var k := UI.label(str((i + 1) % 10) if i < 10 else "", 15, Color(1, 1, 1, 0.45))
	k.position = Vector2(10, 4)
	b.add_child(k)
	var c := UI.label("", 17, Hud.GRN)
	c.name = "price"
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.offset_right = -10
	c.offset_top = 3
	b.add_child(c)
	_cards.append(b)
	return b

func _detail(h: HBoxContainer) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	h.add_child(v)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.y = 200
	box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_turn += e.relative.x * 0.01
			_tilt = clampf(_tilt + e.relative.y * 0.006, -0.7, 0.7)
			_hold = 3.0)
	v.add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.physics_object_picking = false
	box.add_child(_view)
	stage(_view)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 26.0
	_cam.near = 0.02
	_view.add_child(_cam)
	_cam.make_current()
	var top := HBoxContainer.new()
	v.add_child(top)
	_name = UI.label("", 36)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	_kill = UI.label("", 18, UI.ACC)
	top.add_child(_kill)
	_info = UI.label("", 18, Color(0.8, 0.84, 0.9), false)
	v.add_child(_info)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 3)
	v.add_child(g)
	for s in ["DAMAGE", "FIRE RATE", "RANGE", "CONTROL", "MAGAZINE", "SPEED"]:
		var r := HBoxContainer.new()
		var l := UI.label(s, 16, Color(1, 1, 1, 0.6), false)
		l.custom_minimum_size.x = 84
		r.add_child(l)
		var p := ProgressBar.new()
		p.show_percentage = false
		p.max_value = 1.0
		p.custom_minimum_size = Vector2(140, 9)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_theme_stylebox_override("background", UI.sb(Color(1, 1, 1, 0.1), Color.TRANSPARENT, 0, 2, 0))
		p.add_theme_stylebox_override("fill", UI.sb(UI.ACC, Color.TRANSPARENT, 0, 2, 0))
		r.add_child(p)
		var n := UI.label("", 16)
		n.custom_minimum_size.x = 34
		r.add_child(n)
		_bars[s] = [p, n]
		g.add_child(r)
	_sights = HBoxContainer.new()
	_sights.add_theme_constant_override("separation", 6)
	_sights.custom_minimum_size.y = 38
	v.add_child(_sights)
	_act = UI.button("", func() -> void: _buy(_sel) if purse else _favourite(), true, 26)
	v.add_child(_act)

## A small photo studio: dark, with a bright edge along the metal.
static func stage(view: SubViewport) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.058, 0.07)
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.75, 0.82, 0.95)
	sm.sky_horizon_color = Color(0.2, 0.22, 0.26)
	sm.ground_bottom_color = Color(0.03, 0.03, 0.035)
	sm.ground_horizon_color = Color(0.12, 0.12, 0.13)
	sm.sun_angle_max = 0.0
	var s := Sky.new()
	s.sky_material = sm
	s.radiance_size = Sky.RADIANCE_SIZE_64
	e.sky = s
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.25
	we.environment = e
	view.add_child(we)
	for q: Array in [[Vector3(-0.7, -0.8, -0.5), Color(1.0, 0.95, 0.86), 2.0], [Vector3(0.7, -0.25, 0.9), Color(0.62, 0.76, 1.0), 0.9], [Vector3(-0.2, 0.5, -0.9), Color(1.0, 0.65, 0.4), 0.35]]:
		var l := DirectionalLight3D.new()
		l.light_color = q[1]
		l.light_energy = q[2]
		l.basis = Basis.looking_at((q[0] as Vector3).normalized(), Vector3.UP)
		view.add_child(l)

## Box around everything visible in a weapon, in its own space.
static func bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D.IDENTITY
		var c: Node = m
		while c != n:
			x = (c as Node3D).transform * x
			c = c.get_parent()
		var b := x * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _foot(v: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	if purse:
		for g: Dictionary in Purse.GEAR:
			var b := UI.button("", func() -> void:
				if purse.buy_gear(who, g): Sfx.play("shield_up" if g.has("amount") else "pickup", -4.0)
				else: Sfx.play("empty", -4.0)
				_paint())
			b.custom_minimum_size = Vector2(188, 70)
			var pic := TextureRect.new()
			pic.texture = load("res://assets/ui/%s.png" % g.pic)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.position = Vector2(8, 8)
			pic.size = Vector2(56, 54)
			if g.id == "light": pic.modulate = Color(1, 1, 1, 0.6)
			b.add_child(pic)
			var y := 5.0
			for q: Array in [["title", 17, Color.WHITE], ["have", 14, Color(1, 1, 1, 0.6)], ["price", 16, Hud.GRN]]:
				var l := UI.label(g.name if q[0] == "title" else "", q[1], q[2])
				l.name = q[0]
				l.position = Vector2(74, y)
				b.add_child(l)
				y += 19.0
			for c: Control in b.get_children(): c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_gear.append(b)
			h.add_child(b)
	else:
		var l := UI.label("Drag the weapon to turn it. In Duel and Survival you buy your weapons before each round.", 18, Color(1, 1, 1, 0.6), false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
	_ready_b = UI.button("READY" if purse else "BACK", close, true, 28)
	_ready_b.custom_minimum_size = Vector2(140, 52)
	_ready_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if purse else Control.SIZE_SHRINK_END
	h.add_child(_ready_b)

func _pick(i: int) -> void:
	_sel = i
	var w: Dictionary = Weapons.LIST[i]
	if _gun:
		_gun.queue_free()
	_show_gun()
	_name.text = w.name
	_info.text = w.info
	var per: float = w.dmg * w.pel
	if w.has("fatal"): _kill.text = "ONE SHOT TO THE HEAD KILLS"
	elif w.id == "katana": _kill.text = "THE HEAVY STRIKE KILLS"
	elif w.id == "knife": _kill.text = "A STAB IN THE BACK KILLS"
	elif w.id == "shotgun": _kill.text = "ONE SHOT KILLS UP CLOSE"
	elif w.kind == "rocket": _kill.text = "ONE ROCKET KILLS"
	else: _kill.text = "HEAD %d   /   BODY %d" % [roundi(w.dmg * w.head), roundi(w.dmg)]
	var set_bar := func(k: String, f: float, t: String) -> void:
		(_bars[k][0] as ProgressBar).value = clampf(f, 0.04, 1.0)
		(_bars[k][1] as Label).text = t
	set_bar.call("DAMAGE", per / 120.0, str(roundi(per)))
	set_bar.call("FIRE RATE", w.rpm / 850.0, str(int(w.rpm)))
	set_bar.call("RANGE", minf(1.0, w.r1 / 100.0), "%dm" % int(w.r1))
	set_bar.call("CONTROL", 1.0 - w.kick / 5.0, "")
	set_bar.call("MAGAZINE", w.mag / 32.0, str(w.mag) if w.mag > 0 else "-")
	set_bar.call("SPEED", (w.move - 0.72) / 0.5, "%.1f" % (Actor.RUN * w.move))
	for c in _sights.get_children():
		c.queue_free()
	var f: Array = Weapons.FITS[w.id]
	if f.size() > 1:
		_sights.add_child(UI.label("SIGHT", 17, Color(1, 1, 1, 0.6)))
		var ch := UI.choice(f.map(func(o: int) -> String: return Weapons.SIGHTS[o].name), f.find(Weapons.fit(i, _optics().get(w.id, -1))), func(k: int) -> void:
			_optics()[w.id] = f[k]
			Game.cfg.optics = _optics().duplicate()
			Game.save_cfg()
			_gun.queue_free()
			_show_gun())
		ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for b: Button in ch.get_children():
			b.add_theme_font_size_override("font_size", 16)
		_sights.add_child(ch)
	_paint()

func _show_gun() -> void:
	var w := Weapons.build(_sel, _optics().get(Weapons.LIST[_sel].id, -1))
	_gun = w.node
	var b := bounds(_gun)
	_gun.position = -b.get_center()
	_pivot.add_child(_gun)
	_cam.position = Vector3(maxf(b.size.z * 1.12, 0.5), 0, 0)
	_cam.look_at(Vector3.ZERO)

func _buy(i: int) -> void:
	if purse.give_back(i) or purse.buy_gun(i):
		Sfx.play("bolt", -8.0)
	else:
		Sfx.play("empty", -4.0)
	_paint()

func _favourite() -> void:
	Game.set_opt("fav", Weapons.LIST[_sel].id)
	Sfx.play("bolt", -8.0)
	_paint()

func _paint() -> void:
	for i in _cards.size():
		var w: Dictionary = Weapons.LIST[i]
		var own := purse != null and i in purse.guns
		var fav: bool = Game.cfg.fav == w.id
		var c: Label = _cards[i].get_node("price")
		var short: bool = purse != null and not own and w.price > purse.money
		c.text = ("OWNED" if own else Purse.money_text(w.price)) if purse else ("MINE" if fav else "FREE" if w.price == 0 else Purse.money_text(w.price))
		c.add_theme_color_override("font_color", Hud.BLUE if own or fav and purse == null else (Hud.RED if short else Hud.GRN))
		_cards[i].modulate.a = 0.55 if short else 1.0
		var on := i == _sel
		_cards[i].add_theme_stylebox_override("normal", UI.sb(Color(0.2, 0.13, 0.07, 0.95) if on else Color(0.08, 0.1, 0.135, 0.92), UI.ACC if on else (Color(Hud.BLUE, 0.5) if own else Color(1, 1, 1, 0.1)), 2 if on else 1))
	var w: Dictionary = Weapons.LIST[_sel]
	if purse:
		_money.text = Purse.money_text(purse.money)
		_act.disabled = false
		if purse.fresh.has(_sel):
			_act.text = "GIVE IT BACK  (+%s)" % Purse.money_text(w.price)
		elif _sel in purse.guns:
			_act.text = "YOU OWN THIS"
			_act.disabled = true
		elif w.price > purse.money:
			_act.text = "%s MISSING" % Purse.money_text(w.price - purse.money)
			_act.disabled = true
		else:
			_act.text = "BUY  %s" % Purse.money_text(w.price)
		for i in _gear.size():
			var g: Dictionary = Purse.GEAR[i]
			var full: bool = who.shield >= g.amount if g.has("amount") else who.items[g.id] >= Actor.MAX_ITEMS[g.id]
			(_gear[i].get_node("have") as Label).text = "SHIELD %d" % roundi(who.shield) if g.has("amount") else "%d OF %d" % [who.items[g.id], Actor.MAX_ITEMS[g.id]]
			(_gear[i].get_node("price") as Label).text = "FULL" if full else Purse.money_text(g.price)
			_gear[i].get_node("price").add_theme_color_override("font_color", Hud.BLUE if full else (Hud.RED if g.price > purse.money else Hud.GRN))
			_gear[i].disabled = not purse.can_gear(who, g)
			_gear[i].modulate.a = 0.6 if _gear[i].disabled and not full else 1.0
	else:
		_act.disabled = Game.cfg.fav == w.id
		_act.text = "THIS IS YOUR FAVOURITE" if _act.disabled else "MAKE IT MY FAVOURITE"

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	for i in 10:
		if e.is_action_pressed("w%d" % (i + 1)):
			_pick(i)
			if purse: _buy(i)
			get_viewport().set_input_as_handled()
			return
	if e.is_action_pressed("shop") or purse == null and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _process(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	if _hold <= 0.0:
		_turn += delta * 0.35
		_tilt = lerpf(_tilt, 0.12, delta * 2.0)
	_pivot.basis = Basis(Vector3.BACK, _tilt) * Basis(Vector3.UP, _turn)
	if purse:
		left -= delta
		_clock.text = "%s%d s" % [note + "     " if note != "" else "", maxi(0, ceili(left))]
		if left <= 0.0:
			close()

func close() -> void:
	if _over:
		return
	_over = true
	done.emit()
	queue_free()
