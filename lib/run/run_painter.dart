// Draws the run screen on the 240x240 grid: parallax scenery, tiles, items,
// enemies, the pet, juice, the HUD and the intro / pause / result / refusal
// panels. Integer art-pixel coordinates only (no filtering).
import 'package:flutter/material.dart';

import '../bridge.dart';
import '../daytime.dart';
import '../pixel.dart';
import '../sprites.dart';
import 'level.dart';
import 'physics.dart';
import 'run_backdrop.dart';
import 'run_fx.dart';
import 'run_game.dart';
import 'run_session.dart';

const int kHudH = 32;

class RunPainter extends CustomPainter {
  RunPainter(this.s, this.v, this.fx, this.frame, this.hour);

  final RunSession s;
  final PetView v;
  final RunJuice fx;
  final int frame;
  final int hour;

  static final Map<String, int> _feet = {};

  @override
  bool shouldRepaint(covariant RunPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / kGrid;
    canvas.save();
    canvas.translate((size.width - k * kGrid) / 2, (size.height - k * kGrid) / 2);
    canvas.scale(k);
    canvas.clipRect(Rect.fromLTWH(0, 0, kGrid.toDouble(), kGrid.toDouble()));
    final p = Px(canvas);
    final ph = phaseAt(hour);
    final scene = runScene(v.place, ph);
    final g = s.game;

    final cam = g == null ? 0 : _camera(g);
    _backdrop(canvas, scene, ph, cam);
    if (g == null) {
      final t = tileTheme(scene);
      p.rect(0, kGrid - tile, kGrid, tile, t.body);
      p.rect(0, kGrid - tile, kGrid, 4, t.top);
      p.rect(0, kGrid - tile, kGrid, 1, t.light);
      _refusal(p);
    } else {
      final (sx, sy) = fx.shakeOffset;
      canvas.save();
      canvas.translate((sx - cam).toDouble(), (kHudH + sy).toDouble());
      _tiles(p, g.level, cam, tileTheme(scene));
      _goal(p, g.level);
      _pickups(p, g);
      _enemies(p, g);
      _shots(p, g);
      _particles(p);
      _pet(p, g);
      canvas.restore();
      _hud(p, g);
      switch (g.phase) {
        case RunPhase.intro:
          _intro(p);
        case RunPhase.won || RunPhase.lost:
          _result(p, g);
        case RunPhase.playing:
          if (s.paused) _pause(p);
      }
    }
    canvas.restore();
  }

  int _camera(RunGame g) {
    final max = g.level.width * tile - kGrid;
    return (g.pet.x.round() + 6 - kGrid ~/ 2).clamp(0, max);
  }

  void _backdrop(Canvas c, String scene, DayPhase ph, int cam) {
    final (sky, far, near) = RunBackdrop.layers(scene, ph);
    c.drawPicture(sky);
    for (final (pic, off) in [(far, (cam ~/ 4) % kGrid), (near, (cam ~/ 2) % kGrid)]) {
      for (final x in [-off, kGrid - off]) {
        c.save();
        c.translate(x.toDouble(), 0);
        c.drawPicture(pic);
        c.restore();
      }
    }
  }

  // ── level ───────────────────────────────────────────────────────────────

