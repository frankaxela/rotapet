// Seeded, deterministic level generator for the side-scrolling run.
// Pure Dart (no Flutter imports). Tiles are 16 px; the art grid shows 15 tiles.
import 'dart:math';

/// Same ids and order as Kotlin `Clothes.ALL`.
const List<String> kClothesIds = [
  'gorro', 'gafas', 'bufanda', 'lazo', 'corona', 'capa', 'pajarita',
  'diadema', 'botas', 'casco', 'flor', 'antenas',
];

const int tile = 16;
const int kScreenTiles = 15;
const int kLevelHeight = 13; // 208 px; the HUD uses the top 32 px of the screen
const int _floorRow = kLevelHeight - 1;

/// [platform] is one-way: solid only when landing on it from above.
enum Tile { empty, solid, platform, spike }

enum PickupKind { meal, snack, clothing }

enum EnemyKind { gotita, saltin, zumbi }

class Pickup {
  final PickupKind kind;
  final int tx, ty;
  final String? clothingId;
  const Pickup(this.kind, this.tx, this.ty, {this.clothingId});
}

class EnemySpawn {
  final EnemyKind kind;
  final int tx, ty;
  const EnemySpawn(this.kind, this.tx, this.ty);
}

/// A level of [width] x [height] tiles. Row 0 is the ceiling (never passable);
/// the bottom row holds the floor, and a column with no floor there is a pit
/// (falling below the level = death).
class Level {
  final int width, height;
  final int spawnTx, spawnTy, goalTx, goalTy;
  final List<Pickup> pickups;
  final List<EnemySpawn> enemies;
  final List<Tile> _cells; // row-major

  Level({
    required this.width,
    required this.height,
    required List<Tile> cells,
    required this.spawnTx,
    required this.spawnTy,
    required this.goalTx,
    required this.goalTy,
    this.pickups = const [],
    this.enemies = const [],
  }) : _cells = cells {
    assert(cells.length == width * height);
  }

  /// Builds a level from ASCII rows (all the same length), for tests.
  /// Legend: `#` solid, `=` one-way platform, `^` spike, `.` empty,
  /// `S` spawn (empty cell), `G` goal (empty cell). Without `S` the spawn is
  /// (1, height-2); without `G` the goal is (width-2, height-2).
  factory Level.fromRows(List<String> rows,
      {List<Pickup> pickups = const [], List<EnemySpawn> enemies = const []}) {
    final h = rows.length, w = rows.first.length;
    final cells = List<Tile>.filled(w * h, Tile.empty);
    var sx = 1, sy = h - 2, gx = w - 2, gy = h - 2;
    for (var y = 0; y < h; y++) {
      assert(rows[y].length == w, 'ragged row $y');
      for (var x = 0; x < w; x++) {
        switch (rows[y][x]) {
          case '#':
            cells[y * w + x] = Tile.solid;
          case '=':
            cells[y * w + x] = Tile.platform;
          case '^':
            cells[y * w + x] = Tile.spike;
          case 'S':
            sx = x;
            sy = y;
          case 'G':
            gx = x;
            gy = y;
        }
      }
    }
    return Level(
        width: w, height: h, cells: cells, spawnTx: sx, spawnTy: sy,
        goalTx: gx, goalTy: gy, pickups: pickups, enemies: enemies);
  }

  /// Out of range: left/right/above the level are solid, below is empty (pit).
  Tile at(int tx, int ty) {
    if (tx < 0 || tx >= width || ty < 0) return Tile.solid;
    if (ty >= height) return Tile.empty;
    return _cells[ty * width + tx];
  }

  /// ASCII dump (same legend as [Level.fromRows]); with [entities] also marks
  /// food `o`, clothing `c`, gotita `g`, saltin `s`, zumbi `z`.
  String toAscii({bool entities = false}) {
    final rows = List.generate(height, (y) {
      return List.generate(width, (x) {
        if (x == spawnTx && y == spawnTy) return 'S';
        if (x == goalTx && y == goalTy) return 'G';
        return switch (at(x, y)) {
          Tile.solid => '#',
          Tile.platform => '=',
          Tile.spike => '^',
          Tile.empty => '.',
        };
      });
    });
    if (entities) {
      for (final p in pickups) {
        rows[p.ty][p.tx] = p.kind == PickupKind.clothing ? 'c' : 'o';
      }
      for (final e in enemies) {
        rows[e.ty][e.tx] = const {
          EnemyKind.gotita: 'g', EnemyKind.saltin: 's', EnemyKind.zumbi: 'z',
        }[e.kind]!;
      }
    }
    return rows.map((r) => r.join()).join('\n');
  }
}

