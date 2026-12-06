import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/run/level.dart';
import 'package:rotapet/run/physics.dart';

/// 13 rows, [w] wide, solid floor on the last row, ceiling on row 0.
List<String> _flatRows(int w) => [
      '#' * w,
      for (var i = 1; i < kLevelHeight - 1; i++) '.' * w,
      '#' * w,
    ];

Level _flat([int w = 40]) => Level.fromRows(_flatRows(w));

/// Steps [n] idle frames; returns all events.
List<PetEvent> _idle(RunPet p, Level l, int n, [RunInput? input]) {
  final out = <PetEvent>[];
  for (var i = 0; i < n; i++) {
    out.addAll(stepPet(p, input ?? RunInput(), l));
  }
  return out;
}

void main() {
  test('a jump peaks at about 40 px', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    expect(p.onGround, isTrue);
    final y0 = p.y;
    var minY = y0;
    final ev = stepPet(p, RunInput(aPressed: true), l);
    expect(ev, contains(PetEvent.jumped));
    for (var i = 0; i < 30; i++) {
      stepPet(p, RunInput(), l);
      if (p.y < minY) minY = p.y;
    }
    expect(y0 - minY, closeTo(kJumpPx, 2));
    expect(p.onGround, isTrue);
    expect(p.y, y0);
  });

  test('A in the air puffs and flaps up', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    stepPet(p, RunInput(aPressed: true), l);
    _idle(p, l, 8); // past the apex
    expect(p.vy, greaterThan(0));
    expect(p.puffed, isFalse);
    final ev = stepPet(p, RunInput(aPressed: true), l);
    expect(p.puffed, isTrue);
    expect(ev, contains(PetEvent.flapped));
    expect(ev, isNot(contains(PetEvent.jumped)));
    expect(p.vy, lessThan(0));
  });

  test('jump then flap on the next frame peaks at least as high as a plain jump', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    final y0 = p.y;
    stepPet(p, RunInput(aPressed: true), l);
    stepPet(p, RunInput(aPressed: true), l); // flap right after the jump
    var minY = p.y;
    for (var i = 0; i < 60; i++) {
      stepPet(p, RunInput(), l);
      if (p.y < minY) minY = p.y;
    }
    expect(y0 - minY, greaterThanOrEqualTo(kJumpPx - 2));
  });

  test('a flap past the apex sets vy to kFlapVy', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    stepPet(p, RunInput(aPressed: true), l);
    _idle(p, l, 8);
    expect(p.vy, greaterThan(0));
    stepPet(p, RunInput(aPressed: true), l);
    expect(p.vy, closeTo(kFlapVy + kPuffGravity, 1e-9));
  });

  test('puffed falls slower than normal', () {
    final l = _flat();
    double terminal(bool puffed) {
      final p = RunPet.spawn(l)
        ..y = 30
        ..puffed = puffed
        ..onGround = false;
      var maxVy = 0.0;
      for (var i = 0; i < 40; i++) {
        stepPet(p, RunInput(), l);
        if (p.vy > maxVy) maxVy = p.vy;
        if (p.onGround) break;
      }
      return maxVy;
    }

    final normal = terminal(false), puffedV = terminal(true);
    expect(puffedV, kPuffFallMax);
    expect(normal, kFallMax);
    expect(puffedV, lessThan(normal));
    expect(kPuffFallMax, lessThan(kFallMax));
    expect(kPuffSpeed, lessThan(kWalkSpeed));
  });

  test('B exhales: deflates and emits exhaled', () {
    final l = _flat();
    final p = RunPet.spawn(l)
      ..y = 60
      ..onGround = false
      ..puffed = true;
    final ev = stepPet(p, RunInput(bPressed: true), l);
    expect(ev, [PetEvent.exhaled]);
    expect(p.puffed, isFalse);
    // Falls normally afterwards (faster than the puffed cap) and lands.
    var maxVy = 0.0;
    for (var i = 0; i < 60 && !p.onGround; i++) {
      stepPet(p, RunInput(), l);
      if (p.vy > maxVy) maxVy = p.vy;
    }
    expect(maxVy, greaterThan(kPuffFallMax));
    expect(p.onGround, isTrue);
  });

  test('B when not puffed does nothing in physics', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    expect(stepPet(p, RunInput(bPressed: true), l), isEmpty);
    expect(p.puffed, isFalse);
  });

  test('landing resets puffed and emits landed', () {
    final l = _flat();
    final p = RunPet.spawn(l)
      ..y = 150
      ..onGround = false
      ..puffed = true;
    final ev = _idle(p, l, 60);
    expect(ev, contains(PetEvent.landed));
    expect(p.puffed, isFalse);
    expect(p.onGround, isTrue);
  });

  test('holding A does not repeat flaps', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    stepPet(p, RunInput(aPressed: true), l); // jump
    _idle(p, l, 8);
    var flaps = 0;
    for (var i = 0; i < 10; i++) {
      final ev = stepPet(p, RunInput(aPressed: i == 0), l); // held 10 frames
      flaps += ev.where((e) => e == PetEvent.flapped).length;
    }
    expect(flaps, 1);
  });

  test('flapping repeatedly climbs to the ceiling and stays there', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    stepPet(p, RunInput(aPressed: true), l);
    for (var i = 0; i < 200; i++) {
      stepPet(p, RunInput(aPressed: i % 6 == 0), l);
    }
    expect(p.puffed, isTrue);
    expect(p.y, lessThan(2 * tile)); // up against the ceiling row
    expect(p.y, greaterThanOrEqualTo(tile.toDouble()));
  });

  test('walls stop horizontal movement', () {
    final rows = _flatRows(20);
    for (var y = 8; y < 12; y++) {
      rows[y] = rows[y].replaceRange(10, 11, '#');
    }
    final l = Level.fromRows(rows);
    final p = RunPet.spawn(l);
    for (var i = 0; i < 60; i++) {
      stepPet(p, RunInput(right: true), l);
    }
    expect(p.x + 12, 10 * tile.toDouble()); // flush against the column
    expect(p.vx, 0);
    expect(p.facingLeft, isFalse);
  });

  test('left edge of the level is a wall and facing follows input', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    for (var i = 0; i < 60; i++) {
      stepPet(p, RunInput(left: true), l);
    }
    expect(p.x, 0.0); // the level's left edge is solid
    expect(p.facingLeft, isTrue);
  });

  test('one-way platform is passable from below, solid from above', () {
    final rows = _flatRows(20);
    rows[8] = rows[8].replaceRange(0, 20, '=' * 20);
    final l = Level.fromRows(rows);
    // From below: jump up through it.
    final p = RunPet.spawn(l);
    _idle(p, l, 3);
    final platTop = 8 * tile.toDouble();
    p.y = platTop + tile + 4; // just under the platform tile
    p.vy = -8;
    p.onGround = false;
    var minY = p.y;
    for (var i = 0; i < 6; i++) {
      stepPet(p, RunInput(), l);
      if (p.y < minY) minY = p.y;
    }
    expect(minY, lessThan(platTop + tile - 12)); // went through it
    // From above: lands and stands on it.
    final q = RunPet.spawn(l)
      ..y = 3 * tile.toDouble()
      ..onGround = false;
    _idle(q, l, 60);
    expect(q.onGround, isTrue);
    expect(q.y, platTop - 12);
  });

  test('falling below the level emits fellInPit once', () {
    final rows = _flatRows(20);
    rows[kLevelHeight - 1] = '#####.....##########';
    final l = Level.fromRows(rows);
    final p = RunPet.spawn(l)
      ..x = 6 * tile.toDouble()
      ..y = (kLevelHeight - 1) * tile - 12.0
      ..onGround = false;
    final ev = _idle(p, l, 40);
    expect(ev.where((e) => e == PetEvent.fellInPit).length, 1);
    expect(p.y, greaterThanOrEqualTo(kLevelHeight * tile.toDouble()));
  });

  test('touching a spike emits touchedSpike', () {
    final rows = _flatRows(20);
    rows[kLevelHeight - 2] = '.....^^^^^..........';
    final l = Level.fromRows(rows);
    final p = RunPet.spawn(l);
    final ev = <PetEvent>[];
    for (var i = 0; i < 60; i++) {
      ev.addAll(stepPet(p, RunInput(right: true), l));
    }
    expect(ev, contains(PetEvent.touchedSpike));
  });

  test('spike hurts only in the bottom half of its tile', () {
    final rows = _flatRows(20);
    rows[kLevelHeight - 2] = '.....^..............';
    final l = Level.fromRows(rows);
    final ty = kLevelHeight - 2;
    RunPet at(double y) => RunPet.spawn(l)
      ..x = 5 * tile.toDouble() + 2
      ..y = y
      ..onGround = false;
    // Hitbox ends above the half line (ty*16 + 8): top half only.
    final high = at(ty * tile + 8 - kPetSize - 1.0);
    expect(stepPet(high, RunInput(), l), isNot(contains(PetEvent.touchedSpike)));
    // Hitbox reaches into the bottom half.
    final low = at(ty * tile + 8 - kPetSize + 3.0);
    expect(stepPet(low, RunInput(), l), contains(PetEvent.touchedSpike));
  });

  test('no spike event while walking on a clean floor', () {
    final l = _flat();
    final p = RunPet.spawn(l);
    final ev = <PetEvent>[];
    for (var i = 0; i < 30; i++) {
      ev.addAll(stepPet(p, RunInput(right: true), l));
    }
    expect(ev, isNot(contains(PetEvent.touchedSpike)));
    expect(p.x, closeTo(RunPet.spawn(l).x + 30 * kWalkSpeed, 0.001));
  });

  test('puffed moves slower horizontally', () {
    final l = _flat();
    final p = RunPet.spawn(l)
      ..y = 60
      ..onGround = false
      ..puffed = true;
    final x0 = p.x;
    stepPet(p, RunInput(right: true), l);
    expect(p.x - x0, kPuffSpeed);
  });

  test('a running jump clears a 3-tile gap', () {
    final rows = _flatRows(30);
    rows[kLevelHeight - 1] = '##########...#################';
    final l = Level.fromRows(rows);
    final p = RunPet.spawn(l);
    var fell = false, jumped = false;
    for (var i = 0; i < 200; i++) {
      // Jump when the hitbox's left edge is 4 px short of the gap start.
      final atEdge = !jumped && p.onGround && p.x >= 10 * tile - 4.0;
      if (atEdge) jumped = true;
      final ev = stepPet(p, RunInput(right: true, aPressed: atEdge), l);
      if (ev.contains(PetEvent.fellInPit)) fell = true;
    }
    expect(jumped, isTrue);
    expect(fell, isFalse);
    expect(p.x, greaterThan(13 * tile.toDouble())); // past the gap, on solid
    expect(p.onGround, isTrue);
  });

  test('coyote time: a jump just after walking off an edge still jumps', () {
    final rows = _flatRows(20);
    rows[kLevelHeight - 1] = '#####...............';
    final l = Level.fromRows(rows);
    // Walk until the first airborne frame.
    final q = RunPet.spawn(l);
    while (true) {
      stepPet(q, RunInput(right: true), l);
      if (!q.onGround) break;
    }
    final ev = stepPet(q, RunInput(right: true, aPressed: true), l);
    expect(ev, contains(PetEvent.jumped));
    expect(q.puffed, isFalse);
  });
}
