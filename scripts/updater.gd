extends Node
## Keeps the game up to date: looks at the newest release on GitHub, downloads it in the background,
## checks it, swaps the files and starts the new version. Only the exported game does this.

signal changed

const API := "https://api.github.com/repos/houdfsm/tango-duel/releases/latest"
const PAGE := "https://github.com/houdfsm/tango-duel/releases/latest"
const FROM := "https://github.com/houdfsm/tango-duel/releases/download/"
const ZIP := "TangoDuel-Windows.zip"

enum { IDLE, CHECKING, LOADING, UNPACKING, READY, MANUAL }
var state := IDLE
var version := ""             # the new one
var progress := 0.0
var later := false            # the player chose to go on playing; it installs when the game closes
var _http: HTTPRequest
var _size := 0
var _sum := ""
var _dir := ""
var _old_t := 0.0
var _job := -1
var _ok := false
var _api := API
var _from := FROM

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	# a test may point it at this same computer, never anywhere else
	var test := str(Game.args.get("update_from", ""))
	if test.is_valid_int():
		_api = "http://127.0.0.1:%s/latest.json" % test
		_from = "http://127.0.0.1:%s/" % test
	if not OS.has_feature("template") or OS.get_name() != "Windows" or DisplayServer.get_name() == "headless" and test == "":
		return
	_dir = OS.get_executable_path().get_base_dir()
	_tidy()
	if Game.cfg.update and (test != "" or not (Game.args.has("auto") or Game.args.has("nosave") or Game.args.has("shot"))):
		check()

static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split(".")
	var y := b.trim_prefix("v").split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false

func _to(s: int) -> void:
	state = s
	if s != IDLE and s != CHECKING:
		print("UPDATE ", ["", "", "loading ", "unpacking ", "ready ", "manual "][s], version)
	changed.emit()

func _request(to_file := "") -> HTTPRequest:
	if _http:
		_http.queue_free()
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.max_redirects = 8
	_http.timeout = 0.0 if to_file != "" else 15.0
	if to_file != "":
		_http.download_file = to_file
		_http.download_chunk_size = 262144
	add_child(_http)
	return _http

func check() -> void:
	if state != IDLE:
		return
	_to(CHECKING)
	var h := _request()
	if h.request(_api, ["Accept: application/vnd.github+json", "User-Agent: TangoDuel"]) != OK:
		_to(IDLE)
		return
	var r: Array = await h.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		_to(IDLE)            # no internet: play on
		return
	var d: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not d is Dictionary or not newer(str(d.get("tag_name", "")), ProjectSettings.get_setting("application/config/version")):
		_to(IDLE)
		return
	version = str(d.tag_name).trim_prefix("v")
	var url := ""
	for a: Dictionary in d.get("assets", []):
		if a.get("name", "") == ZIP:
			url = str(a.get("browser_download_url", ""))
			_size = int(a.get("size", 0))
			_sum = str(a.get("digest", "")).trim_prefix("sha256:").to_lower()
	if not url.begins_with(_from) or _sum.length() != 64 or not _can_write():
		_to(MANUAL)
		return
	_fetch(url)

