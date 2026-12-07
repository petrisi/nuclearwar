# Nuclear War

Satirical turn-based nuclear strategy for **Windows, Linux + Android**, built with
**Godot 4.7.2** (GDScript). An unofficial fan homage to the legacy of
*Nuclear War* — the card game and the 1989/1990 Amiga/DOS computer game.

> **Disclaimer:** This project is an independent, unofficial fan work created
> as an homage to the legacy of *Nuclear War*: the card game designed by
> Douglas Malewicki and published by Flying Buffalo Inc., and the 1989/1990
> computer game developed by New World Computing for MS-DOS and Amiga.
> It is **not affiliated with, endorsed by, sponsored by, or approved by**
> Flying Buffalo Inc., New World Computing, or any other rights holder of the
> original card game or computer game. No original code, artwork, audio, or
> manual text is included — all code, art, and sound in this repository are
> original creations made for this project. *Nuclear War* and all related
> trademarks are the property of their respective owners.

## Screenshots

| | |
|---|---|
| ![Leader select](docs/screenshots/01_leader_select.png) | ![Nuke tutorial](docs/screenshots/01c_tut_nuke.png) |
| *Pick 2–5 leaders (AI fills the rest); HOW TO PLAY opens the illustrated tutorial.* | *The tutorial's nuke pipeline: BUILD → READY → LOAD → monitor.* |
| ![Diplomacy console](docs/screenshots/03_diplomacy.png) | ![Targeting](docs/screenshots/04_targeting.png) |
| *The diplomacy terminal: weapon stocks, attitudes, city viewer, action bar.* | *LOAD mode: click an enemy city to set the strike target.* |
| ![City tiers](docs/screenshots/03c_city_tiers.png) | ![Global monitor](docs/screenshots/09_monitor_full.png) |
| *Cities grow with population: tent → hut → cottage → mansion → metropolis.* | *The Global Monitor plays back every nation's secret plan at once.* |
| ![Game over](docs/screenshots/11_game_over.png) | |
| *Last nation standing wins; everybody dead and the Earth shatters.* | |

## Features

- **5 nations, 10 satirical leaders** with distinct AI personalities and quirks.
- **Hotseat multiplayer from day one:** 2–5 humans on one machine, AI fills up
  to 5 nations; a privacy pass-screen hides each plan until the monitor.
- **The full loop:** one secret action per turn (BUILD / READY / LOAD /
  DEFENSE / PROPAGANDA / PASS), simultaneous resolution in the Global Monitor,
  intercepts, propaganda migration and backfires, attitude/affinity politics,
  disasters, population-scored endgame.
- **Four-page illustrated HOW TO PLAY tutorial** in the main menu, with
  own-made diagram art, explaining the game loop and how to ready a nuke.
- **Original console-style pixel art** inspired by the Amiga original's look:
  procedural sprites, AI-generated-then-pixelated leader caricatures and city
  icons, synthesized SFX and title march. No ripped assets.
- **Deterministic, engine-independent core** (seeded RNG): 1396 rule checks,
  hotseat flow tests, AI tests, and a 300-game AI-vs-AI balance simulation.
- **Windows + Linux export presets**; shipped binaries verify themselves with
  a built-in `++ autoplay` full-game selftest.
- **Android (arm64) touch adaptation:** landscape, full-height scaling,
  finger-sized tap targets (whole leader cards / corner monitors), full-screen
  item picker, visible attitude labels, back-gesture quit confirm, console
  bezels on any aspect ratio. Prebuilt signed APK on the
  [Releases page](https://github.com/petrisi/nuclearwar/releases) (sideload,
  arm64-v8a). See [`docs/exporting.md`](docs/exporting.md#android).

## Running & building

Requires [Godot 4.7.2](https://godotengine.org/) (standard build, not .NET).

```sh
godot --path .                # play
godot --path . --editor       # open in the editor
godot --headless --path . --import   # first run / after asset changes
```

Export installers/binaries (templates for 4.7.2 must be installed):

```sh
godot --headless --path . --export-release "Linux" build/linux/nuclearwar.x86_64
godot --headless --path . --export-release "Windows Desktop" build/windows/nuclearwar.exe
./build/linux/nuclearwar.x86_64 --headless ++ autoplay   # shipped-build selftest
godot --headless --path . --export-debug "Android" build/android/nuclearwar.apk
adb install -r build/android/nuclearwar.apk              # phone via USB/adb
```

See [`docs/exporting.md`](docs/exporting.md) for presets, template install and
shipped-build verification traps.

## Tests

```sh
godot --headless --path . -s tests/test_core.gd    # core rules (1396 checks)
godot --headless --path . -s tests/test_flow.gd    # hotseat flow / phases
godot --headless --path . -s tests/test_ai.gd      # AI personalities / quirks
godot --headless --path . -s tests/test_assets.gd  # asset integrity (87 checks)
godot --headless --path . -s tests/sim_balance.gd  # 300-game AI balance report
# visual smoke (needs xvfb + mesa): 18 PNGs of every screen to /tmp/shots
xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 -s tests/screenshot.gd
```

## Repository layout

```
data/     leaders, weapons, disasters, personality tables
core/     pure game logic: state, turn resolver, diplomacy, AI, seeded RNG
scenes/   leader_select / tutorial / diplomacy / monitor / game_over / main
assets/   our own pixel art, sounds, fonts
tools/    sprite factory, portrait/city generation + pixelation, SFX synth
tests/    headless unit tests, balance sims, visual smoke
docs/     design brief, art direction, exporting, research sources, screenshots
```

## Documentation

- [Design brief](docs/game-design.md) — rules restatement and scope
- [Art & sound direction](docs/art-direction.md) — palette, pipelines, icon layout
- [Exporting & verification](docs/exporting.md)
- [Research sources](docs/research/sources.md) — public links; no third-party
  text is redistributed here
- [AI city-icon experiment](docs/experiments/city-icons/) — candidates and
  comparison sheet behind the adopted city art

## License

Original code and assets: [MIT](LICENSE). The disclaimer above applies to the
project as a whole: original trademarks and copyrights remain with their
respective owners, and this homage carries no endorsement from them.