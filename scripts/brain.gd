class_name Brain extends Node
## Bot AI. It only knows what it could see or hear; difficulty changes skill, never information.

var me: Actor
var foe: Actor
var d: Dictionary
var map_rid: RID
var spots: PackedVector3Array = []
var pickups: Array = []

var seen := false
var seen_t := 0.0       # how long the foe has been continuously visible
var lost_t := 99.0      # time since last seen
var last_pos := Vector3.INF
var last_vel := Vector3.ZERO
var path := PackedVector3Array()
var pi := 0
var goal := Vector3.INF
var repath := 0.0
var _look_t := 0.0
var err := Vector2.ZERO
var err_goal := Vector2.ZERO
var err_t := 0.0
var strafe := 1.0
var strafe_t := 0.0
var burst_t := 0.0
var rest_t := 0.0
var wpn_t := 0.0
var fav := 0
var stuck_t := 0.0
var last_at := Vector3.ZERO
var nade_t := 6.0
var barrier_t := 2.0
var hold_t := 0.0
var react := 0.5
var scan := 0.0
var scan_dir := 0.0
var sneak := 0.0
var ears := 0.0
var dance_t := 0.0
var dance_roll := 1.5
var pal: Actor           # 4 vs 4: somebody of my team I stay close to

func setup(a: Actor, f: Actor, diff: Dictionary) -> void:
	me = a
	foe = f
	d = diff
	me.dmg_mult = d.dmg
	me.speed_k = d.speed
	me.hurt.connect(_on_hurt)
	listen(foe)

func listen(a: Actor) -> void:
	if not a.fired.is_connected(_on_heard):
		a.fired.connect(_on_heard.bind(a))

## To the other side's base, or at least part of the way.
func push(base: Vector3) -> void:
	var at := me.global_position.lerp(base, randf_range(0.45, 0.9)) + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
	var bd := 1e9
	for p in spots:
		var q := p.distance_squared_to(at)
		if q < bd:
			bd = q
			last_pos = p
	lost_t = 1.0

func new_round() -> void:
	seen = false
	seen_t = 0.0
	lost_t = 99.0
	last_pos = Vector3.INF
	goal = Vector3.INF
	path.clear()
	nade_t = randf_range(4, 8)
	barrier_t = randf_range(1, 3)
	hold_t = 0.0
	react = d.react
	# A different favourite gun each round keeps the duel varied.
	fav = randi() % 8
	sneak = randf()
	if not me.allowed.is_empty():
		var guns: Array = me.allowed.filter(func(i: int) -> bool: return i not in Purse.BASE)
		if guns.is_empty():
			guns = me.allowed if me.allowed.size() == 1 or Weapons.PISTOL not in me.allowed else [Weapons.PISTOL]
		fav = guns[randi() % guns.size()]
	dance_t = 0.0
	dance_roll = randf_range(1.0, 2.5)
	if Game.args.has("fav"):
		fav = int(Game.args.fav)
	me.select(fav if randf() < 0.85 or not me.allowed.is_empty() else Weapons.KNIFE)

func _on_hurt(_a: float, from: Vector3, _b: bool) -> void:
	if not seen:
		last_pos = from if from.distance_to(foe.eye()) > 3.0 else foe.global_position
		lost_t = minf(lost_t, 1.0)
		goal = Vector3.INF
		scan = 0.0

func _on_heard(w: Dictionary, a: Actor) -> void:
	if w.kind != "melee" and not seen and me.global_position.distance_to(a.global_position) < 42.0:
		var fuzz := 2.5 + 3.0 * (1.0 - float(d.strafe))
		last_pos = a.global_position + Vector3(randf_range(-fuzz, fuzz), 0, randf_range(-fuzz, fuzz))
		lost_t = minf(lost_t, 2.0)
		if goal != Vector3.INF and goal.distance_to(last_pos) > 8.0: goal = Vector3.INF

