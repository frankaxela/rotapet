# Rotapet runs, 240×240 grid, tap-to-jump and day/night — design

Date: 2026-12-06 · Status: draft for approval

## Intent and why

The RG Rotate's screen swivels. In one position (display rotation **1**, "controls open") the
physical buttons are exposed — that position should turn caring for the pet into **playing
with it**: the pet becomes the hero of a short side-scrolling run with puff-up flying, in the
spirit of the classic "inflate and float" platformers. Runs feed back into care: a cleared
run brings back **food, clothes and happiness**; a failed one costs hunger and happiness.
So the runs are part of looking after the pet, not a detached minigame.

Separately, the whole game moves from a 180×180 to a **240×240** art grid for more room.

## Goals

- Opening the device (rotation 0) starts a run; rotation 1 (closed) is the pet screen (kept awake, already done). See Ruling F.
- Runs: one procedurally generated level, ~2–4 min, puff-flying, original enemies,
  pickups (food, clothes), colourful animation, chiptune SFX.
- Outcome applied to the pet by the Kotlin engine and saved.
- Clothes collected and stored (count visible), not yet worn.
- Whole game on a 240×240 grid, pixel-perfect (3 screen px per art px).

## Non-goals (for now)

- Wardrobe / wearing clothes on screen or in runs (later feature — the catalogue and save
  format must allow it).
- Several levels per run, meta-progression, shops.
- Any touch input in runs (buttons only; the pet screen keeps touch + buttons).
- Kotlin-driven runs or a game engine (see Approaches — kept as later options).

## Anti-goals (failure even if it "works")

- Anything that copies Nintendo's characters, names, art or music. Mechanics only; the cast,
  enemies, items and levels are original, per the project's ground rules.
- Laggy or floaty-in-a-bad-way controls.
- A run that can be dodged (swivelling back = giving up) or levels that can be impossible.
- Breaking the pixel-perfect rule (no non-integer scaling, no filtering, no anti-aliasing).

## Constraints

- Screen 720×720; art grid **240** (`kGrid`), 1 art px = 3×3 screen px.
- Palette `P` (`lib/pixel.dart`), 3×5 font (`kFont`), Spanish UI text without accents,
  English code. New colours/glyphs go in `pixel.dart`.
- Architecture: Kotlin owns the pet; Flutter draws. Exception agreed: the run itself is
  Dart (like the existing left/right minigame) and reports one result to Kotlin.
- Pet stats change only through `PetEngine`; JVM unit tests cover engine rules.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **1 — chosen** | Run is a self-contained Dart game at 30 fps; one `runFinished` command to Kotlin at the end | Smooth input, small channel surface, matches the existing minigame; bends "Flutter only draws" for the run only |
| 2 — later option | Kotlin simulates the level, Flutter draws streamed frames | Purist, but 30+ channel round-trips/s → latency, lots of code |
| 3 — later option | Flame game engine | Ready collisions/camera, but heavy dependency and harder pixel-perfect 240-grid drawing |

Chosen by the user: **1**. Options 2 and 3 are kept on record for later.

## Part 1 — move to 240×240

- `kGrid` 180 → 240. `CustomPaint` already scales by `size.shortestSide / kGrid` → 3×.
- Sprites keep their pixel size (characters still 16×16 at scale 3 → 48 art px). Scenes,
  bars, panels and layout constants are re-laid out for the wider canvas: icon bars,
  `_sceneTop/_sceneBottom`, `iconPos`, panel geometry, `foodRowsY`, `settingsRowsY`,
  `inPanel`, the ticker, background scenes (casa, cafeteria, parque, calle).
- Touch hit-testing keeps using the shared layout constants, so it follows automatically.
- Text: the 3×5 font becomes physically smaller (3 px vs 4 px per art px). Body text stays
  scale 1; check legibility on the device and bump specific labels to scale 2 if needed.
