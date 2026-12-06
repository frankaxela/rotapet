# Runs, 240 grid, tap-to-jump and day/night — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move Rotapet to a 240×240 grid, add tap-to-jump, a four-phase day/night cycle and
baby bedtimes, then add button-only roguelike runs (rotation 1) whose outcome feeds the pet.

**Architecture:** Kotlin keeps owning the pet (`PetEngine`, `PetStore`); the run is a
self-contained Dart game (`lib/run/`) that reports one `runFinished` command at the end. Pure
logic (day phases, hop arc, level generator, physics, run state machine) lives in small Dart
files with `flutter test` coverage; painters only draw.

**Tech Stack:** Flutter/Dart (CustomPainter, `Px` helpers), Kotlin (JUnit 4), Python
(`tools/make_sounds.py`).

**Spec:** `docs/superpowers/specs/2026-12-06-roguelike-runs-design.md`

## Global Constraints

- Art grid `kGrid = 240`; 1 art px = 3×3 screen px; integer coordinates only; no filtering or anti-aliasing.
- Colours only from `P` in `lib/pixel.dart`; glyphs only from `kFont`; UI text Spanish, uppercase, no accents.
- Original art only — no Nintendo/Bandai characters, names, sprites or music.
- Pet stats change only in `PetEngine`; every command returns `bool`.
- Runs: buttons only — touch ignored during a run (intro, play, result).
- Pet screen keeps touch + buttons.
- Build/test: `JAVA_HOME=%USERPROFILE%\.jdks\ms-21.0.8`; `flutter analyze` clean; `cd android && gradlew test`; `flutter test`.
- Commit after every task (local only; push when the user asks). Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Swivel back to 0 during the intro or the result screen** — intro: no run happened, nothing applied; result: the already-sent outcome stands, nothing sent twice. Test in Task 9 (`RunSession`).
2. **Pet falls asleep / gets sick while a run is in progress** — the run finishes normally, `finishRun` refuses, result screen says `NO HA PODIDO`; no stats change. Test in Task 5.
3. **App hidden (home button) mid-run** — run pauses; returning at rotation 1 resumes, at rotation 0 counts as a loss. Test in Task 9 (`RunSession`).
4. **Holding A (key repeat)** — only fresh presses flap/jump; a held button doesn't machine-gun puffs. Test in Task 7.
5. **The same clothing item picked twice / already owned** — first new copy is kept, every duplicate becomes a snack. Test in Task 5.

---

## Part 1 — 240×240 grid

### Task 1: Switch the whole pet screen to 240×240

**Files:**
- Modify: `lib/pixel.dart` (`kGrid`), `lib/scene.dart` (layout constants, scenes, bars, panels, ticker, toast, minigame), `lib/main.dart` (none expected beyond constants)
- Modify: `pubspec.yaml` (add `flutter_test: {sdk: flutter}` to `dev_dependencies`)
- Create: `test/layout_test.dart`

**Interfaces:**
- Produces (exported from `scene.dart`, used by later tasks): `iconPos(int i) → (int, int)`, `iconAt`, `rowAt`, `inPanel`, `inScene(double y)`, `foodRowsY`, `settingsRowsY`, `foodPanelH`, `statusPanelH`, `settingsPanelH`, plus new public `sceneTop = 26`, `sceneBottom = 206`, `petGroundY` (top-left y of a scale-3 pet standing on the floor).

Layout values (my calls, keep exactly so hit-tests and tests agree):

| Constant | 180 grid | 240 grid |
|---|---|---|
| top bar | 0–21 | 0–25 |
| `sceneTop` / `sceneBottom` | 22 / 150 | **26 / 206** |
| `iconPos(i)` | `(14+(i%4)*42, i<4?2:155)` | **`(21+(i%4)*58, i<4?3:210)`** |
| icon label y | 174 | **231** |
| panel x / width / top | 20 / 140 / 40 | **40 / 160 / 56** |
| `foodRowsY` | [70, 86] | **[88, 104]** |
| `settingsRowsY` | [64,76,88,100,112] | **[82, 96, 110, 124, 138]** |
| panel heights food/status/settings | 70/92/96 | **72 / 100 / 110** |
| `rowAt` x range | 26–154 | **46–194** |

