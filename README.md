# Nuclear War

Satirical turn-based strategy homage to New World Computing's *Nuclear War*
(Amiga 1990 / DOS 1989), for **Windows + Linux**, built with **Godot 4.7.2** (GDScript).
All art and sound in this repo are our own; the title honors the original.

- Design brief: [`docs/game-design.md`](docs/game-design.md)
- Engine rationale & architecture: [`docs/engine-proposal.md`](docs/engine-proposal.md)
- Original Amiga manual (research source): [`docs/research/lemonamiga-manual.txt`](docs/research/lemonamiga-manual.txt)

## Status

Complete playable homage in the original's console art style: leader select →
hotseat diplomacy terminal → global monitor → game over, with synthesized
SFX/title march, 10 pixelated leader caricatures, procedural pixel sprites and
AI-generated city icons (pixelated to the game palette, user-approved).
A four-page illustrated HOW TO PLAY tutorial (own-made diagram art) opens from
the main menu and explains the game loop and the BUILD → READY → LOAD nuke
pipeline.
Core rules, flow and the five personality AIs (+ leader quirks) are implemented
and test-covered; balance tuned via 300-game AI-vs-AI simulations.
**Windows + Linux export presets** exist and the shipped binaries are verified
end-to-end via the built-in `++ autoplay` selftest. Next: final branding/polish.

- Art & sound pipelines: [`docs/art-direction.md`](docs/art-direction.md)
- Exporting & shipped-build verification: [`docs/exporting.md`](docs/exporting.md)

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
godot --headless --path . -s tests/sim_balance.gd  # 300-game AI balance report
godot --headless --path . -s tests/test_assets.gd
# shipped-build selftest (full game in the exported binary):
./build/linux/nuclearwar.x86_64 --headless ++ autoplay
# visual smoke (needs xvfb + mesa): saves 12 PNGs of every screen to /tmp/shots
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