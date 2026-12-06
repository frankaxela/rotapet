// Rotapet — a colourful pixel-art virtual pet for the Anbernic RG Rotate.
//
// Architecture (same as Pixel Pomodoro):
//   Kotlin (android/…/rotapet/) owns the pet simulation, persistence and Wi‑Fi place
//   detection. This Dart side only renders (scene.dart) and forwards input (bridge.dart).
//
// Controls:
//   D-pad ............ move between the 7 menu icons (up/down switches row)
//   A / Start ........ use the icon · confirm
//   B ................ back
//   Select ........... settings (mark home Wi‑Fi, new egg)
//   In the game ...... Left / Right to guess where the pet turns
//
// Runs: opening the RG Rotate (buttons exposed, display rotation [kRunRotation] = 0)
// starts a run (lib/run/); closing it again ends it. Runs are buttons only:
//   Left / Right walk · A jump, then puff up and flap · B exhale (air shot)
//   Start pause · A on the result / refusal panel returns to the pet screen

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bridge.dart';
import 'pixel.dart';
import 'run/physics.dart';
import 'run/run_fx.dart';
import 'run/run_painter.dart';
import 'run/run_session.dart';
import 'scene.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const RotapetApp());
}

class RotapetApp extends StatelessWidget {
  const RotapetApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: PetScreen(),
      );
}

class PetScreen extends StatefulWidget {
  const PetScreen({super.key});

  @override
  State<PetScreen> createState() => _PetScreenState();
}

class _PetScreenState extends State<PetScreen> {
  final bridge = PetBridge();
  final ui = UiModel();
  final focusNode = FocusNode();
  final rng = math.Random();
  late final Timer _loop;
  StreamSubscription<PetView>? _sub;
  PetView view = PetView.initial;
  int frame = 0;

  // ── run state (null run = pet screen) ──
  RunSession? run;
  final juice = RunJuice();
  Timer? _runLoop;
  int _runFrame = 0;
  int _rotation = -1; // last screenRotation seen
  final _held = <LogicalKeyboardKey>{};
  bool _aFresh = false, _bFresh = false;
  late final AppLifecycleListener _life;

  static const _fps30 = Duration(milliseconds: 33);
  static final _runA = {
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.space,
  };

  static const _fps12 = Duration(milliseconds: 83);

  static final _aKeys = {
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.gameButtonStart,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.space,
  };
  static final _bKeys = {
    LogicalKeyboardKey.gameButtonB,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.goBack,
  };
  static final _selectKeys = {
    LogicalKeyboardKey.gameButtonSelect,
    LogicalKeyboardKey.tab,
  };

