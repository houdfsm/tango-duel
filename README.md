# Tango Duel

**An arena shooter for Windows: play online with up to 3 friends or against bots, with realistic weapons, human fighters, four game modes and a lot of dancing. Game created by Tango.**

![Main menu](docs/menu.jpg)

| Play with friends: pick any mode | Online party |
|---|---|
| ![](docs/friends.jpg) | ![](docs/online.jpg) |

| Survival: giants and tiny samurai | Party: big heads |
|---|---|
| ![](docs/survival.jpg) | ![](docs/party.jpg) |
| **Dance, and the bot may join in** | **Rust Harbor** |
| ![](docs/dance.jpg) | ![](docs/harbor.jpg) |
| **Neon District** | **Frostline Bunker** |
| ![](docs/neon.jpg) | ![](docs/frost.jpg) |

## Play it on any PC (no install)

1. Open the [latest release](../../releases/latest) and download **TangoDuel-Windows.zip**.
2. Right-click the zip, choose **Extract All**.
3. Open the extracted folder and double-click **TangoDuel.exe**.

Windows may show "Windows protected your PC", because the app is not code-signed.
Click **More info**, then **Run anyway**.

The first launch takes about 15 seconds while the graphics card prepares its shaders. After that it takes a few seconds.

**You need:** Windows 10 or 11 (64-bit), a graphics card with Vulkan support (Intel, AMD or NVIDIA), 4 GB of RAM, and about 500 MB of disk space.

Keep all the files in the folder together: **godot_iroh.dll** is needed for online play.

## Play with friends

Up to 4 players, each at home. No account, no router setup, and only the host has to choose the game.

1. Everyone downloads the **same version** of the game.
2. One player clicks **PLAY WITH FRIENDS > OPEN A ROOM**, then **COPY INVITATION**, and sends that message to the others (Discord, WhatsApp, anything).
3. The others copy the whole message, click **PLAY WITH FRIENDS > PASTE AND JOIN**.
4. The host picks the game mode, the arena and the sides, then clicks **START**.

| | Against each other | Together against bots |
|---|---|---|
| **Duel** | Last one standing wins the round | Your team against as many bots |
| **Gun Game** | First to 10 kills | First to 10 kills, with bots in the race |
| **Survival** | | More enemies per player. Fallen friends return at the next wave |
| **Party** | A random player becomes the giant or the tiny one | The bots do |

![End of an online game](docs/online_end.jpg)

Good to know:

- Windows may ask whether to allow the game on your network the first time. Click **Allow**.
- The room closes when the host leaves. Friends cannot join in the middle of a game, only between games.
- Players connect directly to each other when possible, so people in your room could see your internet (IP) address. Only play with people you trust.
- If a direct connection is impossible, the game uses the free public relays of [Iroh](https://www.iroh.computer). They have speed limits and no guarantee, so a game may then lag.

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
| **Duel** | 12 rounds against one bot with every weapon. Most rounds won takes the match. |
| **Gun Game** | Every kill gives you the next weapon. The last one is the katana. First to 10 kills wins. Falling off the map costs you a weapon. |
| **Survival** | Waves of soldiers, tiny samurai, rocket guys and giants. They get more numerous each wave. Dance after a kill for style points. Your best wave is saved. |
| **Party** | 8 rounds, each with a surprise rule: moon gravity, big heads, a giant bot, a pocket-size bot, rockets only, katanas only, shotguns on trampolines, dancing that heals you, and more. |

## What is in the game

- **10 weapons plus grenades:** AK-47, M4A1, MP5, MAC-10, pump shotgun, M700 sniper, M14, RPG-7, M1911, katana.
- **Human fighters** with motion-captured movement that aim, reload, drink, crouch and fall like people.
- **8 dances.** The bot sometimes puts its gun down and joins you. If it wins, it dances over you.
- **Shields:** potions to drink and energy walls to place. More of both spawn around each map.
- **4 maps** and **4 bot levels:** Easy, Normal, Hard, Insane. The bot only reacts to what it can see or hear.

- **Sliding:** slide under fire, and jump out of a slide to keep your speed.
- **Real footsteps** for stone, sand and snow. Their volume has its own slider in Settings.

## Aiming

Press **V** to change the sight on your weapon: iron sights, red dot, 2X holographic, 4X scope, or 8X on the sniper. Each weapon takes the sights that suit it, and the game remembers your choice.

Bullets go where you point. **Settings > Aim assist** has three levels:

- **Off:** nothing helps you.
- **Normal** (default): near misses still hit, and the mouse slows down a little over an enemy.
- **Strong:** the same, but more generous.

The crosshair turns red when it is on an enemy.

## Graphics: Low, Normal, High

![The same view on Low, Normal and High](docs/graphics.jpg)

| | Low | Normal | High |
|---|---|---|---|
| Resolution | 60% | 80%, sharpened | 100% (up to 1440 lines) |
| Shadows | Hard, close by | Soft | Soft, detailed, far, also from lamps |
| Textures | Soft | Sharp | Sharpest, also at flat angles |
| Edges | Not smoothed | Smoothed | Smoothed (4x MSAA on a separate graphics card) |
| Extras | None | Glow, bullet holes | Glow, more bullet holes, contact shadows, light in fog, reflections on wet streets |
| Rain and snow | Light | Medium | Full |

Brightness is matched between the levels. **Dynamic resolution** lowers the resolution a little when the graphics card cannot keep up.

Measured in bot matches at 1920x1200 on a laptop with Intel integrated graphics (Core Ultra 5 135U): **Normal** 80 to 102 FPS, **High** 42 to 60 FPS, depending on the map. If it runs slowly, choose Low.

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
| `scripts/arena.gd` | The four maps |
| `scripts/game.gd` | Settings, difficulty levels, graphics presets |
| `scripts/net.gd`, `lobby.gd`, `online.gd` | Rooms, the room screen, online matches |
| `scripts/match.gd`, `hud.gd`, `menu.gd` | Rounds, on-screen display, menus |

Tests (run from the project folder):

```
godot --headless --path . -s tools/check.gd
godot --headless --path . -s tools/input_test.gd
godot --headless --path . -s tools/flow_test.gd
godot --headless --path . -s tools/modes_test.gd
```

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
- Online connection: [Godot Iroh](https://github.com/tipragot/godot-iroh) by Tipragot (MIT)
- Other sound effects and music: generated by `tools/make_audio.py`

## Publishing a new version

Push a version tag and GitHub builds the app and adds it to the releases page (see `.github/workflows/release.yml`):

```
git tag v1.2.1
git push origin v1.2.1
```
