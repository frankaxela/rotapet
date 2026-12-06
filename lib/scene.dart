// Renders one frame: icon bars, the place background (home / café / park / street),
// the pet, props, emotes and overlays. Everything in 240x240 art pixels.

import 'dart:math' as math;
import 'dart:ui' as dartui;

import 'package:flutter/material.dart';

import 'bridge.dart';
import 'daytime.dart';
import 'pixel.dart';
import 'run/level.dart' show kClothesIds;
import 'sprites.dart';

enum Mode { main, food, status, game, settings }

enum Emote { food, snack, heart, clean, medicine, angry, sad }

/// UI-only state owned by the screen (the pet itself lives in Kotlin).
class UiModel {
  Mode mode = Mode.main;
  int icon = 0; // 0..7 (7 = attention bell: explains what the pet needs)
  int sub = 0; // cursor in food / settings
  int statusPage = 0;
  String? toast;
  int toastUntil = 0;
  Emote? emote;
  int emoteUntil = 0;
  bool confirmNewEgg = false;

  /// Frame when the last scene tap started (hop / egg wobble / extra Z).
  int hopStart = -1000;

  // "left or right" minigame
  int gameRound = 0;
  int gameWins = 0;
  int? petDir; // -1 left, 1 right
  bool? lastWin;
  int gameWaitUntil = 0;

  static const settingsRows = ['ESTA WIFI ES MI CASA', 'OLVIDAR CASAS', 'SONIDO', 'NUEVO HUEVO', 'CERRAR'];
  static const statusPages = 5;
}

const sceneTop = 26;
const sceneBottom = 206;

/// Top-left y of a scale-3 pet (48 px) standing on the floor.
const petGroundY = 142;

/// Horizon / floor line shared by all backgrounds.
const _floorY = 170;

// ── layout shared by drawing and touch hit-testing (art pixels) ───────────

/// Top-left of menu icon [i] (0..3 top bar, 4..7 bottom bar; 7 = attention).
(int, int) iconPos(int i) => (21 + (i % 4) * 58, i < 4 ? 3 : 210);

const foodRowsY = [88, 104];
const settingsRowsY = [82, 96, 110, 124, 138];
const _panelTop = 56, _panelX = 40, _panelW = 160;
const foodPanelH = 72, statusPanelH = 100, settingsPanelH = 110;

/// Menu icon (0..7, 7 = attention bell) under art pixel (x, y), or null.
int? iconAt(double x, double y) {
  for (var i = 0; i < 8; i++) {
    final (ix, iy) = iconPos(i);
    if (x >= ix - 4 && x < ix + 22 && y >= iy - 2 && y < iy + 20) return i;
  }
  return null;
}

/// Index of the cursor row (drawn at [rowsY]) under (x, y), or null.
int? rowAt(List<int> rowsY, double x, double y) {
  if (x < 46 || x >= 194) return null;
  for (var i = 0; i < rowsY.length; i++) {
    if (y >= rowsY[i] - 4 && y < rowsY[i] + 8) return i; // 12-px bands (rows are ≥14 apart)
  }
  return null;
}

bool inPanel(double x, double y, int h) =>
    x >= _panelX && x < _panelX + _panelW && y >= _panelTop && y < _panelTop + h;

bool inScene(double y) => y >= sceneTop && y < sceneBottom;

/// Length of the tap hop in 12 fps frames (~0.5 s).
const hopFrames = 6;

/// Vertical offset (art px, <= 0) of the tap hop [f] frames after it started.
int hopOffset(int f) => f <= 0 || f >= hopFrames ? 0 : -(64 * f * (hopFrames - f)) ~/ 36;

/// Sky colours (top, middle, horizon) per phase; shared with the run backdrop.
List<Color> skyBands(DayPhase ph) => switch (ph) {
      DayPhase.sunrise => const [P.dawn1, P.dawn2, P.dawn3],
      DayPhase.sunset => const [P.dusk1, P.dusk2, P.dusk3],
      DayPhase.night => const [P.navy, P.navy, P.navy],
      DayPhase.day => const [P.sky, P.cyan, P.paleCyan],
    };

class ScenePainter extends CustomPainter {
  ScenePainter(this.v, this.ui, this.frame);

  final PetView v;
  final UiModel ui;
  final int frame;

  static final Map<String, dartui.Picture> _bgCache = {};