## Boots nearby: a bot turns towards running feet it cannot see. Silent walking gives nothing away.
func _listen_steps() -> void:
	if seen or foe.dead or foe.noise() < 0.9:
		return
	var far := me.global_position.distance_to(foe.global_position)
	if far < 10.0 + 9.0 * float(d.strafe):
		var fuzz := 0.6 + far * 0.12
		last_pos = foe.global_position + Vector3(randf_range(-fuzz, fuzz), 0, randf_range(-fuzz, fuzz))
		lost_t = minf(lost_t, 1.6)
		if goal != Vector3.INF and goal.distance_to(last_pos) > 5.0: goal = Vector3.INF

func _can_see() -> bool:
	if foe.dead:
		return false
	var e := me.eye()
	var to := foe.global_position + Vector3.UP * 1.0 - e
	if to.length() > 2.5 and rad_to_deg(to.normalized().angle_to(me.aim())) > d.fov * 0.5:
		return false
	return not me.ray(e, foe.eye(), Actor.L_WORLD) or not me.ray(e, foe.global_position + Vector3.UP * 0.9, Actor.L_WORLD)

func _physics_process(delta: float) -> void:
	if me == null or me.dead or me.stuck() or foe.dead:
		if me:
			me.wish = Vector3.ZERO
			me.want_walk = false
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.07
		var s := _can_see()
		if s and not seen and lost_t > 0.6:
			seen_t = 0.0
			react = d.react * randf_range(0.8, 1.3)
		seen = s
	ears -= delta
	if ears <= 0.0:
		ears = 0.35
		_listen_steps()
	if seen:
		seen_t += delta
		lost_t = 0.0
		last_pos = foe.global_position
		last_vel = foe.velocity
	else:
		lost_t += delta
		if lost_t > 0.6:
			seen_t = 0.0
	nade_t -= delta
	barrier_t -= delta
	var dist := me.global_position.distance_to(foe.global_position) if seen else 99.0
	me.alert = lost_t < 4.0
	if _dance_off(delta, dist):
		return
	_weapon_choice(delta, dist)
	_items(dist)
	_move_logic(delta, dist)
	_aim_and_fire(delta, dist)

## If you start dancing in front of the bot, it may put the gun down and join in.
func _dance_off(delta: float, dist: float) -> bool:
	if dance_t > 0.0:
		dance_t -= delta
		me.wish = Vector3.ZERO
		if dance_t <= 0.0 or foe.dancing < 0 or me.dancing < 0:
			dance_t = 0.0
			dance_roll = randf_range(4.0, 8.0)
			me.stop_dance()
		return dance_t > 0.0
	if foe.dancing >= 0 and seen and dist < 30.0:
		dance_roll -= delta
		if dance_roll <= 0.0:
			dance_roll = 6.0
			if randf() < 0.65 and me.is_on_floor():
				me.wish = Vector3.ZERO
				me.velocity = Vector3.ZERO
				me.cancel_use()
				me.dance(foe.dancing if foe.dancing == Fighter.MEW else Fighter.show_off(me))      # who mews gets mewed at
				dance_t = randf_range(5.0, 10.0)
				return true
	return false