## Is there room here, and may we write next to the game?
func _can_write() -> bool:
	DirAccess.make_dir_recursive_absolute(_dir + "/update")
	var f := FileAccess.open(_dir + "/update/try", FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(_dir + "/update/try")
	var d := DirAccess.open(_dir)
	return d != null and d.get_space_left() > _size * 4

func _fetch(url: String) -> void:
	var zip := _dir + "/update/new.zip"
	_to(LOADING)
	set_process(true)
	var h := _request(zip)
	if h.request(url, ["User-Agent: TangoDuel"]) != OK:
		_give_up()
		return
	var r: Array = await h.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		_give_up()
		return
	_to(UNPACKING)
	_ok = false
	_job = WorkerThreadPool.add_task(_unpack.bind(zip), false, "update")
	while not WorkerThreadPool.is_task_completed(_job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	set_process(false)
	DirAccess.remove_absolute(zip)
	if _ok:
		_to(READY)
	else:
		_give_up()

func _give_up() -> void:
	set_process(false)
	_wipe(_dir + "/update")
	_to(IDLE)

## On another thread. Nothing is used unless the download is exactly the published file.
func _unpack(zip: String) -> void:
	if FileAccess.get_sha256(zip) != _sum:
		return
	var z := ZIPReader.new()
	if z.open(zip) != OK:
		return
	var exe := false
	for f in z.get_files():
		if f.ends_with("/"):
			continue
		var rel := f.trim_prefix("TangoDuel/")
		if ".." in rel or ":" in rel or rel.begins_with("/") or "\\" in rel:
			z.close()
			return
		var to := _dir + "/update/files/" + rel
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var data := z.read_file(f)
		var w := FileAccess.open(to, FileAccess.WRITE)
		if w == null or not w.store_buffer(data):
			z.close()
			return
		w.close()
		if rel == "TangoDuel.exe":
			exe = data.size() > 1000000
	z.close()
	_ok = exe

func _process(_d: float) -> void:
	if state == LOADING and _http and _size > 0:
		var p := clampf(float(_http.get_downloaded_bytes()) / _size, 0.0, 1.0)
		if absf(p - progress) >= 0.005:
			progress = p
			changed.emit()

## Puts the new files in place. Windows lets a running program be renamed, so the old one steps aside.
func install(restart: bool) -> bool:
	if state != READY:
		return false
	var me := OS.get_executable_path().get_file()
	var done := []
	for rel in _list(_dir + "/update/files", ""):
		var to: String = _dir + "/" + (me if rel == "TangoDuel.exe" else rel)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var had := FileAccess.file_exists(to)
		if had:
			if FileAccess.file_exists(to + ".old"):
				DirAccess.remove_absolute(to + ".old")
			if DirAccess.rename_absolute(to, to + ".old") != OK:
				return _undo(done)
		if DirAccess.rename_absolute(_dir + "/update/files/" + rel, to) != OK:
			if had: DirAccess.rename_absolute(to + ".old", to)
			return _undo(done)
		done.append([to, had])
	_wipe(_dir + "/update")
	state = IDLE
	print("UPDATE installed ", version)
	if restart:
		OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
	return true

func _undo(done: Array) -> bool:
	for d: Array in done:
		DirAccess.remove_absolute(d[0])
		if d[1]: DirAccess.rename_absolute(d[0] + ".old", d[0])
	_to(MANUAL)
	return false

func _list(root: String, sub: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(root + "/" + sub):
		out.append(sub + f)
	for d in DirAccess.get_directories_at(root + "/" + sub):
		out.append_array(_list(root, sub + d + "/"))
	return out

func _wipe(p: String) -> void:
	if not DirAccess.dir_exists_absolute(p):
		return
	for f in DirAccess.get_files_at(p):
		DirAccess.remove_absolute(p + "/" + f)
	for d in DirAccess.get_directories_at(p):
		_wipe(p + "/" + d)
	DirAccess.remove_absolute(p)

## The version before this one may still be closing: try to clear it away for a while.
func _tidy() -> void:
	_wipe(_dir + "/update")
	for i in 20:
		var left := false
		for f in [OS.get_executable_path().get_file() + ".old", "godot_iroh.dll.old", "HOW TO PLAY.txt.old", "THIRD_PARTY.txt.old", "LICENSE.txt.old"]:
			if FileAccess.file_exists(_dir + "/" + f) and DirAccess.remove_absolute(_dir + "/" + f) != OK:
				left = true
		if not left:
			return
		await get_tree().create_timer(1.0).timeout

## The little card in the main menu.
func card() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.sb(Color(UI.INK, 0.9), Color(UI.ACC2, 0.6), 1, 6, 20))
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -40
	p.offset_top = 34
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 300
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var l := UI.label("", 21, Color.WHITE)
	v.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = 1.0
	bar.add_theme_stylebox_override("background", UI.sb(Color(1, 1, 1, 0.12), Color.TRANSPARENT, 0, 3, 0))
	bar.add_theme_stylebox_override("fill", UI.sb(UI.ACC2, Color.TRANSPARENT, 0, 3, 0))
	v.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var left := [8.0]
	var now := UI.button("UPDATE NOW", func() -> void:
		if state == MANUAL: OS.shell_open(PAGE)
		else: _go(), true, 19)
	var wait := UI.button("LATER", func() -> void:
		later = true
		changed.emit(), false, 19)
	row.add_child(now)
	row.add_child(wait)
	var paint := func() -> void:
		p.visible = state >= LOADING and not (later and state >= READY)
		bar.visible = state in [LOADING, UNPACKING]
		bar.value = progress if state == LOADING else 1.0
		row.visible = state >= READY
		match state:
			LOADING: l.text = "GETTING VERSION %s   %d%%" % [version, roundi(progress * 100.0)]
			UNPACKING: l.text = "CHECKING THE NEW VERSION..."
			READY: l.text = "VERSION %s IS READY.  RESTART IN %d" % [version, ceili(left[0])]
			MANUAL:
				l.text = "VERSION %s IS OUT" % version
				now.text = "OPEN THE DOWNLOAD PAGE"
	changed.connect(paint)
	p.tree_exiting.connect(func() -> void: changed.disconnect(paint))
	paint.call()
	var tick := Timer.new()
	tick.wait_time = 0.25
	tick.autostart = true
	p.add_child(tick)
	tick.timeout.connect(func() -> void:
		if state != READY or later:
			return
		if Net.on or Net.busy:       # never in the middle of a room
			left[0] = 8.0
			return
		left[0] -= 0.25
		paint.call()
		if left[0] <= 0.0:
			_go())
	return p

func _go() -> void:
	if install(true):
		Game.quit()
