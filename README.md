# Nuclear War — remake (working title)

Satirical turn-based strategy remake of New World Computing's *Nuclear War*
(Amiga 1990 / DOS 1989), for **Windows + Linux**, built with **Godot 4.7.2** (GDScript).

- Design brief: [`docs/game-design.md`](docs/game-design.md)
- Engine rationale & architecture: [`docs/engine-proposal.md`](docs/engine-proposal.md)
- Original Amiga manual (research source): [`docs/research/lemonamiga-manual.txt`](docs/research/lemonamiga-manual.txt)

## Status

Playable grey-box remake: leader select → hotseat diplomacy → global monitor → game over.
Core rules, flow and the five personality AIs (+ leader quirks) are implemented and
test-covered; balance tuned via 300-game AI-vs-AI simulations. Next: art/sound pass,
then export presets for Windows/Linux.

## Multiplayer

Hotseat (2–5 humans, AI fills up to 5 nations) is in scope from day one.
Core logic is engine-independent and deterministic (seeded RNG); the Global Monitor
scene only plays back the resolver's event list.

## Running

```sh
godot --path . --editor     # open in editor (Godot 4.7.2 standard build)
godot --path .              # run the game
godot --headless --path . --quit-after 5   # smoke test, no GPU needed
```

## Tests

```sh
godot --headless --path . -s tests/test_core.gd    # core rules (1396 checks)
godot --headless --path . -s tests/test_flow.gd    # hotseat flow / phases
godot --headless --path . -s tests/test_ai.gd      # AI personalities / quirks
godot --headless --path . -s tests/sim_balance.gd
godot --headless --path . -s tests/test_assets.gd  # 300-game AI balance report
# visual smoke (needs xvfb + mesa): saves PNGs of every screen to /tmp/shots
xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/screenshot.gd
```

## Layout

```
data/     leaders, weapons, disasters, personality tables (.tres / JSON)
core/     pure game logic: state, turn resolver, diplomacy, AI, seeded RNG
scenes/   leader_select / diplomacy / monitor / game_over / main
assets/   our own pixel art, sounds, fonts
tests/    headless unit tests + AI balance simulations
docs/     design brief, engine proposal, research
```