// Run scenery: the sky and two parallax layers themed by the place (casa,
// cafeteria, parque by day / calle by night) and the day phase, plus the
// tile colours. Each layer is recorded once into a 240-px-wide Picture that
// wraps seamlessly; the painter draws it twice at an integer offset.
import 'dart:ui';

import '../daytime.dart';
import '../pixel.dart';
import '../scene.dart' show skyBands;

/// Level floor top in screen px (row 12 of 13 under the 32-px HUD).
const int _ground = 224;

/// Colours for one place's tiles.
class TileTheme {
  const TileTheme(this.top, this.light, this.body, this.dot, this.plank, this.edge,
      this.ceiling);
  final Color top, light, body, dot, plank, edge, ceiling;
}

/// 'home' → casa, 'cafe' → cafeteria, else parque (day) / calle (night),
/// the same rule as the pet screen.
String runScene(String place, DayPhase ph) => switch (place) {
      'home' => 'casa',
      'cafe' => 'cafeteria',
      _ => ph == DayPhase.night ? 'calle' : 'parque',
    };

TileTheme tileTheme(String scene) => switch (scene) {
      'casa' => const TileTheme(
          P.wood, P.wallStripe, P.brown, P.darkBrown, P.wood, P.darkBrown, P.darkBrown),
      'cafeteria' => const TileTheme(
          P.sand, P.paleYellow, P.brick, P.mortar, P.orange, P.brick, P.mortar),
      'calle' => const TileTheme(
          P.silver, P.white, P.gray, P.slate, P.silver, P.slate, P.slate),
      _ => const TileTheme(
          P.green, P.lime, P.brown, P.darkBrown, P.wood, P.darkBrown, P.teal),
    };

class RunBackdrop {
  static final Map<String, Picture> _cache = {};

  /// (sky, far layer, near layer) for [scene] at [ph].
  static (Picture, Picture, Picture) layers(String scene, DayPhase ph) => (
        _cache.putIfAbsent('sky-$scene-${ph.name}', () => _rec((p) => _sky(p, scene, ph))),
        _cache.putIfAbsent('far-$scene-${ph.name}', () => _rec((p) => _far(p, scene, ph))),
        _cache.putIfAbsent('near-$scene-${ph.name}', () => _rec((p) => _near(p, scene, ph))),
      );

  static Picture _rec(void Function(Px) draw) {
    final rec = PictureRecorder();
    final c = Canvas(rec)..clipRect(Rect.fromLTWH(0, 0, kGrid.toDouble(), kGrid.toDouble()));
    draw(Px(c));
    return rec.endRecording();
  }

  /// Draws [shape] at x and x-240 so the layer wraps without a seam.
  static void _wrap(int x, void Function(int x) shape) {
    shape(x);
    shape(x - kGrid);
  }

  static void _sky(Px p, String scene, DayPhase ph) {
    final c = skyBands(ph);
    p.rect(0, 0, kGrid, 100, c[0]);
    p.rect(0, 100, kGrid, 60, c[1]);
    p.rect(0, 160, kGrid, 80, c[2]);
    switch (ph) {
      case DayPhase.night:
        for (var i = 0; i < 24; i++) {
          p.px((i * 53 + 11) % kGrid, 40 + (i * 37) % 110, i % 3 == 0 ? P.yellow : P.white);
        }
        p.circle(186, 62, 9, P.moon);
        p.circle(190, 58, 7, c[0]); // crescent
      case DayPhase.day:
        p.circle(196, 58, 10, P.yellow);
        p.rect(30, 64, 30, 6, P.white);
        p.rect(38, 58, 14, 6, P.white);
        p.rect(120, 86, 24, 5, P.white);
      case DayPhase.sunrise:
        p.circle(40, 170, 12, P.yellow);
      case DayPhase.sunset:
        p.circle(200, 170, 12, P.yellow);
    }
    if (ph == DayPhase.sunrise || ph == DayPhase.sunset) {
      p.rect(0, 0, kGrid, kGrid, ph == DayPhase.sunrise ? P.dawnTint : P.duskTint);
    }
  }

