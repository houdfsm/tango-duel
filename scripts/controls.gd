class_name Controls extends Control
## Settings page: every action with its key and its controller button. Click one, press the new one.

var _wait := ""               # the action that gets a new key
var _joy := false
var _held := false
var _btn := {}
var _hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UI.dim())
	var p := UI.panel()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(760, 0)
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label("CONTROLS", 38, UI.ACC))
	var pads := Input.get_connected_joypads()
	_hint = UI.label("", 17, Color(0.75, 0.8, 0.86), false)
	v.add_child(_hint)
	var h := HBoxContainer.new()
	v.add_child(h)
	for q: Array in [["", 330], ["KEYBOARD / MOUSE", 200], ["CONTROLLER" if pads.is_empty() else Input.get_joy_name(pads[0]).to_upper().left(22), 200]]:
		var l := UI.label(q[0], 16, UI.ACC2)
		l.custom_minimum_size.x = q[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(l)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 430
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for c: Array in Game.CONTROLS:
		var r := HBoxContainer.new()
		var l := UI.label(c[1], 19, Color(0.86, 0.9, 0.95), false)
		l.custom_minimum_size.x = 330
		r.add_child(l)
		for joy: bool in [false, true]:
			var b := UI.button("", func() -> void: _ask(c[0], joy), false, 18)
			b.custom_minimum_size = Vector2(200, 34)
			_btn[[c[0], joy]] = b
			r.add_child(b)
		list.add_child(r)
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 10)
	v.add_child(end)
	for b: Button in [UI.button("RESET ALL", func() -> void:
			Game.reset_controls()
			_paint()), UI.button("DONE", queue_free, true)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end.add_child(b)
	add_child(UI.centered(p))
	_paint()

func _paint() -> void:
	for k: Array in _btn:
		var on: bool = _wait == k[0] and _joy == k[1]
		(_btn[k] as Button).text = ("PRESS A BUTTON" if _joy else "PRESS A KEY") if on else Game.code_name(Game.bound(k[0], k[1]), k[1])
		(_btn[k] as Button).add_theme_color_override("font_color", UI.ACC if on else Color(0.92, 0.94, 0.97))
	_hint.text = "Press the new one now. ESC cancels, DELETE leaves it empty." if _wait != "" else "Click a key and press the new one. If it was taken, the two trade places."

func _ask(action: String, joy: bool) -> void:
	_wait = action
	_joy = joy
	_held = true
	_paint()
	await get_tree().create_timer(0.15, true).timeout      # the click that opened this does not count
	_held = false

func _input(e: InputEvent) -> void:
	if _wait == "":
		if e.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			queue_free()
		return
	if e is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if _held:
		return
	if e is InputEventKey and e.pressed and e.physical_keycode in [KEY_ESCAPE, KEY_DELETE]:
		if e.physical_keycode == KEY_DELETE: Game.rebind(_wait, Game.NONE, _joy)
		_wait = ""
		_paint()
		return
	var c := Game.code_of(e, _joy)
	if c == Game.NONE or _joy and c == JOY_BUTTON_START:
		return
	Game.rebind(_wait, c, _joy)
	_wait = ""
	Sfx.play("ui_click", -6.0)
	_paint()