func _weapon_choice(delta: float, dist: float) -> void:
	wpn_t -= delta
	var a: Dictionary = me.ammo[me.cur]
	var w := me.weapon()
	if w.kind != "melee" and a.mag <= 0:
		if seen and dist < 9.0 and w.reload > 1.0 and me.can_use(Weapons.PISTOL) and me.ammo[Weapons.PISTOL].mag > 0 and me.cur != Weapons.PISTOL and me.reload_t <= 0.0:
			me.select(Weapons.PISTOL)
			wpn_t = 2.0
			return
		me.start_reload()
	elif not seen and lost_t > 1.5 and w.kind != "melee" and a.mag < w.mag * 0.5:
		me.start_reload()
	if wpn_t > 0.0 or me.reload_t > 0.0 or me.busy():
		return
	wpn_t = randf_range(2.0, 4.0)
	var r := dist if seen else 14.0
	var best := -1
	var bs := -99.0
	for i in Weapons.LIST.size():
		var q: Dictionary = Weapons.LIST[i]
		if not me.can_use(i):
			continue
		if q.kind == "melee" and me.allowed.size() != 1:
			if r > 3.5 or me.hp < 40.0:
				continue
		elif q.kind != "melee" and me.ammo[i].mag + me.ammo[i].res <= 0:
			continue
		var s := -absf(log(maxf(r, 1.0) / q.best)) * 1.6 + randf() * 0.5
		if i == fav: s += 1.1
		if i == me.cur: s += 0.5
		if q.kind == "rocket" and r < 6.0: s -= 5.0
		if q.id == "m1911" and i != fav: s -= 0.7
		if s > bs:
			bs = s
			best = i
	if best >= 0:
		me.select(best)

func _items(dist: float) -> void:
	if me.busy():
		if seen and dist < 7.0 and seen_t > 0.3:
			me.cancel_use()
		return
	var safe := not seen and lost_t > 0.8
	if safe and me.reload_t <= 0.0 and randf() < d.items * 0.04:
		if me.hp < 45.0 and me.items.medkit > 0:
			me.use("medkit")
		elif me.hp < 70.0:
			me.use("medkit")
	if seen and barrier_t <= 0.0 and me.items.barrier > 0 and me.hp + me.shield < 90.0 and dist > 6.0 and randf() < d.items * 0.05:
		if me.place_barrier():
			hold_t = 2.2
			barrier_t = 8.0
	if nade_t <= 0.0 and me.items.grenade + me.items.stun > 0 and last_pos != Vector3.INF:
		nade_t = randf_range(6.0, 13.0)
		var g := me.global_position.distance_to(last_pos)
		if g > 8.0 and g < 26.0 and lost_t < 4.0 and randf() < d.nades * 0.7 and (not seen or randf() < 0.35):
			var stun: bool = me.items.stun > 0 and foe.stun_t <= 0.0 and (me.items.grenade <= 0 or randf() < 0.5)
			if stun or me.items.grenade > 0:
				_lob(last_pos + (last_vel * 0.4 if seen else Vector3.ZERO), "stun" if stun else "grenade")

func _lob(at: Vector3, kind: String) -> void:
	var from := me.eye()
	var to := at - from
	var fl := Vector3(to.x, 0, to.z)
	var t := clampf(fl.length() / 15.0, 0.5, 1.6)
	var v := fl / t
	v.y = (to.y + 0.5 * 9.8 * t * t) / t
	# Make sure the first metres of the arc are clear.
	if me.ray(from, from + v.normalized() * 3.5, Actor.L_WORLD):
		return
	me.throw_grenade(v, kind)

func _go(to: Vector3) -> void:
	goal = to
	repath = 0.0

func _wander() -> Vector3:
	if spots.is_empty():
		return me.global_position
	if pal and is_instance_valid(pal) and not pal.dead and randf() < 0.75:
		var near := Array(spots).filter(func(p: Vector3) -> bool: return p.distance_squared_to(pal.global_position) < 120.0)
		if not near.is_empty(): return near.pick_random()
	return spots[randi() % spots.size()]

