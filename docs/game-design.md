# Nuclear War — Design Brief

Target: PC homage (Windows + Linux) to **Nuclear War** (New World Computing, Amiga 1990;
DOS version 1989), itself a loose adaptation of Douglas Malewicki's Flying Buffalo card game.

Primary source: the Amiga manual at
<https://www.lemonamiga.com/doc/nuclear-war/1157> (live site behind a Cloudflare
challenge; recovered via Wayback Machine). Verbatim third-party copies are
**not** kept in this repo — see [`research/sources.md`](research/sources.md)
for public links and what we took from each (rules and flow only).

Cross-checks (public links in [`research/sources.md`](research/sources.md)):
DOS manual scan, Wikipedia article, Amiga Reviews review. Findings:
- **The MS-DOS version allowed more than one human player** — hotseat has precedent.
- Endgame presentation: AI winner jumps in the wasteland crowing "I won! I won!";
  human winner → high-score board only; everybody dead → Earth shatters/explodes,
  no high-score entries. Keep all three.
- Confirmed 5 cities ("five major conurbations") per nation.
- Exact formulas (damage spread, build odds, backfire table, affinity deltas) are NOT
  documented anywhere → implemented as flagged assumptions in `data/tuning.json`,
  to be tuned against the original (see §10).

> Note: the computer game is NOT the card game. There is no hand of cards — you *build*
> weapons, and the computer version is single-player vs. 4 AI leaders (5 nations total).

## 1. High concept

Satirical cold-war strategy. You are one of 10 cartoon world leaders. Each nation is a row
of up to 5 cities; population (in millions) is your life, your economy and your score.
Win by being the last nation with living population — or die trying, which is the point.
Tone: black comedy, Monty-Python-esque. Everything is a joke until everyone is dead.

## 2. The players (from the leader-select screen)

