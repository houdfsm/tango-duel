class_name Wheel extends Control
## The emotes in a circle around the middle of the screen, each with a picture of your own fighter doing it.
## How to choose one is in Player._wheel; this only draws it.

const SIDE := 560.0
const TINT := Color("9a63ff")
const CELL := 160             # pixels of one picture in assets/ui/emotes_<fighter>.png, three in a row

var p: Player
var fb: Font
var fs: Font
var open := 0.0
var _grow := PackedFloat32Array()
var _disc: ColorRect
var _mat := ShaderMaterial.new()
var _pics: Texture2D
var _of := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fb = Game.font_bold
	fs = Game.font_semi
	_grow.resize(16)
	_mat.shader = load("res://scripts/wheel.gdshader")
	_mat.set_shader_parameter("count", Fighter.DANCES.size())
	_mat.set_shader_parameter("side", SIDE)
	_mat.set_shader_parameter("tint", TINT)
	_disc = ColorRect.new()
	_disc.material = _mat
	_disc.show_behind_parent = true
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_disc.offset_left = -SIDE * 0.5
	_disc.offset_top = -SIDE * 0.5
	_disc.offset_right = SIDE * 0.5
	_disc.offset_bottom = SIDE * 0.5
	add_child(_disc)
	visible = false

func _process(delta: float) -> void:
	open = move_toward(open, 1.0 if p.wheel else 0.0, delta * 9.0)
	visible = open > 0.0
	if not visible: return
	if _of != p.look:
		_of = p.look
		var f := "res://assets/ui/emotes_%s.png"
		_pics = load(f % (_of if ResourceLoader.exists(f % _of) else "marlo"))
	for i in Fighter.DANCES.size():
		_grow[i] = lerpf(_grow[i], 1.0 if i == p.pick else 0.0, minf(1.0, delta * 18.0))
	_mat.set_shader_parameter("grow", _grow)
	_mat.set_shader_parameter("open", smoothstep(0.0, 1.0, open))
	_mat.set_shader_parameter("at", p.wheel_at)
	queue_redraw()

func _text(f: Font, at: Vector2, s: String, size: int, c: Color) -> void:
	at.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_string(f, at + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6 * c.a))
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func _draw() -> void:
	var c := size * 0.5
	var a := smoothstep(0.0, 1.0, open)
	var k := lerpf(0.84, 1.0, a)
	var n := Fighter.DANCES.size()
	for i in n:
		var g := _grow[i]
		var at := c + Vector2.UP.rotated(TAU * i / n) * (149.0 + 5.0 * g) * k
		var big := (92.0 + 14.0 * g) * k
		if _pics:
			draw_texture_rect_region(_pics, Rect2(at - Vector2(big * 0.5, big * 0.5 + 9.0), Vector2(big, big)), Rect2(i % 3 * CELL, i / 3 * CELL, CELL, CELL), Color(1, 1, 1, a * lerpf(0.78, 1.0, g)))
		_text(fs, at + Vector2(0, big * 0.5 + 3.0), Fighter.DANCES[i][1], 13, Color(Color(0.72, 0.76, 0.83).lerp(Color.WHITE, g), a))
	if p.pick >= 0:
		_text(fb, c + Vector2(0, 2), Fighter.DANCES[p.pick][1], 25, Color(1, 1, 1, a))
		_text(fs, c + Vector2(0, 23), "LET GO TO START", 12, Color(0.75, 0.79, 0.86, a))
	else:
		_text(fb, c + Vector2(0, 2), "EMOTES", 25, Color(1, 1, 1, a))
		_text(fs, c + Vector2(0, 23), "PUSH THE RIGHT STICK" if Game.pad else "MOVE THE MOUSE", 12, Color(0.75, 0.79, 0.86, a))
