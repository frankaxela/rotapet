// Renders one frame: icon bars, the place background (home / café / park / street),
// the pet, props, emotes and overlays. Everything in 180x180 art pixels.

import 'dart:math' as math;
import 'dart:ui' as dartui;

import 'package:flutter/material.dart';

import 'bridge.dart';
import 'pixel.dart';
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

  // "left or right" minigame
  int gameRound = 0;
  int gameWins = 0;
  int? petDir; // -1 left, 1 right
  bool? lastWin;
  int gameWaitUntil = 0;

  static const settingsRows = ['ESTA WIFI ES MI CASA', 'OLVIDAR CASAS', 'SONIDO', 'NUEVO HUEVO', 'CERRAR'];
  static const statusPages = 5;
}

const _sceneTop = 22;
const _sceneBottom = 150;
const _petY = 94;

// ── layout shared by drawing and touch hit-testing (art pixels) ───────────

/// Top-left of menu icon [i] (0..3 top bar, 4..7 bottom bar; 7 = attention).
(int, int) iconPos(int i) => (14 + (i % 4) * 42, i < 4 ? 2 : 155);

const foodRowsY = [70, 86];
const settingsRowsY = [64, 76, 88, 100, 112];
const _panelTop = 40;
const foodPanelH = 70, statusPanelH = 92, settingsPanelH = 96;

/// Menu icon (0..7, 7 = attention bell) under art pixel (x, y), or null.
int? iconAt(double x, double y) {
  for (var i = 0; i < 8; i++) {
    final (ix, iy) = iconPos(i);
    if (x >= ix - 3 && x < ix + 21 && y >= iy - 1 && y < iy + 19) return i;
  }
  return null;
}

/// Index of the cursor row (drawn at [rowsY]) under (x, y), or null.
int? rowAt(List<int> rowsY, double x, double y) {
  if (x < 26 || x >= 154) return null;
  for (var i = 0; i < rowsY.length; i++) {
    if (y >= rowsY[i] - 4 && y < rowsY[i] + 8) return i; // 12-px bands (rows are ≥12 apart)
  }
  return null;
}

bool inPanel(double x, double y, int h) => x >= 20 && x < 160 && y >= _panelTop && y < _panelTop + h;

bool inScene(double y) => y >= _sceneTop && y < _sceneBottom;

class ScenePainter extends CustomPainter {
  ScenePainter(this.v, this.ui, this.frame);

  final PetView v;
  final UiModel ui;
  final int frame;

  static final Map<String, dartui.Picture> _bgCache = {};

