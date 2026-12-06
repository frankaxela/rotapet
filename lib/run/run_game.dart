// Run state machine: intro -> playing -> won | lost, with enemies, air shots
// and pickups on top of the pet physics. Pure Dart, deterministic (no clock,
// no Random): one [RunGame.update] call = one 30 fps frame.
import 'dart:math';
import 'level.dart';
import 'physics.dart';

const int kIntroFrames = 45; // 1.5 s
const int kInvulnFrames = 45;
const int kMaxHealth = 3;

const double kEnemySize = 12;
const double kGotitaSpeed = 0.75;
const double kZumbiSpeed = 0.75;
const double kZumbiAmp = 12; // px, vertical swing of the sine path
const int kZumbiPeriod = 60; // frames per sine cycle
const int kHopPeriod = 40; // frames between saltin hops
const double kHopVy = -5;
const double kHopVx = 1.5;
const double kEnemyGravity = 0.5;
const double kEnemyFallMax = 8;

const double kShotSize = 8;
const double kShotSpeed = 6;
const double kShotRange = 4.0 * tile;

const double kStompVy = -6; // small bounce after a stomp
const double kSpikeBounceVy = -6;
const double kStompTolerance = 6; // px the pet's previous bottom may sink

enum RunPhase { intro, playing, won, lost }

enum RunSfx { jump, puff, shot, hit, pickup, defeat, clear, fail }

class RunResult {
  final bool won;
  final int meals, snacks;
  final List<String> clothes;
  const RunResult(
      {required this.won,
      this.meals = 0,
      this.snacks = 0,
      this.clothes = const []});
}

/// A 12x12 enemy; (x, y) is the top-left corner in art px.
class Enemy {
  final EnemyKind kind;
  double x, y, vx = 0, vy = 0;
  bool facingLeft = false;
  bool onGround = false;

  /// Frames lived: the painter's animation frame.
  int age = 0;
  final double _baseY;
  int _hopWait = kHopPeriod ~/ 2;

  Enemy(this.kind, this.x, this.y) : _baseY = y;

  /// Gotita/saltin stand on the floor of their tile; zumbi hovers in it.
  factory Enemy.fromSpawn(EnemySpawn s) => Enemy(
      s.kind,
      s.tx * tile + (tile - kEnemySize) / 2,
      s.kind == EnemyKind.zumbi
          ? s.ty * tile + 2.0
          : s.ty * tile + tile - kEnemySize);

  void step(Level l, RunPet pet) {
    age++;
    switch (kind) {
      case EnemyKind.gotita:
        _fall(l);
        if (onGround) {
          final dir = facingLeft ? -1.0 : 1.0;
          final lead = dir > 0 ? x + kEnemySize + kGotitaSpeed - 0.001 : x - kGotitaSpeed;
          if (_wallAt(l, lead) || !_groundAt(l, lead)) {
            facingLeft = !facingLeft;
          } else {
            x += dir * kGotitaSpeed;
          }
        }
      case EnemyKind.saltin:
        if (onGround) {
          vx = 0;
          if (--_hopWait <= 0) {
            _hopWait = kHopPeriod;
            facingLeft = pet.x < x;
            final hvx = facingLeft ? -kHopVx : kHopVx;
            // Refuse a hop that would land in a pit: wait for the next one.
            if (_hopLands(l, hvx)) {
              vx = hvx;
              vy = kHopVy;
              onGround = false;
            }
          }
        }
        if (vx != 0) {
          final nx = x + vx;
          if (_wallAt(l, vx > 0 ? nx + kEnemySize - 0.001 : nx)) {
            vx = 0;
          } else {
            x = nx;
          }
        }
        _fall(l);
        if (onGround) vx = 0;
      case EnemyKind.zumbi:
        final dir = facingLeft ? -1.0 : 1.0;
        final nx = x + dir * kZumbiSpeed;
        if (_wallAt(l, dir > 0 ? nx + kEnemySize - 0.001 : nx)) {
          facingLeft = !facingLeft;
        } else {
          x = nx;
        }
        final ny = _baseY + sin(age * 2 * pi / kZumbiPeriod) * kZumbiAmp;
        if (!_solidIn(l, x, ny)) y = ny; // never sink into a wall chunk
    }
  }

