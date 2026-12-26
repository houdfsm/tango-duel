class_name Actor extends CharacterBody3D
## Shared body for the player and the bot: movement, health, shield, arsenal, items.

signal died(victim: Actor, killer: Actor, weapon: String, head: bool)
signal hurt(amount: float, from: Vector3, shield_broke: bool)
signal dealt(amount: float, head: bool, killed: bool, pos: Vector3, on_shield: bool)
signal fired(w: Dictionary)
signal switched(i: int)
signal reloading(t: float)
signal item_event(kind: String, phase: String)
signal caught(victim: Actor)  # my paralyze grenade got somebody

const GRAV := 21.0
const L_WORLD := 1
const L_ACTOR := 2
const L_HIT := 4
const MAX_ITEMS := {medkit = 2, barrier = 3, grenade = 2, stun = 1}
const START_ITEMS := {medkit = 1, barrier = 2, grenade = 1, stun = 0}
const USE_TIME := {medkit = 2.2}
const RUN := 5.7              # running speed; every weapon changes it a little
const WALK := 2.8             # silent walking
const NOISY := 3.1            # faster than this, people hear your boots
const STUN := 6.0             # a paralyze grenade holds you this long
const STUN_SAFE := 5.0        # and afterwards nobody can do it again for a moment
const STEP := 0.55            # low things are stepped onto, not walked around
const EQUIP := 0.36

var display := "BOT"
var is_player := false
var foe: Actor
var foes: Array[Actor] = []
var size := 1.0
var big_head := 1.0
var alert := false
var body: Fighter
var brain: Brain
var team := 0
var tint := Color(0.27, 0.76, 1.0)
# online play
var aid := -1                 # the same number on every computer
var life := 0                 # goes up with every respawn, so late messages about an old life are ignored
var remote := false           # moved by somebody else's computer
var net_floor := true
var dancing := -1             # index into Fighter.DANCES
var max_hp := 100.0
var start_shield := 0.0
var grav_k := 1.0
var speed_k := 1.0
var jump_k := 1.0
var dance_heal := 0.0
var allowed: Array = []       # empty = every weapon
var inf_ammo := false
var hp := 100.0
var shield := 0.0
var dead := false
var frozen := true
var yaw := 0.0
var pitch := 0.0
var wish := Vector3.ZERO
var want_jump := false
var want_crouch := false
var want_walk := false       # silent
var ads := false
var crouch_f := 0.0
var ammo: Array = []
var cur := 0
var prev := Weapons.PISTOL
var items := {}
var fire_cd := 0.0
var reload_t := 0.0
var equip_t := 0.0
var use_t := 0.0
var use_kind := ""
var bloom := 0.0
var slide_t := 0.0
var slide_cd := 0.0
var slide_f := 0.0            # 0 upright, 1 fully down in a slide
var want_slide := false
var stun_t := 0.0             # paralyzed: no moving, no shooting, only looking
var stun_safe := 0.0
var tag_t := 0.0              # just hit: slower for a moment
var _air_t := 0.0             # since the feet left the ground
var _jump_t := 0.0            # a jump that was asked for a moment too early
var _land_t := 0.0            # the knees still give after a landing
var _hopped := false
var optics := {}              # weapon -> chosen sight
var recoil_debt := 0.0
var dmg_mult := 1.0
var last_shot := -99.0
var last_noise := -99.0       # when somebody could last hear the boots
var heavy := false            # the last blade attack was the slow one
var step_acc := 0.0
var stats := {shots = 0, hits = 0, heads = 0, dmg = 0.0, kills = 0, deaths = 0}
var _through: Array[RID] = []        # my own body and those of my friends: my shots go through them
var _shape: CapsuleShape3D
var _col: CollisionShape3D
var _hit_head: Area3D
var _head_shape: SphereShape3D
var _body_shape: CapsuleShape3D
var _hit_body: Area3D
var _was_floor := true
var _step_t := 0.0
var _fall_v := 0.0

