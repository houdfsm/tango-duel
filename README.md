# Tango Duel

**An arena shooter for Windows: play online with up to 7 friends or against bots, in five big war zones, with realistic weapons and scopes, real gun sounds, a weapon shop, human fighters and four game modes. It keeps itself up to date. Game created by Tango.**

![Main menu](docs/menu.jpg)

| Play with friends: 8 in one room | Online in Blackgate Prison |
|---|---|
| ![](docs/friends.jpg) | ![](docs/online.jpg) |

| Buy weapons before every round | Look at every weapon and choose its sight |
|---|---|
| ![](docs/shop.jpg) | ![](docs/weapons.jpg) |

| Blackgate Prison, with the mini map | Sniper scope |
|---|---|
| ![](docs/prison.jpg) | ![](docs/scope.jpg) |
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

**Sides:** everyone alone, two teams, or all together against bots.

| | Alone or in two teams | Together against bots |
|---|---|---|
| **Duel** | Last player or team standing wins the round | Your team against as many bots |
| **Gun Game** | First to 10 kills | First to 10 kills, with bots in the race |
| **Survival** | | More enemies per player. Fallen friends return at the next wave |
| **Party** | A random player becomes the giant or the tiny one | The bots do |

![End of an online game](docs/online_end.jpg)

Good to know:

