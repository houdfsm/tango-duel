# Tango Duel

**An arena shooter for Windows: Team Moggers against Team Brainrot, 4 vs 4, online with up to 7 friends or against bots. Eight fighters to choose from, five big war zones, 12 realistic weapons and scopes, a shop with plenty of money, five game modes, a wheel full of emotes, and your own keyboard and controller layout. It keeps itself up to date. Game created by Tango.**

![Main menu](docs/menu.jpg)

| Choose your fighter | 4 vs 4 |
|---|---|
| ![](docs/fighters.jpg) | ![](docs/squad.jpg) |
| **The emote wheel (hold T)** | **Mewing** |
| ![](docs/emotes.jpg) | ![](docs/mewing.jpg) |
| **The scoreboard (hold Tab)** | **Play with friends: 8 in one room** |
| ![](docs/score.jpg) | ![](docs/friends.jpg) |
| **Buy and sell weapons and equipment** | **Look at every weapon and choose its sight** |
| ![](docs/shop.jpg) | ![](docs/weapons.jpg) |
| **The paralyzer: 6 seconds without moving** | **Sniper scope** |
| ![](docs/paralyzer.jpg) | ![](docs/scope.jpg) |
| **The katana** | **Reloading** |
| ![](docs/katana.jpg) | ![](docs/reload.jpg) |

| Blackgate Prison | The winners dance |
|---|---|
| ![](docs/prison.jpg) | ![](docs/online_end.jpg) |
| **Sunstone Ruins** | **Rust Harbor** |
| ![](docs/ruins.jpg) | ![](docs/harbor.jpg) |
| **Neon District** | **Frostline Bunker** |
| ![](docs/neon.jpg) | ![](docs/frost.jpg) |

## Play it on any PC (no install)

1. Open the [latest release](../../releases/latest) and download **TangoDuel-Windows.zip**.
2. Right-click the zip, choose **Extract All**.
3. Open the extracted folder and double-click **TangoDuel.exe**.

Windows may show "Windows protected your PC", because the app is not code-signed.
Click **More info**, then **Run anyway**.

### Updates

You only do this once. From version 1.3.0 on, the game looks for a new version when it starts, downloads it in the background, checks that the file is complete, and restarts as the new version. Click **LATER** to keep playing: it is then installed when you close the game. You can turn this off with **Settings > Automatic updates**.

- Versions 1.2.0 and older cannot update themselves. Download the zip one last time.
- Keep the game in a normal folder, such as Documents or the Desktop. In a protected folder like Program Files it can only show you a link to the download page.
- To check for updates, the game contacts GitHub. It sends nothing about you or your PC.

The first launch takes about 15 seconds while the graphics card prepares its shaders. After that it takes a few seconds.

**You need:** Windows 10 or 11 (64-bit), a graphics card with Vulkan support (Intel, AMD or NVIDIA), 4 GB of RAM, and about 2 GB of free disk space (updates need room to unpack).

Keep all the files in the folder together: **godot_iroh.dll** is needed for online play.

## Play with friends

Up to 8 players, each at home. No account, no router setup, and only the host has to choose the game.

1. Everyone needs the **same version** of the game. It updates itself, so just start it once.
2. One player clicks **PLAY WITH FRIENDS > OPEN A ROOM**, then **COPY INVITATION**, and sends that message to the others (Discord, WhatsApp, anything).
3. The others copy the whole message, click **PLAY WITH FRIENDS > PASTE AND JOIN**.
4. The host picks the game mode, the arena and the sides, then clicks **START**.

Click **CHANGE FIGHTER** in the room to pick who you play as. Your friends see it.

**4 vs 4:** your fighter decides your team, Moggers or Brainrot. Bots take every free place, so it works with 1 to 8 players. If a team already has four people, the fifth plays for the other side in that match.

**The other modes** have three kinds of sides: everyone alone, two teams, or all together against bots.

