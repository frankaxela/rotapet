import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/run/level.dart';
import 'package:rotapet/run/physics.dart';
import 'package:rotapet/run/run_game.dart';

// Floor top is y = 80 (row 5); a pet standing on it has y = 68.
const _floorY = 68.0;

Level _flat({
  List<Pickup> pickups = const [],
  List<EnemySpawn> enemies = const [],
  String row4 = '#.S.........G#',
  String floor = '##############',
}) =>
    Level.fromRows([
      '##############',
      '#............#',
      '#............#',
      '#............#',
      row4,
      floor,
    ], pickups: pickups, enemies: enemies);

RunGame _playing(Level l) {
  final g = RunGame(l);
  for (var i = 0; i < 45; i++) {
    g.update(RunInput());
  }
  return g;
}

void _onPet(RunGame g, Enemy e) {
  e.x = g.pet.x;
  e.y = g.pet.y;
}

bool _overlapsSolid(Level l, Enemy e) {
  for (var ty = (e.y / tile).floor();
      ty <= ((e.y + kEnemySize - 0.001) / tile).floor();
      ty++) {
    for (var tx = (e.x / tile).floor();
        tx <= ((e.x + kEnemySize - 0.001) / tile).floor();
        tx++) {
      if (l.at(tx, ty) == Tile.solid) return true;
    }
  }
  return false;
}

