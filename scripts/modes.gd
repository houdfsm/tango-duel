class_name Modes extends RefCounted
## The ways to play, and the silly rules of Party mode.

enum { DUEL, GUN_GAME, SURVIVAL, PARTY, SQUAD }

const LIST := [
	{name = "DUEL", desc = "12 rounds against one bot. Win money, buy better weapons.", col = Color("ff8a3c")},
	{name = "GUN GAME", desc = "Every kill gives you the next weapon. The last one is the katana.", col = Color("46c3ff")},
	{name = "SURVIVAL", desc = "Waves of soldiers, giants and tiny samurai. Spend what you earn between waves.", col = Color("ff5a4f")},
	{name = "PARTY", desc = "8 rounds, 8 ridiculous rules: big heads, moon jumps, rocket rumble...", col = Color("c77dff")},
	{name = "4 VS 4", desc = "Moggers against Brainrots. Bots fill both teams. First to 7 rounds.", col = Color("6be58f")},
]

const PARTY_ROUNDS := 8
const FIRST_TO := 7           # rounds to win a 4 vs 4
const LADDER := ["mp5", "mac10", "ak47", "m4a1", "shotgun", "m14", "m700", "deagle", "m1911", "katana"]

## grav, speed, jump: multipliers for both. bot_*: only the bot. only: allowed weapons. time: game speed.
const RULES := [
	{name = "MOON BOOTS", desc = "Gravity went on holiday.", grav = 0.3, jump = 1.1},
	{name = "BIG HEADS", desc = "Hard to miss. Hard to find a hat.", head = 2.6},
	{name = "SOMEBODY FED THE BOT", desc = "He is large. He is slow. He is angry.", bot_size = 1.5, bot_hp = 170.0, bot_speed = 0.8},
	{name = "POCKET SOLDIER", desc = "Where did he go? Look down.", bot_size = 0.5, bot_hp = 40.0, bot_speed = 1.15},
	{name = "ROCKET RUMBLE", desc = "Rockets only. What could go wrong?", only = ["rpg7"], grav = 0.7, dmg = 0.85},
	{name = "SAMURAI SPRINT", desc = "Katanas only, and far too much coffee.", only = ["katana"], speed = 1.25},
	{name = "SILLY RUN", desc = "Everyone forgot how legs work.", silly = true, speed = 1.1},
	{name = "TOO MUCH SUGAR", desc = "The whole world runs faster.", time = 1.3},
	{name = "SHOTGUN TRAMPOLINE", desc = "Shotguns and very bouncy shoes.", only = ["shotgun"], grav = 0.6, jump = 1.5},
	{name = "DANCE FEVER", desc = "Emotes heal you. Yes, really. Hold T and pick one.", heal = 22.0},
	{name = "HOT POTATO", desc = "Pistols, and a new grenade every 3 seconds.", only = ["m1911"], potato = true},
	{name = "SNIPERS ON THE MOON", desc = "One shot, one long jump.", only = ["m700"], grav = 0.35},
]

## Kill messages. %s is whoever lost.
const JOKES := ["%s was sent back to the lobby", "%s tripped over a bullet", "%s forgot to dodge", "%s is taking a nap", "%s has left the chat", "%s got a free haircut", "%s needs a new keyboard", "%s was politely asked to leave", "%s zigged, should have zagged"]
const JOKES_HEAD := ["%s lost their train of thought", "%s should have worn a better hat", "%s caught it with the face"]

static func title(mode: int) -> String:
	return (LIST[mode].name as String).capitalize().replace(" Vs ", " vs ")

static func ids(names: Array) -> Array:
	return names.map(func(n: String) -> int: return Weapons.index_of(n))