/// Flood fill from the spawn for a flyer (flight is unlimited): empty and
/// platform cells are passable, solid/spike are not, row 0 and the bottom row
/// (pit) are not. The goal must be reachable.
bool isCompletable(Level l) {
  bool ok(int x, int y) =>
      x >= 0 &&
      x < l.width &&
      y >= 1 &&
      y < l.height - 1 &&
      (l.at(x, y) == Tile.empty || l.at(x, y) == Tile.platform);
  if (!ok(l.spawnTx, l.spawnTy) || !ok(l.goalTx, l.goalTy)) return false;
  final seen = <int>{l.spawnTy * l.width + l.spawnTx};
  final queue = [l.spawnTy * l.width + l.spawnTx];
  for (var i = 0; i < queue.length; i++) {
    final x = queue[i] % l.width, y = queue[i] ~/ l.width;
    if (x == l.goalTx && y == l.goalTy) return true;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = x + dx, ny = y + dy;
      if (ok(nx, ny) && seen.add(ny * l.width + nx)) queue.add(ny * l.width + nx);
    }
  }
  return false;
}

/// Deterministic for a given [seed]. See [generateLevelWithStats].
Level generateLevel(int seed, {Set<String> owned = const {}}) =>
    generateLevelWithStats(seed, owned: owned).level;

/// Like [generateLevel] but also reports how many builds were needed
/// (`attempts`, 1 = the first build was already completable) and whether the
/// flat fallback was used. Retries use `seed * 31 + attempt`.
({Level level, int attempts, bool fallback}) generateLevelWithStats(int seed,
    {Set<String> owned = const {}}) {
  for (var attempt = 0; attempt < 20; attempt++) {
    final l = _Builder(Random(seed * 31 + attempt), owned).build();
    if (isCompletable(l)) return (level: l, attempts: attempt + 1, fallback: false);
  }
  return (level: generateFlatLevel(seed, owned: owned), attempts: 20, fallback: true);
}

/// The last-resort fallback: an obstacle-free run with food (and maybe a
/// clothing item). Public so tests can check it directly.
Level generateFlatLevel(int seed, {Set<String> owned = const {}}) =>
    _Builder(Random(seed), owned, flat: true).build();

class _Builder {
  final Random rng;
  final Set<String> owned;
  final bool flat;
  late int width;
  late List<Tile> cells;
  final slots = <(int, int)>[]; // candidate pickup cells
  final alcoves = <(int, int)>[];
  final enemies = <EnemySpawn>[];

  _Builder(this.rng, this.owned, {this.flat = false});

  void set(int x, int y, Tile t) => cells[y * width + x] = t;
  void block(int x, int h) {
    for (var y = _floorRow - h; y < _floorRow; y++) {
      set(x, y, Tile.solid);
    }
  }

  void slot(int x, int y) => slots.add((x, y));
  void enemy(EnemyKind k, int x, int y) => enemies.add(EnemySpawn(k, x, y));

  Level build() {
    final screens = 10 + rng.nextInt(5);
    width = screens * kScreenTiles;
    cells = List.filled(width * kLevelHeight, Tile.empty);
    for (var x = 0; x < width; x++) {
      set(x, 0, Tile.solid);
      set(x, _floorRow, Tile.solid);
    }
    const start = 6, endPad = 8;
    var x = start;
    if (flat) {
      for (var sx = 9; sx < width - endPad; sx += 8) {
        slot(sx, _floorRow - 1);
      }
    }
    while (!flat && x < width - endPad) {
      final left = width - endPad - x;
      final d = x / width;
      final w = _chunk(x, left, d);
      x += w;
    }
    return Level(
      width: width, height: kLevelHeight, cells: cells,
      spawnTx: 2, spawnTy: _floorRow - 1,
      goalTx: width - 3, goalTy: _floorRow - 1,
      pickups: _pickups(), enemies: enemies,
    );
  }

