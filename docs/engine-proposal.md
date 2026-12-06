# Engine Proposal — Nuclear War remake

## Recommendation: **Godot 4.7.2-stable** (GDScript, 2D renderer) — ACCEPTED 2026-12-06

Installed at `~/.local/bin/godot` (standard, non-.NET Linux build). 4.8 is still RC;
revisit when it goes stable.

Free, MIT-licensed, ~100 MB editor that runs natively on Linux AND Windows, with one-click
export presets for both targets. No accounts, no royalties, no license servers.

### Why it fits this game specifically

| Game requirement | Godot feature |
|---|---|
| UI-heavy (Diplomacy Terminal is 80% buttons, panels, monitors) | Built-in `Control` node system: buttons, panels, grids, themes, fonts — no hand-rolled UI |
| 2D sprites + cartoon animations (missile arcs, explosions, flying cows) | `Sprite2D`, `AnimationPlayer`, `Tween`, particles — all visual-editor driven |
| Amiga pixel-art look | Nearest-filter textures, `canvas_items` stretch + integer scaling of a 640×400 base viewport |
| Turn logic / AI personalities | Plain GDScript classes, engine-independent; testable headless (`godot --headless`) so we can simulate 10 000 AI-vs-AI games for balance |
| Simultaneous resolution "movie" | Scene = Global Monitor; a deterministic event queue played back with tweens/timers; click-to-skip is trivial |
| SFX-heavy comedy (screams, ticker, booms) | Audio bus system, `AudioStreamPlayer`, random-pitch playback |
| Data-driven leaders/weapons/disasters | `Resource` (.tres) files or JSON — new content without code |
| Easy to learn | GDScript ≈ Python; huge tutorial ecosystem; C# available later if wanted |

### Proposed architecture

```
res://
  data/            # leaders, weapons, disasters, personality tables (.tres / JSON)
  core/            # pure game logic, no engine nodes: GameState, TurnResolver,
                   # DiplomacyModel, AI (5 personality strategies + quirks), RNG (seeded)
  scenes/
    leader_select/ # the 10-monitor grid from the original title screen
    diplomacy/     # terminal: monitors, stockpile lights, action icons, teletype
    monitor/       # global resolution animations + ticker
    game_over/     # scores, high-score table
  assets/          # our own pixel art, sounds, fonts
  tests/           # headless simulation + unit tests (GUT or gdUnit)
```

Key decision: **core logic separated from presentation**. The resolver emits an event list
(`LaunchEvent`, `InterceptEvent`, `MigrationEvent`, `DisasterEvent`, `DeathEvent`…); the
Global Monitor scene is just a player for that list. This makes hotseat/online multiplayer
and replays cheap to add later, and lets AI balance-testing run without graphics.

### Alternatives considered

| Engine | Verdict |
|---|---|
| **LÖVE (Lua)** | Lovely and tiny, but no editor and no UI toolkit — we'd hand-code every button/panel for a very UI-heavy game. Good 2nd choice. |
| **Unity** | Overkill; account + license friction, heavy installs, slower 2D iteration. No advantage here. |
| **Pygame (Python)** | Easiest language, but no editor, no UI system, and Windows packaging (PyInstaller) is a recurring pain. |
| **MonoGame (C#)** | Solid but code-only; more boilerplate than Godot for the same result. |
| **Defold** | Capable, small, Lua; smaller community and fewer 2D-UI examples than Godot. |

### Getting started (Linux)

```sh
# download current stable Godot 4 (standard build, not .NET) from godotengine.org
# then:
godot --path . --editor        # create/open project
godot --headless --path . -s tests/run_balance.gd   # AI simulations
# Export presets: Windows Desktop (x86_64) + Linux/X11 (x86_64) → CI-buildable
```

Windows contributors use the identical editor/project; `.godot/` cache is per-machine,
everything else is plain text + assets in git.