  void _tiles(Px p, Level l, int cam, TileTheme t) {
    for (var tx = cam ~/ tile; tx <= (cam + kGrid) ~/ tile && tx < l.width; tx++) {
      for (var ty = 0; ty < l.height; ty++) {
        final x = tx * tile, y = ty * tile;
        switch (l.at(tx, ty)) {
          case Tile.solid:
            if (ty == 0) {
              p.rect(x, y, tile, tile, t.ceiling);
              p.rect(x, y + tile - 2, tile, 2, t.edge);
              continue;
            }
            p.rect(x, y, tile, tile, t.body);
            p.px(x + (tx * 7 + ty * 3) % 13 + 1, y + 6 + (tx + ty) % 7, t.dot);
            p.px(x + (tx * 5 + ty * 11) % 13 + 1, y + 9 + (tx * 3) % 5, t.dot);
            if (l.at(tx, ty - 1) != Tile.solid) {
              p.rect(x, y, tile, 4, t.top);
              p.rect(x, y, tile, 1, t.light);
              p.rect(x + (tx * 5) % 12, y + 4, 2, 1, t.top);
            }
          case Tile.platform:
            p.rect(x, y, tile, 5, t.plank);
            p.rect(x, y, tile, 1, t.light);
            p.rect(x, y + 4, tile, 1, t.edge);
            p.rect(x + 3, y + 5, 2, 3, t.edge);
            p.rect(x + 11, y + 5, 2, 3, t.edge);
          case Tile.spike:
            for (var i = 0; i < 4; i++) {
              for (var r = 0; r < 4; r++) {
                p.rect(x + i * 4 + 2 - r ~/ 2, y + 8 + r * 2, 1 + (r ~/ 2) * 2, 2,
                    r == 0 ? P.white : P.silver);
              }
            }
            p.rect(x, y + tile - 1, tile, 1, P.gray);
          case Tile.empty:
            break;
        }
      }
    }
  }

  /// Rainbow star gate: five nested arches cycling through [kRainbow].
  void _goal(Px p, Level l) {
    final x0 = l.goalTx * tile - 4, x1 = l.goalTx * tile + tile + 4;
    final y0 = l.goalTy * tile - 18, y1 = l.goalTy * tile + tile;
    for (var i = 0; i < 5; i++) {
      final c = kRainbow[(i + frame ~/ 3) % kRainbow.length];
      p.rect(x0 + i, y0 + i, x1 - x0 - 2 * i, 1, c);
      p.rect(x0 + i, y0 + i, 1, y1 - y0 - i, c);
      p.rect(x1 - 1 - i, y0 + i, 1, y1 - y0 - i, c);
    }
    final bob = (frame ~/ 6).isEven ? 0 : -1;
    p.sprite(kStar, (x0 + x1) ~/ 2 - 4, y0 - 10 + bob, kRunPal);
    if ((frame ~/ 4) % 3 == 0) p.px(x0 - 2, y0 - 3, P.white);
    if ((frame ~/ 4) % 3 == 1) p.px(x1 + 1, y0 + 4, P.white);
  }

  static List<String> _icon(Pickup pk) => switch (pk.kind) {
        PickupKind.meal => kMealIcon,
        PickupKind.snack => kSnackIcon,
        PickupKind.clothing => kClothesIcons[pk.clothingId] ?? kSnackIcon,
      };

  void _pickups(Px p, RunGame g) {
    final bob = (frame ~/ 8).isEven ? 0 : -1;
    for (final pk in g.remaining) {
      final x = pk.tx * tile + 3, y = pk.ty * tile + 3 + bob;
      p.sprite(_icon(pk), x, y, kRunPal);
      if (pk.kind == PickupKind.clothing) {
        final c = kRainbow[(frame ~/ 2) % kRainbow.length];
        p.px(x + (frame ~/ 4) % 10, y - 2, c);
        p.px(x + 9 - (frame ~/ 4) % 10, y + 11, c);
      }
    }
    for (final pop in fx.pops) {
      if (pop.age.isOdd && pop.age > kPopFrames ~/ 2) continue; // flicker out
      p.sprite(_icon(pop.pickup), pop.pickup.tx * tile + 3,
          pop.pickup.ty * tile + 3 - pop.age * 2, kRunPal);
    }
  }

  void _enemies(Px p, RunGame g) {
    for (final e in g.enemies) {
      final frames = kEnemyArt[e.kind.index];
      final f = switch (e.kind) {
        EnemyKind.gotita => (e.age ~/ 8) % 2,
        EnemyKind.saltin => e.onGround ? 0 : 1,
        EnemyKind.zumbi => (e.age ~/ 3) % 2,
      };
      // Zumbi's art faces left; the others are symmetric enough to mirror.
      final flip = e.kind == EnemyKind.zumbi ? !e.facingLeft : e.facingLeft;
      p.sprite(frames[f], e.x.round(), e.y.round(), kRunPal, flipX: flip);
    }
  }