- Windows may ask whether to allow the game on your network the first time. Click **Allow**.
- The room closes when the host leaves. Friends can join in the middle of a game, and a player with a slow PC drops in as soon as their game has loaded.
- Players connect directly to each other when possible, so people in your room could see your internet (IP) address. Only play with people you trust.
- If a direct connection is impossible, the game uses the free public relays of [Iroh](https://www.iroh.computer). They have speed limits and no guarantee, so a game may then lag.

## Money and weapons

In **Duel** and **Survival** you start with a pistol, a katana and some money. Before every round (or wave) the shop opens for 30 seconds:

- Click a weapon twice or press its number to buy it. Do it again to give it back.
- You can also buy potions, medkits, shield walls, grenades and a full shield.
- Click **READY** or press **B** to start. Online, the round starts as soon as everybody is ready.

| | Duel | Survival |
|---|---|---|
| Start | $3,000 | $2,500 |
| Every kill | $300 | $150 to $500, depending on the enemy |
| Round or wave | $3,000 for a win, $2,000 to $3,400 for a loss | $1,000 plus $150 per wave |
| Your weapons | You keep them until you die | You keep them |

You can carry up to $12,000. The bots buy their weapons too. In Gun Game and Party the weapons are part of the rules, so there is no shop.

**WEAPONS** in the main menu shows every weapon from all sides with its damage, range and speed. Choose its sight there, and your favourite: it is selected first in the shop.

## Mini map

The map in the top left corner turns with you. Press **M** for the big one, with everything you can pick up.

- **White arrow:** you. **Coloured arrows:** your friends.
- **Red arrows:** enemies you can see, or who fired in the last two seconds.

## Controls

Keys follow their position on the keyboard, so on AZERTY you move with ZQSD. The Controls screen in the menu shows the letters for your own keyboard.

| Action | Key (QWERTY) |
|---|---|
| Move / look | W A S D / mouse |
| Fire / aim | Left click / right click |
| Jump / sprint / crouch | Space / Shift / Ctrl |
| Slide | C while moving, or Ctrl while sprinting |
| Change the sight | V |
| Reload | R |
| Weapons | 1 to 0, or mouse wheel |
| Last weapon | X |
| Big map | M |
| Close the shop | B |
| Drink shield potion (+50 shield) | Q |
| Medkit (+65 health) | H |
| Deploy shield wall | E |
| Throw grenade | G |
| Dance | T, then 1 to 8 to change the move. Walk or shoot to stop |
| Render stats | F3 |
| Pause | Esc |

## Game modes

| Mode | How it works |
|---|---|
| **Duel** | 12 rounds against one bot. Win money and buy better weapons before each round. Most rounds won takes the match. |
| **Gun Game** | Every kill gives you the next weapon. The last one is the katana. First to 10 kills wins. Falling off the map costs you a weapon. |
| **Survival** | Waves of soldiers, tiny samurai, rocket guys and giants. They get more numerous each wave. Spend what you earn between waves. Dance after a kill for style points. Your best wave is saved. |
| **Party** | 8 rounds, each with a surprise rule: moon gravity, big heads, a giant bot, a pocket-size bot, rockets only, katanas only, shotguns on trampolines, dancing that heals you, and more. |

## What is in the game

- **10 weapons plus grenades:** AK-47, M4A1, MP5, MAC-10, pump shotgun, M700 sniper, M14, RPG-7, M1911, katana.
- **Human fighters** with motion-captured movement that aim, reload, drink, crouch and fall like people.
- **8 dances.** The bot sometimes puts its gun down and joins you. If it wins, it dances over you.
- **Shields:** potions to drink and energy walls to place. More of both spawn around each map.
- **5 maps** full of places to hide: Rust Harbor, Sunstone Ruins, Neon District, Frostline Bunker and **Blackgate Prison**, a ruined cell block with watchtowers and barbed wire. Houses, trenches of sandbags, wrecks, rooftops and tunnels.
- **4 bot levels:** Easy, Normal, Hard, Insane. The bot only reacts to what it can see or hear.

- **Sliding:** slide under fire, and jump out of a slide to keep your speed.
- **Real gun sounds:** recordings of real rifles, pistols and shotguns, with their echo, and duller from far away.
- **Real footsteps** for stone, sand and snow. Their volume has its own slider in Settings.

## Aiming

Press **V** to change the sight on your weapon: iron sights, red dot, 2X holographic, 4X scope, or 8X on the sniper. Each weapon takes the sights that suit it, and the game remembers your choice.

Scopes work like real ones: a round lens with an etched reticle and the distance to the target. Your breathing moves the aim, so hold **Shift** to hold your breath for a steady shot.

Bullets go where you point. **Settings > Aim assist** has three levels:

- **Off:** nothing helps you.
- **Normal** (default): near misses still hit, and the mouse slows down a little over an enemy.
- **Strong:** the same, but more generous.

The crosshair turns red when it is on an enemy.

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

Measured at 1920x1080 on a laptop with Intel integrated graphics (Core Ultra 5 135U): **Normal** about 88 to 108 FPS, **High** about 50 to 64 FPS, depending on the map. If it runs slowly, choose Low.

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
| `scripts/fighter.gd`, `rig.gd` | The human body: posing, dances, falling |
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

After changing a map, a weapon or a sight, run `tools/bake_optics.gd` and `tools/bake_ui.tscn` again: they make the sight models, the weapon pictures and the mini maps.

`tools/net_test.gd` lets several copies on one computer play an online match by themselves. The first lines of the file show how.

## Credits

**Game created by Tango.**

- Engine: [Godot](https://godotengine.org) (MIT)
- Characters and animations: [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) (MIT)
- Weapons: [Stein Indie](https://stein-indie.itch.io/classic-weapons-pack), [3dmodelscc0](https://3dmodelscc0.itch.io/free-cc0-guns-explosives-pack), [Low Poly RPG7](https://opengameart.org/content/low-poly-rpg7) (all CC0)
- Textures, skies, katana and prop models: [Poly Haven](https://polyhaven.com) (CC0)
- Font: Rajdhani by Indian Type Foundry (SIL Open Font License, see `assets/fonts/OFL.txt`)
- Full licence texts: [THIRD_PARTY.txt](THIRD_PARTY.txt)
- Footsteps: [Fantozzi's Footsteps](https://opengameart.org/content/fantozzis-footsteps-grasssand-stone) and [42 Snow and Gravel Footsteps](https://opengameart.org/content/42-snow-and-gravel-footsteps) by Corsica_S and qubodup (both CC0)
- Gunshots and explosions: [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library) by Ben Jaszczak, Brian Nelson, Kevin Heras and Matthew Nanney (CC0)
- Online connection: [Godot Iroh](https://github.com/tipragot/godot-iroh) by Tipragot (MIT)
- Other sound effects and music: generated by `tools/make_audio.py`

## Publishing a new version

Set the new number in `project.godot` (`config/version`) and `export_presets.cfg`, commit and push. Then push the same number as a tag, and GitHub builds the app and adds it to the releases page (see `.github/workflows/release.yml`):

```
git tag v1.4.1
git push origin v1.4.1
```

Players get the new version by themselves the next time they start the game.