| Screen name | Manual name | Parody of | Personality | Quirk |
|---|---|---|---|---|
| Ronnie Raygun | Ronnie Raygun | Ronald Reagan | Warmonger | Senile; sometimes resets all attitudes to neutral; nap-dependent crankiness |
| F. M. Satcher | Prime Minister Satcher | Margaret Thatcher | Warmonger | Fits of extreme violence; loves a good bloodbath |
| Infidel Castro | Infidel Kastro | Fidel Castro | Standard | Upstart; suckers up to strong leaders, loyal ally if courted |
| Col. Khadaffy | Col. Malomar Kadaffy | Muammar Gaddafi | Chaotic | Truly random; occasionally bolts a 100 Mt warhead onto any missile (may fall off) |
| Kookamamie | Ayatollah Kookamamie | Ayatollah Khomeini | Chaotic | Random, fanatical, unpredictable |
| Mao the Pun | Mao the Pun | Mao Zedong | Standard | Domestic focus; periodic population explosions; tit-for-tat |
| Jimi Farmer | Jimi Farmer | Jimmy Carter | Pacifist | Prefers propaganda; "family crises" (brother Bili) randomly cancel his whole turn |
| Tricky Dick | Tricky Dick | Richard Nixon | Liar | Everyone likes him even when he attacks ("I've been Dicked again") |
| Gorbecheef | Mikhail Gorabachef | Mikhail Gorbachev | Liar | Acts friendly, then surprise all-out strike; soda-spill meltdown backstory |
| Ghanji | Ghanji | Mahatma Gandhi (reggae-star backstory is the manual's joke) | Pacifist | Never initiates nukes; propaganda at boosted effectiveness; gullible |

Personality types (AI archetypes): **Standard, Pacifist, Liar, Chaotic, Warmonger** — two
leaders each. Pacifists are easily angered by nukes but susceptible to lies; Warmongers
befriend you if you nuke their enemies; Liars' displayed faces can be false; Chaotics are
pure RNG.

## 3. Core gameplay loop

```
Leader select (pick 4 opponents out of 10, or random fill)
        │
        ▼
┌─► Diplomacy Terminal (your turn, hidden planning)
│     • inspect any nation's cities/population via leader monitors
│     • set your "happy face" attitude toward each leader
│     • read their faces + 0–99 affinity rating toward you
│     • choose exactly ONE action:
│         BUILD | PROPAGANDA | DEFENSE | NUCLEAR STRIKE (stage/load)
│     • click the Nuclear War logo to commit
│         ▼
│   Global Monitor Screen (simultaneous resolution, animated)
│     • every nation's action plays out: missile/bomber flights, interceptions,
│       explosions, population migrations, disasters
│     • ticker tape of messages along the bottom; click to fast-forward
│     • dead nations perform their Final Strike; monitors go dead
│         ▼
└── back to Diplomacy Terminal … until one nation (or none) remains
```

### Actions (one per turn)

1. **Build** — produce one item: missile, bomber, warhead or defense system.
   Production capacity scales with number of living cities (5 cities = peak, 1 = minimum);
   bigger items are harder to build. Stockpile indicators: green light = have ≥1, red = 0.
   *Building two turns in a row ("stockpiling") makes ALL leaders distrust you.*
2. **Propaganda** — target an enemy city; 1–10 million of its people emigrate to you
   (depends on city size + other factors). Highest chance of any action to misfire, with
   wild backfire results (see Disasters). Overuse is punished.
3. **Defense** — deploy one defense system; it intercepts incoming carriers **during the
   turn it is deployed** (i.e. you must predict the attack).
4. **Nuclear strike** — takes ≥2 turns:
   - Turn A: ready a carrier (missile or bomber) on the pad.
   - Turn B: pick target city + load a warhead → launch.
   - Bombers can keep loading warheads on subsequent turns up to payload capacity
     (multi-run bombing); playing any non-warhead action while a bomber is deployed
     nullifies it. A readied missile with no warhead loaded is wasted if you do something else.
   - Launching two carriers in a row without warheads annoys allies.

### Simultaneous resolution

All 5 nations commit secretly, then everything resolves together on the Global Monitor —
attacks can cross in flight, a city targeted by two nations is wasted for the second
("military exercise"), and a nation can die and still get its Final Strike.

## 4. Cities & population

- Up to 5 cities per nation. City icon by population:
  Tent 1–4 M → Thatched Hut 5–9 M → Cottage 10–19 M → Mansion 20–29 M → Metropolis 30 M+.
- A city reduced to 0 is a **permanent crater** — never rebuildable; it permanently cuts
  your production capacity.
- Enormous population can force a Metropolis to become a **Domed City** (the manual's
  hidden "Nuclear War Challenge": end a game with any Domed Cities).
- Hitting an already-destroyed city wastes the action ("military exercise").

## 5. Arsenal (exact values from the manual)

### Warheads (base kill = guaranteed floor; actual damage has a random factor)

| Warhead | Yield | Nickname | Base kill |
|---|---|---|---|
| 10 Mt | 10 | "Boom-Boom" | 2 M |
| 20 Mt | 20 | "Raging Death" | 5 M |
| 50 Mt | 50 | "The Cleanser" | 10 M |
| 100 Mt | 100 | "Buster" | 25 M |

"Buster" hitting a nuclear **stockpile** can be catastrophic for everyone (chain reaction).

### Missiles (single use, one warhead, explode with payload)

| Missile | Max payload |
|---|---|
| Carnage | 10 Mt |
| Gravedigger | 20 Mt |
| Deathbringer | 50 Mt |
| Pacifier | 100 Mt (only missile that can carry "Buster") |

### Bombers (reusable across runs until capacity spent or nullified)

| Bomber | Nickname | Max payload |
|---|---|---|
| NP-1 | "Nuclear Postman" | 50 Mt total, any combination |
| GR-2 | "The Grim Reaper" | 100 Mt total, any combination |

### Defenses

| System | Stops |
|---|---|
| Laser Net | missiles only |
| Peacekeeper MegaCannon | missiles AND bombers |

## 6. Diplomacy model

- Each ordered pair of leaders has an affinity **0–99** (0 = all attacks aimed at you,
  50 = neutral, 99 = devoted friend… unless you're the last two nations alive).
- You set your *displayed* attitude (5 happy faces: Hostile / Unfriendly / Neutral /
  Friendly / Benevolent) toward each leader; the same face affects each personality type
  differently (Hostile impresses a Warmonger, enrages a Pacifist).
- Every action shifts affinities: attacking a friend flips them to equal hatred
  ("betrayal is costly"), stockpiling/consecutive empty launches annoy everyone,
  propaganda and disasters shift opinion too.
- AI targeting uses affinity (most-hated first), personality, and leader quirks.

## 7. Disasters / random events (mostly propaganda backfires)

| Event | Effect |
|---|---|
| Earthquake | levels one random city outright |
| Nuclear Meltdown | one city permanently uninhabitable |
| Population Explosion | sudden baby boom, population jump (Mao's specialty) |
| Mass Defections | people leave for a neighbor (can also happen in your favor) |
| Forcible Ejections | "Human Catapult" flings dissidents to a country of their choice |
| Cattletech | catapulted airborne cows devastate the target nation ("Cherchez la vache!") |
| Flying Saucers | aliens clone a city — double population |
| 16-Ton Weight | drops repeatedly on a random city until flattened |
| Space Cadets | a city straps on a rocket + plastic dome and leaves for orbit |

## 8. Death, Final Strike, victory, scoring

- When a nation's last city dies, it immediately fires its **Final Strike**: best remaining
  carrier+warhead combos, one random living city in EVERY surviving nation, most-hated
  first if arsenal is short; excess weapons wasted. Then its monitor goes dead.
- Game ends when one nation remains (or all die simultaneously — nobody wins; keep this,
  it's the soul of the game).
- If the human dies early, the game fast-forwards AI-only to a conclusion.
- Score = surviving cities + final population; persistent high-score table.

## 9. Scope proposal

**MVP (faithful core):**
- 5 nations total, any mix of human/AI: single-player (1 human + 4 AI) **and hotseat
  multiplayer (2–5 humans, AI fills remaining slots)** — in scope from day one.
  Hotseat planning is sequential with a "pass the device" privacy screen between humans;
  the Global Monitor resolution is public. All 10 leaders, 5 personality AIs + quirks.
- Diplomacy Terminal + Global Monitor, full arsenal, disasters, Final Strike, scoring
- Original-style pixel-art look (our own redrawn caricatures — do NOT rip the original art),
  remade sound-alike SFX (screams, explosions, ticker), Amiga-era palette, integer upscaling
- Windows + Linux builds

**Stretch goals (discuss):**
- Online multiplayer, spectators
- Optional modern ruleset (card-game mode à la Flying Buffalo with hands of cards)
- Modernized UI/UX, tooltips, undo-planning, replay of the resolution phase
- New leaders / disasters as DLC-style content packs (data-driven definitions)

**Legal note (not legal advice):** "Nuclear War" card-game IP belongs to Flying Buffalo /
Rebellion Unplugged; the computer game was New World Computing (assets later absorbed via
3DO → Ubisoft). Parody leader names/caricatures are our own redraws. Consider an original
title (e.g. "Atomic Poker", "Nuclear Winter Games") and clearly parody branding before any
public release.

## 10. Open questions — verify by playing the original (WinUAE/FS-UAE or DOSBox)

- Exact damage formula above the base kill (random spread per warhead)
- Build success probabilities per item vs. city count
- Propaganda success/backfire probability table; which disasters map to which backfires
- Affinity delta values per action; AI decision weights
- Domed City population threshold; stockpile chain-reaction mechanics
- Starting population/city layout per nation (looks like 5 cities, ~25 M total? verify)