# Core API (step 2) — engine-independent game logic

All logic lives in `core/*.gd` (pure `RefCounted`, no scene nodes), content in `data/*.json`.
Run tests: `godot --headless --path . -s tests/test_core.gd` (exit 0 = pass).

## Files

| File | Role |
|---|---|
| `core/defs.gd` (`NWDefs`) | loads/validates leaders, weapons, disasters, tuning; `item(id)`, `kind_of(id)`, `t/ti/tf(key)` |
| `core/rng.gd` (`NWRng`) | seeded RNG; ALL randomness goes through it → reproducible games |
| `core/game_state.gd` (`NWState`) | nations (cities, stockpile, readied carrier), turn, winner; `new_game(defs, seed, leader_ids, human_flags)`, `snapshot_json()` |
| `core/diplomacy.gd` (`NWDiplomacy`) | affinity 0–99 matrix + displayed-face matrix; `mirror_betrayal`, `most_hated` |
| `core/turn_resolver.gd` (`NWResolver`) | `resolve_turn(state, actions) -> Array[event]`; mutates state, emits playback events |

## Actions (one per nation per turn; nation idx → dict)

```gdscript
{type="build",      item="pacifier"}
{type="propaganda", target_nation=2, target_city=0}
{type="defense",    item="laser_net"}          # intercepts THIS turn only — predict the attack
{type="ready",      item="carnage"}            # carrier onto the pad
{type="load",       item="w10", target_nation=2, target_city=0}  # launch (bombers: keep loading)
{type="pass"}
```

Invalid actions become `pass` + an `invalid_action` event. A readied carrier is wasted
if its owner does anything other than `load` (manual rule).

## Event vocabulary (for the Global Monitor playback scene)

`build_ok build_fail stockpile_distrust ready launch intercept impact city_destroyed
military_exercise wasted_carrier bomber_nullified defense_deployed propaganda
propaganda_fizzle backfire disaster warhead_falloff stockpile_chain chain_impact
final_strike eliminated quirk dome_city pass invalid_action empty_launch_distrust game_over`

Every event is a Dictionary with `type` + payload fields (nation indices, item ids,
`killed_m`, `migrated_m`, …). Resolution order is fixed and documented at the top of
`turn_resolver.gd`; iteration is always nation-index order → deterministic replays.

## Balance knobs

Everything numeric lives in `data/tuning.json`. Values marked ASSUMPTION are our
reconstruction (original formulas undocumented); MANUAL marks confirmed values.
Tests override knobs via `make_game(..., tune={...})` to force outcomes.

## Hotseat

`NWState.new_game` takes `human_flags` per nation — 1–5 humans, any mix, no AI required
in core. AI personalities (step 2b) will produce the same action dicts.

## Flow & UI (step 3)

`core/game_flow.gd` (`NWFlow`) drives phases: `setup → [pass → planning]* → resolution → game_over`.
Living humans plan in nation-index order; the pass-the-device screen appears only with
2+ humans.

## AI personalities (step 2b)

`core/ai.gd` (`NWAI.choose(state, nation)`) emits the same action dicts as humans and sets
displayed faces each turn. Parameters: `data/ai.json` (per-personality launch/propaganda/
build/defense/ready chances, targeting mode, face policy, pacifist cornered threshold,
warmonger blitz gate). Leader quirks modify mood/targeting (violence_fits, nap_cranky,
courts_strong, false_friend, random_aid, no_first_nuke). Decision order:
defend-if-threatened → finish readied carrier → propaganda → ready-if-warhead-fits →
build → fallback. Uses `state.rng` only (deterministic).

Balance: `tests/sim_balance.gd` (300 AI-vs-AI games) prints win rates and per-personality
combat diagnostics; exit 1 on hangs/illegal actions. Tuned outcome: standard/pacifist/
liar/chaotic ≈ 22–25% wins each; warmonger ≈ 5% (high-risk: the manual's mirror-betrayal
rule makes the world coalition against early aggression). Related assumption knobs:
`aff_decay_per_turn` (grudges cool toward 50), `defense_build` (defensive industry).

Scenes (grey-box, UI built in code): `leader_select` (10 leaders, 2–5 slots, HUMAN/AI
toggles) → `diplomacy` (monitors + face cycling + affinity, city viewer with targeting,
stockpile lights, floating item picker, one-action planning, NUCLEAR WAR commit) →
`monitor` (event ticker playback, click to fast-forward) → `game_over` (scores, restart).
`scenes/main/main.gd` is the router owning the flow; scenes communicate via signals.
Visual smoke: `tests/screenshot.gd` under xvfb saves PNGs of all screens to /tmp/shots.

## Test coverage (1157 checks)

defs, new game, build formula + stockpile penalty, 2-turn strike flow, defense timing
(same-turn intercept; laser vs bomber vs peacekeeper), bomber multi-run + nullify,
wasted missiles, propaganda (success/Ghanji boost/cratering/backfire), military
exercise, Final Strike (most-hated-first, cascades), all-dead = nobody wins, betrayal
mirror, Farmer crisis, Khadaffy oversize/falloff, domed cities, 5-human hotseat,
byte-identical determinism replay, 20 seeded fuzz games × ≤300 turns with invariants.