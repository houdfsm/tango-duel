class_name UI extends RefCounted
## Shared look for menus.

const ACC := Color("ff8a3c")
const ACC2 := Color("46c3ff")
const INK := Color(0.035, 0.045, 0.065)

static func sb(c: Color, border := Color.TRANSPARENT, bw := 0, rad := 4, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.5
	s.content_margin_bottom = pad * 0.5
	return s

static func label(t: String, size := 20, c := Color.WHITE, bold := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Game.font_bold if bold else Game.font_semi)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

static func button(t: String, cb: Callable, primary := false, size := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", Game.font_bold)
	b.add_theme_font_size_override("font_size", size)
	var base := ACC if primary else Color(0.1, 0.125, 0.17, 0.92)
	b.add_theme_stylebox_override("normal", sb(base, Color(1, 1, 1, 0.1), 1))
	b.add_theme_stylebox_override("hover", sb(base.lightened(0.14), ACC if not primary else Color.WHITE, 2))
	b.add_theme_stylebox_override("pressed", sb(base.darkened(0.2), ACC, 2))
	b.add_theme_stylebox_override("focus", sb(Color.TRANSPARENT, ACC2, 2))
	b.add_theme_color_override("font_color", INK if primary else Color(0.92, 0.94, 0.97))
	b.add_theme_color_override("font_hover_color", INK if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", INK if primary else Color.WHITE)
	b.mouse_entered.connect(func() -> void: Sfx.play("ui_hover", -8.0))
	b.pressed.connect(func() -> void:
		Sfx.play("ui_click", -6.0)
		cb.call())
	return b

static func panel(pad := 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(Color(INK, 0.93), Color(1, 1, 1, 0.09), 1, 8, pad))
	return p

static func dim() -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0.01, 0.015, 0.025, 0.72)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.add_to_group("popup")
	return d

static func centered(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(child)
	return c

## A row of buttons where exactly one is chosen.
static func choice(names: Array, cur: int, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var all: Array[Button] = []
	var paint := func(k: int) -> void:
		for j in all.size():
			var on := j == k
			all[j].add_theme_stylebox_override("normal", sb(ACC if on else Color(0.1, 0.125, 0.17, 0.92), Color(1, 1, 1, 0.1), 1, 4, 6))
			all[j].add_theme_color_override("font_color", INK if on else Color(0.8, 0.84, 0.9))
	for i in names.size():
		var b := button(names[i], func() -> void:
			paint.call(i)
			cb.call(i), false, 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		all.append(b)
		h.add_child(b)
	paint.call(cur)
	return h

## The same, with a picture of every crosshair on its button.
static func crosshairs() -> HBoxContainer:
	var h := choice(["", "", ""], clampi(Game.cfg.cross, 0, 2), func(i: int) -> void: Game.set_opt("cross", i))
	for i in h.get_child_count():
		var b: Button = h.get_child(i)
		b.custom_minimum_size.y = 40
		b.tooltip_text = Hud.CROSSHAIRS[i].capitalize()
		b.draw.connect(func() -> void:
			b.draw_rect(Rect2(b.size * 0.5 - Vector2(19, 15), Vector2(38, 30)), Color(0.2, 0.2, 0.19, 1.0))
			Hud.crosshair(b, b.size * 0.5, i))
	return h

static func settings(on_close: Callable) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim())
	var p := panel()
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	p.add_child(all)
	all.add_child(label("SETTINGS", 38, ACC))
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 48)
	all.add_child(two)
	var sides: Array[VBoxContainer] = []
	for i in 2:
		var q := VBoxContainer.new()
		q.add_theme_constant_override("separation", 7)
		q.custom_minimum_size = Vector2(500, 0)
		two.add_child(q)
		sides.append(q)
	var at := [0]
	var row := func(name: String, c: Control) -> void:
		var h := HBoxContainer.new()
		var l := label(name, 21, Color(0.82, 0.86, 0.92), false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		c.custom_minimum_size.x = 270
		h.add_child(c)
		sides[at[0]].add_child(h)
	var qd := label(Game.QUALITY_DESC[Game.level()], 16, Color(0.7, 0.75, 0.82), false)
	qd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qd.custom_minimum_size = Vector2(500, 42)
	row.call("Graphics", choice(["Low", "Normal", "High"], Game.level() - 1, func(i: int) -> void:
		Game.set_opt("quality", i + 1)
		qd.text = Game.QUALITY_DESC[i + 1]))
	sides[0].add_child(qd)
	row.call("Aiming / scope", choice(["Click once", "Hold"], 0 if Game.cfg.aim_toggle else 1, func(i: int) -> void: Game.set_opt("aim_toggle", i == 0)))
	for t: Array in [["Slight aim assist", "assist"], ["Red glow around enemies", "outline"], ["Dynamic resolution (keeps FPS up)", "dynres"], ["Fullscreen", "fullscreen"], ["VSync", "vsync"], ["Show FPS", "fps"], ["Automatic updates", "update"], ["Invert looking up and down", "invert"], ["Controller vibration", "vibrate"]]:
		var c := CheckButton.new()
		c.button_pressed = Game.cfg[t[1]]
		c.toggled.connect(func(on: bool) -> void: Game.set_opt(t[1], on))
		row.call(t[0], c)
	at[0] = 1
	row.call("Crosshair", crosshairs())
	for t: Array in [["Brightness", "bright", 0.6, 1.6, 0.02], ["Mouse sensitivity", "sens", 0.1, 4.0, 0.05], ["Controller sensitivity", "pad_sens", 0.2, 3.0, 0.05], ["Field of view", "fov", 75.0, 120.0, 1.0], ["Volume", "master", 0.0, 1.0, 0.02], ["Footsteps", "steps", 0.0, 1.0, 0.02], ["Music", "music", 0.0, 1.0, 0.02]]:
		var h := HBoxContainer.new()
		var s := HSlider.new()
		s.min_value = t[2]
		s.max_value = t[3]
		s.step = t[4]
		s.value = Game.cfg[t[1]]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pct: bool = t[3] == 1.0 or t[1] == "bright"
		var show := func(x: float) -> String: return "%d%%" % roundi(x * 100.0) if pct else ("%d" % x if t[3] > 50.0 else "%.2f" % x)
		var l := label(show.call(s.value), 19)
		l.custom_minimum_size.x = 60
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s.value_changed.connect(func(x: float) -> void:
			l.text = show.call(x)
			Game.set_opt(t[1], x))
		h.add_child(s)
		h.add_child(l)
		row.call(t[0], h)
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 10)
	all.add_child(end)
	var keys := button("CUSTOMIZE CONTROLS", func() -> void: root.add_child(Controls.new()))
	var back := button("BACK", func() -> void:
		root.queue_free()
		on_close.call(), true)
	for b: Button in [keys, back]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end.add_child(b)
	root.add_child(centered(p))
	return root