  bool _solidIn(Level l, double px, double py) {
    for (var ty = (py / tile).floor();
        ty <= ((py + kEnemySize - 0.001) / tile).floor();
        ty++) {
      for (var tx = (px / tile).floor();
          tx <= ((px + kEnemySize - 0.001) / tile).floor();
          tx++) {
        if (l.at(tx, ty) == Tile.solid) return true;
      }
    }
    return false;
  }

  /// Dry-runs a hop with horizontal speed [hvx]; true if it lands on a floor.
  bool _hopLands(Level l, double hvx) {
    final sim = Enemy(kind, x, y)
      ..vx = hvx
      ..vy = kHopVy;
    for (var i = 0; i < 90; i++) {
      final nx = sim.x + sim.vx;
      if (sim._wallAt(l, sim.vx > 0 ? nx + kEnemySize - 0.001 : nx)) {
        sim.vx = 0;
      } else {
        sim.x = nx;
      }
      sim._fall(l);
      if (sim.onGround) return true;
      if (sim.y > l.height * tile) return false;
    }
    return false;
  }

  bool _wallAt(Level l, double px) {
    final tx = (px / tile).floor();
    for (var ty = (y / tile).floor();
        ty <= ((y + kEnemySize - 0.001) / tile).floor();
        ty++) {
      if (l.at(tx, ty) == Tile.solid) return true;
    }
    return false;
  }

  bool _groundAt(Level l, double px) {
    final t = l.at((px / tile).floor(), ((y + kEnemySize + 1) / tile).floor());
    return t == Tile.solid || t == Tile.platform;
  }

  void _fall(Level l) {
    final prevBottom = y + kEnemySize;
    vy = min(vy + kEnemyGravity, kEnemyFallMax);
    y += vy;
    onGround = false;
    final left = (x / tile).floor();
    final right = ((x + kEnemySize - 0.001) / tile).floor();
    if (vy > 0) {
      final ty = ((y + kEnemySize - 0.001) / tile).floor();
      for (var tx = left; tx <= right; tx++) {
        final t = l.at(tx, ty);
        if (t == Tile.solid ||
            (t == Tile.platform && prevBottom <= ty * tile + 0.001)) {
          y = ty * tile - kEnemySize;
          vy = 0;
          onGround = true;
          return;
        }
      }
    } else if (vy < 0) {
      final ty = (y / tile).floor();
      for (var tx = left; tx <= right; tx++) {
        if (l.at(tx, ty) == Tile.solid) {
          y = (ty + 1) * tile.toDouble();
          vy = 0;
          return;
        }
      }
    }
  }
}

/// The exhaled puff of air (8x8, top-left (x, y)).
class AirShot {
  double x, y;
  final bool left;
  double travelled = 0;
  AirShot(this.x, this.y, {required this.left});
}

bool _overlap(double ax, double ay, double aw, double ah, double bx, double by,
        double bw, double bh) =>
    ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;

class RunGame {
  final Level level;
  RunPhase phase = RunPhase.intro;
  int health = kMaxHealth;

  /// Frames since the run started (the intro counts too).
  int frame = 0;

  /// Frames of invulnerability left (the painter blinks while > 0).
  int invuln = 0;
  final RunPet pet;
  final List<Enemy> enemies;
  final List<AirShot> shots = [];
  final List<Pickup> remaining;
  RunResult? result;

  int _meals = 0, _snacks = 0;
  final List<String> _clothes = [];

  RunGame(this.level)
      : pet = RunPet.spawn(level),
        enemies = level.enemies.map(Enemy.fromSpawn).toList(),
        remaining = List.of(level.pickups);