  void _shots(Px p, RunGame g) {
    for (final sh in g.shots) {
      final x = sh.x.round(), y = sh.y.round();
      p.circle(x + 4, y + 4, 3, P.white);
      p.px(x + (sh.left ? 6 : 1), y + 2, P.cyan);
      p.px(x + (sh.left ? 7 : 0), y + 5, P.cyan);
    }
  }

  void _particles(Px p) {
    for (final q in fx.particles) {
      p.px(q.x.round(), q.y.round(), q.color);
    }
  }

  // ── pet ─────────────────────────────────────────────────────────────────

  /// Index of the lowest non-empty row (to stand the sprite on the hitbox floor).
  static int _feetRow(String species, List<String> rows) => _feet.putIfAbsent(species,
      () => rows.lastIndexWhere((r) => r.split('').any((c) => c != '.')));

  void _pet(Px p, RunGame g) {
    if (g.invuln > 0 && (frame ~/ 2).isOdd) return; // blink
    final pet = g.pet;
    final art = kCharacters[v.species] ?? kCharacters['egg']!;
    final x = pet.x.round(), y = pet.y.round();
    if (!pet.puffed) {
      final feet = _feetRow(v.species, art.rows);
      final top = y + kPetSize.toInt() - 1 - feet;
      p.sprite(art.rows, x - 2, top, art.palette(), flipX: pet.facingLeft);
      return;
    }
    // Puffed: a round bubble in the species colours with puffed cheeks.
    final cx = x + 6, cy = y + 5;
    final r = (frame ~/ 4).isEven ? 9 : 8;
    p.circle(cx, cy, r + 1, P.ink);
    p.circle(cx, cy, r, art.b);
    p.circle(cx - 1, cy - 1, r - 1, art.a);
    p.px(cx - 4, cy - 5, P.white);
    p.rect(cx - 5, cy - 6, 2, 1, P.white);
    final d = pet.facingLeft ? -1 : 1;
    for (final ex in [cx - 3 + d, cx + 2 + d]) {
      p.rect(ex, cy - 3, 1, 2, P.ink);
    }
    p.rect(cx - 6 + d, cy + 1, 2, 2, P.pink); // cheeks
    p.rect(cx + 5 + d, cy + 1, 2, 2, P.pink);
    p.rect(cx + d, cy + 2, 2, 2, P.ink); // "o" mouth, holding the air
  }

  // ── HUD + panels ────────────────────────────────────────────────────────

  void _hud(Px p, RunGame g) {
    p.rect(0, 0, kGrid, kHudH, P.ink);
    for (var i = 0; i < kGrid; i++) {
      p.px(i, kHudH - 1, kRainbow[((i + frame) ~/ 6) % kRainbow.length]);
    }
    for (var i = 0; i < kMaxHealth; i++) {
      p.sprite(kHeart, 6 + i * 18, 10, {'x': i < g.health ? P.pink : P.slate}, scale: 3);
    }
    final got = g.level.pickups.where((pk) => !g.remaining.contains(pk)).toList();
    final meals = got.where((pk) => pk.kind == PickupKind.meal).length;
    final snacks = got.where((pk) => pk.kind == PickupKind.snack).length;
    p.sprite(kMealIcon, 64, 10, kRunPal);
    p.text('$meals', 77, 13, [P.white], scale: 1);
    p.sprite(kSnackIcon, 88, 10, kRunPal);
    p.text('$snacks', 101, 13, [P.white], scale: 1);
    for (final c in got.where((pk) => pk.kind == PickupKind.clothing)) {
      p.sprite(_icon(c), 114, 10, kRunPal);
    }
    // Progress to the goal.
    const bx = 134, bw = 90;
    p.rect(bx, 15, bw, 3, P.slate);
    final done = (bw * g.pet.x / (g.level.goalTx * tile)).round().clamp(0, bw);
    for (var i = 0; i < done; i++) {
      p.px(bx + i, 15, kRainbow[(i ~/ 9) % kRainbow.length]);
      p.px(bx + i, 16, kRainbow[(i ~/ 9) % kRainbow.length]);
    }
    p.sprite(kStar, bx + bw + 2, 11, kRunPal);
  }

  void _panel(Px p, int y, int h) {
    p.rect(20, y, kGrid - 40, h, const Color(0xEE1A1C2C));
    p.rainbowBorder(20, y, kGrid - 40, h, frame);
  }

