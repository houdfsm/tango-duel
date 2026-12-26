extends Node
## Global state: settings, input map, graphics presets, scene changes.

const CREDIT := "GAME CREATED BY TANGO"
const ROUNDS := 12
const SAVE := "user://settings.cfg"
const QUALITY_NAMES := ["Auto", "Low", "Normal", "High"]
const QUALITY_DESC := ["", "Fastest. Simple hard shadows, softer picture, no extra effects.",
	"Balanced. Sharper picture, soft shadows, glow, bullet holes, more particles.",
	"Best looking. Full resolution, smooth edges, reflections, contact shadows, light in the fog. Heavy on small laptops."]

enum Diff { EASY, NORMAL, HARD, INSANE }
const DIFFS := [
	{name = "EASY", desc = "Slow reactions, shaky aim. Good for warming up.", color = Color("5fd68b"),
		react = 0.85, err = 6.0, settle = 2.6, turn = 3.2, dmg = 0.6, burst = 0.35, rest = 0.9, strafe = 0.3, items = 0.35, fov = 95.0, lead = 0.0, head = 0.0, nades = 0.15, speed = 0.8},
	{name = "NORMAL", desc = "A fair fight. It heals, flanks and uses cover.", color = Color("4fb7ff"),
		react = 0.5, err = 3.6, settle = 1.9, turn = 5.5, dmg = 0.8, burst = 0.5, rest = 0.5, strafe = 0.55, items = 0.7, fov = 115.0, lead = 0.5, head = 0.1, nades = 0.4, speed = 0.9},
	{name = "HARD", desc = "Quick, accurate, and it throws grenades at your cover.", color = Color("ffa63d"),
		react = 0.3, err = 2.1, settle = 1.3, turn = 9.0, dmg = 1.0, burst = 0.75, rest = 0.28, strafe = 0.9, items = 1.0, fov = 135.0, lead = 0.85, head = 0.25, nades = 0.7, speed = 1.0},
	{name = "INSANE", desc = "Near-perfect aim. It will not wait for you.", color = Color("ff4b5c"),
		react = 0.17, err = 1.1, settle = 0.8, turn = 15.0, dmg = 1.1, burst = 1.2, rest = 0.12, strafe = 1.0, items = 1.0, fov = 160.0, lead = 1.0, head = 0.45, nades = 0.9, speed = 1.05},
]