- `tools/check_sprites.py --preview` and the icon tool are unaffected (icon has its own grid).

## Part 2 — runs

> Ruling F (confirmed on the device 2026-12-06): the RG Rotate reports rotation 0 when OPENED (buttons exposed) and 1 when closed — runs start when opened (rotation 0); the pet screen and keep-awake are on the closed position.

### Flow

1. Display rotation changes to 1 → Flutter gets `screenRotation: 1` and switches to the run
   screen. If the pet is an egg, asleep, sick or dead: a panel says why (`NO PUEDE SALIR:
   ESTA DURMIENDO` …) and nothing else happens.
2. Short intro ("¡A LA AVENTURA!"), level generated from a fresh seed, play.
3. End:
   - **Goal reached** → result screen listing finds → `runFinished{won: true, meals, snacks,
     clothes}`.
   - **Out of health or fell into a pit** → result screen → `runFinished{won: false}`.
   - **Swivelled back to 0 mid-run** → counts as a loss (`won: false`), immediately.
4. Back to the pet screen (rotation 0) after the result, or on swivel.

### Outcome (Kotlin, `PetEngine.finishRun`)

- Win: +1 happy heart; each meal found +1 hunger heart; each snack +1 happy heart (all capped
  at 4; snacks do **not** count toward the snack-sickness rule); new clothes added to the
  collection; a clothing item already owned converts to a snack.
- Loss: −1 hunger heart, −1 happy heart; finds are lost.
- Refused (returns false) if the pet can't play (egg / asleep / sick / dead) at finish time.
- No cooldown between runs (each run is minutes of play; my call).
- The swivel bonus (`PetEngine.spin`, +1 happy per 30 min) is **removed** — a run's result is
  the only gameplay effect of swivelling. The whee/land sounds stay.

### Clothes

- Catalogue of 12 original items with stable ids, in Kotlin and Dart:
  `gorro` (beanie), `gafas` (glasses), `bufanda` (scarf), `lazo` (bow), `corona` (crown),
  `capa` (cape), `pajarita` (bow tie), `diadema` (headband), `botas` (boots),
  `casco` (helmet), `flor` (flower), `antenas` (antenna headband).
- Saved in `PetState.clothes: Set<String>` (persisted; survives evolution and a new egg?
  → **kept across eggs**, it's the player's collection — my call).
- Snapshot field `clothes: [ids]`; Estado page shows `ROPA: n/12`.
- For now drawn only as pickup / result icons (≈10×10 art px). Wardrobe later.

### Controls (buttons; rotation 1 exposes them)

| Input | On the ground | In the air |
|---|---|---|
| Left / Right | walk | drift |
| A | jump | **puff**: inflate and flap up a little; repeat to keep flying |
| B | — | **exhale**: deflate, shoots a small air puff forward (defeats enemies), then falls |
| Start | pause | pause |

Puffed: slow rise per flap, slow fall, can't shoot until exhaling, moves slower horizontally.
Flight is unlimited (like the genre) but the level design caps vertical space.
**Runs are buttons only — no touch controls** (user decision); touches are ignored during a
run, including on the result screen (A continues).

### Level

- Pure Dart generator: `generateLevel(seed)` → tile grid (16 px tiles at 240 art px →
  15 tiles visible horizontally, 13 vertically under the HUD), 10–14 screens long.
- Built from hand-made **chunks** (flat, gap, steps, floating platforms, tall wall that needs
  flight, enemy group, pickup alcove), difficulty ramps along the level.
- Guaranteed completable: a validator checks every gap/wall against the movement envelope
  (jump + unlimited flight under the ceiling); regenerate on failure.
- Goal: a rainbow star gate at the end.
- 3–5 food pickups (meals/snacks), 0–1 clothing item (≈50 % chance, from the not-owned set
  when possible), placed in alcoves / risky spots.

### Enemies (original)

