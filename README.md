# BloodKnuckle

A fast 90s-style first-person shooter built with Godot 4.8. Your car got towed. Everyone will pay.

Seven levels: Neon Gutter, Dead Weight, Blackout, House Always Wins, Paper Trail, Hard Hat and Penthouse, where the Landlord
is waiting. Each opens with a page of the story; the pause menu shows it again.
Weapons and ammunition carry over, and the game autosaves at the start of each level. Look for cracked walls. In Blackout
the power is out until you find the generator: press L for the flashlight. Under water you lose 1 health per second.

## Fighters
| Name | Health | Speed | Special |
|---|---|---|---|
| Knox Harlan | 100 | 100% | none |
| Big Berta Lund | 175 | 78% | punches and kicks 60% harder, is pushed around less |
| Silas Quill | 85 | 100% | scope on every gun (hold right mouse), much less spread |
| Dash Moreno | 75 | 120% | double jump |

## Download
Finished builds are under [Releases](https://github.com/bjornhellem/bloodknuckle/releases); nothing else to install.
- **macOS** (Apple silicon and Intel): unpack, then open BloodKnuckle. It is signed and checked by Apple.
  Say yes when it asks about the local network.
- **Windows**: unpack and run `BloodKnuckle.exe`. SmartScreen may warn: *More info > Run anyway*. Allow it through the firewall to host.
- **Linux** (x86-64, Vulkan): unpack and run `./BloodKnuckle`.

**UPDATE THE GAME** in the main menu fetches the newest release from GitHub, checks it, installs it and restarts. Saved games and
settings stay. A dedicated server is updated by downloading it again.

## Play
From the source: install Godot 4.8 and double-click `play.command`, or run `./play.command`.

| Key | Action | Key | Action |
|---|---|---|---|
| WASD, mouse | move, look | 1-9, 0, wheel | weapons |
| Space | jump, swim up, jetpack up | J | jetpack on/off |
| C, Ctrl (Mac: C, Option) | crouch (silent), dive | H | use medkit |
| Shift | walk | T / Tab | chat / scores |
| Left mouse | fire | F6 / F9 | quicksave / quickload |
| Right mouse | detonate tin cans, or scope (Silas) | Esc | menu |
| Q / F | punch / kick | E | use doors, buttons, fountains, slot machines |
| L | flashlight | | |

## LAN
Every computer picks **PLAY LAN**. The first becomes the server; the rest find it and join. Everyone needs the same
version. Ports: UDP 27960 (game) and 27961 (discovery, same network only).

### Maps and house rules
Scrapyard Slam, Meltdown (molten steel), High Tide (a deep canal), Cold Cuts (indoor freezer), Checkout Time (a hotel)
and Breakfast of Chumps: a breakfast table where you are the size of a sugar cube. Mind the edges, the fans on the bridges and
the spilled milk. A slice of toast throws you up on the toaster. Push somebody over the edge and the point is yours.

Listen: running is loud, walking (Shift) is soft and crouching makes no sound at all, so you can sneak up on people, bots included.
Whoever aims through a scope gives off a glare. It is brightest for the one the scope points at.

**Snipers only** is a game of its own on its own map, Room With a View: ten rooftops, one player on each, too far apart to jump.
Bullets fall: 0.6 m at 40 m, 2.3 m at 80, 5.1 m at 120. The scope shows the distance to what you point at; then raise the rifle until
the mark with that number is on the target.
Everybody is Silas Quill with a scoped rifle. A headshot is final, a body shot takes two. The zip line (E) moves you to an empty roof.

PLAY LAN > HOUSE RULES applies when your computer hosts:
- **Game**: deathmatch or snipers only
- **New map every round**, or pick one map, or a random first map
- **Chaos**: thunderstorms, acid rain, blackouts, earthquakes and low gravity at random times, after a 3-second warning. A slider sets how long the
  quiet spells between them are, 75 seconds on average to begin with
- **Everybody rolls the dice**: a random fighter every life. You can also roll just for yourself on the fighter screen

Esc > CHANGE FIGHTER switches fighter from your next life, without leaving the game.

## Dedicated server
Releases also hold `BloodKnuckleServer` for Linux (x86-64 and arm64), Windows and macOS. It needs no display and no Godot:
`./BloodKnuckleServer --bots=4 --skill=2 --frags=25 --name="Basement"`. On Windows use `BloodKnuckleServer.console.exe` to see
its messages, on macOS `./start-server.command`. Stop it with Ctrl+C. All options below work there too. From the source:

`./server.sh --bots=4 --skill=2 --frags=25 --name="Basement"` needs only the Godot 4.8 binary (set `GODOT=/path/to/godot`
if it is not on the PATH) and no display. Players elsewhere use JOIN BY ADDRESS. Traffic is not encrypted and there is
no password, so prefer a VPN to opening the port to the internet. House rules: `--map=meltdown` (or `random`), `--rotate=off`,
`--chaos=off`, `--chaos_every=120` (seconds), `--dice_all`, `--sniper`.

## Playing against Claude
Turn on **Play against Claude** in PLAY LAN, or pass `--claude` to the server. Claude picks strategy and trash talk every
few seconds; a bot does the aiming. It uses the `claude` command on the hosting computer and counts against that
account's usage. Match state, player names and chat are sent to Anthropic. `--claude-model=sonnet` changes the model.

## Tests
`tests/run.sh` runs everything, `tests/run.sh movement net` runs some, `tests/shots.sh` takes screenshots.

## Making a release
GitHub Actions (`.github/workflows/build.yml`) makes the Windows and Linux builds on each push to `main`, starts each server on its
own system, joins it with the game and lets the game update itself. The Mac builds are made on a Mac. To publish, set the version in
`scripts/defs.gd` and `project.godot`, push a tag such as `v0.5.0`, then run `tools/release-mac.sh publish`: it makes and tests the
Mac builds, adds them to the draft release from GitHub and publishes it. Without `publish` it only makes and tests them.

The Mac builds can be signed and notarized, so they open without a detour through the security settings. That takes a *Developer ID
Application* certificate in the keychain and a notary login saved once with `xcrun notarytool store-credentials bloodknuckle`.
Without them players must choose *Open Anyway* the first time, and only `tools/release-mac.sh publish unsigned` publishes the builds.
`export_presets.cfg` describes the builds.

## Layout
- `scripts/world.gd` authoritative simulation, prediction, events; `scripts/net.gd` connections and discovery
- `scripts/player.gd` movement shared by server and clients; `scripts/bot_brain.gd`, `scripts/claude_coach.gd` opponents
- `scripts/defs.gd` weapons, monsters, items, speeds; `levels/` maps as code
- `scripts/decor.gd` scenery with its own shape: breakfast things, rooftop furniture
- `scripts/updater.gd` installs new releases; `tests/update.sh` rehearses it with a finished build
- `scripts/chaos.gd` random events in deathmatch; `scripts/story.gd` the plot
- `scripts/rig.gd` skeletons and animation; `scripts/models.gd` scenery and materials
- `tools/` generates all textures, sounds and models (nothing is third-party): `tools/bake.sh [models|textures|sounds|music|art] [names]`
- `tools/bake_art.gd` draws the fist on the main menu; `scripts/fist.gd` makes it drip
- `tools/metal.cpp` plays the heavy tracks: guitars, bass and drums, with the riffs written as text

## Credits
Co-programmed by [bjornhellem](https://github.com/bjornhellem) and Claude.

## License
MIT, see [LICENSE](LICENSE).
