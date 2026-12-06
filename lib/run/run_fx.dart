// Visual juice for the run: sparkle trail, defeat bursts, pickup pops and the
// screen shake. Derived from the game state each frame (purely visual, no
// effect on play). Positions are art px in level space.
import 'dart:math';
import 'dart:ui';

import '../pixel.dart';
import 'level.dart';
import 'physics.dart';
import 'run_game.dart';

class Particle {
  double x, y, vx, vy;
  int life;
  final Color color;
  Particle(this.x, this.y, this.vx, this.vy, this.life, this.color);
}

/// A picked-up item floating up from where it was (drawn by the painter).
class Pop {
  final Pickup pickup;
  int age = 0;
  Pop(this.pickup);
}

const int kPopFrames = 16;
const int kShakeFrames = 8;

class RunJuice {
  final particles = <Particle>[];
  final pops = <Pop>[];
  int shake = 0;

  final _rng = Random(7);
  Set<Enemy> _enemies = {};
  Set<Pickup> _pickups = {};
  int _age = 0;

  /// Forget everything (a new run).
  void reset() {
    particles.clear();
    pops.clear();
    shake = 0;
    _enemies = {};
    _pickups = {};
    _age = 0;
  }

  /// Integer camera offset while shaking.
  (int, int) get shakeOffset =>
      shake > 0 ? ((shake.isEven ? 2 : -2), (shake % 3 == 0 ? 1 : -1)) : (0, 0);

  /// Call once per played frame, after [RunGame.update].
  void update(RunGame g, List<RunSfx> sfx) {
    _age++;
    if (_age == 1) {
      _enemies = g.enemies.toSet();
      _pickups = g.remaining.toSet();
    }
    // Enemies that vanished above the bottom of the level were defeated.
    final now = g.enemies.toSet();
    for (final e in _enemies.difference(now)) {
      if (e.y < g.level.height * tile) _burst(e.x + 6, e.y + 6);
    }
    _enemies = now;

    final left = g.remaining.toSet();
    for (final p in _pickups.difference(left)) {
      pops.add(Pop(p));
      for (var i = 0; i < 6; i++) {
        final a = i * pi / 3;
        particles.add(Particle(p.tx * tile + 8.0, p.ty * tile + 8.0, cos(a) * 1.5,
            sin(a) * 1.5, 10, i.isEven ? P.yellow : P.white));
      }
    }
    _pickups = left;

    if (sfx.contains(RunSfx.hit)) shake = kShakeFrames;
    if (shake > 0) shake--;

    final pet = g.pet;
    if (pet.puffed && !pet.onGround && _age.isEven) {
      particles.add(Particle(
          pet.x + (pet.facingLeft ? kPetSize + 2 : -2),
          pet.y + 4 + _rng.nextInt(6),
          (pet.facingLeft ? 0.6 : -0.6),
          0.3,
          14,
          kRainbow[_rng.nextInt(kRainbow.length)]));
    }

    for (final p in particles) {
      p.x += p.vx;
      p.y += p.vy;
      p.life--;
    }
    particles.removeWhere((p) => p.life <= 0);
    for (final p in pops) {
      p.age++;
    }
    pops.removeWhere((p) => p.age >= kPopFrames);
  }

  void _burst(double x, double y) {
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5 + _rng.nextDouble() * 0.3;
      final v = 1.5 + _rng.nextDouble() * 1.5;
      particles.add(Particle(x, y, cos(a) * v, sin(a) * v, 12 + _rng.nextInt(6),
          kRainbow[(i * 3) % kRainbow.length]));
    }
  }
}