  List<RunSfx> update(RunInput input) {
    if (phase == RunPhase.won || phase == RunPhase.lost) return const [];
    final sfx = <RunSfx>[];
    frame++;
    if (phase == RunPhase.intro) {
      if (frame >= kIntroFrames) phase = RunPhase.playing;
      return sfx;
    }

    final hadInvuln = invuln > 0;
    final prevBottom = pet.y + kPetSize;
    var fell = false, spike = false;
    for (final e in stepPet(pet, input, level)) {
      switch (e) {
        case PetEvent.jumped:
          sfx.add(RunSfx.jump);
        case PetEvent.flapped:
          sfx.add(RunSfx.puff);
        case PetEvent.exhaled:
          sfx.add(RunSfx.shot);
          shots.add(AirShot(
              pet.facingLeft ? pet.x - kShotSize : pet.x + kPetSize,
              pet.y + (kPetSize - kShotSize) / 2,
              left: pet.facingLeft));
        case PetEvent.fellInPit:
          fell = true;
        case PetEvent.touchedSpike:
          spike = true; // fires every frame; invulnerability latches it
        case PetEvent.landed:
          break;
      }
    }
    if (fell) return _end(sfx, won: false);

    for (final e in enemies) {
      e.step(level, pet);
    }
    enemies.removeWhere((e) => e.y > level.height * tile);
    _stepShots(sfx);

    if (spike && invuln == 0) {
      pet.vy = kSpikeBounceVy;
      pet.onGround = false;
      if (_hit(sfx)) return _end(sfx, won: false);
    }

    for (final e in List.of(enemies)) {
      if (!_overlap(pet.x, pet.y, kPetSize, kPetSize, e.x, e.y, kEnemySize,
          kEnemySize)) {
        continue;
      }
      if (pet.vy > 0 && prevBottom <= e.y + kStompTolerance) {
        enemies.remove(e);
        pet.vy = kStompVy;
        pet.onGround = false;
        pet.y = min(pet.y, e.y - kPetSize);
        sfx.add(RunSfx.defeat);
      } else if (invuln == 0 && _hit(sfx)) {
        return _end(sfx, won: false);
      }
    }

    for (final p in List.of(remaining)) {
      if (_overlap(pet.x, pet.y, kPetSize, kPetSize, p.tx * tile + 2.0,
          p.ty * tile + 2.0, 12, 12)) {
        remaining.remove(p);
        switch (p.kind) {
          case PickupKind.meal:
            _meals++;
          case PickupKind.snack:
            _snacks++;
          case PickupKind.clothing:
            if (p.clothingId != null) _clothes.add(p.clothingId!);
        }
        sfx.add(RunSfx.pickup);
      }
    }

    if (_overlap(pet.x, pet.y, kPetSize, kPetSize, level.goalTx * tile * 1.0,
        level.goalTy * tile * 1.0, tile * 1.0, tile * 1.0)) {
      return _end(sfx, won: true);
    }
    if (hadInvuln && invuln > 0) invuln--;
    return sfx;
  }

  /// Applies one health hit; true when health ran out.
  bool _hit(List<RunSfx> sfx) {
    health--;
    invuln = kInvulnFrames;
    sfx.add(RunSfx.hit);
    return health <= 0;
  }

  List<RunSfx> _end(List<RunSfx> sfx, {required bool won}) {
    phase = won ? RunPhase.won : RunPhase.lost;
    result = RunResult(
        won: won,
        meals: won ? _meals : 0,
        snacks: won ? _snacks : 0,
        clothes: won ? List.unmodifiable(_clothes) : const []);
    sfx.add(won ? RunSfx.clear : RunSfx.fail);
    return sfx;
  }

  void _stepShots(List<RunSfx> sfx) {
    for (final s in List.of(shots)) {
      s.x += s.left ? -kShotSpeed : kShotSpeed;
      s.travelled += kShotSpeed;
      final lead = s.left ? s.x : s.x + kShotSize - 0.001;
      final midY = s.y + kShotSize / 2;
      if (s.travelled > kShotRange ||
          level.at((lead / tile).floor(), (midY / tile).floor()) ==
              Tile.solid) {
        shots.remove(s);
        continue;
      }
      for (final e in enemies) {
        if (_overlap(s.x, s.y, kShotSize, kShotSize, e.x, e.y, kEnemySize,
            kEnemySize)) {
          enemies.remove(e);
          shots.remove(s);
          sfx.add(RunSfx.defeat);
          break;
        }
      }
    }
  }
}