  @override
  void initState() {
    super.initState();
    _sub = bridge.states.listen((v) {
      view = v;
      _onRotation(v.screenRotation);
    });
    _loop = Timer.periodic(_fps12, (_) => _onFrame());
    _life = AppLifecycleListener(
      onHide: () {
        run?.onHidden();
        _held.clear();
      },
      // The latest rotation we know; a fresher snapshot (Kotlin pushes on start)
      // goes through _onRotation and ends the run if the screen moved meanwhile.
      onShow: () {
        run?.onShown(_rotation);
        _afterRunChange();
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    _runLoop?.cancel();
    _loop.cancel();
    _sub?.cancel();
    focusNode.dispose();
    super.dispose();
  }

  void _onFrame() {
    frame++;
    if (ui.mode == Mode.game && ui.gameRound >= 5 && frame >= ui.gameWaitUntil) _finishGame();
    if (run == null) setState(() {}); // a run repaints from its own 30 fps loop
  }

  // ── runs ────────────────────────────────────────────────────────────────

  /// Every snapshot carries the display rotation: [kRunRotation] opens a run, anything else ends it.
  void _onRotation(int r) {
    final before = _rotation;
    _rotation = r;
    final open = run;
    if (open != null && r != kRunRotation) {
      open.onRotation(r);
      _afterRunChange();
    } else if (r == kRunRotation && before != kRunRotation && open == null) {
      _startRun();
    }
  }

  void _startRun() {
    final why = runRefusal(dead: view.dead, egg: view.isEgg, asleep: view.asleep, sick: view.sick);
    run = RunSession(
      canPlay: why == null,
      seed: DateTime.now().millisecondsSinceEpoch,
      owned: view.clothes.toSet(),
      reason: why,
    );
    ui.mode = Mode.main; // whatever menu was open stays behind
    juice.reset();
    _held.clear();
    _aFresh = _bFresh = false;
    _runFrame = 0;
    if (why != null) bridge.sfx('refuse');
    _runLoop?.cancel();
    _runLoop = Timer.periodic(_fps30, (_) => _onRunFrame());
    setState(() {});
  }

  void _onRunFrame() {
    final r = run;
    if (r == null) return;
    final input = RunInput(
      left: _held.contains(LogicalKeyboardKey.arrowLeft),
      right: _held.contains(LogicalKeyboardKey.arrowRight),
      aPressed: _aFresh,
      bPressed: _bFresh,
    );
    _aFresh = _bFresh = false;
    final sounds = r.tick(input);
    for (final s in sounds) {
      bridge.sfx(s.name);
    }
    if (r.game != null && !r.paused) juice.update(r.game!, sounds);
    _runFrame++;
    _afterRunChange();
    setState(() {});
  }

  /// Sends a finished run's outcome (once) and leaves the run screen when closed.
  void _afterRunChange() {
    final r = run;
    if (r == null) return;
    final out = r.takeOutcome();
    if (out != null) {
      bridge.runFinished(out).then((ok) {
        r.accepted = ok;
        // Swivelled away mid-run: the result screen is gone, so say it on the pet screen.
        if (r.closed) _toast(!ok ? 'NO HA PODIDO' : out.won ? 'META!' : 'AVENTURA PERDIDA', frames: 36);
      });
    }
    if (r.closed) {
      _runLoop?.cancel();
      _runLoop = null;
      run = null;
      _held.clear();
      setState(() {});
    }
  }

  /// Runs are buttons only. Left/right are held; A/B count as fresh presses.
  KeyEventResult _onRunKey(RunSession r, KeyEvent event) {
    final k = event.logicalKey;
    if (event is KeyUpEvent) {
      _held.remove(k);
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    _held.add(k);
    if (k == LogicalKeyboardKey.gameButtonStart) {
      if (r.active) {
        r.togglePause();
        bridge.sfx(r.paused ? 'back' : 'ok');
      } else {
        r.confirm();
      }
    } else if (_runA.contains(k)) {
      if (r.active) {
        _aFresh = true;
      } else {
        r.confirm();
      }
    } else if (_bKeys.contains(k)) {
      if (r.active) {
        _bFresh = true;
      } else if (r.game == null) {
        r.confirm(); // B also leaves the refusal panel
      }
    }
    if (r.closed) bridge.sfx('back');
    _afterRunChange();
    return KeyEventResult.handled;
  }

  // ── feedback helpers ────────────────────────────────────────────────────

  void _toast(String text, {int frames = 24}) {
    ui.toast = text;
    ui.toastUntil = frame + frames;
  }

  void _emote(Emote e) {
    ui.emote = e;
    ui.emoteUntil = frame + 18;
  }

  /// Set when an action chose its own sound, so input handling skips the generic one.
  bool _played = false;

  void _sfx(String name) {
    _played = true;
    bridge.sfx(name);
  }

  static const _okSounds = {
    'feedMeal': 'eat',
    'feedSnack': 'eat',
    'medicine': 'medicine',
    'clean': 'clean',
  };

  Future<void> _do(String method, {Emote? onOk, String? refused, Map<String, Object?>? args}) async {
    _played = true; // the sound depends on the answer
    final ok = await bridge.send(method, args);
    if (ok && onOk != null) _emote(onOk);
    if (ok && _okSounds[method] != null) bridge.sfx(_okSounds[method]!);
    if (!ok && refused != null) {
      _toast(refused);
      bridge.sfx('refuse');
    }
  }

  /// Runs one input event, then plays the generic UI sound if the action didn't pick one.
  void _withSound(void Function() handle) {
    final before = (ui.mode, ui.icon, ui.sub, ui.statusPage);
    _played = false;
    handle();
    if (_played) return;
    if (ui.mode != before.$1) {
      bridge.sfx(ui.mode == Mode.main ? 'back' : 'ok');
    } else if ((ui.icon, ui.sub, ui.statusPage) != (before.$2, before.$3, before.$4)) {
      bridge.sfx('move');
    }
  }

  String get _refusal => view.asleep
      ? 'ESTA DURMIENDO'
      : view.sick
          ? 'ESTA ENFERMO'
          : 'NO QUIERE';

  // ── actions ─────────────────────────────────────────────────────────────

  void _activate() {
    if (view.dead) {
      bridge.send('newEgg');
      _sfx('ok');
      return;
    }
    switch (ui.icon) {
      case 0:
        ui.mode = Mode.food;
        ui.sub = 0;
      case 1:
        bridge.send('lights');
        _sfx('lights');
      case 2:
        if (view.asleep || view.sick || view.isEgg) {
          _toast(_refusal);
          _sfx('refuse');
        } else {
          ui
            ..mode = Mode.game
            ..gameRound = 0
            ..gameWins = 0
            ..lastWin = null
            ..petDir = null;
        }
      case 3:
        _do('medicine', onOk: Emote.medicine, refused: 'NO ESTA ENFERMO');
      case 4:
        _do('clean', onOk: Emote.clean, refused: 'YA ESTA LIMPIO');
      case 5:
        ui.mode = Mode.status;
        ui.statusPage = 0;
      case 6:
        // true = it was misbehaving and learned; false = scolded for nothing
        bridge.send('discipline').then((ok) => _emote(ok ? Emote.angry : Emote.sad));
        _sfx('scold');
      case 7:
        _explainAttention();
    }
  }

  /// Bell: says why the pet is calling and moves the cursor to the icon that helps.
  void _explainAttention() {
    final (String why, int? fix) = switch (view) {
      PetView(dead: true) => ('PULSA A: NUEVO HUEVO', null),
      PetView(asleep: true, lightsOn: true) => ('DUERME: APAGA LA LUZ', 1),
      PetView(sick: true) => ('ESTA ENFERMO: MEDICINA', 3),
      PetView(hunger: 0) => ('TIENE HAMBRE: COMIDA', 0),
      PetView(happy: 0) => ('ESTA TRISTE: JUEGA', 2),
      PetView(calling: true) => ('SE PORTA MAL: DISCIPLINA', 6),
      PetView(poops: > 0) => ('ESTA SUCIO: BANO', 4),
      PetView(attention: true) => ('QUIERE ATENCION', null),
      _ => ('TODO BIEN', null),
    };
    _toast(why, frames: 40);
    if (fix != null) ui.icon = fix;
    _sfx(fix != null ? 'ok' : 'move');
  }

  void _guess(int dir) {
    if (frame < ui.gameWaitUntil || ui.gameRound >= 5) return;
    ui.petDir = rng.nextBool() ? 1 : -1;
    ui.lastWin = ui.petDir == dir;
    if (ui.lastWin!) ui.gameWins++;
    ui.gameRound++;
    ui.gameWaitUntil = frame + 12;
    _sfx(ui.lastWin! ? 'good' : 'bad');
  }

  void _finishGame() {
    final won = ui.gameWins >= 3;
    ui.mode = Mode.main;
    bridge.sfx(won ? 'win' : 'lose');
    _do('play', args: {'won': won}, onOk: won ? Emote.heart : null, refused: _refusal);
    _toast(won ? 'GANADO ${ui.gameWins}/5' : 'PERDIDO ${ui.gameWins}/5');
  }

  void _settingsAction() {
    switch (ui.sub) {
      case 0:
        _played = true;
        bridge.send('markHome').then((ok) {
          bridge.sfx(ok ? 'ok' : 'refuse');
          _toast(
            ok
                ? 'CASA GUARDADA'
                : view.placeKnown
                    ? 'NO HAY WIFI CONOCIDA'
                    : 'ACTIVA LA UBICACION',
            frames: 36,
          );
        });
      case 1:
        bridge.send('clearHomes').then((_) => _toast('CASAS OLVIDADAS'));
        _sfx('ok');
      case 2:
        _played = true;
        bridge.send('toggleSound').then((on) {
          if (on) bridge.sfx('ok');
        });
      case 3:
        if (view.dead || ui.confirmNewEgg) {
          bridge.send('newEgg');
          ui.confirmNewEgg = false;
          ui.mode = Mode.main;
        } else {
          ui.confirmNewEgg = true;
          _toast('PULSA A OTRA VEZ', frames: 36);
        }
        _sfx('ok');
      default:
        ui.mode = Mode.main;
    }
  }

  void _chooseFood() {
    ui.mode = Mode.main;
    ui.sub == 0
        ? _do('feedMeal', onOk: Emote.food, refused: _refusal)
        : _do('feedSnack', onOk: Emote.snack, refused: _refusal);
  }

  void _statusNext() {
    ui.statusPage++;
    if (ui.statusPage >= UiModel.statusPages) ui.mode = Mode.main;
  }

  void _openSettings() {
    ui.mode = Mode.settings;
    ui.sub = 0;
    ui.confirmNewEgg = false;
  }

  // ── input ───────────────────────────────────────────────────────────────

  /// Tap on the scene: the pet hops (egg wobbles, sleeper gets an extra Z). Visual only.
  void _poke() {
    if (frame - ui.hopStart < hopFrames) return; // already hopping
    ui.hopStart = frame;
    if (!view.isEgg && !view.asleep) _sfx('hop');
  }

  /// Touch: (x, y) in art pixels of the 240x240 grid.
  void _onTap(double x, double y) {
    switch (ui.mode) {
      case Mode.main:
        final i = iconAt(x, y);
        if (i != null) {
          ui.icon = i;
          _activate();
        } else if (view.dead) {
          bridge.send('newEgg');
        } else if (inScene(y)) {
          _poke();
        }
      case Mode.food:
        final r = rowAt(foodRowsY, x, y);
        if (r != null) {
          ui.sub = r;
          _chooseFood();
        } else if (!inPanel(x, y, foodPanelH)) {
          ui.mode = Mode.main;
        }
      case Mode.status:
        inPanel(x, y, statusPanelH) ? _statusNext() : ui.mode = Mode.main;
      case Mode.game:
        if (inScene(y)) {
          _guess(x < kGrid / 2 ? -1 : 1);
        } else {
          ui.mode = Mode.main; // tapping a bar quits
        }
      case Mode.settings:
        final r = rowAt(settingsRowsY, x, y);
        if (r != null) {
          ui.sub = r;
          _settingsAction();
        } else if (!inPanel(x, y, settingsPanelH)) {
          ui.mode = Mode.main;
        }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final r = run;
    if (r != null) return _onRunKey(r, event);
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    final a = _aKeys.contains(k), b = _bKeys.contains(k), select = _selectKeys.contains(k);
    final left = k == LogicalKeyboardKey.arrowLeft, right = k == LogicalKeyboardKey.arrowRight;
    final up = k == LogicalKeyboardKey.arrowUp, down = k == LogicalKeyboardKey.arrowDown;
    _withSound(() => _keyAction(a: a, b: b, select: select, left: left, right: right, up: up, down: down));
    return KeyEventResult.handled;
  }

  void _keyAction({
    required bool a,
    required bool b,
    required bool select,
    required bool left,
    required bool right,
    required bool up,
    required bool down,
  }) {
    switch (ui.mode) {
      case Mode.main:
        if (left) ui.icon = (ui.icon + 7) % 8;
        if (right) ui.icon = (ui.icon + 1) % 8;
        if (up || down) ui.icon = ui.icon < 4 ? ui.icon + 4 : ui.icon - 4;
        if (a) _activate();
        if (select) _openSettings();
      case Mode.food:
        if (up || down) ui.sub = 1 - ui.sub;
        if (a) _chooseFood();
        if (b) ui.mode = Mode.main;
      case Mode.status:
        if (a || right || down) _statusNext();
        if (left || up) ui.statusPage = math.max(0, ui.statusPage - 1);
        if (b) ui.mode = Mode.main;
      case Mode.game:
        if (left) _guess(-1);
        if (right) _guess(1);
        if (b) ui.mode = Mode.main; // quit without playing
      case Mode.settings:
        final n = UiModel.settingsRows.length;
        if (up) ui.sub = (ui.sub + n - 1) % n;
        if (down) ui.sub = (ui.sub + 1) % n;
        if (a) _settingsAction();
        if (b || select) ui.mode = Mode.main;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // B may arrive as Android "back"
      child: Focus(
        focusNode: focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: ColoredBox(
          color: P.ink,
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  // Touch: tap what you see; long-press = settings (Select).
                  // A run is buttons only: touch does nothing while it is on screen.
                  onTapUp: run != null
                      ? null
                      : (d) {
                          final k = kGrid / box.maxWidth;
                          _withSound(() => _onTap(d.localPosition.dx * k, d.localPosition.dy * k));
                        },
                  onLongPress: run != null ? null : () => _withSound(_openSettings),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: run != null
                        ? RunPainter(run!, view, juice, _runFrame, DateTime.now().hour)
                        : ScenePainter(view, ui, frame),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