  /// Writes one chunk at [x]; returns its width (<= [left]).
  int _chunk(int x, int left, double d) {
    // (chunk, weight) with the weights shifting from easy to hard.
    final table = <(int, double)>[
      (0, 3 - 2 * d), // flat
      (1, 4 * d), // gap
      (2, 2), // steps
      (3, 2), // floating platforms
      (4, 3 * d), // wall that needs flight
      (5, 4 * d), // enemy group
      (6, 1.5), // pickup alcove
      (7, 3 * d), // spike strip
    ];
    final total = table.fold<double>(0, (a, e) => a + e.$2);
    var r = rng.nextDouble() * total;
    var kind = 0;
    for (final (k, wgt) in table) {
      r -= wgt;
      if (r <= 0) {
        kind = k;
        break;
      }
    }
    final w = switch (kind) {
      1 => 3 + 2, // 1 margin + gap + 1 margin, gap set below
      2 => 6,
      3 => 10,
      4 => 7,
      5 => 8,
      6 => 5,
      7 => 8,
      _ => 3 + rng.nextInt(4),
    };
    if (w > left) {
      slot(x + left ~/ 2, _floorRow - 1);
      return left;
    }
    switch (kind) {
      case 1:
        final gap = 2 + rng.nextInt(2); // 2..3 tiles
        final gw = gap + 2;
        if (gw > left) break;
        for (var i = 0; i < gap; i++) {
          set(x + 1 + i, _floorRow, Tile.empty);
        }
        slot(x, _floorRow - 1);
        return gw;
      case 2:
        const hs = [1, 2, 2, 1];
        for (var i = 0; i < 4; i++) {
          block(x + 1 + i, hs[i]);
          slot(x + 1 + i, _floorRow - 1 - hs[i]);
        }
      case 3:
        final rows = [8, 6, 8, 9];
        for (var i = 0; i < 3; i++) {
          final px = x + i * 3 + rng.nextInt(2);
          final py = rows[rng.nextInt(rows.length)];
          for (var k = 0; k < 2; k++) {
            set(px + k, py, Tile.platform);
          }
          slot(px, py - 1);
          if (d > 0.3 && rng.nextInt(3) == 0) {
            enemy(EnemyKind.gotita, px + 1, py - 1);
          }
        }
      case 4:
        final h = 5 + rng.nextInt(4); // wall top at row 7..4 (floor row 12)
        block(x + 3, h);
        if (rng.nextBool()) block(x + 4, h - 1);
        slot(x + 1, _floorRow - 1);
        slot(x + 3, _floorRow - 1 - h - 1);
      case 5:
        final n = 1 + (d * 2).floor().clamp(0, 1) + rng.nextInt(2); // 1..3
        for (var i = 0; i < n; i++) {
          final ex = x + 1 + i * 2 + rng.nextInt(2);
          final k = EnemyKind.values[rng.nextInt(3)];
          enemy(k, ex, k == EnemyKind.zumbi ? 6 + rng.nextInt(3) : _floorRow - 1);
        }
        slot(x + 7, _floorRow - 1);
      case 6:
        for (var i = 1; i <= 3; i++) {
          set(x + i, 8, Tile.solid);
        }
        alcoves.add((x + 2, _floorRow - 2));
        slot(x + 2, _floorRow - 2);
        slot(x, _floorRow - 1);
      case 7:
        final n = 2 + rng.nextInt(3);
        for (var i = 0; i < n; i++) {
          set(x + 2 + i, _floorRow - 1, Tile.spike);
        }
        slot(x, _floorRow - 1);
        slot(x + 3 + n, _floorRow - 1);
        if (d > 0.4 && rng.nextBool()) {
          enemy(EnemyKind.saltin, x + 1, _floorRow - 1);
        }
      default:
        slot(x + w ~/ 2, _floorRow - 1);
        if (d > 0.25 && rng.nextInt(3) == 0) {
          enemy(EnemyKind.values[rng.nextInt(2)], x + w - 1, _floorRow - 1);
        }
    }
    return w;
  }

  List<Pickup> _pickups() {
    final out = <Pickup>[];
    final pool = [...slots]..sort((a, b) => a.$1.compareTo(b.$1));
    if (rng.nextBool()) {
      final fresh = kClothesIds.where((c) => !owned.contains(c)).toList();
      final ids = fresh.isEmpty ? kClothesIds : fresh;
      final id = ids[rng.nextInt(ids.length)];
      final src = alcoves.isNotEmpty ? alcoves : pool;
      final at = src[rng.nextInt(src.length)];
      out.add(Pickup(PickupKind.clothing, at.$1, at.$2, clothingId: id));
      pool.removeWhere((s) => (s.$1 - at.$1).abs() < 3);
    }
    final n = 3 + rng.nextInt(3);
    // One food item per equal slice of the remaining slots (spread over the level).
    for (var i = 0; i < n; i++) {
      final lo = pool.length * i ~/ n, hi = pool.length * (i + 1) ~/ n;
      final s = pool[lo + rng.nextInt(max(1, hi - lo))];
      out.add(Pickup(rng.nextBool() ? PickupKind.meal : PickupKind.snack,
          s.$1, s.$2));
    }
    return out;
  }
}