func _ready() -> void:
	collision_layer = L_ACTOR
	collision_mask = L_WORLD | L_ACTOR
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	_shape = CapsuleShape3D.new()
	_col = CollisionShape3D.new()
	_col.shape = _shape
	_col.position.y = 0.9
	add_child(_col)
	_head_shape = SphereShape3D.new()
	_hit_head = _hitbox(_head_shape, true)
	_body_shape = CapsuleShape3D.new()
	_hit_body = _hitbox(_body_shape, false)
	_through = [get_rid(), _hit_head.get_rid(), _hit_body.get_rid()]
	resize(size, big_head)
	reset_round()

func _hitbox(sh: Shape3D, head: bool) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = L_HIT
	a.collision_mask = 0
	a.monitoring = false
	a.set_meta("actor", self)
	a.set_meta("head", head)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	a.add_child(cs)
	add_child(a)
	return a

## Friends never block each other, neither the way nor the line of fire.
func befriend(o: Actor) -> void:
	add_collision_exception_with(o)
	for id: RID in [o._hit_head.get_rid(), o._hit_body.get_rid()]:
		if id not in _through: _through.append(id)

## Giant, tiny and big-headed fighters: colliders and hitboxes follow the model.
func resize(k: float, head := 1.0) -> void:
	size = k
	big_head = head
	_shape.radius = minf(0.36 * k, 0.46)
	_shape.height = 1.8 * k
	_col.position.y = 0.9 * k
	_head_shape.radius = 0.17 * k * head
	_body_shape.height = 1.45 * k
	_body_shape.radius = 0.29 * k
	_place_hitboxes()

func head_pos() -> Vector3:
	if body and body.head_fresh():
		return global_position + body.head_off
	return global_position + Vector3.UP * (lerpf(1.64, 1.24, crouch_f) + (big_head - 1.0) * 0.12) * size

func _place_hitboxes() -> void:
	_hit_head.global_position = head_pos()
	_hit_body.position.y = lerpf(0.75, 0.56, crouch_f) * size
	_body_shape.height = lerpf(1.45, 1.1, crouch_f) * size

func reset_round() -> void:
	hp = max_hp
	shield = start_shield
	dead = false
	stop_dance()
	ammo.clear()
	for w in Weapons.LIST:
		ammo.append({mag = w.mag, res = w.res, rel = 0.0})
	items = START_ITEMS.duplicate()
	fire_cd = 0.0
	reload_t = 0.0
	equip_t = 0.0
	use_t = 0.0
	use_kind = ""
	bloom = 0.0
	slide_t = 0.0
	slide_f = 0.0
	want_slide = false
	stun_t = 0.0
	stun_safe = 0.0
	tag_t = 0.0
	_jump_t = 0.0
	_land_t = 0.0
	_step_t = 0.0
	last_noise = -99.0
	last_shot = -99.0
	recoil_debt = 0.0
	velocity = Vector3.ZERO
	collision_layer = L_ACTOR
	_hit_head.collision_layer = L_HIT
	_hit_body.collision_layer = L_HIT
	ads = false
	wish = Vector3.ZERO

func spawn(at: Transform3D) -> void:
	global_position = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	reset_round()
	reset_physics_interpolation()

func weapon() -> Dictionary:
	return Weapons.LIST[cur]

## The sight fitted to a weapon (index into Weapons.SIGHTS).
func sight_i(i: int) -> int:
	return Weapons.fit(i, optics.get(Weapons.LIST[i].id, -1))

func sight() -> Dictionary:
	return Weapons.SIGHTS[sight_i(cur)]

## Zoom of the current weapon when aiming (tangent factor: 0.25 = 4x).
func zoom() -> float:
	return sight().get("zoom", weapon().zoom)

func eye_h() -> float:
	return (lerpf(1.62, 1.12, crouch_f) - slide_f * 0.2) * size

func eye() -> Vector3:
	return global_position + Vector3.UP * eye_h()

func aim() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD

## The weapons in your hands and on your back, in the order of the number keys.
func slots() -> Array:
	return range(Weapons.LIST.size()).filter(can_use)

func can_use(i: int) -> bool:
	return allowed.is_empty() or i in allowed

func dance(i: int) -> void:
	if dead or busy():
		return
	dancing = i
	pause_reload()
	if body:
		body.dance(Fighter.DANCES[i][0])

