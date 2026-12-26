class_name Skins extends Control
## Choose your fighter: the Moggers or the Brainrots. The one you pick stands beside this list at once.

const SAYS := ["Sharp jaws, sharper aim.", "Nobody knows why. Everybody knows their names."]

var _cards := {}              # id -> button
var _name: Label
var _line: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()       # dark behind the cards, clear where the fighter stands
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.96), Color(0.02, 0.03, 0.05, 0.86), Color(0.02, 0.03, 0.05, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.48, 0.66])
	gt.gradient = g
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.add_to_group("popup")
	add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 48
	v.offset_right = 700
	v.offset_top = 20
	v.offset_bottom = -22
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	v.add_child(UI.label("CHOOSE YOUR FIGHTER", 44, UI.ACC))
	for t in 2:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		v.add_child(h)
		h.add_child(UI.label(["TEAM MOGGERS", "TEAM BRAINROT"][t], 25, Fighter.TEAM_COL[t]))
		var says := UI.label(SAYS[t], 17, Color(1, 1, 1, 0.55), false)
		says.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(says)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		v.add_child(r)
		for e: Array in [Fighter.MOGGERS, Fighter.BRAINROT][t]:
			r.add_child(_card(e[0], e[1], Fighter.TEAM_COL[t]))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	v.add_child(foot)
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", -6)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(txt)
	_name = UI.label("", 34)
	txt.add_child(_name)
	_line = UI.label("", 18, Color(0.85, 0.88, 0.93), false)
	txt.add_child(_line)
	var done := UI.button("DONE", queue_free, true, 28)
	done.custom_minimum_size = Vector2(150, 58)
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(done)
	_mark()
	(_cards[Game.cfg.skin] as Button).grab_focus()

func _card(id: String, called: String, col: Color) -> Button:
	var b := UI.button("", _pick.bind(id))
	b.custom_minimum_size = Vector2(157, 216)
	b.clip_contents = true
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/skin_%s.png" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top"]: pic.set("offset_" + side, 3)
	pic.offset_right = -3
	pic.offset_bottom = -34
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var l := UI.label(called, 20)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -33
	l.offset_bottom = -3
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.set_meta("parts", [pic, l, col])
	_cards[id] = b
	return b

func _pick(id: String) -> void:
	if id == Game.cfg.skin:
		return
	Game.set_opt("skin", id)
	Net.set_skin(id)
	_mark()

func _mark() -> void:
	for id: String in _cards:
		var b: Button = _cards[id]
		var part: Array = b.get_meta("parts")
		var on: bool = id == Game.cfg.skin
		var col: Color = part[2]
		b.add_theme_stylebox_override("normal", UI.sb(Color(col.darkened(0.72), 0.95) if on else Color(0.1, 0.125, 0.17, 0.9), col if on else Color(1, 1, 1, 0.1), 3 if on else 1, 5, 4))
		b.add_theme_stylebox_override("hover", UI.sb(Color(col.darkened(0.62), 0.95), col, 3 if on else 2, 5, 4))
		(part[0] as Control).modulate = Color.WHITE if on else Color(0.78, 0.8, 0.84)
		(part[1] as Label).add_theme_color_override("font_color", col.lightened(0.35) if on else Color(0.8, 0.84, 0.9))
	var e: Array = Fighter.cast()[Game.cfg.skin]
	_name.text = e[1]
	_name.add_theme_color_override("font_color", Fighter.TEAM_COL[e[0]])
	_line.text = e[2]

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