| | Alone or in two teams | Together against bots |
|---|---|---|
| **Duel** | Last player or team standing wins the round | Your team against as many bots |
| **Gun Game** | First to 10 kills | First to 10 kills, with bots in the race |
| **Survival** | | More enemies per player. Fallen friends return at the next wave |
| **Party** | A random player becomes the giant or the tiny one | The bots do |

Good to know:

- Windows may ask whether to allow the game on your network the first time. Click **Allow**.
- The room closes when the host leaves. Friends can join in the middle of a game, and a player with a slow PC drops in as soon as their game has loaded.
- Players connect directly to each other when possible, so people in your room could see your internet (IP) address. Only play with people you trust.
- If a direct connection is impossible, the game uses the free public relays of [Iroh](https://www.iroh.computer). They have speed limits and no guarantee, so a game may then lag.

## Fighters

Click **FIGHTERS** in the main menu. Everybody runs, aims and gets hit the same way: only the looks are different.

| Team Moggers | Team Brainrot |
|---|---|
| **Marlo** streams every kill, in a navy polo and under a head full of curls | **Triple T**, the wooden log with the bat, knocks three times |
| **El Chico** has cheekbones that cut glass | **Cappuccina** has a cup for a head, a tutu, and dances on tiptoe |
| **Clavicle** comes in black tie with a fresh fade | **Tralalero** is a shark with three legs and three sneakers |
| **Mewtiful** wears a crown and does not talk, he mews | **Chimpanzini** is half ape, half banana |

They are jokes about internet culture, not real people: the names are puns and the faces do not belong to anybody.

## Emotes

Hold **T** (**D-pad down** on a controller): a wheel with nine emotes opens. Push the mouse or the right stick towards one and let go.

- A short press on **T** does the last emote again, or stops the one you are doing.
- Right click closes the wheel. The number keys and the mouse wheel work as well.
- You cannot shoot while the wheel is open. Walking, jumping, aiming or shooting ends an emote.
- Everybody in the room sees and hears it. Bots like to join in, above all when you mew.

**Mewing** is the calm one: finger on the lips, along the jawline, and a slow nod, in time with a "bye bye" beat that was made for this game. Everybody in the room hears it.

**Your own song for mewing:** put a file called `mewing.mp3` (or `mewing.ogg`, `mewing.wav`) next to **TangoDuel.exe** and start the game again. It then plays instead of the beat. Only you hear it, and updates leave the file alone.

## Money and weapons

In **Duel**, **4 vs 4** and **Survival** you start with a pistol, a combat knife and a lot of money. Before every round (or wave) the shop opens for 30 seconds:

- Click a weapon twice or press its number to buy it.
- **Everything can be sold again:** weapons, shields, medkits, walls and grenades. You get the full price back, or 60% for a gun that was already fired. Right-click a weapon to sell it.
- **SAME AS LAST TIME** buys what you had in the last fight.
- Press **B** to put the shop away and look around, and **B** again to come back.
- Click **READY** when you have everything. As soon as everybody is ready, the fight starts.
- Forgot something? The shop can still be opened with **B** in the first 20 seconds of the fight. It closes when somebody hits you.

| | Duel and 4 vs 4 | Survival |
|---|---|---|
| Start | $10,000 | $6,000 |
| Every kill | $500 | $100 to $400, depending on the enemy |
| Round or wave | $5,000 for a win, $4,000 to $5,500 for a loss | $1,500 plus $150 per wave |
| What you bought | You keep it until you die | You keep it |

| | Price | | Price |
|---|---|---|---|
| AK-47 | $1,500 | RPG-7 | $3,000 |
| M4A1 | $1,600 | Desert Eagle | $1,000 |
| MP5 | $1,200 | Katana | $800 |
| MAC-10 | $600 | Shield (50 / 100) | $250 / $500 |
| Pump shotgun | $1,000 | Medkit, wall | $150 each |
| M700 sniper | $2,600 | Grenade | $300 |
| M14 | $1,900 | Paralyzer | $500 |

You can save up to $30,000. The bots buy their weapons too. In Gun Game and Party the weapons are part of the rules, so there is no shop.

**WEAPONS** in the main menu shows every weapon from all sides with its damage, range and speed. Choose its sight there, and your favourite: it is selected first in the shop.

## Mini map

The map in the top left corner turns with you. Press **M** for the big one, with everything you can pick up.

- **White arrow:** you. **Coloured arrows:** your friends.
- **Red arrows:** enemies you can see, who fired in the last two seconds, or who are **making noise**: running, jumping and sliding.
- Hold **Shift** to walk silently. Nobody hears you, and you stay off their map. Listen for the others: you hear which side their steps come from.

## Controls

Everything can be changed under **CONTROLS** in the main menu, or **Settings > Customize controls**: one column for keyboard and mouse, one for a controller. If a key is taken, the two actions trade places.

Keys follow their position on the keyboard, so on AZERTY you move with ZQSD. The Controls screen shows the letters for your own keyboard.

| Action | Key (QWERTY) | Controller |
|---|---|---|
| Move / look | W A S D / mouse | Left stick / right stick |
| Fire, or a quick cut with a blade | Left click | RT |
| Aim, or a slow, heavy strike with a blade | Right click | LT |
| Jump, and climb onto things up to chest height | Space | A |
| Silent walk, or hold your breath in a scope | Shift | L3 |
| Crouch, or slide while running | Ctrl | B |
| Reload | R | X |
| Grenade / paralyzer | G / F | LB / R3 |
| Shop | B | D-pad right |
| Emotes: hold for the wheel, tap for the last one | T | D-pad down |
| Scoreboard | Tab (hold) | View / Back (hold) |

The Controls screen lists all the others, such as medkit, wall, map and sights. **F3** shows the render stats, and **Esc** pauses.

**Aiming:** click once to aim and once more to stop, or hold the button. Choose in **Settings > Aiming / scope**.

## Game modes

| Mode | How it works |
|---|---|
| **4 vs 4** | Moggers against Brainrot. A round is won when the other team is down, and the first team with 7 rounds wins. When you are out you watch your team: click for the next player, and alone against bots hold jump to make it three times faster. |
| **Duel** | 12 rounds against one bot from the other team. Win money and buy better weapons before each round. Most rounds won takes the match. |
| **Gun Game** | Every kill gives you the next weapon. The last one is the katana. First to 10 kills wins. Falling off the map costs you a weapon. |
| **Survival** | Waves of soldiers, tiny samurai, rocket guys and giants. They get more numerous each wave. Spend what you earn between waves. Do an emote after a kill for style points. Your best wave is saved. |
| **Party** | 8 rounds, each with a surprise rule: moon gravity, big heads, a giant bot, a pocket-size bot, rockets only, katanas only, shotguns on trampolines, emotes that heal you, and more. |

## What is in the game

- **12 weapons:** AK-47, M4A1, MP5, MAC-10, pump shotgun, M700 sniper, M14, RPG-7, M1911, Desert Eagle, combat knife, katana.
- **The paralyzer:** a grenade that does no damage, but whoever is within 5.5 metres and has no wall in between cannot move or shoot for 6 seconds, only look around. It catches you as well if you stand too close. Afterwards nobody can be caught again for 5 seconds.
- **Few grenades:** you start each round with one and can carry two, and only one paralyzer.
- **Rifles take time, some weapons take one shot:** the AK-47, M4A1 and MP5 do 20 damage to the body and 35 to the head. One hit in the head from the Desert Eagle or the sniper kills, even through a full shield. So does the heavy strike of the katana.
- **Every weapon reloads in its own way**, by itself when it is empty. The screen warns you when you run low. The pistol never runs out.
- **The lighter the weapon, the faster you run:** the knife is the fastest, then the katana, the pistols, the submachine guns and the rifles. The rocket launcher is the slowest.
- **Hands that really hold the weapon:** every finger lies where it belongs, on the grip, the trigger, the pump or the magazine. Your own arms have veins, nails, sleeves and watches, and every fighter has their own: fur, fins, wood or a dinner jacket.
- **Weapons with weight:** they lag behind when you turn, dip when you land, move with your steps and swing up when you draw them.
- **Bodies with weight:** it takes a moment to get going, to turn around and to stop. You are slower uphill, after a landing and when you are hit, and bullets push. Fighters lean into their steps and fall differently depending on what hit them.
- **Eight fighters** with motion-captured movement. They press the stock of a rifle into the shoulder, look over the sights, reload, heal and crouch like people.
- **9 emotes.** The bot sometimes puts its gun down and joins you. If it wins, it dances over you.
- **Cover you bring yourself:** two folding steel walls with a window of armoured glass at the start of every round.
- **5 maps** full of places to hide: Rust Harbor, Sunstone Ruins, Neon District, Frostline Bunker and **Blackgate Prison**, a ruined cell block with watchtowers and barbed wire. Houses, trenches of sandbags, wrecks, rooftops and tunnels.
- **4 bot levels:** Easy, Normal, Hard, Insane. The bot only reacts to what it can see or hear.
- **Sliding:** slide under fire, and jump out of a slide to keep your speed.
- **Real gun sounds:** recordings of real rifles, pistols and shotguns, with their echo, and duller from far away.
- **Real footsteps** for stone, sand and snow. Their volume has its own slider in Settings.

## Aiming

Press **V** to change the sight on your weapon: iron sights, red dot, 2X holographic, 4X scope, or 8X on the sniper. Each weapon takes the sights that suit it, and the game remembers your choice.

Scopes work like real ones: a round lens with an etched reticle and the distance to the target. Your breathing moves the aim, so hold **Shift** to hold your breath for a steady shot.

**A very slight aim assist, the same for everybody:** over an enemy you can see, your view turns a little slower, and a bullet that would miss the body by a few centimetres still hits it. On a controller the view also follows a little while you move. It never helps with headshots, and you still have to find, lead and hit your enemy yourself. You can turn it off in Settings.

**Crosshair:** choose one of three in **Settings > Crosshair**: the cross with a gap, which opens when you move or shoot, a small plus, or just a red dot.

![The three crosshairs](docs/crosshairs.jpg)

## Graphics: Low, Normal, High

![The same view on Low, Normal and High](docs/graphics.jpg)

| | Low | Normal | High |
|---|---|---|---|
| Resolution | 60% | 80%, sharpened | 85%, sharpened. 100% on a separate graphics card (up to 1440 lines) |
| Shadows | Hard, close by | Soft | Soft, detailed, far. Also from lamps on a separate graphics card |
| Textures | Soft | Sharp | Sharpest, also at flat angles |
| Edges | Not smoothed | Smoothed | Smoothed (4x MSAA on a separate graphics card) |
| Extras | None | Glow, bullet holes | Glow, more bullet holes, contact shadows, reflections on wet streets. Light in fog on a separate graphics card |
| Rain and snow | Light | Medium | Full |

Brightness is matched between the levels, and has its own slider in Settings. **Dynamic resolution** lowers the resolution a little when the graphics card cannot keep up.

Measured at 1920x1080 on a laptop with Intel integrated graphics (Core Ultra 5 135U): in 4 vs 4 with eight different fighters **Normal** runs at about 80 FPS and **High** at about 65 FPS, and faster with fewer of them. If it runs slowly, choose Low.

The game only draws what you are looking at: things outside your view or hidden behind walls are skipped. Press **F3** in a match to see how much is being drawn.

## Run or change the source code

1. Install [Godot 4.8](https://godotengine.org/download) (standard version). On Windows: `winget install GodotEngine.GodotEngine`
2. Get the code: `git clone https://github.com/houdfsm/tango-duel.git`
3. Open Godot, choose **Import**, and select `project.godot`. The first import takes a minute or two.
4. Press **F5** to play.

To build the app yourself: **Editor > Manage Export Templates > Download**, then **Project > Export > Windows > Export Project**.

| Path | Contents |
|---|---|
| `scripts/actor.gd` | Movement, health, weapons and items, shared by you and the bot |
| `scripts/player.gd` | First-person controls and camera |
| `scripts/brain.gd` | Bot AI |
| `scripts/weapons.gd` | Weapon stats and models |
| `scripts/modes.gd` | Game modes, party rules, jokes |
| `scripts/fighter.gd`, `rig.gd` | The eight fighters: posing, holding weapons, emotes, falling |
| `scripts/grips.gd`, `heft.gd`, `loose.gd` | Where every finger lies, how heavy a weapon feels, tails and tutus that swing |
| `scripts/wheel.gd`, `mew.gd` | The emote wheel, and mewing |
| `scripts/skins.gd` | The screen to choose your fighter |
| `scripts/motion.gd` | How weapons move: reloading and blade attacks |
| `scripts/controls.gd` | The screen to change keys and controller buttons |
| `scripts/arena.gd` | The five maps |
| `scripts/purse.gd`, `armory.gd` | Money and prices, the weapon screen and shop |
| `scripts/minimap.gd` | Mini map and big map |
| `scripts/game.gd` | Settings, difficulty levels, graphics presets |
| `scripts/net.gd`, `lobby.gd`, `online.gd` | Rooms, the room screen, online matches |
| `scripts/updater.gd` | Automatic updates |
| `scripts/match.gd`, `hud.gd`, `menu.gd` | Rounds, on-screen display, menus |

Tests (run from the project folder):

```
godot --headless --path . -s tools/check.gd
godot --headless --path . -s tools/input_test.gd
godot --headless --path . -s tools/flow_test.gd
godot --headless --path . -s tools/modes_test.gd
```

After changing a map, a weapon or a sight, run `tools/bake_optics.gd`, `tools/bake_gear.gd` and `tools/bake_ui.tscn` again: they make the sights, the Desert Eagle, the knife and the equipment, the weapon pictures and the mini maps.

The brainrot fighters, the arms you see from your own eyes and everything the moggers wear are built by scripts in `tools/people` (they need [Blender 4.5](https://www.blender.org)), and `tools/bake_people.gd` turns them into game files. `tools/hands` works out how the fingers close around each weapon.

`tools/net_test.gd` lets several copies on one computer play an online match by themselves. The first lines of the file show how.

## Credits

**Game created by Tango.**

- Engine: [Godot](https://godotengine.org) (MIT)
- Fighters: made for this game, with bodies and animations from [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) (MIT)
- Weapons: [Stein Indie](https://stein-indie.itch.io/classic-weapons-pack), [3dmodelscc0](https://3dmodelscc0.itch.io/free-cc0-guns-explosives-pack), [Low Poly RPG7](https://opengameart.org/content/low-poly-rpg7) (all CC0)
- Desert Eagle, combat knife and equipment models: made for this game
- Textures, skies, katana and prop models: [Poly Haven](https://polyhaven.com) (CC0)
- Font: Rajdhani by Indian Type Foundry (SIL Open Font License, see `assets/fonts/OFL.txt`)
- Full licence texts: [THIRD_PARTY.txt](THIRD_PARTY.txt)
- Footsteps: [Fantozzi's Footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone) and [42 Snow and Gravel Footsteps](https://opengameart.org/content/42-snow-and-gravel-footsteps) by Corsica_S and qubodup (both CC0)
- Gunshots and explosions: [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) by Ben Jaszczak, Brian Nelson, Kevin Heras and Matthew Nanney (CC0)
- Online connection: [Godot Iroh](https://github.com/tipragot/godot-iroh) by Tipragot (MIT)
- The "bye bye" voices in the mewing beat: [owstu](https://freesound.org/people/owstu/sounds/534715/) and [Alivvie](https://freesound.org/people/Alivvie/sounds/323361/) on Freesound (CC0)
- Other sound effects and music, including the mewing beat itself: generated by `tools/make_audio.py`, `tools/make_zap.py` and `tools/make_mew.py`

## Publishing a new version

Set the new number in `project.godot` (`config/version`) and `export_presets.cfg`, commit and push. Then push the same number as a tag, and GitHub builds the app and adds it to the releases page (see `.github/workflows/release.yml`):

```
git tag v1.7.2
git push origin v1.7.2
```

Players get the new version by themselves the next time they start the game.