func _move_logic(delta: float, dist: float) -> void:
	hold_t -= delta
	var at := me.global_position
	var hurt := me.hp + me.shield * 0.6 < 55.0
	me.want_crouch = false
	me.want_walk = false
	var w := me.weapon()
	if seen:
		strafe_t -= delta
		if strafe_t <= 0.0:
			# people pause between steps; the easier the bot, the longer it stands still
			strafe_t = randf_range(0.6, 1.8)
			strafe = (-1.0 if randf() < 0.5 else 1.0) if randf() < 0.45 + 0.5 * d.strafe else 0.0
			var trick := randf()
			if trick < 0.12 * d.strafe and dist < 14.0:
				me.want_jump = true
			elif trick < 0.26 * d.strafe and dist > 5.0 and me.weapon().kind != "melee":
				me.want_slide = true
		var to := (foe.global_position - at)
		to.y = 0
		to = to.normalized()
		var side := to.cross(Vector3.UP) * strafe
		var want: float = 2.0 if w.kind == "melee" else clampf(w.best, 4.0, 20.0)
		var fb := 0.0
		if dist > want * 1.25: fb = 1.0
		elif dist < want * 0.6: fb = -0.8
		if hurt and w.kind != "melee" and dist < 14.0: fb = -1.0
		if hold_t > 0.0:
			me.want_crouch = true
			me.wish = Vector3.ZERO
			return
		var mv := side * float(d.strafe) + to * fb
		if w.kind == "melee":
			mv = to + side * 0.25
		if _blocked(mv):
			strafe = -strafe if strafe != 0.0 else 1.0
			mv = -side * float(d.strafe) + to * fb * 0.4
			if _blocked(mv):
				_go(foe.global_position)
				_follow(delta)
				return
		me.wish = mv.limit_length(1.0)
		goal = Vector3.INF
		return
	# Not visible: heal in cover, fetch pickups, chase, or patrol.
	if goal == Vector3.INF or at.distance_to(goal) < 1.4:
		scan -= delta
		if goal != Vector3.INF and scan > 0.0:
			me.wish = Vector3.ZERO
			return
		var picked := Vector3.INF
		if (hurt or me.hp < 70.0) and randf() < d.items:
			var bd := 26.0
			for p in pickups:
				if is_instance_valid(p) and p.ready_now and (p.kind != "ammo"):
					var q: float = at.distance_to(p.global_position)
					if q < bd:
						bd = q
						picked = p.global_position
		if picked != Vector3.INF:
			_go(picked)
		elif last_pos != Vector3.INF and lost_t < 12.0:
			_go(last_pos)
			if at.distance_to(last_pos) < 2.0:
				last_pos = Vector3.INF
				goal = Vector3.INF
				lost_t = 99.0
		else:
			_go(_wander())
		scan = randf_range(0.1, 0.7)
	if me.busy():
		me.wish = Vector3.ZERO
		me.want_crouch = true
		return
	_follow(delta)
	# close to where they heard you, careful bots put their feet down silently
	me.want_walk = last_pos != Vector3.INF and lost_t > 1.0 and at.distance_to(last_pos) < 11.0 and sneak < float(d.strafe) * 0.6
	if not me.want_walk and randf() < 0.12 * d.strafe * delta:
		me.want_slide = true

func _blocked(dir: Vector3) -> bool:
	if dir.length() < 0.1:
		return false
	var a := me.global_position + Vector3.UP * 0.5
	var n := dir.normalized()
	if me.ray(a, a + n * 0.95, Actor.L_WORLD):
		return true
	# do not strafe off a ledge
	return me.ray(a + n * 0.9, a + n * 0.9 + Vector3.DOWN * 2.2, Actor.L_WORLD).is_empty()

func _follow(delta: float) -> void:
	repath -= delta
	var at := me.global_position
	if repath <= 0.0:
		repath = 0.45
		path = NavigationServer3D.map_get_path(map_rid, at, goal, true)
		pi = 1
	while pi < path.size() and Vector2(path[pi].x - at.x, path[pi].z - at.z).length() < 0.45:
		pi += 1
	if pi >= path.size():
		me.wish = Vector3.ZERO
		if goal != Vector3.INF and at.distance_to(goal) > 1.4:
			goal = Vector3.INF
			last_pos = Vector3.INF
		return
	var to := path[pi] - at
	to.y = 0
	me.wish = to.normalized()
	stuck_t += delta
	if stuck_t > 0.8:
		if at.distance_to(last_at) < 0.5 and not me.busy():
			me.want_jump = true
			me.wish = me.wish.rotated(Vector3.UP, randf_range(-1.6, 1.6))
			goal = Vector3.INF
			if randf() < 0.5:
				last_pos = Vector3.INF
		last_at = at
		stuck_t = 0.0