func stop_dance() -> void:
	if dancing >= 0:
		dancing = -1
		if body:
			body.stop_emote()

func muzzle() -> Vector3:
	return eye() + aim() * 0.7

func busy() -> bool:
	return use_t > 0.0

## Cannot move or use anything: waiting for the start, or paralyzed.
func stuck() -> bool:
	return frozen or stun_t > 0.0

## Electricity runs through this fighter. Only their own computer decides that.
func paralyze(t := STUN) -> void:
	if dead or frozen or remote or stun_t > 0.0 or stun_safe > 0.0:
		return
	cancel_use()
	pause_reload()
	stop_dance()
	ads = false
	slide_t = 0.0
	stun_t = t
	Sfx.play_at("zap", eye(), 0.0, 1.2)

func on_ground() -> bool:
	return net_floor if remote else is_on_floor()

func _tell(ev: String, a: Array) -> void:
	if Net.game and not remote:
		Net.tell(ev, a)

## Another player's fighter: position and stance arrive over the network, only the visible timers run here.
func _remote_tick(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	equip_t = maxf(0.0, equip_t - delta)
	use_t = maxf(0.1, use_t - delta) if use_t > 0.0 else 0.0
	reload_t = maxf(0.05, reload_t - delta) if reload_t > 0.0 else 0.0
	_shape.height = lerpf(1.8, 1.25, crouch_f) * size
	_col.position.y = _shape.height * 0.5
	_place_hitboxes()
	if net_floor and slide_f < 0.3 and not dead:
		var v := Vector2(velocity.x, velocity.z).length()
		_steps(v, delta)

## Boots on the ground. Walking silently or crouched makes no sound and leaves no trace on the map.
func _steps(v: float, delta: float) -> void:
	if v < NOISY:
		step_acc = 1.2
		return
	step_acc += v * delta
	if step_acc > 2.35:
		step_acc = 0.0
		last_noise = Time.get_ticks_msec() / 1000.0
		Sfx.step(global_position, is_player, v)

## Can the others hear this fighter now?
func noise() -> float:
	return clampf(1.0 - (Time.get_ticks_msec() / 1000.0 - last_noise - 0.45) / 0.6, 0.0, 1.0)

func _physics_process(delta: float) -> void:
	if remote:
		_remote_tick(delta)
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	equip_t = maxf(0.0, equip_t - delta)
	stun_safe = maxf(0.0, stun_safe - delta)
	if stun_t > 0.0:
		stun_t = maxf(0.0, stun_t - delta)
		if stun_t <= 0.0: stun_safe = STUN_SAFE
	bloom = maxf(0.0, bloom - delta * 3.2)
	if recoil_debt > 0.0:
		var r := minf(recoil_debt, delta * (recoil_debt * 7.0 + 0.02))
		recoil_debt -= r
		pitch -= r
	if reload_t > 0.0:
		var was := reload_t
		reload_t -= delta
		var u: float = weapon().reload
		if was > u * 0.42 and reload_t <= u * 0.42:
			Sfx.play_at("mag_in", eye(), -6.0)
		if was > u * 0.2 and reload_t <= u * 0.2 and weapon().id != "rpg7":
			Sfx.play_at("bolt", eye(), -9.0)
		if reload_t <= 0.0:
			var a: Dictionary = ammo[cur]
			var n := mini(int(weapon().mag) - int(a.mag), a.res)
			a.mag += n
			if not inf_ammo and not weapon().has("endless"):
				a.res -= n
	elif equip_t <= 0.0 and not dead and not stuck() and use_t <= 0.0 and dancing < 0 and weapon().kind != "melee":
		var a: Dictionary = ammo[cur]
		# an interrupted reload goes on where it stopped; an empty magazine is changed by itself
		if a.rel > 0.0 or a.mag <= 0 and a.res > 0 and Time.get_ticks_msec() / 1000.0 - last_shot > 0.2:
			start_reload()
	if use_t > 0.0:
		use_t -= delta
		if use_t <= 0.0:
			_finish_use()
	if dancing >= 0:
		if Vector2(velocity.x, velocity.z).length() > 1.2 or dead:
			stop_dance()
		elif dance_heal > 0.0:
			hp = minf(max_hp, hp + dance_heal * delta)
	if not dead:
		_move(delta)

## The body has weight: it takes a moment to get going, to turn around and to stop, it slows down uphill,
## after a landing and when it is hit, and in the air it mostly keeps the way it was going.
func _move(delta: float) -> void:
	_step_t = maxf(0.0, _step_t - delta)
	_land_t = maxf(0.0, _land_t - delta)
	tag_t = maxf(0.0, tag_t - delta)
	_jump_t = 0.13 if want_jump else maxf(0.0, _jump_t - delta)
	want_jump = false
	var on := is_on_floor() or _step_t > 0.0
	if on and not _was_floor:
		if _fall_v < -5.0:
			Sfx.play_at("land", global_position, -4.0)
			last_noise = Time.get_ticks_msec() / 1000.0
			landed(-_fall_v)
		if _hopped or _fall_v < -5.0:
			_land_t = clampf(-_fall_v * 0.035, 0.12, 0.5)
		_hopped = false
	_air_t = 0.0 if on else _air_t + delta
	_was_floor = on
	_fall_v = velocity.y
	var dir := Vector3.ZERO if stuck() else wish.limit_length(1.0)
	var fwd := dir.normalized().dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD)
	var top: float = RUN * weapon().move * speed_k
	var spd := top * (lerpf(0.94, 1.0, fwd) if fwd > 0.0 else lerpf(0.94, 0.8, -fwd))
	if want_walk:
		spd = WALK * minf(1.0, speed_k)
	if ads:
		spd *= 0.6
	if busy():
		spd *= 0.6
	if tag_t > 0.0:
		spd *= 0.78
	spd *= 1.0 - _land_t * 0.9
	var hill := get_floor_normal() if is_on_floor() else Vector3.UP
	spd *= 1.0 + clampf(Vector3(hill.x, 0, hill.z).dot(dir), -0.6, 0.25) * 0.5
	slide_t = maxf(0.0, slide_t - delta)
	slide_cd = maxf(0.0, slide_cd - delta)
	var flat := Vector3(velocity.x, 0, velocity.z)
	# Slide: crouch while sprinting, or the slide key while moving at all
	if on and not stuck() and slide_cd <= 0.0 and crouch_f < 0.3 and (want_slide and flat.length() > 2.5 or want_crouch and fwd > 0.3 and flat.length() > top * 0.86):
		flat = _start_slide(flat, dir)
	want_slide = false
	if want_crouch and not stuck():
		spd = minf(spd, 2.6 * speed_k)
	slide_f = move_toward(slide_f, 1.0 if slide_t > 0.12 else 0.0, delta * 6.0)
	crouch_f = move_toward(crouch_f, 1.0 if want_crouch or slide_t > 0.0 else (0.0 if _can_stand() else crouch_f), delta * 6.5)
	_shape.height = lerpf(1.8, 1.25, crouch_f) * size
	_col.position.y = _shape.height * 0.5
	_place_hitboxes()
	if slide_t > 0.0:
		if on:
			flat = flat.move_toward(dir * 2.0, delta * 9.5) + Vector3(hill.x, 0, hill.z) * GRAV * 0.6 * delta
			if Engine.get_physics_frames() % 5 == 0:
				Fx.burst("dust", global_position + Vector3.UP * 0.08, -flat.normalized() if flat.length() > 0.5 else Vector3.UP)
	elif on:
		var rate := lerpf(54.0, 30.0, clampf(flat.length() / maxf(spd, 0.1), 0.0, 1.0))
		if dir == Vector3.ZERO: rate = 34.0
		elif flat.dot(dir) < 0.0: rate = 40.0
		flat = flat.move_toward(dir * spd, delta * rate)
	else:
		flat = flat.move_toward(dir * spd, delta * (14.0 if dir != Vector3.ZERO else 2.5))
	velocity.x = flat.x
	velocity.z = flat.z
	# a jump also counts just before landing and just after running off an edge
	var hop := _jump_t > 0.0 and not stuck() and (crouch_f < 0.6 or slide_t > 0.0) and (on and _land_t < 0.06 or not on and _air_t < 0.1 and not _hopped)
	if hop:
		slide_t = 0.0           # jumping out of a slide keeps the speed
		_step_t = 0.0
		velocity.y = maxf(7.3 * jump_k, _climb())
		_jump_t = 0.0
		_hopped = true
		_was_floor = false
	elif not on:
		velocity.y -= GRAV * grav_k * (1.1 if velocity.y < 0.0 else 1.0) * delta
	if on and velocity.y <= 0.0 and dir != Vector3.ZERO:
		_step_up(flat)
	if _step_t > 0.0 and velocity.y < 0.0:
		velocity.y = 0.0
	floor_snap_length = 0.0 if _step_t > 0.0 or hop else 0.35
	move_and_slide()
	if slide_t > 0.0:
		last_noise = Time.get_ticks_msec() / 1000.0
	elif on:
		_steps(Vector2(get_real_velocity().x, get_real_velocity().z).length(), delta)
	if global_position.y < -20.0:
		take(999.0, null, "THE VOID", false, global_position)

