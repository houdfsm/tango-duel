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

## action -> physical key (int) or mouse button (negative)
const KEYS := {
	"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT,
	"crouch": KEY_CTRL, "reload": KEY_R, "drink": KEY_Q, "medkit": KEY_H, "barrier": KEY_E, "grenade": KEY_G,
	"last": KEY_X, "dance": KEY_T, "slide": KEY_C, "scope": KEY_V, "score": KEY_TAB, "shop": KEY_B, "map": KEY_M, "stats": KEY_F3,
	"w1": KEY_1, "w2": KEY_2, "w3": KEY_3, "w4": KEY_4, "w5": KEY_5, "w6": KEY_6, "w7": KEY_7, "w8": KEY_8, "w9": KEY_9, "w10": KEY_0,
	"fire": -MOUSE_BUTTON_LEFT, "ads": -MOUSE_BUTTON_RIGHT,
}

## Measured picture brightness correction per map and level (1 = as lit).
const EXPOSURE := [[1.0, 1.05, 1.0, 1.07], [1.0, 1.02, 1.0, 1.05], [1.0, 1.73, 1.45, 1.58], [1.0, 1.01, 1.0, 1.03], [1.0, 1.07, 1.0, 0.96]]

signal settings_changed

var cfg := {quality = 0, dynres = true, fullscreen = true, vsync = true, fps = true, sens = 1.0, fov = 95.0, master = 0.8, music = 0.45, invert = false, map = 4, diff = 1, mode = 0, assist = 1, outline = true, best_wave = 0, steps = 0.5, bright = 1.0, update = true, optics = {}, fav = "ak47", name = ""}
var args := {}
var _fade: ColorRect
var _fade_label: Label
var _busy := false
var _quitting := false
var loading := false          # a match keeps the curtain closed until it is really ready
var font_bold: Font = load("res://assets/fonts/Rajdhani-Bold.ttf")
var font_semi: Font = load("res://assets/fonts/Rajdhani-SemiBold.ttf")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for a in KEYS:
		InputMap.add_action(a)
		var k: int = KEYS[a]
		if k < 0:
			var m := InputEventMouseButton.new()
			m.button_index = -k as MouseButton
			InputMap.action_add_event(a, m)
		else:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(a, e)
	load_cfg()
	for k in ["map", "diff", "quality", "mode", "assist"]:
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
	cfg.mode = clampi(cfg.mode, 0, 3)
	cfg.assist = clampi(cfg.assist, 0, 2)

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
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE if cfg.vsync else DisplayServer.VSYNC_DISABLED)

## The FOV setting is horizontal (at 16:9), as in most shooters; the camera wants vertical.
func vfov() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(cfg.fov) * 0.5) * 9.0 / 16.0))

func diff() -> Dictionary:
	return DIFFS[cfg.diff]

func key_label(action: String) -> String:
	var k: int = KEYS[action]
	if k < 0:
		return "LMB" if k == -MOUSE_BUTTON_LEFT else "RMB"
	if k == KEY_SPACE: return "SPACE"
	if k == KEY_SHIFT: return "SHIFT"
	if k == KEY_CTRL: return "CTRL"
	if k == KEY_TAB: return "TAB"
	if k >= KEY_0 and k <= KEY_9:
		return str(k - KEY_0)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(k)
	return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(k as Key)).to_upper()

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