func _aim_and_fire(delta: float, dist: float) -> void:
	var w := me.weapon()
	var e := me.eye()
	var target := Vector3.INF
	if last_pos != Vector3.INF and (seen or lost_t < 0.5):
		var hgt := 1.05
		if d.head > 0.0 and w.pel == 1 and not w.has("fatal") and fmod(seen_t, 1.6) < 1.6 * d.head:
			hgt = 1.6
		if foe.crouch_f > 0.5:
			hgt *= 0.68
		target = last_pos + Vector3.UP * hgt
		if w.kind == "rocket":
			target.y = last_pos.y + 0.35
		if w.has("speed"):
			target += last_vel * (e.distance_to(target) / w.speed) * d.lead
	elif last_pos != Vector3.INF and lost_t < 5.0 and me.ray(e, last_pos + Vector3.UP, Actor.L_WORLD).is_empty():
		target = last_pos + Vector3.UP * 1.2
	var ty := me.yaw
	var tp := 0.0
	if target != Vector3.INF:
		var v := target - e
		ty = atan2(-v.x, -v.z)
		tp = atan2(v.y, Vector2(v.x, v.z).length())
	elif me.wish.length() > 0.1:
		scan_dir = sin(Time.get_ticks_msec() * 0.0013) * 0.5
		ty = atan2(-me.wish.x, -me.wish.z) + scan_dir
	else:
		ty = me.yaw + sin(Time.get_ticks_msec() * 0.0021) * 1.8 * delta
	# Aim error drifts, and shrinks the longer it tracks you.
	err_t -= delta
	if err_t <= 0.0:
		err_t = randf_range(0.18, 0.5)
		var m: float = deg_to_rad(d.err) * (1.0 + float(d.settle) * exp(-seen_t * 1.6)) * (1.0 + foe.velocity.length() * 0.06)
		err_goal = Vector2(randfn(0.0, 0.6), randfn(0.0, 0.4)) * m
	err = err.lerp(err_goal, minf(1.0, delta * 5.0))
	if target != Vector3.INF:
		ty += err.x
		tp += err.y
	var k: float = 1.0 - exp(-delta * float(d.turn) * (1.0 if seen else 0.6))
	me.yaw = wrapf(me.yaw + clampf(angle_difference(me.yaw, ty) * k, -delta * 11.0, delta * 11.0), -PI, PI)
	me.pitch = clampf(lerpf(me.pitch, tp, k), -1.4, 1.4)
	me.ads = seen and dist > 11.0 and w.kind != "melee" and me.reload_t <= 0.0
	# trigger
	if not seen or seen_t < react or me.busy():
		burst_t = 0.0
		return
	if w.kind == "melee":
		if dist < 2.4:
			me.try_fire(true, randf() < 0.3)
		return
	if w.kind == "rocket" and dist < 5.0:
		return
	var off := absf(angle_difference(me.yaw, ty)) + absf(me.pitch - tp)
	var tol := deg_to_rad(3.0) + 0.45 / maxf(dist, 1.0)
	rest_t -= delta
	if rest_t > 0.0 or off > tol:
		return
	if w.auto:
		if me.try_fire(true):
			burst_t += 60.0 / w.rpm
		if burst_t > d.burst * randf_range(0.7, 1.6) and dist > 5.0:
			burst_t = 0.0
			rest_t = d.rest * randf_range(0.5, 1.2)
	elif me.try_fire(true):
		rest_t = d.rest * randf_range(0.4, 1.0)