## Every action the player can put on another key: [action, name, key, controller].
## Keys are physical key codes, mouse buttons are negative. Controller: button number, or 100 + axis * 2 (+1 = positive side).
const CONTROLS := [
	["fwd", "MOVE FORWARD", KEY_W, 102], ["back", "MOVE BACK", KEY_S, 103], ["left", "MOVE LEFT", KEY_A, 100], ["right", "MOVE RIGHT", KEY_D, 101],
	["fire", "FIRE / FAST ATTACK", -MOUSE_BUTTON_LEFT, 111], ["ads", "AIM / HEAVY ATTACK", -MOUSE_BUTTON_RIGHT, 109], ["reload", "RELOAD", KEY_R, JOY_BUTTON_X],
	["walk", "SILENT WALK / HOLD BREATH", KEY_SHIFT, JOY_BUTTON_LEFT_STICK], ["jump", "JUMP", KEY_SPACE, JOY_BUTTON_A], ["crouch", "CROUCH", KEY_CTRL, JOY_BUTTON_B], ["slide", "SLIDE (OR CROUCH WHILE RUNNING)", KEY_C, NONE],
	["next", "NEXT WEAPON", -MOUSE_BUTTON_WHEEL_DOWN, JOY_BUTTON_Y], ["prev", "PREVIOUS WEAPON", -MOUSE_BUTTON_WHEEL_UP, NONE], ["last", "LAST WEAPON", KEY_Q, NONE],
	["medkit", "USE MEDKIT", KEY_H, JOY_BUTTON_DPAD_UP], ["barrier", "PLACE WALL", KEY_E, JOY_BUTTON_RIGHT_SHOULDER], ["grenade", "THROW GRENADE", KEY_G, JOY_BUTTON_LEFT_SHOULDER], ["stun", "THROW PARALYZER", KEY_F, JOY_BUTTON_RIGHT_STICK],
	["scope", "CHANGE SIGHT", KEY_V, JOY_BUTTON_DPAD_LEFT], ["shop", "WEAPON SHOP", KEY_B, JOY_BUTTON_DPAD_RIGHT], ["map", "BIG MAP", KEY_M, NONE], ["score", "SCOREBOARD", KEY_TAB, JOY_BUTTON_BACK],
	["dance", "EMOTES (HOLD)", KEY_T, JOY_BUTTON_DPAD_DOWN], ["stats", "SHOW STATISTICS", KEY_F3, NONE],
	["w1", "WEAPON 1", KEY_1, NONE], ["w2", "WEAPON 2", KEY_2, NONE], ["w3", "WEAPON 3", KEY_3, NONE], ["w4", "WEAPON 4", KEY_4, NONE], ["w5", "WEAPON 5", KEY_5, NONE],
	["w6", "WEAPON 6", KEY_6, NONE], ["w7", "WEAPON 7", KEY_7, NONE], ["w8", "WEAPON 8", KEY_8, NONE], ["w9", "WEAPON 9", KEY_9, NONE], ["w10", "WEAPON 10", KEY_0, NONE],
]
const NONE := -1000
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "PAD UP", JOY_BUTTON_DPAD_DOWN: "PAD DOWN", JOY_BUTTON_DPAD_LEFT: "PAD LEFT", JOY_BUTTON_DPAD_RIGHT: "PAD RIGHT",
	100: "L STICK LEFT", 101: "L STICK RIGHT", 102: "L STICK UP", 103: "L STICK DOWN", 104: "R STICK LEFT", 105: "R STICK RIGHT", 106: "R STICK UP", 107: "R STICK DOWN", 109: "LT", 111: "RT"}

## Measured picture brightness correction per map and level (1 = as lit).
const EXPOSURE := [[1.0, 1.05, 1.0, 1.07], [1.0, 1.02, 1.0, 1.05], [1.0, 1.73, 1.45, 1.58], [1.0, 1.01, 1.0, 1.03], [1.0, 1.07, 1.0, 0.96]]

signal settings_changed

var cfg := {quality = 0, dynres = true, fullscreen = true, vsync = true, fps = true, sens = 1.0, fov = 95.0, master = 0.8, music = 0.45, invert = false, map = 4, diff = 1, mode = 0, outline = true, best_wave = 0, steps = 0.5, bright = 1.0, update = true, optics = {}, fav = "ak47", name = "", aim_toggle = true, keys = {}, pads = {}, pad_sens = 1.0, vibrate = true, assist = true, cross = 0, skin = "marlo"}
var args := {}
var _fade: ColorRect
var _fade_label: Label
var _busy := false
var _quitting := false
var pad := false              # the last thing touched was a controller
var loading := false          # a match keeps the curtain closed until it is really ready
var font_bold: Font = load("res://assets/fonts/Rajdhani-Bold.ttf")
var font_semi: Font = load("res://assets/fonts/Rajdhani-SemiBold.ttf")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	load_cfg()
	for c: Array in CONTROLS:
		InputMap.add_action(c[0], 0.35)
		_bind(c[0])
	InputMap.add_action("pause")
	InputMap.action_add_event("pause", _event(KEY_ESCAPE, false))
	InputMap.action_add_event("pause", _event(JOY_BUTTON_START, true))
	for q: Array in [["look_left", 104], ["look_right", 105], ["look_up", 106], ["look_down", 107]]:
		InputMap.add_action(q[0], 0.12)
		InputMap.action_add_event(q[0], _event(q[1], true))
	for k in ["map", "diff", "quality", "mode"]:
		if args.has(k):
			cfg[k] = int(args[k])
	if args.has("nodyn"):
		cfg.dynres = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.025, 0.035)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	_fade_label = Label.new()
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.add_theme_font_override("font", font_bold)
	_fade_label.add_theme_font_size_override("font_size", 40)
	_fade.add_child(_fade_label)
	apply_window()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and not args.has("nosave"):
		Engine.max_fps = 30         # nobody is looking: leave the computer to the other programs
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = 0