Scenes: re-lay each background for 240 wide × 180 tall scene (×4/3 of old positions, rounded), floor line at y≈170. Pet keeps scale 3 (48 px), walking range widened to the new width.

- [ ] **Step 1: Add `flutter_test` and write `test/layout_test.dart`**

```dart
test('every icon centre hits its own icon', () {
  for (var i = 0; i < 8; i++) {
    final (x, y) = iconPos(i);
    expect(iconAt(x + 9.0, y + 9.0), i);
  }
});
test('icons, rows and panels fit inside the grid', () {
  for (var i = 0; i < 8; i++) { final (x, y) = iconPos(i); expect(x + 18 <= kGrid && y + 18 <= kGrid, isTrue); }
  for (final y in [...foodRowsY, ...settingsRowsY]) expect(inPanel(120, y.toDouble(), settingsPanelH), isTrue);
});
test('row bands do not overlap', () {
  expect(rowAt(settingsRowsY, 120, settingsRowsY[1] - 4.0), 1);
  expect(rowAt(settingsRowsY, 120, settingsRowsY[0] + 7.0), 0);
});
test('scene band sits between the bars', () { expect(inScene(sceneTop.toDouble()), isTrue); expect(inScene(sceneBottom.toDouble()), isFalse); });
```

- [ ] **Step 2: Run** `flutter test test/layout_test.dart` — Expected: FAIL (old 180 values / missing `sceneTop`).
- [ ] **Step 3: Set `kGrid = 240`, apply the layout table, re-lay the four scenes, bars, panels, ticker, toast and minigame overlay.**
- [ ] **Step 4: Run** `flutter test && flutter analyze` — Expected: all pass, no issues.
- [ ] **Step 5: Device check** — build, install, screenshot main screen, each panel (food, status, settings), minigame and the Spotify ticker; tap each icon via adb at `(x+9)*3, (y+9)*3`. Expected: everything inside the screen, text legible (bump individual labels to scale 2 only if unreadable), taps hit the right icon.
- [ ] **Step 6: Commit** `feat: move to a 240x240 art grid`.

---

## Part 3 — pet screen extras

### Task 2: Babies sleep, PIXI bedtime 20:00 → 08:00

**Files:**
- Modify: `android/app/src/main/kotlin/dev/samuel/rotapet/Species.kt` (PIXI row, `isSleepTime`)
- Test: `android/app/src/test/kotlin/dev/samuel/rotapet/PetEngineTest.kt`

**Interfaces:** Produces `Species.PIXI.sleepHour == 20`, `wakeHour == 8`; `isSleepTime` returns false only for `Stage.EGG`.

- [ ] **Step 1: Write failing tests**

```kotlin
@Test fun `pixi sleeps at night`() {
    assertTrue(Species.PIXI.isSleepTime(21)); assertTrue(Species.PIXI.isSleepTime(3))
    assertFalse(Species.PIXI.isSleepTime(9)); assertFalse(Species.PIXI.isSleepTime(19))
}
@Test fun `an egg never sleeps`() { assertFalse(Species.EGG.isSleepTime(23)) }
```

- [ ] **Step 2: Run** `cd android && gradlew test` — Expected: FAIL on `pixi sleeps at night`.
- [ ] **Step 3: PIXI → `sleepHour = 20, wakeHour = 8`; drop `Stage.BABY` from the never-sleeps branch.**
- [ ] **Step 4: Run** `gradlew test` — Expected: PASS, including the existing `baby becomes a child after 65 minutes` (runs at 10:00).
- [ ] **Step 5: Commit** `feat: babies sleep too (PIXI 20:00-08:00)`.

### Task 3: Four-phase day/night in every scene

