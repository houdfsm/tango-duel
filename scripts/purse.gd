class_name Purse extends RefCounted
## One fighter's money, guns and equipment. Used wherever there is a shop: Duel, 4 vs 4 and Survival.

const START := 10000
const TOP := 30000
const KILL := 500
const WIN := 5000
const WAVE := 1500            # Survival: for every wave, plus a little more each time
const LOSS := [4000, 4500, 5000, 5500]      # losing several times in a row pays more, so nobody is out of the fight
const BASE := [Weapons.PISTOL, Weapons.KNIFE]
const SHOP_TIME := 30.0       # before a round; it starts at once when everybody is ready
const LATE := 20.0            # and the shop stays open for the first seconds of the fight
const USED := 0.6             # the share of the price you get for a gun that was fired
const POINT := 5              # one point of shield costs this much, and is worth as much when you sell it
const GEAR := [
	{id = "armor", name = "HEAVY SHIELD", price = 500, amount = 100, pic = "gear_plate"},
	{id = "light", name = "LIGHT SHIELD", price = 250, amount = 50, pic = "gear_plate"},
	{id = "medkit", name = "MEDKIT", price = 150, pic = "gear_medkit"},
	{id = "barrier", name = "WALL", price = 150, pic = "gear_wall"},
	{id = "grenade", name = "GRENADE", price = 300, pic = "gear_frag"},
	{id = "stun", name = "PARALYZER", price = 500, pic = "gear_stun"},
]
## What bots like to buy, out of 100.
const TASTE := {ak47 = 24, m4a1 = 24, mp5 = 15, mac10 = 5, shotgun = 8, m700 = 7, m14 = 10, rpg7 = 2, deagle = 5}

signal paid(amount: int)
var money := START
var guns: Array = BASE.duplicate()
var fresh := {}               # guns nobody has fired yet: the whole price comes back
var bought := {}              # equipment that was paid for; what everybody gets for free cannot be sold
var lost := 0
var _last := {}               # guns and equipment you went into the last fight with
var _kept := {}

static func money_text(n: int) -> String:
	return "$%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else "$%d" % n

func earn(n: int) -> void:
	money = mini(TOP, money + n)
	paid.emit(n)

func round_over(won: bool, draw := false) -> void:
	if won:
		lost = 0
		earn(WIN)
	else:
		earn(LOSS[mini(lost, LOSS.size() - 1)])
		if not draw: lost += 1

## Between two rounds: going down costs you everything you bought. If you survive, you keep it (see unpack).
func pack(a: Actor) -> void:
	_kept = {} if a.dead else {shield = a.shield, items = a.items.duplicate()}
	if a.dead:
		guns = BASE.duplicate()
		fresh.clear()
		bought.clear()

func unpack(a: Actor) -> void:
	if _kept.is_empty():
		return
	a.shield = _kept.shield
	for k: String in a.items:
		a.items[k] = maxi(a.items[k], _kept.items.get(k, 0))
	_kept = {}

# --- guns ------------------------------------------------------------------------

func buy_gun(i: int, a: Actor = null) -> bool:
	var price: int = Weapons.LIST[i].price
	if i in guns or price > money:
		return false
	money -= price
	guns.append(i)
	fresh[i] = true
	if a and i < a.ammo.size():
		a.ammo[i] = {mag = Weapons.LIST[i].mag, res = Weapons.LIST[i].res, rel = 0.0}
	return true

func gun_value(i: int) -> int:
	return int(Weapons.LIST[i].price) if fresh.has(i) else int(Weapons.LIST[i].price * USED)

func can_sell(i: int) -> bool:
	return i in guns and i not in BASE

func sell_gun(i: int) -> bool:
	if not can_sell(i):
		return false
	money += gun_value(i)
	fresh.erase(i)
	guns.erase(i)
	return true

# --- shield, medkits, walls, grenades ------------------------------------------------

## A shield is filled up to its size, so you only pay for what is missing.
func gear_cost(a: Actor, g: Dictionary) -> int:
	return ceili((g.amount - a.shield) * POINT) if g.has("amount") else int(g.price)