## Kerbs, rubble, pallets and low walls: lifts the feet onto them instead of stopping there.
func _step_up(flat: Vector3) -> void:
	if flat.length() < 0.5:
		return
	var d := flat.normalized()
	var p := global_position + d * (_shape.radius + 0.1)
	var h := ray(p + Vector3.UP * (STEP + 0.08) * size, p + Vector3.UP * 0.05, L_WORLD)
	if not h or (h.normal as Vector3).y < 0.7:
		return
	var up: float = (h.position as Vector3).y - global_position.y
	if up < 0.07 or up > STEP * size or not test_move(global_transform, d * 0.1):
		return
	var lifted := global_transform.translated(Vector3.UP * (up + 0.02))
	if test_move(global_transform, Vector3.UP * (up + 0.02)) or test_move(lifted, d * 0.14):
		return
	global_position.y += up + 0.02
	_step_t = 0.13
	stepped(up)

## Jumping at something up to chest height pulls you onto it: the speed that takes you there, or 0.
func _climb() -> float:
	var d := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	if wish.dot(d) < 0.3:
		return 0.0
	for far: float in [0.55, 0.95]:
		var p := global_position + d * (_shape.radius + far)
		var h := ray(p + Vector3.UP * 1.95 * size, p + Vector3.UP * 0.9, L_WORLD)
		if h and (h.normal as Vector3).y > 0.7:
			var up: float = (h.position as Vector3).y - global_position.y
			if not test_move(global_transform, Vector3.UP * (up + 0.1)):
				return sqrt(2.0 * GRAV * grav_k * (up + 0.22))
	return 0.0