  bool get _night {
    final h = DateTime.now().hour;
    return h >= 20 || h < 7;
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

    canvas.drawPicture(_background(v.place, _night));
    _sceneLife(p);
    _poops(p);
    _pet(p);
    _placeLabel(p);
    if (!v.lightsOn) {
      p.rect(0, _sceneTop, kGrid, _sceneBottom - _sceneTop, const Color(0xDD0A0A1A));
      if (v.asleep) _zzz(p, 100, 80);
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

  dartui.Picture _background(String place, bool night) =>
      _bgCache.putIfAbsent('$place-$night', () {
        final rec = dartui.PictureRecorder();
        final p = Px(Canvas(rec));
        switch (place) {
          case 'home':
            _home(p, night);
          case 'cafe':
            _cafe(p, night);
          default:
            night ? _street(p) : _park(p);
        }
        return rec.endRecording();
      });

  void _home(Px p, bool night) {
    p.rect(0, _sceneTop, kGrid, 98, P.wall);
    for (var x = 0; x < kGrid; x += 12) {
      p.rect(x, _sceneTop, 4, 98, P.wallStripe);
    }
    p.rect(0, 118, kGrid, 2, P.wood);
    p.rect(0, 120, kGrid, 30, P.brown);
    for (var y = 124; y < _sceneBottom; y += 6) {
      p.rect(0, y, kGrid, 1, P.darkBrown);
    }
    for (var i = 0; i < 14; i++) {
      p.rect((i * 37) % kGrid, 120 + (i % 5) * 6, 1, 6, P.darkBrown);
    }

    // window
    p.rect(14, 36, 48, 40, P.white);
    p.rect(17, 39, 42, 34, night ? P.navy : P.sky);
    if (night) {
      p.circle(48, 50, 5, P.moon);
      for (final (x, y) in const [(22, 44), (30, 60), (40, 42), (54, 66)]) {
        p.px(x, y, P.white);
      }
    } else {
      p.circle(47, 49, 6, P.yellow);
      p.rect(20, 60, 16, 4, P.white);
      p.rect(23, 57, 9, 3, P.white);
    }
    p.rect(37, 39, 2, 34, P.white);
    p.rect(17, 55, 42, 2, P.white);
    p.rect(10, 76, 56, 3, P.wood);

    // picture frame
    p.rect(84, 36, 24, 18, P.darkBrown);
    p.rect(86, 38, 20, 14, P.paleCyan);
    p.rect(86, 46, 20, 6, P.green);
    p.circle(100, 42, 2, P.yellow);

    // bed with blanket and pillow
    p.rect(164, 88, 8, 32, P.darkBrown);
    p.rect(124, 104, 46, 8, P.white);
    p.rect(124, 108, 34, 8, P.blue);
    p.rect(124, 108, 34, 1, P.sky);
    p.rect(148, 100, 14, 6, P.paleCyan);
    p.rect(126, 116, 3, 4, P.darkBrown);
    p.rect(160, 116, 3, 4, P.darkBrown);

    // plant
    p.rect(20, 108, 12, 12, P.orange);
    p.rect(20, 108, 12, 2, P.red);
    p.circle(26, 100, 6, P.green);
    p.circle(21, 96, 4, P.lime);
    p.circle(31, 95, 4, P.green);

    // rug
    p.ellipse(90, 141, 42, 6, P.pink);
    p.ellipse(90, 141, 34, 4, P.magenta);
  }

  void _cafe(Px p, bool night) {
    p.rect(0, _sceneTop, kGrid, 94, P.brick);
    for (var row = 0; row < 12; row++) {
      final y = _sceneTop + row * 8;
      p.rect(0, y, kGrid, 1, P.mortar);
      for (var x = row.isOdd ? 8 : 0; x < kGrid; x += 16) {
        p.rect(x, y, 1, 8, P.mortar);
      }
    }

    // big window onto the street
    p.rect(8, 34, 74, 48, P.darkBrown);
    p.rect(11, 37, 68, 42, night ? P.navy : P.paleCyan);
    for (final (x, w, h) in const [(11, 14, 22), (27, 10, 30), (39, 16, 18), (57, 12, 26), (70, 9, 14)]) {
      p.rect(x, 79 - h, w, h, night ? P.slate : P.silver);
      for (var wy = 79 - h + 3; wy < 76; wy += 5) {
        for (var wx = x + 2; wx < x + w - 2; wx += 4) {
          p.rect(wx, wy, 2, 2, night ? P.yellow : P.white);
        }
      }
    }
    p.rect(44, 37, 2, 42, P.darkBrown);

    // neon sign
    p.textCentered('CAFE', 44, [P.pink], scale: 3, shadow: P.magenta, center: 130);

    // hanging lamps
    for (final x in const [104, 156]) {
      p.rect(x, _sceneTop, 1, 14, P.ink);
      p.rect(x - 5, 36, 11, 4, P.yellow);
      p.rect(x - 3, 40, 7, 1, P.paleYellow);
    }

    // counter
    p.rect(0, 112, kGrid, 4, P.wood);
    p.rect(0, 116, kGrid, 34, P.darkBrown);
    for (var x = 10; x < kGrid; x += 20) {
      p.rect(x, 120, 1, 30, P.brown);
    }

    // coffee machine + cup
    p.rect(12, 92, 22, 20, P.silver);
    p.rect(14, 94, 18, 6, P.gray);
    p.rect(21, 100, 4, 3, P.ink);
    p.rect(20, 106, 7, 6, P.white);
    p.rect(20, 106, 7, 1, P.brown);

    // cake under a glass dome
    p.ellipse(152, 102, 13, 10, P.paleCyan);
    p.rect(144, 104, 16, 8, P.pink);
    p.rect(144, 104, 16, 2, P.white);
    p.px(152, 103, P.red);
  }

  void _park(Px p) {
    p.rect(0, _sceneTop, kGrid, 30, P.sky);
    p.rect(0, 52, kGrid, 30, P.cyan);
    p.rect(0, 82, kGrid, 22, P.paleCyan);
    p.circle(150, 40, 9, P.yellow);
    for (final (x, y) in const [(30, 36), (96, 48)]) {
      p.circle(x, y, 5, P.white);
      p.circle(x + 8, y - 2, 6, P.white);
      p.circle(x + 16, y, 5, P.white);
    }
    // hills
    p.ellipse(40, 104, 60, 14, P.teal);
    p.ellipse(150, 104, 50, 12, P.teal);
    // grass + path
    p.rect(0, 104, kGrid, 46, P.green);
    p.rect(0, 104, kGrid, 1, P.lime);
    for (var y = 104; y < _sceneBottom; y++) {
      final half = 8 + (y - 104) ~/ 2;
      p.rect(90 - half, y, half * 2, 1, P.sand);
    }
    // trees
    for (final tx in const [22, 160]) {
      p.rect(tx - 2, 84, 5, 22, P.brown);
      p.circle(tx, 76, 13, P.green);
      p.circle(tx - 5, 72, 7, P.lime);
    }
    // bench
    p.rect(118, 104, 30, 3, P.brown);
    p.rect(118, 111, 30, 3, P.wood);
    p.rect(120, 114, 2, 6, P.darkBrown);
    p.rect(144, 114, 2, 6, P.darkBrown);
    // flowers
    for (final (x, y, c) in const [(10, 120, P.pink), (34, 132, P.yellow), (150, 128, P.magenta), (168, 140, P.orange)]) {
      p.px(x, y, P.yellow);
      p.px(x - 1, y, c);
      p.px(x + 1, y, c);
      p.px(x, y - 1, c);
      p.px(x, y + 1, c);
    }
  }

  void _street(Px p) {
    p.rect(0, _sceneTop, kGrid, 30, P.ink);
    p.rect(0, 52, kGrid, 30, P.navy);
    p.rect(0, 82, kGrid, 22, P.purple);
    p.circle(148, 38, 8, P.moon);
    p.circle(151, 35, 2, P.silver);
    // buildings with lit windows
    var x = 0;
    var i = 0;
    while (x < kGrid) {
      final w = 18 + (i * 7) % 14;
      final h = 26 + (i * 13) % 34;
      p.rect(x, 104 - h, w - 1, h, i.isEven ? P.slate : P.gray);
      for (var wy = 104 - h + 4; wy < 100; wy += 6) {
        for (var wx = x + 3; wx < x + w - 4; wx += 5) {
          if ((wx * 7 + wy * 3 + i) % 5 < 2) p.rect(wx, wy, 2, 3, P.yellow);
        }
      }
      x += w;
      i++;
    }
    // pavement + road
    p.rect(0, 104, kGrid, 14, P.gray);
    p.rect(0, 118, kGrid, 2, P.silver);
    p.rect(0, 120, kGrid, 30, P.slate);
    for (var dx = 4; dx < kGrid; dx += 24) {
      p.rect(dx, 134, 10, 2, P.yellow);
    }
    // street lamps with a dithered glow
    for (final lx in const [30, 150]) {
      p.rect(lx, 70, 2, 34, P.silver);
      p.rect(lx - 4, 68, 10, 3, P.silver);
      p.rect(lx - 3, 71, 8, 2, P.paleYellow);
      for (var gy = 73; gy < 118; gy++) {
        final half = (gy - 73) ~/ 3 + 3;
        for (var gx = lx + 1 - half; gx <= lx + 1 + half; gx++) {
          if ((gx + gy) % 4 == 0) p.px(gx, gy, P.paleYellow);
        }
      }
    }
  }

  /// Small animated touches on top of the cached background.
  void _sceneLife(Px p) {
    if (v.place == 'outside' && _night) {
      for (var i = 0; i < 24; i++) {
        final sx = (i * 47) % kGrid;
        final sy = _sceneTop + 2 + (i * 29) % 40;
        if ((frame ~/ 3 + i) % 9 != 0) p.px(sx, sy, P.white);
      }
    } else if (v.place == 'outside') {
      // a butterfly
      final bx = 40 + ((frame * 0.8) % 100).floor();
      final by = 96 + (6 * math.sin(frame / 6)).round();
      final c = (frame ~/ 2).isEven ? P.pink : P.magenta;
      p.px(bx, by, P.ink);
      p.px(bx - 1, by - 1, c);
      p.px(bx + 1, by - 1, c);
    } else if (v.place == 'cafe') {
      // steam from the cup
      for (var k = 0; k < 2; k++) {
        final ph = (frame + k * 6) % 14;
        p.px(22 + k * 3 + (ph ~/ 4) % 2, 104 - ph, P.white);
      }
    }
  }

  // ── the pet ─────────────────────────────────────────────────────────────

  /// Minigame: a round's answer is on screen (the pet has turned).
  bool get _showingTurn => ui.mode == Mode.game && ui.petDir != null && frame < ui.gameWaitUntil;

  /// Spotify is playing and the pet is free to move.
  bool get _dancing =>
      v.musicPlaying && !v.isEgg && !v.asleep && !v.dead && ui.mode != Mode.game;

  int get _petX {
    // Front-facing sprites barely change when mirrored, so the turn is a hop sideways.
    if (_showingTurn) return 66 + ui.petDir! * 16;
    if (_dancing) return 66 + const [0, 5, 0, -5][(frame ~/ 3) % 4]; // side step

    if (v.isEgg || v.asleep || v.dead || ui.mode == Mode.game) return 66;
    final pos = (frame ~/ 2) % 108;
    return 30 + (pos < 54 ? pos : 108 - pos);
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
            : !v.isEgg && !v.asleep && (frame ~/ 2) % 108 >= 54;
    final bob = v.isEgg
        ? ((frame ~/ 4) % 4 == 0 ? 1 : 0)
        : _dancing
            ? ((frame ~/ 3).isOdd ? -4 : 0) // hop on every other beat
            : (!v.asleep && (frame ~/ 3).isEven ? 1 : 0);
    final blink = frame % 60 < 2;

    p.ellipse(x + 24, 143, 15, 2, P.shadow);
    p.sprite(art.rows, x + (v.isEgg ? bob : 0), _petY + (v.isEgg ? 0 : bob),
        art.palette(eyesClosed: v.asleep || blink),
        scale: 3, flipX: flip);

    if (v.asleep && v.lightsOn) _zzz(p, x + 44, _petY);
    if (_dancing) _notes(p, x);
    if (v.sick && (frame ~/ 6).isEven) {
      p.sprite(kSkull, x + 46, _petY - 6, {'x': P.white}, scale: 2);
    }
    if ((v.calling || v.attention) && !v.asleep) {
      p.rect(x + 40, _petY - 14, 9, 11, P.white);
      p.text('!', x + 44, _petY - 11, [P.red]);
    }
    if (ui.emote != null && frame < ui.emoteUntil) _emote(p, ui.emote!, x + 18, _petY - 18);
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
      final ny = _petY + 8 - ph;
      p.text('♪', nx, ny, [cols[k]], scale: 2, shadow: P.ink);
    }
  }

  void _zzz(Px p, int x, int y) {
    const cols = [P.cyan, P.pink, P.yellow];
    for (var k = 0; k < 3; k++) {
      final ph = (frame ~/ 3 + k * 6) % 18;
      final zy = y - ph * 2;
      if (zy > _sceneTop) p.text('Z', x + k * 5 + ph ~/ 6, zy, [cols[k]], scale: k == 1 ? 2 : 1);
    }
  }

  void _poops(Px p) {
    for (var i = 0; i < v.poops; i++) {
      final x = 140 + (i % 2) * 20;
      final y = 128 - (i ~/ 2) * 15;
      p.sprite(kPoop, x, y, {'o': P.ink, 'x': P.brown, 'h': P.wood}, scale: 2);
      // stink: a little lime wisp wiggling above the tip
      final wiggle = (frame ~/ 4 + i).isEven ? 0 : 1;
      p.px(x + 8 + wiggle, y - 3, P.lime);
      p.px(x + 9 - wiggle, y - 5, P.lime);
    }
  }

  void _tomb(Px p) {
    p.circle(90, 112, 18, P.gray);
    p.rect(72, 112, 37, 30, P.gray);
    p.rect(68, 140, 45, 4, P.slate);
    p.textCentered('RIP', 108, [P.white], scale: 2);
    p.textCentered('${v.ageDays} DIAS', 124, [P.silver]);
    if ((frame ~/ 8).isEven) p.textCentered('PULSA A: NUEVO HUEVO', 30, [P.yellow]);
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
    if (!v.dead) p.text('$name - $where', 4, _sceneTop + (music ? 13 : 3), [P.white], shadow: P.ink);
  }

  /// "♪ TITLE - ARTIST" ticker along the top of the scene; scrolls when too long.
  void _nowPlaying(Px p) {
    final artist = pixelSafe(v.musicArtist ?? '');
    final song = pixelSafe(v.musicTitle ?? '');
    final line = artist.isEmpty ? song : '$song - $artist';
    const top = _sceneTop + 1, h = 9, maxW = kGrid - 14;
    p.rect(0, top, kGrid, h, const Color(0xCC000000));
    p.text('♪', 3, top + 2, [P.pink]);
    final w = p.advance(line, 1);
    p.c.save();
    p.c.clipRect(Rect.fromLTWH(10, top.toDouble(), maxW.toDouble(), h.toDouble()));
    if (w <= maxW) {
      p.text(line, 10, top + 2, [P.yellow]);
    } else {
      const gap = 24;
      final off = (frame ~/ 2) % (w + gap); // 6 art px/s at 12 fps
      p.text(line, 10 - off, top + 2, [P.yellow]);
      p.text(line, 10 - off + w + gap, top + 2, [P.yellow]);
    }
    p.c.restore();
  }

  // ── icon bars ───────────────────────────────────────────────────────────

  void _bars(Px p) {
    p.rect(0, 0, kGrid, _sceneTop, P.ink);
    p.rect(0, _sceneBottom, kGrid, kGrid - _sceneBottom, P.ink);
    for (var x = 0; x < kGrid; x++) {
      final c = kRainbow[(x ~/ 6 + frame ~/ 2) % kRainbow.length];
      p.px(x, _sceneTop - 1, c);
      p.px(x, _sceneBottom, c);
    }
    for (var i = 0; i < kIcons.length; i++) {
      final (x, y) = iconPos(i);
      final selected = i == ui.icon;
      if (selected) p.rect(x - 3, y - 1, 24, 20, P.slate);
      final Color color;
      if (i == 7) {
        color = v.attention && (frame ~/ 4).isEven ? P.yellow : P.gray;
      } else {
        color = selected ? kIconColors[i] : P.silver;
      }
      p.sprite(kIcons[i], x, y, {'x': color}, scale: 2);
    }
    p.textCentered(kIconLabels[ui.icon], 174, [P.gray]);
  }

  // ── overlays ────────────────────────────────────────────────────────────

  void _panel(Px p, String title, {int top = _panelTop, int h = statusPanelH}) {
    p.rect(0, _sceneTop, kGrid, _sceneBottom - _sceneTop, const Color(0x99000000));
    p.rect(20, top, 140, h, P.ink);
    p.rainbowBorder(20, top, 140, h, frame);
    p.textCentered(title, top + 6, [P.yellow, P.orange, P.pink], scale: 2, shadow: P.purple);
  }

  void _cursorRow(Px p, String label, int y, bool selected, Color color) {
    if (selected) {
      p.rect(26, y - 3, 128, 11, P.slate);
      if ((frame ~/ 4).isEven) p.text('>', 30, y, [P.white]);
    }
    p.text(label, 38, y, [color]);
  }

  void _foodMenu(Px p) {
    _panel(p, 'COMIDA', h: foodPanelH);
    _cursorRow(p, 'COMIDA  +1 HAMBRE', foodRowsY[0], ui.sub == 0, P.orange);
    _cursorRow(p, 'CHUCHE  +1 FELIZ', foodRowsY[1], ui.sub == 1, P.pink);
    p.textCentered('A ELEGIR   B VOLVER', 100, [P.gray]);
  }

  void _hearts(Px p, int filled, int y) {
    for (var i = 0; i < 4; i++) {
      p.sprite(kHeart, 52 + i * 20, y, {'x': i < filled ? P.pink : P.slate}, scale: 3);
    }
  }

  void _status(Px p) {
    _panel(p, 'ESTADO');
    final page = ui.statusPage;
    final name = (kCharacters[v.species] ?? kCharacters['egg']!).name;
    switch (page) {
      case 0:
        p.textCentered(name, 70, [P.white], scale: 2);
        p.textCentered('EDAD ${v.ageDays} DIAS', 90, [P.cyan]);
        p.textCentered('PESO ${v.weight} G', 100, [P.lime]);
      case 1:
        p.textCentered('HAMBRE', 70, [P.orange], scale: 2);
        _hearts(p, v.hunger, 92);
      case 2:
        p.textCentered('FELICIDAD', 70, [P.pink], scale: 2);
        _hearts(p, v.happy, 92);
      case 3:
        p.textCentered('DISCIPLINA', 70, [P.sky], scale: 2);
        p.rect(40, 94, 100, 10, P.slate);
        p.rect(42, 96, v.discipline * 24, 6, P.sky);
        p.textCentered('${v.discipline * 25} %', 110, [P.white]);
      default:
        final where = switch (v.place) {
          'home' => 'CASA',
          'cafe' => 'CAFETERIA',
          _ => 'FUERA',
        };
        p.textCentered('LUGAR: $where', 70, [P.yellow], scale: 1);
        p.textCentered(v.onWifi ? 'CON WIFI' : 'SIN WIFI', 82, [P.silver]);
        p.textCentered('CASAS GUARDADAS: ${v.homeCount}', 94, [P.silver]);
        if (!v.placeKnown) p.textCentered('ACTIVA LA UBICACION', 106, [P.red]);
    }
    p.textCentered('${page + 1}/${UiModel.statusPages}   A SIGUIENTE  B SALIR', 120, [P.gray]);
  }

  void _game(Px p) {
    p.rect(0, _sceneTop + 10, kGrid, 26, const Color(0xAA000000));
    p.textCentered('IZQUIERDA O DERECHA?', _sceneTop + 14, [P.yellow], scale: 1);
    for (var r = 0; r < 5; r++) {
      final Color c;
      if (r < ui.gameRound) {
        c = r < ui.gameWins ? P.lime : P.red; // wins first, then misses (simple tally)
      } else {
        c = P.slate;
      }
      p.rect(62 + r * 12, _sceneTop + 24, 8, 6, c);
    }
    if (_showingTurn) {
      p.textCentered(ui.lastWin! ? 'BIEN!' : 'FALLO', 84, [ui.lastWin! ? P.lime : P.red],
          scale: 2, shadow: P.ink);
      // Arrow on the side the pet looked.
      final left = ui.petDir! < 0;
      p.text(left ? '<' : '>', left ? _petX - 4 : _petX + 42, _petY + 14, [P.yellow],
          scale: 3, shadow: P.ink);
    } else {
      p.text('<', 30, 112, [P.white], scale: 3);
      p.text('>', 142, 112, [P.white], scale: 3);
    }
  }

  void _settings(Px p) {
    _panel(p, 'AJUSTES', h: settingsPanelH);
    for (var i = 0; i < UiModel.settingsRows.length; i++) {
      final label = i == 2 ? 'SONIDO: ${v.soundOn ? "SI" : "NO"}' : UiModel.settingsRows[i];
      _cursorRow(p, label, settingsRowsY[i], ui.sub == i,
          switch (i) { 2 => P.yellow, 3 => P.pink, 4 => P.silver, _ => P.cyan });
    }
    p.textCentered('CASAS: ${v.homeCount}  ${v.onWifi ? "CON" : "SIN"} WIFI', 124, [P.gray]);
  }

  void _toast(Px p, String text) {
    final w = p.advance(text, 1) + 8;
    final x = (kGrid - w) ~/ 2;
    p.rect(x, 134, w, 11, P.ink);
    p.rainbowBorder(x, 134, w, 11, frame);
    p.textCentered(text, 137, [P.white]);
  }
}
