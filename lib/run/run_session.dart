// The controller between the RG Rotate's swivel / app lifecycle and a
// [RunGame]. Pure Dart: main.dart feeds it rotation, visibility and input,
// and sends the outcome it hands out (exactly once) to Kotlin.
import 'level.dart';
import 'physics.dart';
import 'run_game.dart';

/// Display rotation of the run screen. On the RG Rotate, opened (buttons
/// exposed) reports rotation 0 and closed reports rotation 1 (confirmed on
/// the device), so a run lives at 0 and the pet screen at 1.
const int kRunRotation = 0;

/// Frames (30 fps) the result screen ignores A after the game ends, so a
/// button-mashing player doesn't skip it by accident.
const int kResultLockFrames = 20;

/// Why the pet can't go on a run (most final first), or null if it can.
String? runRefusal(
    {required bool dead,
    required bool egg,
    required bool asleep,
    required bool sick}) {
  if (dead) return 'HA MUERTO';
  if (egg) return 'ES UN HUEVO';
  if (asleep) return 'ESTA DURMIENDO';
  if (sick) return 'ESTA ENFERMO';
  return null;
}

/// One visit to the run screen: from the swivel to [kRunRotation] until it is
/// [closed] (swivel back, or A on the result / refusal panel).
///
/// Rules: swivelling away during the intro costs nothing; during play (paused
/// or not) it is a loss; once the game has ended its own result stands.
class RunSession {
  RunSession({
    required bool canPlay,
    required int seed,
    this.owned = const {},
    String? reason,
  })  : refusal = canPlay ? null : 'NO PUEDE SALIR: ${reason ?? 'NO QUIERE'}',
        game = canPlay ? RunGame(generateLevel(seed, owned: owned)) : null;

  /// Clothes the pet already had when the run started (the result screen
  /// marks a find as new or as a repeat that turns into a snack).
  final Set<String> owned;

  /// The panel text when the pet can't play (then [game] is null).
  final String? refusal;
  final RunGame? game;

  bool _closed = false;
  bool _paused = false;
  RunResult? _outcome;
  bool _outcomeTaken = false;
  int _sinceEnd = 0;

  /// What Kotlin answered to `runFinished` (null until it answers): false
  /// means the pet couldn't take the result (`NO HA PODIDO`).
  bool? accepted;

  /// Back on the pet screen: nothing more happens in this session.
  bool get closed => _closed;

  /// A game is in its intro or being played (not ended, not closed).
  bool get active {
    final g = game;
    return !_closed &&
        g != null &&
        (g.phase == RunPhase.intro || g.phase == RunPhase.playing) &&
        _outcome == null;
  }

  bool get paused => _paused && active;

  bool get _midRun => active && game!.phase == RunPhase.playing;

  /// The display rotation changed; anything but [kRunRotation] leaves the run screen.
  void onRotation(int r) {
    if (r == kRunRotation || _closed) return;
    if (_midRun) _outcome = const RunResult(won: false);
    _closed = true;
  }

  /// The app went to the background (screen off, other app): pause.
  void onHidden() {
    if (active) _paused = true;
  }

  /// Back in the foreground at [rotation]: resume at [kRunRotation], otherwise leave.
  void onShown(int rotation) {
    if (rotation == kRunRotation) {
      _paused = false;
    } else {
      onRotation(rotation);
    }
  }

  /// Start button.
  void togglePause() {
    if (active) _paused = !_paused;
  }

  /// A on the result screen or the refusal panel: back to the pet screen.
  void confirm() {
    if (game == null || (!active && _sinceEnd >= kResultLockFrames)) _closed = true;
  }

  /// One 30 fps frame. Returns the sounds to play.
  List<RunSfx> tick(RunInput input) {
    if (!_closed && game != null && !active && _outcome != null) _sinceEnd++;
    if (!active || _paused) return const [];
    final g = game!;
    final sfx = g.update(input);
    if (g.result != null) _outcome = g.result;
    return sfx;
  }

  /// The outcome to send to Kotlin, exactly once; null otherwise.
  RunResult? takeOutcome() {
    if (_outcome == null || _outcomeTaken) return null;
    _outcomeTaken = true;
    return _outcome;
  }
}