  DayPhase get _phase => phaseAt(DateTime.now().hour);

  bool get _night => _phase == DayPhase.night;

  /// Three horizontal sky bands inside a window pane.
  void _paneSky(Px p, int x, int y, int w, int h, DayPhase ph) {
    final c = skyBands(ph);
    final b = h ~/ 3;
    p.rect(x, y, w, b, c[0]);
    p.rect(x, y + b, w, b, c[1]);
    p.rect(x, y + 2 * b, w, h - 2 * b, c[2]);
  }

  // ── paint ───────────────────────────────────────────────────────────────

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / kGrid;
    canvas.save();
    canvas.translate((size.width - s * kGrid) / 2, (size.height - s * kGrid) / 2);
    canvas.scale(s);
    canvas.clipRect(Rect.fromLTWH(0, 0, kGrid.toDouble(), kGrid.toDouble()));
    final p = Px(canvas);

    canvas.drawPicture(_background(v.place, _phase));
    _sceneLife(p);
    _poops(p);
    _pet(p);
    _placeLabel(p);
    if (!v.lightsOn) {
      p.rect(0, sceneTop, kGrid, sceneBottom - sceneTop, P.dim);
      if (v.asleep) _zzz(p, 133, 106);
    }
    _bars(p);

    switch (ui.mode) {
      case Mode.food:
        _foodMenu(p);
      case Mode.status:
        _status(p);
      case Mode.game:
        _game(p);
      case Mode.settings:
        _settings(p);
      case Mode.main:
        break;
    }
    if (ui.toast != null && frame < ui.toastUntil) _toast(p, ui.toast!);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ScenePainter old) => true;

  // ── backgrounds (cached per place + day/night) ──────────────────────────

  dartui.Picture _background(String place, DayPhase phase) =>
      _bgCache.putIfAbsent('$place-${phase.name}', () {
        final rec = dartui.PictureRecorder();
        final p = Px(Canvas(rec));
        switch (place) {
          case 'home':
            _home(p, phase);
          case 'cafe':
            _cafe(p, phase);
          default:
            phase == DayPhase.night ? _street(p) : _park(p, phase);
        }
        if (phase == DayPhase.sunrise || phase == DayPhase.sunset) {
          p.rect(0, sceneTop, kGrid, sceneBottom - sceneTop,
              phase == DayPhase.sunrise ? P.dawnTint : P.duskTint);
        }
        return rec.endRecording();
      });

  void _home(Px p, DayPhase phase) {
    p.rect(0, sceneTop, kGrid, _floorY - sceneTop, P.wall);
    for (var x = 0; x < kGrid; x += 16) {
      p.rect(x, sceneTop, 5, _floorY - sceneTop, P.wallStripe);
    }
    p.rect(0, _floorY, kGrid, 2, P.wood);
    p.rect(0, _floorY + 2, kGrid, sceneBottom - _floorY - 2, P.brown);
    for (var y = _floorY + 6; y < sceneBottom; y += 8) {
      p.rect(0, y, kGrid, 1, P.darkBrown);
    }
    for (var i = 0; i < 18; i++) {
      p.rect((i * 49) % kGrid, _floorY + 2 + (i % 4) * 8, 1, 8, P.darkBrown);
    }

    // window
    p.rect(20, 46, 64, 52, P.white);
    switch (phase) {
      case DayPhase.night:
        p.rect(24, 50, 56, 44, P.navy);
        p.circle(64, 66, 7, P.moon); // stars twinkle in _sceneLife
      case DayPhase.day:
        p.rect(24, 50, 56, 44, P.sky);
        p.circle(63, 65, 8, P.yellow);
        p.rect(27, 80, 21, 5, P.white);
        p.rect(31, 76, 12, 4, P.white);
      case DayPhase.sunrise:
        _paneSky(p, 24, 50, 56, 44, phase);
        p.circle(36, 86, 7, P.yellow); // low sun on the left
        p.rect(24, 88, 56, 6, P.dawn3);
      case DayPhase.sunset:
        _paneSky(p, 24, 50, 56, 44, phase);
        p.circle(68, 86, 7, P.yellow); // low sun on the right
        p.rect(24, 88, 56, 6, P.dusk3);
    }
    p.rect(50, 50, 3, 44, P.white);
    p.rect(24, 72, 56, 3, P.white);
    p.rect(14, 98, 76, 4, P.wood);

    // picture frame
    p.rect(116, 46, 36, 28, P.darkBrown);
    p.rect(119, 49, 30, 22, P.paleCyan);
    p.rect(119, 63, 30, 8, P.green);
    p.circle(141, 56, 3, P.yellow);

    // bed: tall headboard on the right, low footboard on the left
    p.rect(218, 128, 8, _floorY - 128, P.darkBrown); // headboard
    p.rect(216, 125, 12, 4, P.wood); // cap
    p.rect(160, 146, 6, _floorY - 146, P.darkBrown); // footboard
    p.rect(160, 143, 6, 3, P.wood);
    p.rect(166, 158, 52, 5, P.wood); // side rail
    p.rect(166, 148, 52, 10, P.white); // mattress, down to the rail
    p.rect(202, 142, 14, 6, P.paleCyan); // pillow
    p.rect(166, 146, 36, 14, P.blue); // blanket, draping over the side
    p.rect(166, 146, 36, 1, P.sky);

    // plant
    p.rect(27, 154, 16, 16, P.orange);
    p.rect(27, 154, 16, 3, P.red);
    p.circle(35, 141, 8, P.green);
    p.circle(28, 135, 5, P.lime);
    p.circle(41, 134, 5, P.green);

    // rug
    p.ellipse(120, 189, 56, 8, P.pink);
    p.ellipse(120, 189, 45, 5, P.magenta);
  }

  void _cafe(Px p, DayPhase phase) {
    final night = phase == DayPhase.night;
    final dusk = phase == DayPhase.sunset;
    p.rect(0, sceneTop, kGrid, _floorY - sceneTop, P.brick);
    for (var row = 0; row < 18; row++) {
      final y = sceneTop + row * 8;
      p.rect(0, y, kGrid, 1, P.mortar);
      for (var x = row.isOdd ? 8 : 0; x < kGrid; x += 16) {
        p.rect(x, y, 1, 8, P.mortar);
      }
    }

    // big window onto the street
    p.rect(11, 45, 98, 64, P.darkBrown);
    if (phase == DayPhase.day) {
      p.rect(15, 49, 90, 56, P.paleCyan);
    } else {
      _paneSky(p, 15, 49, 90, 56, phase);
      if (!night) p.circle(dusk ? 88 : 26, 70, 6, P.yellow); // low sun
    }
    for (final (x, w, h) in const [(15, 19, 29), (36, 13, 40), (52, 21, 24), (76, 16, 35), (93, 12, 19)]) {
      p.rect(x, 105 - h, w, h, night ? P.slate : (phase == DayPhase.day ? P.silver : P.gray));
      for (var wy = 105 - h + 4; wy < 101; wy += 7) {
        for (var wx = x + 3; wx < x + w - 3; wx += 5) {
          p.rect(wx, wy, 2, 3, night || dusk ? P.yellow : P.white);
        }
      }
    }
    p.rect(59, 49, 3, 56, P.darkBrown);

    // neon sign
    p.textCentered('CAFE', 56, [P.pink], scale: 4, shadow: P.magenta, center: 173);

    // hanging lamps
    for (final x in const [139, 208]) {
      p.rect(x, sceneTop, 1, 19, P.ink);
      p.rect(x - 6, 48, 13, 5, P.yellow);
      p.rect(x - 4, 53, 9, 1, P.paleYellow);
    }

    // counter
    p.rect(0, _floorY, kGrid, 5, P.wood);
    p.rect(0, _floorY + 5, kGrid, sceneBottom - _floorY - 5, P.darkBrown);
    for (var x = 13; x < kGrid; x += 27) {
      p.rect(x, _floorY + 11, 1, sceneBottom - _floorY - 11, P.brown);
    }

    // coffee machine + cup
    p.rect(16, 143, 29, 27, P.silver);
    p.rect(19, 146, 24, 8, P.gray);
    p.rect(28, 154, 5, 4, P.ink);
    p.rect(27, 162, 9, 8, P.white);
    p.rect(27, 162, 9, 1, P.brown);

    // cake under a glass dome
    p.ellipse(203, 152, 17, 13, P.paleCyan);
    p.rect(192, 159, 21, 11, P.pink);
    p.rect(192, 159, 21, 3, P.white);
    p.px(203, 158, P.red);
  }

  void _park(Px p, DayPhase phase) {
    final sky = skyBands(phase);
    p.rect(0, sceneTop, kGrid, 40, sky[0]);
    p.rect(0, 66, kGrid, 40, sky[1]);
    p.rect(0, 106, kGrid, 32, sky[2]);
    switch (phase) {
      case DayPhase.sunrise:
        p.circle(60, 124, 12, P.yellow); // rising behind the hills
      case DayPhase.sunset:
        p.circle(185, 124, 12, P.yellow); // sinking behind the hills
      default:
        p.circle(200, 53, 12, P.yellow);
    }
    for (final (x, y) in const [(40, 48), (128, 64)]) {
      final c = phase == DayPhase.day ? P.white : (phase == DayPhase.sunrise ? P.dawn3 : P.dusk2);
      p.circle(x, y, 7, c);
      p.circle(x + 11, y - 3, 8, c);
      p.circle(x + 21, y, 7, c);
    }
    // hills
    p.ellipse(53, 138, 80, 18, P.teal);
    p.ellipse(200, 138, 67, 16, P.teal);
    // grass + path
    p.rect(0, 138, kGrid, sceneBottom - 138, P.green);
    p.rect(0, 138, kGrid, 1, P.lime);
    for (var y = 138; y < sceneBottom; y++) {
      final half = 11 + (y - 138) ~/ 2;
      p.rect(120 - half, y, half * 2, 1, P.sand);
    }
    // trees
    for (final tx in const [29, 213]) {
      p.rect(tx - 3, 112, 7, 29, P.brown);
      p.circle(tx, 101, 17, P.green);
      p.circle(tx - 7, 96, 9, P.lime);
    }
    // bench
    p.rect(157, 146, 40, 4, P.brown);
    p.rect(157, 155, 40, 4, P.wood);
    p.rect(160, 159, 3, 8, P.darkBrown);
    p.rect(192, 159, 3, 8, P.darkBrown);
    // flowers
    for (final (x, y, c) in const [(13, 160, P.pink), (45, 176, P.yellow), (200, 171, P.magenta), (224, 187, P.orange)]) {
      p.px(x, y, P.yellow);
      p.px(x - 1, y, c);
      p.px(x + 1, y, c);
      p.px(x, y - 1, c);
      p.px(x, y + 1, c);
    }
  }

  void _street(Px p) {
    p.rect(0, sceneTop, kGrid, 40, P.ink);
    p.rect(0, 66, kGrid, 40, P.navy);
    p.rect(0, 106, kGrid, 32, P.purple);
    p.circle(197, 51, 11, P.moon);
    p.circle(201, 47, 3, P.silver);
    // buildings with lit windows
    var x = 0;
    var i = 0;
    while (x < kGrid) {
      final w = 24 + (i * 9) % 18;
      final h = 36 + (i * 17) % 46;
      p.rect(x, 138 - h, w - 1, h, i.isEven ? P.slate : P.gray);
      for (var wy = 138 - h + 5; wy < 133; wy += 8) {
        for (var wx = x + 4; wx < x + w - 5; wx += 7) {
          if ((wx * 7 + wy * 3 + i) % 5 < 2) p.rect(wx, wy, 3, 4, P.yellow);
        }
      }
      x += w;
      i++;
    }
    // pavement + road
    p.rect(0, 138, kGrid, _floorY - 138, P.gray);
    p.rect(0, _floorY, kGrid, 2, P.silver);
    p.rect(0, _floorY + 2, kGrid, sceneBottom - _floorY - 2, P.slate);
    for (var dx = 5; dx < kGrid; dx += 32) {
      p.rect(dx, 190, 13, 3, P.yellow);
    }
    // street lamps with a dithered glow
    for (final lx in const [40, 200]) {
      p.rect(lx, 93, 3, 45, P.silver);
      p.rect(lx - 5, 90, 13, 4, P.silver);
      p.rect(lx - 4, 94, 11, 3, P.paleYellow);
      for (var gy = 97; gy < 157; gy++) {
        final half = (gy - 97) ~/ 3 + 4;
        for (var gx = lx + 1 - half; gx <= lx + 1 + half; gx++) {
          if ((gx + gy) % 4 == 0) p.px(gx, gy, P.paleYellow);
        }
      }
    }
  }

  /// Small animated touches on top of the cached background.
  void _sceneLife(Px p) {
    // window stars (home / cafe): gentle twinkle at night, a few at dusk
    if (v.place == 'home' || v.place == 'cafe') {
      final ph = _phase;
      if (ph == DayPhase.night || ph == DayPhase.sunset) {
        final stars = v.place == 'home'
            ? const [(30, 58), (40, 80), (53, 56), (72, 88), (36, 54), (76, 60)]
            : const [(20, 53), (33, 60), (47, 54), (68, 52), (82, 58), (98, 53)];
        final n = ph == DayPhase.night ? stars.length : 3;
        for (var i = 0; i < n; i++) {
          final (x, y) = stars[i];
          if ((frame ~/ 4 + i * 3) % 7 != 0) p.px(x, y, P.white);
        }
      }
    }
    if (v.place == 'outside' && _night) {
      for (var i = 0; i < 24; i++) {
        final sx = (i * 61) % kGrid;
        final sy = sceneTop + 3 + (i * 29) % 53;
        if ((frame ~/ 3 + i) % 9 != 0) p.px(sx, sy, P.white);
      }
    } else if (v.place == 'outside') {
      // a butterfly
      final bx = 53 + ((frame * 1.07) % 133).floor();
      final by = 128 + (8 * math.sin(frame / 6)).round();
      final c = (frame ~/ 2).isEven ? P.pink : P.magenta;
      p.px(bx, by, P.ink);
      p.px(bx - 1, by - 1, c);
      p.px(bx + 1, by - 1, c);
    } else if (v.place == 'cafe') {
      // steam from the cup
      for (var k = 0; k < 2; k++) {
        final ph = (frame + k * 6) % 18;
        p.px(29 + k * 4 + (ph ~/ 4) % 2, 160 - ph, P.white);
      }
    }
  }

  // ── the pet ─────────────────────────────────────────────────────────────

  /// Minigame: a round's answer is on screen (the pet has turned).
  bool get _showingTurn => ui.mode == Mode.game && ui.petDir != null && frame < ui.gameWaitUntil;

  /// Spotify is playing and the pet is free to move.
  bool get _dancing =>
      v.musicPlaying && !v.isEgg && !v.asleep && !v.dead && ui.mode != Mode.game;

  static const _petHome = 96; // centred (pet is 48 wide)
  static const _walkMin = 40, _walkRange = 112;

  int get _petX {
    // Front-facing sprites barely change when mirrored, so the turn is a hop sideways.
    if (_showingTurn) return _petHome + ui.petDir! * 21;
    if (_dancing) return _petHome + const [0, 7, 0, -7][(frame ~/ 3) % 4]; // side step

    if (v.isEgg || v.asleep || v.dead || ui.mode == Mode.game) return _petHome;
    final pos = (frame ~/ 2) % (_walkRange * 2);
    return _walkMin + (pos < _walkRange ? pos : _walkRange * 2 - pos);
  }

  void _pet(Px p) {
    if (v.dead) {
      _tomb(p);
      return;
    }
    final art = kCharacters[v.species] ?? kCharacters['egg']!;
    final x = _petX;
    final flip = ui.mode == Mode.game
        ? (ui.petDir ?? 1) < 0
        : _dancing
            ? (frame ~/ 6).isOdd
            : !v.isEgg && !v.asleep && (frame ~/ 2) % (_walkRange * 2) >= _walkRange;
    final bob = v.isEgg
        ? ((frame ~/ 4) % 4 == 0 ? 1 : 0)
        : _dancing
            ? ((frame ~/ 3).isOdd ? -4 : 0) // hop on every other beat
            : (!v.asleep && (frame ~/ 3).isEven ? 1 : 0);
    final blink = frame % 60 < 2;
    final since = frame - ui.hopStart;
    final hop = v.isEgg || v.asleep ? 0 : hopOffset(since);
    // The egg wobbles sideways instead of hopping.
    final wobble = v.isEgg && since >= 0 && since < hopFrames ? const [-2, 2, -2, 2, -1, 1][since] : 0;

    p.ellipse(x + 24, petGroundY + 49, 20, 3, P.shadow);
    p.sprite(art.rows, x + (v.isEgg ? bob + wobble : 0), petGroundY + (v.isEgg ? 0 : bob) + hop,
        art.palette(eyesClosed: v.asleep || blink),
        scale: 3, flipX: flip);

    if (v.asleep && v.lightsOn) _zzz(p, x + 44, petGroundY);
    if (v.asleep && since >= 0 && since < 12) p.text('Z', x + 40, petGroundY - 2 - since * 2, [P.white], scale: 2);
    // dust puff where the pet lands
    if (since >= hopFrames && since < hopFrames + 3 && !v.isEgg && !v.asleep) {
      final d = since - hopFrames;
      for (final s in const [-1, 1]) {
        p.rect(x + 24 + s * (12 + d * 3) - 1, petGroundY + 47 - d, 3, 3, P.white);
      }
    }
    if (_dancing) _notes(p, x);
    if (v.sick && (frame ~/ 6).isEven) {
      p.sprite(kSkull, x + 46, petGroundY - 6, {'x': P.white}, scale: 2);
    }
    if ((v.calling || v.attention) && !v.asleep) {
      p.rect(x + 40, petGroundY - 14, 9, 11, P.white);
      p.text('!', x + 44, petGroundY - 11, [P.red]);
    }
    if (ui.emote != null && frame < ui.emoteUntil) _emote(p, ui.emote!, x + 18, petGroundY - 18);
  }

  void _emote(Px p, Emote e, int x, int y) {
    final rise = (ui.emoteUntil - frame) ~/ 3;
    final ey = y + rise - 4;
    switch (e) {
      case Emote.food:
        p.sprite(kIcons[0], x, ey, {'x': P.orange}, scale: 1);
      case Emote.snack:
        p.circle(x + 4, ey + 4, 4, P.pink);
        p.circle(x + 4, ey + 4, 1, P.white);
      case Emote.heart:
        p.sprite(kHeart, x, ey, {'x': P.pink}, scale: 2);
      case Emote.clean:
        for (final (dx, dy) in const [(0, 0), (8, 3), (3, 8)]) {
          p.px(x + dx, ey + dy, P.cyan);
          p.px(x + dx - 1, ey + dy, P.white);
          p.px(x + dx + 1, ey + dy, P.white);
        }
      case Emote.medicine:
        p.sprite(kIcons[3], x, ey, {'x': P.red});
      case Emote.angry:
        p.text('!', x + 4, ey, [P.red], scale: 2);
      case Emote.sad:
        p.text('?', x + 2, ey, [P.sky], scale: 2);
    }
  }

  /// Music notes floating up around a dancing pet.
  void _notes(Px p, int x) {
    const cols = [P.pink, P.cyan, P.yellow];
    for (var k = 0; k < 3; k++) {
      final ph = (frame + k * 8) % 24;
      final nx = x + 4 + k * 18 + (ph ~/ 6) % 2;
      final ny = petGroundY + 8 - ph;
      p.text('♪', nx, ny, [cols[k]], scale: 2, shadow: P.ink);
    }
  }

  void _zzz(Px p, int x, int y) {
    const cols = [P.cyan, P.pink, P.yellow];
    for (var k = 0; k < 3; k++) {
      final ph = (frame ~/ 3 + k * 6) % 18;
      final zy = y - ph * 2;
      if (zy > sceneTop) p.text('Z', x + k * 5 + ph ~/ 6, zy, [cols[k]], scale: k == 1 ? 2 : 1);
    }
  }

  void _poops(Px p) {
    for (var i = 0; i < v.poops; i++) {
      final x = 190 + (i % 2) * 26;
      final y = 172 - (i ~/ 2) * 20;
      p.sprite(kPoop, x, y, {'o': P.ink, 'x': P.brown, 'h': P.wood}, scale: 2);
      // stink: a little lime wisp wiggling above the tip
      final wiggle = (frame ~/ 4 + i).isEven ? 0 : 1;
      p.px(x + 8 + wiggle, y - 3, P.lime);
      p.px(x + 9 - wiggle, y - 5, P.lime);
    }
  }

  void _tomb(Px p) {
    p.circle(120, 150, 24, P.gray);
    p.rect(96, 150, 49, 38, P.gray);
    p.rect(90, 186, 61, 5, P.slate);
    p.textCentered('RIP', 144, [P.white], scale: 3);
    p.textCentered('${v.ageDays} DIAS', 166, [P.silver]);
    if ((frame ~/ 8).isEven) p.textCentered('PULSA A: NUEVO HUEVO', 40, [P.yellow]);
  }

  void _placeLabel(Px p) {
    final name = (kCharacters[v.species] ?? kCharacters['egg']!).name;
    final where = switch (v.place) {
      'home' => 'CASA',
      'cafe' => 'CAFETERIA',
      _ => _night ? 'CALLE' : 'PARQUE',
    };
    final music = v.musicPlaying;
    if (music) _nowPlaying(p);
    // With the ticker up there is no room for the big label (the home window
    // starts at y46): drop to scale 1 in the 7 px gap under the ticker band.
    if (!v.dead) {
      p.text('$name - $where', 6, sceneTop + (music ? 14 : 5), [P.white],
          scale: music ? 1 : 2, shadow: music ? null : P.ink); // a 1 px shadow smears scale-1 text
    }
  }

  /// "♪ TITLE - ARTIST" ticker along the top of the scene; scrolls when too long.
  void _nowPlaying(Px p) {
    final artist = pixelSafe(v.musicArtist ?? '');
    final song = pixelSafe(v.musicTitle ?? '');
    final line = artist.isEmpty ? song : '$song - $artist';
    const top = sceneTop + 1, h = 12, maxW = kGrid - 18;
    p.rect(0, top, kGrid, h, P.tickerBand);
    p.text('♪', 4, top + 3, [P.pink]);
    final w = p.advance(line, 1);
    p.c.save();
    p.c.clipRect(Rect.fromLTWH(14, top.toDouble(), maxW.toDouble(), h.toDouble()));
    if (w <= maxW) {
      p.text(line, 14, top + 3, [P.yellow]);
    } else {
      const gap = 32;
      final off = (frame ~/ 2) % (w + gap); // 6 art px/s at 12 fps
      p.text(line, 14 - off, top + 3, [P.yellow]);
      p.text(line, 14 - off + w + gap, top + 3, [P.yellow]);
    }
    p.c.restore();
  }

  // ── icon bars ───────────────────────────────────────────────────────────

  void _bars(Px p) {
    p.rect(0, 0, kGrid, sceneTop, P.ink);
    p.rect(0, sceneBottom, kGrid, kGrid - sceneBottom, P.ink);
    for (var x = 0; x < kGrid; x++) {
      final c = kRainbow[(x ~/ 8 + frame ~/ 2) % kRainbow.length];
      p.px(x, sceneTop - 1, c);
      p.px(x, sceneBottom, c);
    }
    for (var i = 0; i < kIcons.length; i++) {
      final (x, y) = iconPos(i);
      final selected = i == ui.icon;
      if (selected) p.rect(x - 4, y - 2, 26, 22, P.slate);
      final Color color;
      if (i == 7) {
        color = v.attention && (frame ~/ 4).isEven ? P.yellow : P.gray;
      } else {
        color = selected ? kIconColors[i] : P.silver;
      }
      p.sprite(kIcons[i], x, y, {'x': color}, scale: 2);
    }
    p.textCentered(kIconLabels[ui.icon], 231, [P.gray]);
  }

  // ── overlays ────────────────────────────────────────────────────────────

  void _panel(Px p, String title, {int top = _panelTop, int h = statusPanelH}) {
    p.rect(0, sceneTop, kGrid, sceneBottom - sceneTop, P.shade60);
    p.rect(_panelX, top, _panelW, h, P.ink);
    p.rainbowBorder(_panelX, top, _panelW, h, frame);
    p.textCentered(title, top + 6, [P.yellow, P.orange, P.pink], scale: 2, shadow: P.purple);
  }

  void _cursorRow(Px p, String label, int y, bool selected, Color color) {
    if (selected) {
      p.rect(46, y - 3, 148, 11, P.slate);
      if ((frame ~/ 4).isEven) p.text('>', 50, y, [P.white]);
    }
    p.text(label, 58, y, [color]);
  }

  void _foodMenu(Px p) {
    _panel(p, 'COMIDA', h: foodPanelH);
    _cursorRow(p, 'COMIDA  +1 HAMBRE', foodRowsY[0], ui.sub == 0, P.orange);
    _cursorRow(p, 'CHUCHE  +1 FELIZ', foodRowsY[1], ui.sub == 1, P.pink);
    p.textCentered('A ELEGIR   B VOLVER', 118, [P.gray]);
  }

  void _hearts(Px p, int filled, int y) {
    for (var i = 0; i < 4; i++) {
      p.sprite(kHeart, 71 + i * 26, y, {'x': i < filled ? P.pink : P.slate}, scale: 3);
    }
  }

  void _status(Px p) {
    _panel(p, 'ESTADO');
    final page = ui.statusPage;
    final name = (kCharacters[v.species] ?? kCharacters['egg']!).name;
    switch (page) {
      case 0:
        p.textCentered(name, 78, [P.white], scale: 2);
        p.textCentered('EDAD ${v.ageDays} DIAS', 104, [P.cyan]);
        p.textCentered('PESO ${v.weight} G', 116, [P.lime]);
      case 1:
        p.textCentered('HAMBRE', 78, [P.orange], scale: 2);
        _hearts(p, v.hunger, 102);
      case 2:
        p.textCentered('FELICIDAD', 78, [P.pink], scale: 2);
        _hearts(p, v.happy, 102);
      case 3:
        p.textCentered('DISCIPLINA', 78, [P.sky], scale: 2);
        p.rect(60, 100, 120, 10, P.slate);
        p.rect(62, 102, v.discipline * 29, 6, P.sky);
        p.textCentered('${v.discipline * 25} %', 118, [P.white]);
      default:
        final where = switch (v.place) {
          'home' => 'CASA',
          'cafe' => 'CAFETERIA',
          _ => 'FUERA',
        };
        p.textCentered('LUGAR: $where', 78, [P.yellow], scale: 1);
        p.textCentered(v.onWifi ? 'CON WIFI' : 'SIN WIFI', 90, [P.silver]);
        p.textCentered('CASAS GUARDADAS: ${v.homeCount}', 102, [P.silver]);
        p.textCentered('ROPA: ${v.clothes.length}/${kClothesIds.length}', 114, [P.pink]);
        if (!v.placeKnown) p.textCentered('ACTIVA LA UBICACION', 126, [P.red]);
    }
    p.textCentered('${page + 1}/${UiModel.statusPages}   A SIGUIENTE  B SALIR', 142, [P.gray]);
  }

  void _game(Px p) {
    p.rect(0, sceneTop + 13, kGrid, 35, P.shade67);
    p.textCentered('IZQUIERDA O DERECHA?', sceneTop + 19, [P.yellow], scale: 1);
    for (var r = 0; r < 5; r++) {
      final Color c;
      if (r < ui.gameRound) {
        c = r < ui.gameWins ? P.lime : P.red; // wins first, then misses (simple tally)
      } else {
        c = P.slate;
      }
      p.rect(82 + r * 16, sceneTop + 31, 11, 8, c);
    }
    if (_showingTurn) {
      p.textCentered(ui.lastWin! ? 'BIEN!' : 'FALLO', 112, [ui.lastWin! ? P.lime : P.red],
          scale: 2, shadow: P.ink);
      // Arrow on the side the pet looked.
      final left = ui.petDir! < 0;
      p.text(left ? '<' : '>', left ? _petX - 6 : _petX + 56, petGroundY + 18, [P.yellow],
          scale: 3, shadow: P.ink);
    } else {
      p.text('<', 40, 150, [P.white], scale: 3);
      p.text('>', 190, 150, [P.white], scale: 3);
    }
  }

  void _settings(Px p) {
    _panel(p, 'AJUSTES', h: settingsPanelH);
    for (var i = 0; i < UiModel.settingsRows.length; i++) {
      final label = i == 2 ? 'SONIDO: ${v.soundOn ? "SI" : "NO"}' : UiModel.settingsRows[i];
      _cursorRow(p, label, settingsRowsY[i], ui.sub == i,
          switch (i) { 2 => P.yellow, 3 => P.pink, 4 => P.silver, _ => P.cyan });
    }
    p.textCentered('CASAS: ${v.homeCount}  ${v.onWifi ? "CON" : "SIN"} WIFI', 152, [P.gray]);
  }

  void _toast(Px p, String text) {
    final w = p.advance(text, 1) + 8;
    final x = (kGrid - w) ~/ 2;
    p.rect(x, 176, w, 13, P.ink);
    p.rainbowBorder(x, 176, w, 13, frame);
    p.textCentered(text, 180, [P.white]);
  }
}