**Files:**
- Create: `lib/daytime.dart`, `test/daytime_test.dart`
- Modify: `lib/scene.dart` (`_night` → phase; background cache key; window/sky art; dim overlay)

**Interfaces:**
- Produces: `enum DayPhase { sunrise, day, sunset, night }`; `DayPhase phaseAt(int hour)`. Callers compare `phase == DayPhase.night` directly.

- [ ] **Step 1: Write `test/daytime_test.dart`**

```dart
test('phase boundaries', () {
  expect(phaseAt(5), DayPhase.night);  expect(phaseAt(6), DayPhase.sunrise);
  expect(phaseAt(7), DayPhase.sunrise); expect(phaseAt(8), DayPhase.day);
  expect(phaseAt(18), DayPhase.day);   expect(phaseAt(19), DayPhase.sunset);
  expect(phaseAt(20), DayPhase.sunset); expect(phaseAt(21), DayPhase.night);
  expect(phaseAt(0), DayPhase.night);
});
```

- [ ] **Step 2: Run** `flutter test test/daytime_test.dart` — Expected: FAIL (file missing).
- [ ] **Step 3: Implement `phaseAt`** (06–08 sunrise, 08–19 day, 19–21 sunset, 21–06 night).
- [ ] **Step 4: Use it in `scene.dart`:** cache key `'$place-${phase.name}'`; outdoor scene = calle only at `night`, parque otherwise; casa/cafe windows and park/street sky drawn per phase (sunrise: orange→pink bands + low sun; day: current; sunset: purple→orange + low sun + first stars; night: navy + moon + twinkling stars); translucent warm dim over the scene at sunrise/sunset. Add any new colours to `P`.
- [ ] **Step 5: Run** `flutter test && flutter analyze` — Expected: pass. Device check: temporarily force each phase (debug override constant, removed before commit) and screenshot casa + parque for all four.
- [ ] **Step 6: Commit** `feat: sunrise/day/sunset/night cycle in every scene`.

### Task 4: Tap the scene to make the pet jump

**Files:**
- Modify: `lib/scene.dart` (`UiModel.hopStart`, hop offset in `_pet`, dust puff), `lib/main.dart` (`_onTap` main mode), `tools/make_sounds.py` + `android/.../Sfx.kt` (`hop`)
- Test: `test/hop_test.dart`

**Interfaces:**
- Produces: `int hopOffset(int framesSinceStart)` in `scene.dart` (12 fps frames; 0 outside the hop); `const hopFrames = 6`.

- [ ] **Step 1: Write `test/hop_test.dart`**

```dart
test('hop arc goes up 16 px and lands', () {
  expect(hopOffset(0), 0);
  expect(hopOffset(hopFrames ~/ 2), -16);
  expect(hopOffset(hopFrames), 0);
  expect(hopOffset(hopFrames + 5), 0);
  for (var f = 0; f <= hopFrames; f++) expect(hopOffset(f) <= 0, isTrue);
});
```

- [ ] **Step 2: Run** `flutter test test/hop_test.dart` — Expected: FAIL.
- [ ] **Step 3: Implement** `hopOffset` (integer parabola over `hopFrames`); in `_onTap` main mode: tap with `iconAt == null && inScene(y)` → if awake, not egg, not dead and no hop running: `ui.hopStart = frame`, `_sfx('hop')`; egg → existing wobble for 6 frames; asleep → draw an extra "Z" for 12 frames. `_pet` adds `hopOffset(frame - ui.hopStart)` to y and draws a 3-px dust puff at the feet on the landing frame. Generate `sfx_hop.wav` (short upward square blip) and add `"hop"` to `Sfx.NAMES`.
- [ ] **Step 4: Run** `flutter test && flutter analyze && python tools/make_sounds.py` — Expected: pass, `sfx_hop.wav` listed.
- [ ] **Step 5: Device check** — adb tap at screen centre, screenshot mid-hop; tap an icon → icon action, no hop.
- [ ] **Step 6: Commit** `feat: tap the scene to make the pet jump`.

---

## Part 2 — runs

