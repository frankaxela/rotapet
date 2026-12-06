# Rotapet

A colourful **pixel-art virtual pet** for the **Anbernic RG Rotate** (720×720 square
screen, Android 12 / GammaOS Android 14, physical buttons). Same architecture as
Samuel's *Pixel Pomodoro*: **Kotlin owns the logic, Flutter only draws.**

## Ground rules

- **Original characters only.** The game *structure* follows the 1996 virtual pet
  (needs, care mistakes, 1 → 1 → 2 → 6 → 1 evolution tree). Never copy Bandai's
  character names, designs or sprite rips — not even "recoloured".
- **Pixel-perfect:** everything is drawn on a **240×240 grid** (`kGrid`), 1 art pixel =
  3×3 screen pixels. No anti-aliasing, no images scaled with filtering.
- **Palette:** use the `P` colours in `lib/pixel.dart` (Sweetie 16 + extras). Add new
  colours there, not inline.
- **Font:** 3×5 uppercase pixel font, no accents (write `DIAS`, `BANO`). Add glyphs to
  `kFont` if needed.
- UI text is Spanish; code and comments in English.

## Architecture

```
Flutter (lib/)                          Kotlin (android/app/src/main/kotlin/dev/samuel/rotapet/)
  main.dart   input → commands            MainActivity.kt  channels, permissions, 15 s tick loop
  scene.dart  renders a frame   ◄─state── PetEngine.kt     minute-by-minute simulation + actions
  bridge.dart channels + PetView ─cmd──►  Species.kt       cast, stats, Evolution rules
  sprites.dart cast + icons               PetStore.kt      JSON persistence + HomeNetworks (SHA-256)
  pixel.dart  palette, font, Px helpers   PlaceMonitor.kt  Wi‑Fi → HOME / CAFE / OUTSIDE
```

- **Exception — runs (`lib/run/`):** the side-scrolling run is game logic written in pure
  Dart (`level.dart` generator, `physics.dart`, `run_game.dart` state machine,
  `run_session.dart` rotation/lifecycle controller; drawing in `run_painter.dart`,
  `run_backdrop.dart`, `run_fx.dart`). Kotlin only applies the outcome
  (`PetEngine.finishRun`). Opening the RG Rotate (display rotation **0**, buttons exposed,
  `kRunRotation`) starts a run; closing it (rotation **1**, `PET_ROTATION` in
  `MainActivity.kt`) returns to the pet screen — closing mid-run is a loss, during the intro
  it costs nothing. Runs are buttons only (touch ignored), 30 fps.
- Channels: `rotapet/commands` (MethodChannel, every action returns `bool` = accepted) and
  `rotapet/state` (EventChannel, map from `PetEngine.snapshot()` + place fields).
- Commands: `feedMeal`, `feedSnack`, `play{won}`, `lights`, `medicine`, `clean`,
  `discipline`, `newEgg`, `markHome`, `clearHomes`, `sfx{name}`, `toggleSound`,
  `runFinished{won, meals, snacks, clothes}` (false = refused: egg/asleep/sick/dead).
  The state map also carries `screenRotation` and `clothes`.
- Input: buttons and touch both work everywhere. Touch hit-testing reuses the layout
  constants in `scene.dart` (`iconPos`, `*RowsY`, `inPanel`) — change them, not copies.
- Sound: `tools/make_sounds.py` synthesises `res/raw/sfx_*.wav`; `Sfx.kt` plays them
  (SoundPool). UI sounds come from Flutter; pet events (call, sick, hatch, evolve,
  death) from `Sfx.eventFor` diffing snapshots. Toggle persisted in prefs.
- Spotify: `NowPlaying.kt` reads Spotify's media session (needs **notification access**
  for `MediaListener`). While it plays: ticker at the top + the pet dances, and
  `PetEngine.setMusic` adds +1 happy heart per 20 min of music (only minutes observed live).
- Hearts drain `DECAY_SLOWDOWN` (4×) slower than the `Species` table (PIXI: 20 min/heart).
- Launcher icon: `python tools/make_icon.py` (Pillow) draws it from the egg sprite.
- The engine simulates **one-minute steps** from `lastTick` to now, so the pet lives on
  while the app is closed (catch-up capped at 7 days). Clock/zone/random are injected.
- Backgrounds are recorded once per `place-night` into a `Picture` cache; only small
  animations are drawn each frame (12 fps timer).

## The cast (`Species.kt` ↔ `kCharacters`)

| Stage | Species | Notes |
|---|---|---|
| Egg | HUEVO (`egg`) | hatches after 5 min |
| Baby | PIXI | 65 min, sleeps 20:00–08:00 |
| Child | BLOOP | until age 3 |
| Teen | NOVA (good) / SMOG (poor care) | ≤1 care mistake → NOVA |
| Adult | COMETA > ORBI > GLITCH > MOCHI > SLIMO > ROCA | healthiest → least healthy |
| Secret | NEBULA | GLITCH with ≤1 care mistake reaches age 11 |

Adult rules live in `Evolution.adultFrom` (care + discipline mistakes of the teen stage).

## Place backgrounds (Wi‑Fi)

Home Wi‑Fi → **CASA** · unknown Wi‑Fi → **CAFETERIA** · no Wi‑Fi → **PARQUE** (day) /
**CALLE** (night). Home networks are marked from Settings (Select) and stored hashed.
Reading the SSID needs `ACCESS_FINE_LOCATION` + location enabled; without it every
network counts as unknown.

## Build & test

The repo (github.com/frankaxela/rotapet, MIT) includes the full Android project —
minSdk 31, permissions, notification-listener service, icon and sounds are committed.
On this PC set `JAVA_HOME` to a JDK 17+ (Android Studio's bundled JBR is broken).

```bash
flutter run                      # on the RG Rotate via adb
flutter analyze
cd android && ./gradlew test     # PetEngineTest (pure JVM)
python3 tools/check_sprites.py   # every character row must be 16 chars
python3 tools/check_sprites.py --preview cast.png   # render the cast (needs Pillow)
```

## Reference

`docs/tamagotchi-referencia.md` — how the 1996 original works (needs, menus, care
mistakes, evolution thresholds), free asset sources and the Wi‑Fi design.

## Roadmap / ideas

- [ ] Notifications when it needs attention (foreground service or WorkManager)
- [ ] Place effects on gameplay (sleeps better at home, more snacks at the café…)
- [ ] Walk animation between places when the Wi‑Fi changes
- [x] Sound effects (generated chiptune, `tools/make_sounds.py`)
- [x] Spotify now-playing ticker + dancing pet
- [x] Roguelike runs when the RG Rotate is opened (clothes collection, 8 run SFX)
- [ ] Wardrobe: wear the collected clothes on the pet
- [ ] Two-frame animations per character
- [ ] Hall of fame: past pets with age and final form