func stepped(_h: float) -> void:
	pass

func _start_slide(flat: Vector3, dir: Vector3) -> Vector3:
	slide_t = 0.85
	slide_cd = 1.25
	stop_dance()
	cancel_use()
	Sfx.play_at("slide%d" % (randi() % 2), global_position, -9.0 if is_player else -5.0)
	var to := dir if dir.length() > 0.2 else flat
	return to.normalized() * clampf(flat.length() + 3.8, 8.2, 10.6) * minf(speed_k, 1.2)

func landed(_v: float) -> void:
	pass

func _can_stand() -> bool:
	if crouch_f <= 0.01:
		return true
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * size, global_position + Vector3.UP * 1.85 * size, L_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# --- arsenal ---------------------------------------------------------------

## Another weapon. While one is already on its way up (mouse wheel), the movement just finishes with the new one.
func select(i: int) -> void:
	if i == cur or dead or stun_t > 0.0 or i < 0 or i >= Weapons.LIST.size() or not can_use(i):
		return
	cancel_use()
	stop_dance()
	pause_reload()
	var fresh := equip_t <= 0.0
	if fresh: prev = cur
	cur = i
	bloom = 0.0
	equip_t = EQUIP if fresh else maxf(equip_t, 0.14)
	fire_cd = minf(fire_cd, 0.4)
	Sfx.play_at("switch", eye(), -8.0 if fresh else -16.0)
	switched.emit(i)

