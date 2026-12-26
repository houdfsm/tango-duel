class_name Purse extends RefCounted
## One fighter's money and the guns they own. Used in Duel and Survival.

const START := 3000
const TOP := 12000
const KILL := 300
const WIN := 3000
const LOSS := [2000, 2500, 3000, 3400]      # losing several times in a row pays more, so nobody is out of the fight
const BASE := [Weapons.PISTOL, Weapons.KNIFE]
const SHOP_TIME := 30.0
const GEAR := [
	{id = "armor", name = "HEAVY SHIELD", price = 1000, amount = 100, pic = "gear_plate"},
	{id = "light", name = "LIGHT SHIELD", price = 500, amount = 50, pic = "gear_plate"},
	{id = "medkit", name = "MEDKIT", price = 300, pic = "gear_medkit"},
	{id = "barrier", name = "WALL", price = 300, pic = "gear_wall"},
	{id = "grenade", name = "GRENADE", price = 250, pic = "gear_frag"},
]

signal paid(amount: int)
var money := START
var guns: Array = BASE.duplicate()
var fresh := {}               # bought in this buying time: can still be given back
var lost := 0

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

## Going down costs you the guns you bought.
func drop_guns() -> void:
	guns = BASE.duplicate()

func buy_gun(i: int) -> bool:
	var price: int = Weapons.LIST[i].price
	if i in guns or price > money:
		return false
	money -= price
	guns.append(i)
	fresh[i] = true
	return true

func give_back(i: int) -> bool:
	if not fresh.has(i):
		return false
	fresh.erase(i)
	guns.erase(i)
	money += int(Weapons.LIST[i].price)
	return true

func can_gear(a: Actor, g: Dictionary) -> bool:
	return money >= g.price and (a.shield < g.amount if g.has("amount") else a.items[g.id] < Actor.MAX_ITEMS[g.id])

func buy_gear(a: Actor, g: Dictionary) -> bool:
	if not can_gear(a, g):
		return false
	money -= int(g.price)
	if g.has("amount"):
		a.shield = g.amount
	else:
		a.items[g.id] += 1
	return true

## What bots do with their money: the best gun they can pay for, most of the time.
func auto_buy(a: Actor) -> void:
	fresh.clear()
	if guns.size() <= BASE.size() or money > 7000:
		var pool := range(Weapons.LIST.size()).filter(func(i: int) -> bool: return i not in guns and i != Weapons.KATANA and Weapons.LIST[i].price <= money)
		pool.sort_custom(func(x: int, y: int) -> bool: return Weapons.LIST[x].price > Weapons.LIST[y].price)
		if not pool.is_empty() and randf() < 0.9:
			buy_gun(pool[randi() % mini(3, pool.size())])
	for g: Dictionary in GEAR:
		if money > int(g.price) + (100 if g.has("amount") else 500):
			buy_gear(a, g)

## The gun to hold when the fight starts.
func best() -> int:
	var b: int = Weapons.PISTOL
	for i: int in guns:
		if Weapons.LIST[i].price > Weapons.LIST[b].price or fresh.has(i) and not fresh.has(b):
			b = i
	return b