### Task 5: Run outcome and clothes in the engine (Kotlin)

**Files:**
- Create: `android/.../Clothes.kt`
- Modify: `PetEngine.kt` (`PetState.clothes`, `finishRun`, remove `spin` + `lastSpinBonusAt` + `SPIN_COOLDOWN_MIN`, snapshot `clothes`), `PetStore.kt` (persist `clothes`; drop `lastSpinBonusAt`), `MainActivity.kt` (`runFinished` command; `swivelFinished` keeps sounds, no stat change), `lib/bridge.dart` (`PetView.clothes: List<String>`; drop `spinBonusAt`), `lib/main.dart` (drop spin-bonus celebration)
- Test: `PetEngineTest.kt` (replace the two spin tests)

**Interfaces:**
- Produces: `object Clothes { val ALL: List<String> }` = `gorro, gafas, bufanda, lazo, corona, capa, pajarita, diadema, botas, casco, flor, antenas` (same ids and order as Dart `kClothesIds`, defined in Task 6); `PetState.clothes: MutableSet<String>`; `PetEngine.finishRun(won: Boolean, meals: Int, snacks: Int, clothes: List<String>): Boolean`; command `runFinished{won: bool, meals: int, snacks: int, clothes: List<String>}` → `bool`; snapshot `"clothes" to List<String>`.

- [ ] **Step 1: Write failing tests**

```kotlin
@Test fun `a won run adds happiness, food and new clothes`() {   // BLOOP, settle timers first
    // hunger=1, happy=1 → finishRun(true, meals = 2, snacks = 1, clothes = listOf("gorro"))
    // expect hunger 3, happy 3 (1 win + 1 snack), clothes == {"gorro"}, returns true
}
@Test fun `hearts are capped at four`()                          // hunger 4, happy 4 → still 4/4
@Test fun `a lost run costs one hunger and one happy heart`()     // 3/3 → finishRun(false,…) → 2/2; finds ignored
@Test fun `duplicate clothes become snacks`()                     // owns "gorro"; happy=1; finishRun(true,0,0,listOf("gorro","gorro","capa")) → clothes {"gorro","capa"}, happy = 1+1(win)+2(dupes) capped → 4
@Test fun `unknown clothing ids are ignored`()                    // listOf("sombrero") → clothes unchanged
@Test fun `run snacks do not count toward snack sickness`()       // 6 snacks via finishRun → sick == false
@Test fun `finishing a run is refused while asleep or sick`()      // asleep → false, stats unchanged; sick → false
@Test fun `clothes survive a new egg`()                           // owns {"capa"} → newEgg() → still {"capa"}
```

(Fill each body with the exact setup and `assertEquals` named in its comment.)

- [ ] **Step 2: Run** `gradlew test` — Expected: FAIL (`finishRun` unresolved).
- [ ] **Step 3: Implement** `Clothes.kt`, `PetState.clothes` (default empty), `finishRun` per spec (refuse unless `canInteract && !sick`; win: +1 happy, +meals hunger, +snacks happy, new valid ids added, duplicates → +1 happy each; loss: −1/−1; cap 0..4); `newEgg()` carries `clothes` over; persist as JSON array; remove spin code and its tests; MainActivity `runFinished` handler; `PetView.clothes`.
- [ ] **Step 4: Run** `gradlew test && flutter analyze` — Expected: PASS / no issues.
- [ ] **Step 5: Commit** `feat: run outcomes and a clothes collection in the engine`.

### Task 6: Level generator and validator (pure Dart)

**Files:**
- Create: `lib/run/level.dart`, `test/run/level_test.dart`