void main() {
  test('zumbi next to a solid block never overlaps a solid tile', () {
    final l = Level.fromRows([
      '#' * 20,
      '#${'.' * 18}#',
      '#${'.' * 18}#',
      '#.S...###..........#',
      '#...########.......#',
      '#' * 20,
    ], enemies: const [EnemySpawn(EnemyKind.zumbi, 4, 3)]);
    final g = _playing(l);
    for (var i = 0; i < 120; i++) {
      g.update(RunInput());
      for (final e in g.enemies) {
        expect(_overlapsSolid(l, e), isFalse, reason: 'frame $i');
      }
    }
  });

  test('saltin at a pit edge never hops into the pit', () {
    final l = Level.fromRows([
      '#' * 20,
      '#${'.' * 18}#',
      '#${'.' * 18}#',
      '#${'.' * 18}#',
      '#.S.............G..#',
      '#####......#########',
    ], enemies: const [EnemySpawn(EnemyKind.saltin, 4, 4)]);
    final g = _playing(l);
    g.pet.x = 14 * 16.0; // across the pit
    g.pet.y = _floorY;
    final e = g.enemies.first;
    for (var i = 0; i < 120; i++) {
      g.pet.x = 14 * 16.0;
      g.pet.y = _floorY;
      g.update(RunInput());
    }
    expect(g.enemies, contains(e));
    expect(e.x, lessThan(5 * 16.0));
  });

  test('intro then playing', () {
    final g = RunGame(_flat());
    expect(g.phase, RunPhase.intro);
    expect(g.health, 3);
    final x0 = g.pet.x;
    for (var i = 0; i < 44; i++) {
      // Input is ignored during the intro.
      expect(g.update(RunInput(right: true, aPressed: true)), isEmpty);
    }
    expect(g.phase, RunPhase.intro);
    expect(g.pet.x, x0);
    g.update(RunInput());
    expect(g.phase, RunPhase.playing);
    expect(g.frame, 45);
  });

  test('reaching the goal wins with the collected finds', () {
    final g = _playing(_flat(pickups: const [
      Pickup(PickupKind.meal, 3, 4),
      Pickup(PickupKind.snack, 5, 4),
      Pickup(PickupKind.clothing, 7, 4, clothingId: 'gorro'),
    ]));
    expect(g.remaining.length, 3);
    final sfx = <RunSfx>[];
    for (final tx in [3, 5, 7]) {
      g.pet.x = tx * 16.0 + 2;
      g.pet.y = _floorY;
      sfx.addAll(g.update(RunInput()));
    }
    expect(g.remaining, isEmpty);
    expect(g.phase, RunPhase.playing);
    expect(sfx.where((s) => s == RunSfx.pickup).length, 3);
    g.pet.x = 12 * 16.0 + 2;
    g.pet.y = _floorY;
    final end = g.update(RunInput());
    expect(g.phase, RunPhase.won);
    expect(end, contains(RunSfx.clear));
    expect(g.result!.won, isTrue);
    expect(g.result!.meals, 1);
    expect(g.result!.snacks, 1);
    expect(g.result!.clothes, ['gorro']);
  });

  test('three side hits lose the run', () {
    final g = _playing(_flat(enemies: const [EnemySpawn(EnemyKind.gotita, 8, 4)]));
    for (var i = 1; i <= 3; i++) {
      _onPet(g, g.enemies.first);
      final sfx = g.update(RunInput());
      expect(sfx, contains(RunSfx.hit));
      expect(g.health, 3 - i);
      if (i == 3) break;
      for (var n = 0; n < 60 && g.invuln > 0; n++) {
        g.update(RunInput());
      }
      expect(g.invuln, 0);
    }
    expect(g.phase, RunPhase.lost);
    expect(g.result!.won, isFalse);
  });

  test('a hit grants invulnerability', () {
    final g = _playing(_flat(enemies: const [EnemySpawn(EnemyKind.gotita, 8, 4)]));
    _onPet(g, g.enemies.first);
    g.update(RunInput());
    expect(g.health, 2);
    expect(g.invuln, 45);
    for (var i = 0; i < 45; i++) {
      _onPet(g, g.enemies.first);
      final sfx = g.update(RunInput());
      expect(sfx, isNot(contains(RunSfx.hit)));
      expect(g.health, 2);
    }
    // 45 protected frames are over: the next contact hurts again.
    _onPet(g, g.enemies.first);
    g.update(RunInput());
    expect(g.health, 1);
  });

  test('air shot defeats an enemy', () {
    final g = _playing(_flat(enemies: const [EnemySpawn(EnemyKind.gotita, 4, 4)]));
    g.pet.x = 32;
    g.pet.y = _floorY - 1; // one px in the air
    g.pet.onGround = false;
    g.pet.puffed = true;
    g.pet.facingLeft = false;
    final sfx = g.update(RunInput(bPressed: true));
    expect(sfx, contains(RunSfx.shot));
    expect(g.shots.length, 1);
    for (var i = 0; i < 10 && g.enemies.isNotEmpty; i++) {
      sfx.addAll(g.update(RunInput()));
    }
    expect(g.enemies, isEmpty);
    expect(sfx, contains(RunSfx.defeat));
    expect(g.shots, isEmpty);
    expect(g.health, 3);
  });

  test('air shot flies at most 4 tiles and stops at walls', () {
    final far = _playing(Level.fromRows([
      '#####################',
      '#...................#',
      '#...................#',
      '#...................#',
      '#.S.................#',
      '#####################',
    ], enemies: const [EnemySpawn(EnemyKind.gotita, 14, 4)]));
    far.pet.x = 32;
    far.pet.y = _floorY - 1;
    far.pet.onGround = false;
    far.pet.puffed = true;
    far.update(RunInput(bPressed: true));
    for (var i = 0; i < 30; i++) {
      far.update(RunInput());
    }
    expect(far.shots, isEmpty);
    expect(far.enemies.length, 1);

    final wall = _playing(Level.fromRows([
      '##############',
      '#............#',
      '#............#',
      '#............#',
      '#.S..#.......#',
      '##############',
    ], enemies: const [EnemySpawn(EnemyKind.gotita, 8, 4)]));
    wall.pet.x = 32;
    wall.pet.y = _floorY - 1;
    wall.pet.onGround = false;
    wall.pet.puffed = true;
    wall.update(RunInput(bPressed: true));
    for (var i = 0; i < 30; i++) {
      wall.update(RunInput());
    }
    expect(wall.enemies.length, 1);
  });

  test('stomping from above defeats without damage', () {
    final g = _playing(_flat(enemies: const [EnemySpawn(EnemyKind.gotita, 6, 4)]));
    final e = g.enemies.first;
    g.pet.x = e.x;
    g.pet.y = e.y - kPetSize - 6;
    g.pet.vy = 8;
    g.pet.onGround = false;
    final sfx = g.update(RunInput());
    expect(g.enemies, isEmpty);
    expect(sfx, contains(RunSfx.defeat));
    expect(sfx, isNot(contains(RunSfx.hit)));
    expect(g.health, 3);
    expect(g.pet.vy, lessThan(0)); // small bounce
  });

  test('falling in a pit loses immediately', () {
    final g = _playing(_flat(floor: '###....#######'));
    g.pet.x = 4 * 16.0 + 2;
    g.pet.y = _floorY;
    g.pet.onGround = false;
    final sfx = <RunSfx>[];
    for (var i = 0; i < 40 && g.phase == RunPhase.playing; i++) {
      sfx.addAll(g.update(RunInput()));
    }
    expect(g.phase, RunPhase.lost);
    expect(g.health, 3);
    expect(g.result!.won, isFalse);
    expect(sfx.where((s) => s == RunSfx.fail).length, 1);
  });

  test('spike contact is one health hit with a bounce, not repeated while invulnerable',
      () {
    final g = _playing(_flat(row4: '#.S.^.......G#'));
    g.pet.x = 4 * 16.0 + 2;
    g.pet.y = _floorY;
    final sfx = g.update(RunInput());
    expect(sfx.where((s) => s == RunSfx.hit).length, 1);
    expect(g.health, 2);
    expect(g.invuln, 45);
    expect(g.pet.vy, lessThan(0));
    expect(g.phase, RunPhase.playing);
    for (var i = 0; i < 44; i++) {
      g.pet.x = 4 * 16.0 + 2;
      g.pet.y = _floorY;
      expect(g.update(RunInput()), isNot(contains(RunSfx.hit)));
      expect(g.health, 2);
    }
  });

  test('zumbi follows a sine path, saltin hops, gotita turns at edges', () {
    // Zumbi.
    final z = _playing(Level.fromRows([
      '#' * 30,
      '#${'.' * 28}#',
      '#${'.' * 28}#',
      '#${'.' * 28}#',
      '#.S${'.' * 26}#',
      '#' * 30,
    ], enemies: const [EnemySpawn(EnemyKind.zumbi, 20, 2)]));
    final ys = <double>[];
    final x0 = z.enemies.first.x;
    for (var i = 0; i < 60; i++) {
      z.update(RunInput());
      ys.add(z.enemies.first.y);
    }
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    expect(maxY - minY, greaterThan(10));
    expect(z.enemies.first.x, isNot(x0));

    // Saltin: hops (leaves the floor) and ends up closer to the pet.
    final s = _playing(Level.fromRows([
      '#' * 30,
      '#${'.' * 28}#',
      '#${'.' * 28}#',
      '#${'.' * 28}#',
      '#.S${'.' * 26}#',
      '#' * 30,
    ], enemies: const [EnemySpawn(EnemyKind.saltin, 20, 4)]));
    final floorY = s.enemies.first.y;
    final sx0 = s.enemies.first.x;
    var minSy = floorY;
    for (var i = 0; i < 100; i++) {
      s.update(RunInput());
      if (s.enemies.first.y < minSy) minSy = s.enemies.first.y;
    }
    expect(minSy, lessThan(floorY - 10));
    expect(s.enemies.first.x, lessThan(sx0));

    // Gotita on an island: turns at the pit edge and at the wall.
    final gt = _playing(Level.fromRows([
      '################',
      '#..............#',
      '#..............#',
      '#..............#',
      '#.S............#',
      '#####....#######',
    ], enemies: const [EnemySpawn(EnemyKind.gotita, 11, 4)]));
    final e = gt.enemies.first;
    var flips = 0;
    var last = e.facingLeft;
    for (var i = 0; i < 400; i++) {
      gt.update(RunInput());
      expect(e.x, inInclusiveRange(9 * 16.0, 15 * 16.0 - 12));
      expect(e.y, _floorY);
      if (e.facingLeft != last) flips++;
      last = e.facingLeft;
    }
    expect(flips, greaterThanOrEqualTo(2));
  });

  test('maps pet events to sfx', () {
    final g = _playing(_flat());
    expect(g.update(RunInput(aPressed: true)), contains(RunSfx.jump));
    expect(g.update(RunInput(aPressed: true)), contains(RunSfx.puff));
  });

  test('update after the end does nothing', () {
    final g = _playing(_flat());
    g.pet.x = 12 * 16.0 + 2;
    g.pet.y = _floorY;
    g.update(RunInput());
    expect(g.phase, RunPhase.won);
    final res = g.result;
    final x = g.pet.x, f = g.frame;
    expect(g.update(RunInput(left: true, aPressed: true)), isEmpty);
    expect(g.pet.x, x);
    expect(g.frame, f);
    expect(identical(g.result, res), isTrue);
    expect(g.phase, RunPhase.won);
  });
}