  /// Distant shapes (scroll at 1/4 of the camera).
  static void _far(Px p, String scene, DayPhase ph) {
    final night = ph == DayPhase.night;
    switch (scene) {
      case 'casa':
        for (var i = 0; i < 4; i++) {
          _wrap(i * 60 + 8, (x) {
            final h = 30 + (i % 2) * 10;
            p.rect(x, _ground - h, 40, h, i.isEven ? P.wall : P.wallStripe);
            for (var r = 0; r < 10; r++) {
              p.rect(x - 2 + r * 2, _ground - h - 10 + r, 44 - r * 4, 1, P.red);
            }
            p.rect(x + 8, _ground - h + 8, 8, 8, night ? P.yellow : P.paleCyan);
            p.rect(x + 24, _ground - h + 8, 8, 8, night ? P.navy : P.paleCyan);
          });
        }
      case 'cafeteria':
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 4, (x) {
            final h = 60 + (i % 2) * 14;
            p.rect(x, _ground - h, 70, h, i.isEven ? P.wallStripe : P.wall);
            for (var s = 0; s < 7; s++) {
              p.rect(x + s * 10, _ground - 40, 10, 6, s.isEven ? P.pink : P.white);
            }
            p.rect(x + 8, _ground - 30, 54, 22, night ? P.yellow : P.paleCyan);
            p.rect(x + 12, _ground - h + 10, 10, 10, night ? P.yellow : P.paleCyan);
            p.rect(x + 48, _ground - h + 10, 10, 10, night ? P.navy : P.paleCyan);
          });
        }
      case 'calle':
        for (var i = 0; i < 6; i++) {
          _wrap(i * 40, (x) {
            final h = 60 + (i * 29) % 50;
            p.rect(x, _ground - h, 34, h, i.isEven ? P.slate : P.navy);
            for (var wy = _ground - h + 6; wy < _ground - 8; wy += 10) {
              for (var wx = 4; wx < 30; wx += 8) {
                p.rect(x + wx, wy, 4, 5, (wx + wy + i) % 3 == 0 ? P.yellow : P.ink);
              }
            }
          });
        }
      default: // parque: rolling hills
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 40, (x) => p.ellipse(x, _ground, 56, 34 + (i % 2) * 14, P.teal));
        }
    }
  }

  /// Closer props (scroll at 1/2 of the camera).
  static void _near(Px p, String scene, DayPhase ph) {
    final night = ph == DayPhase.night;
    switch (scene) {
      case 'casa':
        _wrap(0, (x) {
          for (var f = 0; f < 30; f++) {
            p.rect(x + f * 8, _ground - 14, 5, 14, P.white);
            p.rect(x + f * 8 + 1, _ground - 16, 3, 2, P.white);
          }
          p.rect(x, _ground - 10, kGrid, 2, P.silver);
        });
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 30, (x) => p.ellipse(x, _ground - 6, 14, 9, P.green));
        }
      case 'cafeteria':
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 20, (x) {
            p.rect(x + 13, _ground - 34, 2, 34, P.silver);
            for (var r = 0; r < 8; r++) {
              p.rect(x + 14 - r * 2, _ground - 42 + r, r * 4, 1, r.isEven ? P.red : P.white);
            }
            p.rect(x + 3, _ground - 14, 22, 3, P.wood);
            p.rect(x + 6, _ground - 11, 2, 11, P.darkBrown);
            p.rect(x + 20, _ground - 11, 2, 11, P.darkBrown);
          });
        }
      case 'calle':
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 20, (x) {
            p.rect(x, _ground - 56, 3, 56, P.gray);
            p.rect(x - 2, _ground - 60, 8, 4, P.silver);
            p.rect(x - 1, _ground - 56, 6, 2, night ? P.yellow : P.white);
          });
        }
      default: // parque: trees and bushes
        for (var i = 0; i < 3; i++) {
          _wrap(i * 80 + 24, (x) {
            p.rect(x - 2, _ground - 30, 5, 30, P.brown);
            p.circle(x, _ground - 40, 14, P.green);
            p.circle(x - 4, _ground - 44, 5, P.lime);
          });
          _wrap(i * 80 + 64, (x) => p.ellipse(x, _ground - 4, 10, 7, P.green));
        }
    }
  }
}