**Interfaces:**
- Produces: `const List<String> kClothesIds` (12 ids, same order as Kotlin `Clothes.ALL`); `const tile = 16`; `enum Tile { empty, solid, platform, spike }` (platform = one-way from below); `enum PickupKind { meal, snack, clothing }`; `enum EnemyKind { gotita, saltin, zumbi }`; `class Pickup { PickupKind kind; int tx, ty; String? clothingId }`; `class EnemySpawn { EnemyKind kind; int tx, ty }`; `class Level { int width, height /*tiles*/; Tile at(int tx, int ty); int spawnTx, spawnTy, goalTx, goalTy; List<Pickup> pickups; List<EnemySpawn> enemies }`; `Level generateLevel(int seed, {Set<String> owned = const {}})`; `bool isCompletable(Level l)`.
- Height: 11 tiles (176 px under a 4-px HUD gap; camera only scrolls horizontally). Width: 15 tiles per screen × 10–14 screens.

- [ ] **Step 1: Write `test/run/level_test.dart`**

```dart
test('same seed, same level', () { expect(_dump(generateLevel(42)), _dump(generateLevel(42))); });
test('500 seeds are all completable and well-formed', () {
  for (var s = 0; s < 500; s++) {
    final l = generateLevel(s);
    expect(isCompletable(l), isTrue, reason: 'seed $s');
    expect(l.width ~/ 15, inInclusiveRange(10, 14));
    final food = l.pickups.where((p) => p.kind != PickupKind.clothing).length;
    expect(food, inInclusiveRange(3, 5));
    expect(l.pickups.where((p) => p.kind == PickupKind.clothing).length, lessThanOrEqualTo(1));
    expect(l.at(l.goalTx, l.goalTy), Tile.empty);
  }
});
test('clothing prefers items not owned yet', () {
  final owned = kClothesIds.take(11).toSet();            // kClothesIds lives in level.dart (this task)
  for (var s = 0; s < 200; s++) {
    final c = generateLevel(s, owned: owned).pickups.where((p) => p.kind == PickupKind.clothing);
    for (final p in c) expect(p.clothingId, kClothesIds.last);
  }
});
test('validator rejects an unreachable goal', () { expect(isCompletable(_levelWithSealedGoal()), isFalse); });
```

(`_dump` = tiles + spawns as a string; `_levelWithSealedGoal` builds a `Level` whose goal is boxed in by `solid`.)

- [ ] **Step 2: Run** `flutter test test/run/level_test.dart` — Expected: FAIL.
- [ ] **Step 3: Implement** `kClothesIds` (same 12 ids/order as `Clothes.ALL`), chunk library (flat, gap ≤ 3 tiles, steps, floating platforms, wall needing flight, enemy group, pickup alcove, spike strip), difficulty ramp, ~50 % clothing chance; `isCompletable` = BFS over standable/flyable cells using the movement envelope: walk, jump up 3 tiles / across 4, unlimited flight under the ceiling (row 0 is never passable), spikes and pits not standable; regenerate with `seed * 31 + attempt` until valid.
- [ ] **Step 4: Run** `flutter test test/run/level_test.dart` — Expected: PASS.
- [ ] **Step 5: Commit** `feat: seeded level generator with completability check`.

### Task 7: Pet physics with puff-flying (pure Dart)

**Files:**
- Create: `lib/run/physics.dart`, `test/run/physics_test.dart`

**Interfaces:**
- Consumes: `Level`, `Tile`, `tile` (Task 6).
- Produces: `class RunInput { bool left, right; bool aPressed, bPressed; }` (*Pressed = fresh press this frame only); `class RunPet { double x, y, vx, vy; bool puffed, onGround, facingLeft; }`; `enum PetEvent { jumped, flapped, exhaled, landed, fellInPit, touchedSpike }`; `List<PetEvent> stepPet(RunPet p, RunInput i, Level l)` (one 30 fps frame). Constants: `kJumpPx = 40` (max jump height), `kFlapVy`, `kFallMax`, `kPuffFallMax < kFallMax`, `kWalkSpeed`, `kPuffSpeed < kWalkSpeed`. Hitbox 12×12 px.

- [ ] **Step 1: Write `test/run/physics_test.dart`**