## Leaves cleanly: the scene and shared caches must be gone before the renderer shuts down.
func quit() -> void:
	if _quitting:
		return
	_quitting = true
	_busy = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	Net.leave()
	Updater.install(false)       # a finished download goes in while you leave
	Sfx.stop_all()
	Fx.clear()
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
	for i in 3:
		await get_tree().process_frame
	Weapons.release()
	Armory.release()
	Hud.release()
	Fighter.release()
	Projectile._meshes.clear()
	Mats.release()
	for i in 3:
		await get_tree().process_frame
	get_tree().quit()

func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) == OK:
		for k in cfg:
			var v: Variant = c.get_value("s", k, cfg[k])
			if typeof(v) == typeof(cfg[k]):
				cfg[k] = v
	cfg.diff = clampi(cfg.diff, 0, 3)
	cfg.quality = clampi(cfg.quality, 0, 3)
	cfg.skin = Fighter.known(cfg.skin)
	cfg.cross = clampi(int(cfg.cross), 0, 2)
	cfg.mode = clampi(cfg.mode, 0, Modes.LIST.size() - 1)
	# an action that is new in this version stays empty if you already use its key for something else
	for joy: bool in [false, true]:
		var mine: Dictionary = cfg.pads if joy else cfg.keys
		for q: Array in CONTROLS:
			if not mine.has(q[0]) and mine.values().has(int(q[3 if joy else 2])) and int(q[3 if joy else 2]) != NONE:
				mine[q[0]] = NONE

func save_cfg() -> void:
	if args.has("auto") or args.has("shot") or args.has("nosave"):
		return
	var c := ConfigFile.new()
	for k in cfg:
		c.set_value("s", k, cfg[k])
	c.save(SAVE)

func set_opt(k: String, v: Variant) -> void:
	cfg[k] = v
	save_cfg()
	if k in ["fullscreen", "vsync"]:
		apply_window()
	settings_changed.emit()

func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if args.has("win"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(int(args.get("w", "1280")), int(args.get("h", "720"))))
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if args.has("ghost"):      # test windows stay out of the way
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
			DisplayServer.window_set_position(Vector2i(-6000, 0))
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE if cfg.vsync else DisplayServer.VSYNC_DISABLED)

## The mouse belongs to the game while you play, and to you in every menu.
func grab(on: bool) -> void:
	_wants = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on and not args.has("ghost") else Input.MOUSE_MODE_VISIBLE
var _wants := false

func grabbed() -> bool:
	return _wants if args.has("ghost") else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

## The FOV setting is horizontal (at 16:9), as in most shooters; the camera wants vertical.
func vfov() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(cfg.fov) * 0.5) * 9.0 / 16.0))

func diff() -> Dictionary:
	return DIFFS[cfg.diff]

# --- controls ----------------------------------------------------------------------

static func _event(code: int, joy: bool) -> InputEvent:
	if joy and code >= 100:
		var m := InputEventJoypadMotion.new()
		m.axis = ((code - 100) / 2) as JoyAxis
		m.axis_value = 1.0 if code % 2 else -1.0
		return m
	if joy:
		var j := InputEventJoypadButton.new()
		j.button_index = code as JoyButton
		return j
	if code < 0:
		var b := InputEventMouseButton.new()
		b.button_index = -code as MouseButton
		return b
	var k := InputEventKey.new()
	k.physical_keycode = code as Key
	return k

func _control(action: String) -> Array:
	for c: Array in CONTROLS:
		if c[0] == action: return c
	return []