- **Gotita** — walks back and forth on platforms.
- **Saltin** — hops toward the pet.
- **Zumbi** — flies in a sine wave.
- Defeated by the air puff or by landing on them from above; touching one from the side costs
  1 health. Health: 3 (HUD hearts), short invulnerability blink after a hit.

### Look and feel

- 30 fps run loop (pet screen stays 12 fps). Camera follows the pet horizontally, with
  parallax background (2 layers) themed by the current place (casa/cafeteria/parque/calle) and
  day/night.
- The pet is its current species sprite at scale 1 (16 px). Puffed state: drawn inside a round
  body-coloured bubble (`a`/`b` colours of the species) with puffed cheeks — works for every
  species without per-species art.
- Colourful juice: sparkle trail while flying, burst particles on defeating an enemy, coin-like
  pop on pickups, rainbow goal gate (reuse `kRainbow`), screen shake on hit (integer px only).
- New SFX via `tools/make_sounds.py`: `jump`, `puff`, `shot`, `hit`, `pickup`, `clear`,
  `fail`, `defeat`.

### Code layout (my call)

- `lib/run/level.dart` — tiles, chunks, generator, validator (pure Dart, tested).
- `lib/run/physics.dart` — pet movement/puff, collisions (pure Dart, tested).
- `lib/run/run_game.dart` — run state machine, enemies, pickups.
- `lib/run/run_painter.dart` — drawing.
- `main.dart` — switches between pet screen and run on `screenRotation`.
- Kotlin: `PetEngine.finishRun`, `PetState.clothes`, `PetStore`, `Clothes.kt` catalogue,
  `runFinished` command, `clothes` in the snapshot.

### Testing

- Kotlin (JUnit): win/loss outcomes, caps, duplicate clothes → snack, refusal when asleep/sick,
  clothes persist across new eggs.
- Dart (`flutter test`): generator determinism per seed, every generated level passes the
  validator for 500 seeds, physics (jump height, flap, fall speed), enemy collisions.
- Device: play a run with the hinge in position 1, swivel mid-run, check SFX and 30 fps.

## Part 3 — pet screen extras

### Tap to jump (user request)

- On the pet screen (rotation 0, main mode), tapping anywhere in the **scene** — not on the
  icon bars, which keep their actions — makes the pet jump: a ~0.5 s hop arc (up ~16 art px
  and back, integer steps) with a short `hop` SFX and a tiny dust puff on landing.
- My calls: only when awake, not an egg, not dead (an egg wobbles instead; a sleeping pet
  shows an extra "Z" and stays asleep); a new tap during a hop is ignored; purely visual —
  no stat effect.

### Day / night cycle (user request)

- Four phases from the local clock: **amanecer** (sunrise) 06–08, **dia** 08–19,
  **atardecer** (sunset) 19–21, **noche** 21–06 (my proposal, not objected to).
- Shown in every scene: the casa and cafeteria windows, the parque/calle sky (calle at night,
  parque otherwise). Sunrise/sunset: orange-pink-purple gradients, low sun; night: moon and
  twinkling stars; the scene gets a light dim at sunrise/sunset.
- Background cache keys become `place-phase` instead of `place-night`.
- Sleep (user decision, option b): **babies sleep too**, and every species keeps **its own
  bedtime** from the `Species` table, like the original — so bedtime won't always line up
  with the window's night phase, on purpose.
  - Remove the "babies never sleep" rule from `Species.isSleepTime`.
  - Give PIXI a bedtime: **20:00 → 08:00** (my call: little ones go to bed earliest).
    Egg still never sleeps.
  - Engine tests: PIXI asleep at 21:00 and awake at 09:00; the existing 65-minute baby test
    runs at 10:00 and is unaffected.
  - While asleep the pet can't go on a run (already in Part 2) and the window shows whatever
    phase the clock says.

## Left to the builder

- Exact physics numbers, chunk shapes, enemy tuning, particle details, intro/result screen
  layout, scene re-layout at 240, which labels need scale 2.