```dart
test('a jump peaks at about 40 px', ...)                    // flat level; aPressed once; track min y → spawnY - 40 ± 2
test('A in the air puffs and flaps up', ...)                // after jump apex: aPressed → puffed, vy < 0, event flapped
test('puffed falls slower than normal', ...)                // terminal fall speed puffed < normal
test('B exhales: deflates and emits exhaled', ...)
test('holding A does not repeat flaps', ...)                // aPressed true only on first frame of a 10-frame hold → exactly one flap
test('walls stop horizontal movement', ...)                 // run into solid column → x stops left of it
test('one-way platform is passable from below, solid from above', ...)
test('falling below the level emits fellInPit', ...)
test('touching a spike emits touchedSpike', ...)
```

(Each test builds a tiny hand-made `Level` and steps `stepPet` frame by frame; assertions are the comments' numbers/events.)

- [ ] **Step 2: Run** `flutter test test/run/physics_test.dart` — Expected: FAIL.
- [ ] **Step 3: Implement `stepPet`** (axis-separated AABB vs tiles; gravity; jump only when `onGround && aPressed`; in air `aPressed` → `puffed = true`, `vy = kFlapVy`; `bPressed && puffed` → deflate + `exhaled`; landing resets `puffed`).
- [ ] **Step 4: Run** `flutter test test/run/physics_test.dart` — Expected: PASS.
- [ ] **Step 5: Commit** `feat: run physics with puff flying`.

### Task 8: Run state machine, enemies and pickups (pure Dart)

**Files:**
- Create: `lib/run/run_game.dart`, `test/run/run_game_test.dart`

**Interfaces:**
- Consumes: Tasks 6–7.
- Produces: `enum RunPhase { intro, playing, won, lost }`; `class RunResult { bool won; int meals, snacks; List<String> clothes }`; `class RunGame { RunGame(Level level); RunPhase phase; int health /*3*/; int frame; RunPet pet; List<Enemy> enemies; List<AirShot> shots; List<Pickup> remaining; RunResult? result; List<RunSfx> update(RunInput i) }`; `enum RunSfx { jump, puff, shot, hit, pickup, defeat, clear, fail }`. Intro lasts 45 frames (1.5 s). Invulnerability 45 frames after a hit.

- [ ] **Step 1: Write `test/run/run_game_test.dart`**

```dart
test('intro then playing', ...)                               // 45 updates → phase playing
test('reaching the goal wins with the collected finds', ...)  // teleport pet onto a meal, a snack and the clothing pickup, then the goal → won, result meals 1 snacks 1 clothes [id]
test('three side hits lose the run', ...)                     // place a gotita on the pet 3× with invulnerability elapsed → lost, result.won false
test('a hit grants invulnerability', ...)                     // second contact within 45 frames → health unchanged
test('air shot defeats an enemy', ...)                        // exhale facing an enemy 2 tiles away → enemy removed, RunSfx.defeat
test('stomping from above defeats without damage', ...)
test('falling in a pit loses immediately', ...)
test('zumbi follows a sine path, saltin hops, gotita turns at edges', ...)
```

- [ ] **Step 2: Run** `flutter test test/run/run_game_test.dart` — Expected: FAIL.
- [ ] **Step 3: Implement `RunGame.update`** — phase gating, `stepPet`, enemy behaviours, shot travel (≤ 4 tiles), contact rules (from above with `vy > 0` = stomp), pickups collected on overlap, goal overlap → `won`, health 0 / pit → `lost`; map `PetEvent`s to `RunSfx`.
- [ ] **Step 4: Run** `flutter test` — Expected: PASS.
- [ ] **Step 5: Commit** `feat: run state machine with enemies and pickups`.

### Task 9: Run screen, rotation switching and results (integration)

**Files:**
- Create: `lib/run/run_painter.dart`, `lib/run/run_session.dart`, `test/run/run_session_test.dart`
- Modify: `lib/main.dart` (switch on `view.screenRotation`; 30 fps ticker while in a run; button mapping; ignore touch in runs; lifecycle pause), `lib/bridge.dart` (`PetView.screenRotation`, `runFinished(RunResult)`), `lib/scene.dart` (Estado page: `ROPA: n/12`), `lib/sprites.dart` (enemy, pickup, clothing icons, goal gate), `lib/pixel.dart` (colours/glyphs `¡` → write `A LA AVENTURA!`), `tools/make_sounds.py` + `Sfx.kt` (`jump, puff, shot, hit, pickup, defeat, clear, fail`), `README.md`, `CLAUDE.md`, `CREDITS.md`

**Interfaces:**
- Consumes: Tasks 5–8.
- Produces: `class RunSession` — the pure controller between rotation/lifecycle and `RunGame`:
  `RunSession({required bool canPlay, required int seed, Set<String> owned})`;
  `void onRotation(int r)`; `void onHidden()`; `void onShown(int rotation)`;
  `List<RunSfx> tick(RunInput i)`; `bool get active`; `bool get paused`;
  `RunResult? takeOutcome()` (returns the outcome to send exactly once, then null);
  `String? refusal` (`NO PUEDE SALIR: ESTA DURMIENDO` / `…ENFERMO` / `…ES UN HUEVO` / `…HA MUERTO` when `!canPlay`).

- [ ] **Step 1: Write `test/run/run_session_test.dart`**

```dart
test('swivel to 0 while playing = loss sent once', ...)          // playing → onRotation(0) → takeOutcome().won false; second takeOutcome() null
test('swivel to 0 during the intro sends nothing', ...)          // intro → onRotation(0) → takeOutcome() null, active false
test('swivel to 0 on the result screen does not resend', ...)    // won → takeOutcome() once → onRotation(0) → null
test('hidden mid-run pauses; shown at 1 resumes', ...)           // onHidden → paused; onShown(1) → !paused, phase playing
test('hidden mid-run, shown at 0 = loss', ...)                   // onShown(0) → takeOutcome().won false
test('cannot play → refusal, no game', ...)                      // canPlay false → refusal non-null, active false
```

- [ ] **Step 2: Run** `flutter test test/run/run_session_test.dart` — Expected: FAIL.
- [ ] **Step 3: Implement `RunSession`**, then wire `main.dart`: on `screenRotation` 1 create a session (seed = `DateTime.now().millisecondsSinceEpoch`, `owned = view.clothes`, `canPlay` from view + refusal reason); 30 fps `Timer` while active; keys → `RunInput` (fresh-press flags from `KeyDownEvent` only, held left/right from a pressed-set); `Start` pauses; `GestureDetector` disabled while a session exists; `AppLifecycleListener` → `onHidden/onShown`; outcome → `bridge.runFinished` → result screen shows finds or `NO HA PODIDO` if refused; A on result screen or swivel to 0 returns to the pet screen. `run_painter.dart`: parallax (2 layers, themed by `place` + `phaseAt(hour)`), tiles, pickups (meal/snack/clothing icons), enemies (2-frame animations), pet (species sprite scale 1; puffed = round bubble in species `a`/`b` colours with cheeks), sparkle trail while flying, defeat burst, rainbow goal gate (`kRainbow`), integer screen shake on hit, HUD hearts + finds, intro and result panels. Add `ROPA: n/12` to the Estado place page. Generate the 8 run SFX; play `RunSfx` via `bridge.sfx`.
- [ ] **Step 4: Run** `flutter test && flutter analyze && cd android && gradlew test` — Expected: all pass.
- [ ] **Step 5: Device check** — swivel to 1: intro → play with buttons (jump, puff-fly, exhale, stomp), reach the goal → result → swivel back; start another run and swivel back mid-run → loss applied (hearts −1/−1); touch during a run does nothing; check Estado shows `ROPA`. Screenshots of intro, play, puffed flight and result.
- [ ] **Step 6: Docs** — README (Spanish: runs, controls, clothes, day/night, tap-to-jump, sleep), CLAUDE.md (architecture exception for `lib/run/`, commands `runFinished`, grid 240), CREDITS (new original enemies/items/SFX).
- [ ] **Step 7: Commit** `feat: roguelike runs on the RG Rotate's open-controls position`.
