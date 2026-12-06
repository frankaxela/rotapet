import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/run/level.dart';

String _dump(Level l) =>
    '${l.toAscii()}|${l.spawnTx},${l.spawnTy}|${l.goalTx},${l.goalTy}|'
    '${l.pickups.map((p) => '${p.kind}@${p.tx},${p.ty}:${p.clothingId}').join(';')}|'
    '${l.enemies.map((e) => '${e.kind}@${e.tx},${e.ty}').join(';')}';

Level _levelWithSealedGoal() => Level.fromRows([
      '.........',
      '.........',
      '.....###.',
      '.....#G#.',
      '.S...###.',
      '#########',
    ]);

void main() {
  test('same seed, same level', () {
    expect(_dump(generateLevel(42)), _dump(generateLevel(42)));
    expect(_dump(generateLevel(42)), isNot(_dump(generateLevel(43))));
  });

  test('500 seeds are all completable and well-formed', () {
    for (var s = 0; s < 500; s++) {
      final l = generateLevel(s);
      expect(l.height, 13);
      expect(isCompletable(l), isTrue, reason: 'seed $s');
      final st = generateLevelWithStats(s);
      expect(st.fallback, isFalse, reason: 'seed $s used fallback');
      expect(st.attempts, 1, reason: 'seed $s needed a retry');
      expect(l.width ~/ 15, inInclusiveRange(10, 14));
      expect(l.width % 15, 0);
      final food =
          l.pickups.where((p) => p.kind != PickupKind.clothing).length;
      expect(food, inInclusiveRange(3, 5), reason: 'seed $s');
      expect(
          l.pickups.where((p) => p.kind == PickupKind.clothing).length,
          lessThanOrEqualTo(1));
      expect(l.at(l.goalTx, l.goalTy), Tile.empty);
      expect(l.goalTx, greaterThan(l.width - 15));
      expect(l.spawnTx, lessThan(8));
      expect(l.at(l.spawnTx, l.spawnTy), Tile.empty);
      expect(l.at(l.spawnTx, l.spawnTy + 1), Tile.solid);
      for (var x = 0; x < l.width; x++) {
        expect(l.at(x, 0), Tile.solid, reason: 'ceiling');
      }
      for (final p in l.pickups) {
        expect(l.at(p.tx, p.ty), Tile.empty, reason: 'seed $s pickup');
        expect(l.at(p.tx, l.height - 1), Tile.solid,
            reason: 'seed $s pickup over a pit');
      }
      for (final e in l.enemies) {
        expect(l.at(e.tx, e.ty), Tile.empty, reason: 'seed $s enemy');
        if (e.kind != EnemyKind.zumbi) {
          final below = l.at(e.tx, e.ty + 1);
          expect(below == Tile.solid || below == Tile.platform, isTrue,
              reason: 'seed $s ${e.kind} floats');
        }
      }
    }
  });

  test('difficulty ramps: more enemies in the second half', () {
    var first = 0, second = 0;
    for (var s = 0; s < 100; s++) {
      final l = generateLevel(s);
      for (final e in l.enemies) {
        if (e.tx < l.width ~/ 2) {
          first++;
        } else {
          second++;
        }
      }
    }
    expect(second, greaterThan(first));
  });

  test('clothing prefers items not owned yet', () {
    final owned = kClothesIds.take(11).toSet();
    var seen = 0;
    for (var s = 0; s < 200; s++) {
      final c = generateLevel(s, owned: owned)
          .pickups
          .where((p) => p.kind == PickupKind.clothing);
      for (final p in c) {
        expect(p.clothingId, kClothesIds.last);
        seen++;
      }
    }
    expect(seen, greaterThan(40));
  });

  test('kClothesIds matches Kotlin Clothes.ALL', () {
    expect(kClothesIds, [
      'gorro', 'gafas', 'bufanda', 'lazo', 'corona', 'capa', 'pajarita',
      'diadema', 'botas', 'casco', 'flor', 'antenas',
    ]);
  });

  test('validator rejects an unreachable goal', () {
    expect(isCompletable(_levelWithSealedGoal()), isFalse);
  });

  test('validator accepts open level and treats spikes/pits as blocked', () {
    final open = Level.fromRows([
      '.........',
      '.........',
      '.........',
      '.S.^^..G.',
      '####.####',
    ]);
    expect(isCompletable(open), isTrue);
    expect(open.at(3, 3), Tile.spike);
    expect(open.spawnTx, 1);
    expect(open.goalTx, 7);
    final sealedBySpikes = Level.fromRows([
      '.........',
      '.S.^^..G.',
      '####.####',
    ]);
    // row 0 is the ceiling, so the only corridor (row 1) is cut by spikes.
    expect(isCompletable(sealedBySpikes), isFalse);
  });

  test('pit: bottom row never links ledges; flying over a pit does', () {
    final viaBottomRow = Level.fromRows([
      '#########',
      '#########',
      '#########',
      '#S#####G#',
      '#.#####.#',
      '#.......#', // bottom row is a pit here: not walkable/flyable
    ]);
    expect(isCompletable(viaBottomRow), isFalse);
    final flyOver = Level.fromRows([
      '.........',
      '.........',
      '.........',
      '.S.....G.',
      '###...###',
    ]);
    expect(isCompletable(flyOver), isTrue);
  });

  test('flat fallback is well-formed', () {
    for (var s = 0; s < 100; s++) {
      final l = generateFlatLevel(s);
      expect(isCompletable(l), isTrue);
      final food = l.pickups.where((p) => p.kind != PickupKind.clothing);
      expect(food.length, inInclusiveRange(3, 5));
      for (final p in l.pickups) {
        expect(l.at(p.tx, p.ty), Tile.empty);
        expect(l.at(p.tx, p.ty + 1), Tile.solid);
      }
    }
    final withClothes = [
      for (var s = 0; s < 100; s++) ...generateFlatLevel(s).pickups
    ].where((p) => p.kind == PickupKind.clothing);
    expect(withClothes, isNotEmpty);
  });

  test('all clothes owned still yields a valid clothing id', () {
    final owned = kClothesIds.toSet();
    var seen = 0;
    for (var s = 0; s < 200; s++) {
      for (final p in generateLevel(s, owned: owned).pickups) {
        if (p.kind == PickupKind.clothing) {
          expect(kClothesIds, contains(p.clothingId));
          seen++;
        }
      }
    }
    expect(seen, greaterThan(40));
  });
}