## Remembers how far a reload got; it continues when the weapon comes back.
func pause_reload() -> void:
	if reload_t > 0.0 and cur < ammo.size():
		ammo[cur].rel = reload_t
	reload_t = 0.0

func start_reload() -> void:
	var a: Dictionary = ammo[cur]
	var w := weapon()
	if dead or stuck() or reload_t > 0.0 or busy() or w.kind == "melee" or a.mag >= w.mag or a.res <= 0:
		a.rel = 0.0
		return
	reload_t = a.rel if a.rel > 0.0 else float(w.reload)
	a.rel = 0.0
	if reload_t > w.reload * 0.5:
		Sfx.play_at("mag_out", eye(), -6.0)
	reloading.emit(reload_t)

## Cone in degrees. Bullets go where you point; moving, jumping and long bursts cost a little.
func spread_deg() -> float:
	var w := weapon()
	var s: float = w.ads if ads else w.hip
	var v := Vector2(velocity.x, velocity.z).length()
	var mv := clampf(v / 7.0, 0.0, 1.0) * (0.06 if ads else 0.3)
	if not is_on_floor() and grav_k > 0.9:
		mv += 0.4 if ads else 0.8
	if w.pel > 1:
		mv *= 0.5
	return (s + mv + bloom * (0.35 if ads else 1.0)) * lerpf(1.0, 0.7, crouch_f)

## `strong`: the slow, deadly attack of a blade.
func try_fire(edge: bool, strong := false) -> bool:
	var w := weapon()
	if dead or stuck() or fire_cd > 0.0 or equip_t > 0.0 or reload_t > 0.0 or (not w.auto and not edge):
		return false
	if busy():
		cancel_use()
	stop_dance()
	var a: Dictionary = ammo[cur]
	if w.kind != "melee" and a.mag <= 0:
		if a.res > 0:
			start_reload()
		elif edge:
			Sfx.play_at("empty", eye(), -6.0)
			fire_cd = 0.25
		return false
	stats.shots += 1
	if w.kind == "melee":
		heavy = strong
		fire_cd = 60.0 / float(w.hrpm if heavy else w.rpm)
		Sfx.blade(w.id, heavy, is_player, eye())
		_slash(w, heavy)
		_tell("swing", [aid, cur, heavy])
		fired.emit(w)
		return true
	fire_cd = 60.0 / w.rpm
	last_shot = Time.get_ticks_msec() / 1000.0
	if is_player:
		Sfx.shot(w.id, true)
	else:
		Sfx.shot(w.id, false, muzzle())
	a.mag -= 1
	var from := eye()
	var mz := muzzle()
	var sp := deg_to_rad(spread_deg())
	var b := Fx.facing(aim())
	if w.kind == "gun":
		var hit_any := false
		var ends := PackedVector3Array()
		var tot := {}
		for p in int(w.pel):
			var th := randf() * TAU
			var rr := sqrt(randf()) * sp
			var d := (b * Vector3(cos(th) * tan(rr), sin(th) * tan(rr), -1.0)).normalized()
			var h := ray(from, from + d * 160.0)
			if is_player and w.pel == 1 and not (h and h.collider.has_meta("actor")):
				var near := bend(from, d)
				if near != Vector3.ZERO:
					d = near
					h = ray(from, from + d * 160.0)
			var end: Vector3 = h.position if h else from + d * 120.0
			ends.append(end)
			if p % 3 == 0:
				Fx.tracer(mz, end)
			if h:
				var o: Object = h.collider
				if o.has_meta("actor"):
					var v: Actor = o.get_meta("actor")
					var dist := from.distance_to(end)
					var dm: float = w.dmg * lerpf(1.0, w.fall, clampf((dist - w.r0) / (w.r1 - w.r0), 0.0, 1.0))
					var hd: bool = o.get_meta("head")
					if hd:
						dm = w.get("fatal", dm * float(w.head))
					if not tot.has(v):
						tot[v] = [0.0, false, end]
					tot[v][0] += dm
					tot[v][1] = tot[v][1] or hd
					hit_any = true
				else:
					if o.has_method("absorb"):
						o.absorb(w.dmg)
						Fx.burst("blue", end, h.normal)
					else:
						Fx.impact(end, h.normal, p < 6)
		for v: Actor in tot:
			_land(v, tot[v][0], tot[v][1], tot[v][2])
		if hit_any:
			stats.hits += 1
		_tell("shot", [aid, cur, mz, ends])
	else:
		var th := randf() * TAU
		var d := (b * Vector3(cos(th) * tan(sp) * randf(), sin(th) * tan(sp) * randf(), -1.0)).normalized()
		var h := ray(from, from + d * 120.0)
		var tgt: Vector3 = h.position if h else from + d * 120.0
		var start := mz
		if ray(from, mz):
			start = from + d * 0.15
		var pr := Projectile.new()
		var pd := (tgt - start).normalized() if start.distance_to(tgt) > 1.0 else d
		pr.launch(self, w, start, pd)
		_tell("rocket", [aid, cur, start, pd])
		Fx.root.add_child(pr)
	bloom = minf(bloom + w.bloom, 1.1)
	Fx.burst("muzzle", mz, aim())
	Fx.flare(mz, aim(), clampf(0.16 + w.kick * 0.05, 0.16, 0.42))
	Fx.flash(mz, Color(1, 0.72, 0.4), 2.6, 7.0)
	var k := deg_to_rad(w.kick) * (0.75 if ads else 1.0) * lerpf(1.0, 0.75, crouch_f)
	if is_player:
		# the view climbs a little and settles back on target by itself
		k *= 0.6
		pitch = minf(pitch + k, 1.5)
		yaw += k * randf_range(-0.2, 0.2)
		recoil_debt += k * 0.92
	fired.emit(w)
	if a.mag <= 0 and a.res > 0 and w.mag == 1:
		fire_cd = 0.3
	return true