  /// Word-wraps [text] to [maxW] art px at [scale].
  static List<String> wrap(Px p, String text, int maxW, int scale) {
    final lines = <String>[];
    var line = '';
    for (final w in text.split(' ')) {
      final next = line.isEmpty ? w : '$line $w';
      if (line.isNotEmpty && p.advance(next, scale) - scale > maxW) {
        lines.add(line);
        line = w;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    return lines;
  }

  List<Color> get _rainbowText =>
      List.generate(kRainbow.length, (i) => kRainbow[(i + frame ~/ 3) % kRainbow.length]);

  void _intro(Px p) {
    _panel(p, 84, 70);
    p.textCentered('A LA AVENTURA!', 96, _rainbowText, scale: 2, shadow: P.ink);
    p.textCentered('< > ANDAR   A SALTAR / INFLAR', 120, [P.white]);
    p.textCentered('B SOPLAR   START PAUSA', 132, [P.silver]);
  }

  void _pause(Px p) {
    _panel(p, 96, 48);
    p.textCentered('PAUSA', 106, [P.yellow], scale: 3, shadow: P.ink);
    p.textCentered('START SEGUIR', 130, [P.silver]);
  }

  void _result(Px p, RunGame g) {
    final r = g.result!;
    // (icon or null, text, colour) per line; the panel fits its content.
    final rows = <(List<String>?, String, Color)>[];
    if (r.won) {
      rows.add((null, '+1 FELIZ', P.pink));
      if (r.meals > 0) rows.add((kMealIcon, 'COMIDA X${r.meals}', P.orange));
      if (r.snacks > 0) rows.add((kSnackIcon, 'CHUCHE X${r.snacks}', P.pink));
      for (final id in r.clothes) {
        final isNew = !s.owned.contains(id);
        rows.add((
          kClothesIcons[id] ?? kSnackIcon,
          '${kClothesNames[id] ?? id} ${isNew ? 'NUEVA!' : '= CHUCHE'}',
          isNew ? P.lime : P.pink,
        ));
      }
      if (rows.length == 1) rows.add((null, 'SIN HALLAZGOS', P.silver));
    } else {
      rows.add((null, g.health <= 0 ? 'SIN VIDA' : 'SE HA CAIDO', P.silver));
      rows.add((null, 'HAMBRE -1   FELIZ -1', P.orange));
    }
    if (s.accepted == false) rows.add((null, 'NO HA PODIDO', P.red));

    final h = 36 + rows.length * 14 + 22;
    final top = (kHudH + (kGrid - kHudH - h) ~/ 2).clamp(kHudH + 2, kGrid - h);
    _panel(p, top, h);
    if (r.won) {
      p.textCentered('META!', top + 10, _rainbowText, scale: 3, shadow: P.ink);
    } else {
      p.textCentered('OH NO!', top + 10, [P.red], scale: 3, shadow: P.ink);
    }
    var y = top + 36;
    for (final (icon, text, c) in rows) {
      if (icon == null) {
        p.textCentered(text, y, [c]);
      } else {
        p.sprite(icon, 70, y - 3, kRunPal);
        p.text(text, 86, y, [c]);
      }
      y += 14;
    }
    p.textCentered('A CONTINUAR', top + h - 14, [P.white]);
  }

  void _refusal(Px p) {
    // "NO PUEDE SALIR:" on its own line, then the reason, wrapped to fit.
    final cut = s.refusal!.indexOf(': ');
    final parts = cut < 0
        ? [s.refusal!]
        : [s.refusal!.substring(0, cut + 1), s.refusal!.substring(cut + 2)];
    final lines = parts.expand((part) => wrap(p, part, 180, 2)).toList();
    final h = 40 + lines.length * 14;
    final top = (kGrid - h) ~/ 2;
    _panel(p, top, h);
    for (var i = 0; i < lines.length; i++) {
      p.textCentered(lines[i], top + 12 + i * 14, [i == 0 ? P.yellow : P.white],
          scale: 2, shadow: P.ink);
    }
    p.textCentered('A VOLVER', top + h - 14, [P.silver]);
  }
}