func gear_full(a: Actor, g: Dictionary) -> bool:
	return a.shield >= g.amount if g.has("amount") else a.items[g.id] >= Actor.MAX_ITEMS[g.id]

func can_gear(a: Actor, g: Dictionary) -> bool:
	return not gear_full(a, g) and money >= gear_cost(a, g)

func buy_gear(a: Actor, g: Dictionary) -> bool:
	if not can_gear(a, g):
		return false
	money -= gear_cost(a, g)
	if g.has("amount"):
		a.shield = g.amount
	else:
		a.items[g.id] += 1
		bought[g.id] = mini(bought.get(g.id, 0) + 1, a.items[g.id])
	return true

## What selling one piece brings now; 0 if there is nothing to sell. Your shield sits on the card of its size.
func gear_value(a: Actor, g: Dictionary) -> int:
	if g.has("amount"):
		return int(a.shield * POINT) if (a.shield > 50.0) == (g.amount > 50) else 0
	return int(g.price) if mini(bought.get(g.id, 0), a.items[g.id]) > 0 else 0

func sell_gear(a: Actor, g: Dictionary) -> bool:
	var v := gear_value(a, g)
	if v <= 0:
		return false
	money += v
	if g.has("amount"):
		a.shield = 0.0
	else:
		a.items[g.id] -= 1
		bought[g.id] = mini(bought[g.id] - 1, a.items[g.id])
	return true

# --- the same again --------------------------------------------------------------------

## Notes what you go into the fight with. `more`: something was added after it began.
func remember(a: Actor, more := false) -> void:
	var g := guns.filter(func(i: int) -> bool: return i not in BASE)
	var it := a.items.duplicate()
	var sh := a.shield
	if more and not _last.is_empty():
		for i: int in _last.guns:
			if i not in g: g.append(i)
		for k: String in it: it[k] = maxi(it[k], _last.items.get(k, 0))
		sh = maxf(sh, _last.shield)
	_last = {guns = g, shield = sh, items = it}

## Everything from the last fight that is missing now.
func missing(a: Actor) -> Array:
	var out := []
	if _last.is_empty():
		return out
	for i: int in _last.guns:
		if i not in guns: out.append(i)
	for g: Dictionary in GEAR:
		if g.has("amount"):
			if (_last.shield > 50.0) == (g.amount > 50) and _last.shield > 0.0 and a.shield < g.amount: out.append(g)
		else:
			for n in _last.items.get(g.id, 0) - a.items[g.id]: out.append(g)
	return out

func missing_cost(a: Actor) -> int:
	var n := 0
	for q: Variant in missing(a):
		n += int(Weapons.LIST[q].price) if q is int else gear_cost(a, q)
	return n

func buy_again(a: Actor) -> bool:
	var any := false
	for q: Variant in missing(a):
		if (buy_gun(q, a) if q is int else buy_gear(a, q)): any = true
	return any

# --- bots ---------------------------------------------------------------------------------

## What bots do with their money: a gun they like, a shield, and now and then something to throw.
func auto_buy(a: Actor) -> void:
	if guns.size() <= BASE.size() or money > 16000 and randf() < 0.35:
		var pool := range(Weapons.LIST.size()).filter(func(i: int) -> bool: return i not in guns and TASTE.has(Weapons.LIST[i].id) and Weapons.LIST[i].price <= money)
		var sum := 0
		for i: int in pool: sum += int(TASTE[Weapons.LIST[i].id])
		var roll := randi() % maxi(1, sum)
		for i: int in pool:
			roll -= int(TASTE[Weapons.LIST[i].id])
			if roll < 0:
				buy_gun(i, a)
				break
	for g: Dictionary in GEAR:
		if randf() < float({armor = 1.0, light = 1.0, medkit = 0.6, barrier = 0.4, grenade = 0.4, stun = 0.3}[g.id]):
			buy_gear(a, g)

## The gun to hold when the fight starts.
func best() -> int:
	var b: int = Weapons.PISTOL
	for i: int in guns:
		if Weapons.LIST[i].price > Weapons.LIST[b].price or fresh.has(i) and not fresh.has(b):
			b = i
	return b