## Slight aim assist, only for people: see Player.bend.
func bend(_from: Vector3, _d: Vector3) -> Vector3:
	return Vector3.ZERO

func _slash(w: Dictionary, strong: bool) -> void:
	var hand := cur
	await get_tree().create_timer(w.hwait if strong else w.wait, false).timeout
	if dead or cur != hand:
		return
	var far: float = w.r0 + (0.25 if strong else 0.0)
	var front := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	for f: Actor in foes:
		if f.dead:
			continue
		var to := f.global_position + Vector3.UP * f.size - eye()
		var flat := Vector3(to.x, 0, to.z)
		if to.length() < far + 0.3 * f.size and (flat.length() < 0.7 or flat.normalized().dot(front) > 0.5) and not ray(eye(), f.eye(), L_WORLD):
			var dm: float = w.hdmg if strong else w.dmg
			# from behind, the knife needs only one push
			if strong and w.has("back") and (Basis(Vector3.UP, f.yaw) * Vector3.FORWARD).dot(flat.normalized()) > 0.45:
				dm = w.back
			stats.hits += 1
			Sfx.play_at("slash_hit", f.eye(), 2.0 if strong else 0.0, 0.85 if strong else 1.0)
			_land(f, dm, false, f.global_position + Vector3.UP * 1.2 * f.size)
			return
	var h := ray(eye(), eye() + aim() * far, L_WORLD)
	if h:
		if h.collider.has_method("absorb"):
			h.collider.absorb(w.hdmg * 0.5 if strong else w.dmg)
		Fx.impact(h.position, h.normal, false)

func ray(a: Vector3, b: Vector3, mask := L_WORLD | L_HIT) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, _through)
	q.collide_with_areas = mask & L_HIT != 0
	return get_world_3d().direct_space_state.intersect_ray(q)

func _land(v: Actor, amount: float, head: bool, pos: Vector3) -> void:
	if v.team == team and v != self:
		return
	var on_shield := v.shield > 0.0
	var real := minf(amount * dmg_mult, v.hp + v.shield)
	Fx.burst("blue" if on_shield else "spark", pos, (eye() - pos).normalized())
	# a bullet pushes: a rifle a little, a shotgun up close a lot
	var way := pos - eye()
	way.y *= 0.3
	v.take(amount * dmg_mult, self, weapon().name, head, eye(), way.normalized() * clampf(real * 0.018, 0.15, 2.4))
	if v != self:
		stats.dmg += real
		if head:
			stats.heads += 1
		dealt.emit(real, head, v.dead, pos, on_shield)