## The key (or controller button) an action is on now.
func bound(action: String, joy := false) -> int:
	return int((cfg.pads if joy else cfg.keys).get(action, _control(action)[3 if joy else 2]))

func _bind(action: String) -> void:
	InputMap.action_erase_events(action)
	for joy: bool in [false, true]:
		var code := bound(action, joy)
		if code != NONE:
			InputMap.action_add_event(action, _event(code, joy))
	InputMap.action_set_deadzone(action, 0.2 if action in ["fwd", "back", "left", "right"] else 0.35)

## Puts an action on another key. If the key was taken, the two actions trade places.
func rebind(action: String, code: int, joy: bool) -> void:
	var d: Dictionary = cfg.pads if joy else cfg.keys
	var old := bound(action, joy)
	for c: Array in CONTROLS:
		if c[0] != action and code != NONE and bound(c[0], joy) == code:
			d[c[0]] = old
			_bind(c[0])
	d[action] = code
	_bind(action)
	save_cfg()

func reset_controls() -> void:
	cfg.keys = {}
	cfg.pads = {}
	for c: Array in CONTROLS: _bind(c[0])
	save_cfg()

## What a key press, click or stick movement would be called in CONTROLS; NONE if it is nothing usable.
static func code_of(e: InputEvent, joy: bool) -> int:
	if joy:
		if e is InputEventJoypadButton and e.pressed: return e.button_index
		if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6: return 100 + e.axis * 2 + (1 if e.axis_value > 0.0 else 0)
	elif e is InputEventKey and e.pressed and not e.echo:
		return e.physical_keycode if e.physical_keycode != 0 else e.keycode
	elif e is InputEventMouseButton and e.pressed:
		return -e.button_index
	return NONE

static func code_name(k: int, joy: bool) -> String:
	if k == NONE: return "-"
	if joy: return PAD_NAMES.get(k, "BUTTON %d" % k)
	if k < 0:
		return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB", MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN"}.get(-k, "MOUSE %d" % -k)
	if k == KEY_SPACE: return "SPACE"
	if k == KEY_SHIFT: return "SHIFT"
	if k == KEY_CTRL: return "CTRL"
	if k == KEY_ALT: return "ALT"
	if k == KEY_TAB: return "TAB"
	if k >= KEY_0 and k <= KEY_9:
		return str(k - KEY_0)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(k)
	var l := OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(k as Key)).to_upper()
	return l if l != "" else OS.get_keycode_string(k).to_upper()

func key_label(action: String) -> String:
	var joy := pad and bound(action, true) != NONE
	return code_name(bound(action, joy), joy)

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		pad = true
		if not grabbed() and e.is_pressed():
			_focus()
	elif e is InputEventKey or e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 3.0:
		pad = false

## Controller in a menu: something has to be selected before the arrows can move on from it.
func _focus() -> void:
	var now := get_viewport().gui_get_focus_owner()
	var top: Node = get_tree().root
	for d in get_tree().get_nodes_in_group("popup"):
		if d.is_visible_in_tree(): top = d.get_parent()
	if now and now.is_visible_in_tree() and top.is_ancestor_of(now):
		return
	for b: Button in top.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
			b.grab_focus()
			get_viewport().set_input_as_handled()
			return

func rumble(weak: float, strong_: float, t: float) -> void:
	if pad and cfg.vibrate:
		for j in Input.get_connected_joypads():
			Input.start_joy_vibration(j, weak, strong_, t)

## 1 Low, 2 Normal, 3 High. Until the player picks one, the graphics card decides.
func level() -> int:
	if cfg.quality > 0:
		return cfg.quality
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return 3
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: return 2
	return 1

## A real graphics card, not the one built into the processor.
func strong() -> bool:
	return args.has("strong") or RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU

func base_scale() -> float:
	if level() == 3 and not strong():
		return 0.85 * minf(1.0, 1200.0 / maxf(1.0, DisplayServer.window_get_size().y))
	# above 1440 lines nobody sees the extra pixels, but the graphics card feels them
	var cap := minf(1.0, 1440.0 / maxf(1.0, DisplayServer.window_get_size().y))
	return float([1.0, 0.6, 0.8, 1.0][level()]) * (cap if level() == 3 else 1.0)

## Dynamic resolution never goes below this, so High always looks like High.
func min_scale() -> float:
	return base_scale() * float([0.8, 0.75, 0.75, 0.8][level()])

func apply_graphics(env: Environment, sun: DirectionalLight3D) -> void:
	var q := level()
	var vp := get_viewport()
	vp.use_occlusion_culling = not args.has("noocc")
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if q == 1 else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = base_scale()
	vp.fsr_sharpness = 0.3
	vp.msaa_3d = Viewport.MSAA_4X if q == 3 and strong() else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q >= 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = [0, Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][q]
	vp.texture_mipmap_bias = [0.0, 1.2, 0.0, -0.4][q]
	vp.mesh_lod_threshold = [1.0, 4.0, 1.5, 0.7][q]
	vp.positional_shadow_atlas_size = [0, 0, 0, 2048][q]
	RenderingServer.directional_shadow_atlas_set_size([0, 1024, 2048, 4096 if strong() else 2560][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([0, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_glow_set_use_bicubic_upscale(q == 3)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if strong() else RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 2 if strong() else 1, 25, 60)
	var fv := 64 if strong() else 44
	RenderingServer.environment_set_volumetric_fog_volume_size(fv, fv)
	if env:
		if not env.has_meta("exposure"):
			env.set_meta("exposure", env.tonemap_exposure)
			env.set_meta("ambient", env.ambient_light_energy)
		env.glow_enabled = q >= 2
		env.ssao_enabled = q == 3
		env.ssr_enabled = q == 3 and cfg.map == 2   # wet streets
		env.volumetric_fog_enabled = q == 3 and strong()
		# effects may add or remove light: this keeps the picture equally bright on every level
		env.tonemap_exposure = float(env.get_meta("exposure")) * EXPOSURE[clampi(cfg.map, 0, 4)][q] * float(cfg.bright)
	if sun:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = [0, DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if strong() else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS][q]
		sun.directional_shadow_max_distance = [0, 26, 42, 80 if strong() else 60][q]
	# what nobody notices: shadows of small things, and lamps far away
	for m: MeshInstance3D in get_tree().get_nodes_in_group("prop_mesh"):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q == 3 or (q == 2 and not m.get_meta("small")) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l: OmniLight3D in get_tree().get_nodes_in_group("lamp"):
		l.distance_fade_begin = [0.0, 16.0, 24.0, 36.0][q]
		l.distance_fade_length = [0.0, 6.0, 8.0, 10.0][q]
	for l: OmniLight3D in get_tree().get_nodes_in_group("shadow_lamp"):
		l.shadow_enabled = q == 3 and strong()
	for p: GPUParticles3D in get_tree().get_nodes_in_group("weather"):
		p.amount_ratio = [1.0, 0.2, 0.5, 1.0][q]
	Fx.set_decals([0, 0, 48, 96][q])

var _next := []

func go(scene: String, text := "") -> void:
	if _busy:
		_next = [scene, text]      # a scene change is running: this one comes right after it
		return
	_busy = true
	_fade_label.text = text
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.25)
	await tw.finished
	await get_tree().process_frame
	get_tree().paused = false
	Engine.time_scale = 1.0
	Fx.clear()
	get_tree().change_scene_to_file(scene)
	loading = false
	for i in 4:
		await get_tree().process_frame
	var t := 0.0
	while loading and t < 25.0 and not _quitting:
		await get_tree().process_frame
		t += get_process_delta_time()
	if _quitting:
		return
	_busy = false
	if not _next.is_empty():
		var n := _next
		_next = []
		go(n[0], n[1])
		return
	tw = create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.4)