func take(amount: float, from: Actor, wname: String, head: bool, src: Vector3, push := Vector3.ZERO) -> void:
	if remote:
		# only the owner's computer changes a fighter's health
		if not dead and Net.game:
			if shield > 0.0:
				Sfx.play_at("shield_hit", eye(), -6.0)
			Net.game.send_hurt(self, amount, from, wname, head, src, push)
		return
	velocity += push
	if dead or (frozen and from != null):
		return
	var broke := false
	if shield > 0.0:
		var s := minf(shield, amount)
		shield -= s
		amount -= s
		broke = shield <= 0.0
		Sfx.play_at("shield_break" if broke else "shield_hit", eye(), 0.0 if broke else -6.0)
		if broke:
			Fx.burst("blue", global_position + Vector3.UP)
	hp -= amount
	tag_t = 0.32
	stop_dance()
	hurt.emit(amount, src, broke)
	if hp <= 0.0:
		hp = 0.0
		dead = true
		cancel_use()
		collision_layer = 0
		_hit_head.collision_layer = 0
		_hit_body.collision_layer = 0
		if from and from != self and Net.game == null:
			from.stats.kills += 1
		died.emit(self, from, wname, head)

# --- items -----------------------------------------------------------------

func use(kind: String) -> void:
	if dead or stuck() or busy() or items.get(kind, 0) <= 0:
		return
	if kind == "medkit" and hp >= max_hp:
		return
	pause_reload()
	stop_dance()
	use_kind = kind
	use_t = USE_TIME[kind]
	Sfx.play_at("deploy", eye(), -12.0, 1.5)
	item_event.emit(kind, "start")

func cancel_use() -> void:
	if use_t > 0.0:
		use_t = 0.0
		item_event.emit(use_kind, "cancel")
		use_kind = ""

func _finish_use() -> void:
	items[use_kind] -= 1
	hp = minf(max_hp, hp + 65.0)
	Sfx.play_at("heal", eye(), -4.0)
	item_event.emit(use_kind, "done")
	use_kind = ""

func place_barrier() -> bool:
	if dead or stuck() or items.barrier <= 0:
		return false
	var f := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var p := global_position + f * 1.5
	var g := ray(p + Vector3.UP * 1.2, p + Vector3.DOWN * 2.0, L_WORLD)
	if not g:
		return false
	items.barrier -= 1
	var b := Barrier.new()
	Fx.root.add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, yaw), g.position)
	b.pop()
	if Net.game:
		Net.game.add_wall(b, self)
	item_event.emit("barrier", "done")
	return true

func throw_grenade(vel := Vector3.ZERO, kind := "grenade") -> bool:
	if dead or stuck() or items[kind] <= 0 or busy():
		return false
	items[kind] -= 1
	Sfx.play_at("pin", eye(), -4.0)
	var d := aim()
	if vel == Vector3.ZERO:
		vel = d * 17.0 + Vector3.UP * 3.0 + velocity * 0.4
	var g := Grenade.new()
	g.thrower = self
	g.kind = kind
	Fx.root.add_child(g)
	g.global_position = eye() + d * 0.45
	g.reset_physics_interpolation()
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-9, 9), 4, randf_range(-9, 9))
	_tell("nade", [aid, g.global_position, vel, kind == "stun"])
	item_event.emit(kind, "done")
	return true

## Would picking this up do anything?
func wants(kind: String) -> bool:
	if kind == "ammo": return true
	if kind == "health": return hp < max_hp
	return items[kind] < MAX_ITEMS[kind]

func give(kind: String) -> bool:
	match kind:
		"ammo":
			for i in ammo.size():
				var w: Dictionary = Weapons.LIST[i]
				ammo[i].res = mini(w.res, ammo[i].res + ceili(w.res * 0.5))
		"health":
			if hp >= max_hp:
				return false
			hp = minf(max_hp, hp + 40.0)
		_:
			if items[kind] >= MAX_ITEMS[kind]:
				return false
			items[kind] += 1
	Sfx.play_at("pickup", eye(), -2.0)
	item_event.emit(kind, "got")
	return true
