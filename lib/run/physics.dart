// Pet physics for the side-scrolling run: walk, jump, puff up and fly, exhale.
// Pure Dart (dart:math only), one call = one 30 fps frame. Units: art px and
// px/frame. Mechanics only; all art is original.
import 'dart:math';
import 'level.dart';

/// Hitbox size in art px (the pet sprite is drawn around it).
const double kPetSize = 12;

/// Max jump height in px (grounded jump, A not held).
const double kJumpPx = 40;

/// Gravity in px/frame^2 for a normal (not puffed) pet. With the jump speed
/// below the apex is 39.6 px (~[kJumpPx]) and the jump lasts ~13 frames: quick
/// up, quick down, so it feels snappy rather than floaty.
const double kGravity = 2.0;
const double kJumpVy = -11.6;

/// Terminal fall speed, normal (24 px = 1.5 tiles per frame is too fast; 11
/// stays below one tile per frame so collision never tunnels).
const double kFallMax = 11;

/// Puffed: light gravity, slow fall (a gentle ~75 px/s sink).
const double kPuffGravity = 0.5;
const double kPuffFallMax = 2.5;

/// Each flap sets vy to this (up) unless the pet already rises faster (a flap
/// never slows an ascent). With [kPuffGravity] one flap rises ~14 px,
/// so you tap A repeatedly to climb: slow, deliberate, unlimited.
const double kFlapVy = -3.5;

const double kWalkSpeed = 4.0; // px/frame = 120 px/s
const double kPuffSpeed = 2.5; // puffed is slower sideways

/// Frames after leaving a ledge in which A still makes a normal jump.
const int kCoyoteFrames = 3;

class RunInput {
  bool left, right;

  /// Fresh presses: true for exactly one frame, never while merely held.
  bool aPressed, bPressed;
  RunInput({
    this.left = false,
    this.right = false,
    this.aPressed = false,
    this.bPressed = false,
  });
}

/// (x, y) is the TOP-LEFT of the 12x12 hitbox, in art px from the level's
/// top-left corner.
class RunPet {
  double x, y, vx, vy;
  bool puffed, onGround, facingLeft;

  /// Frames of jump grace left after leaving the ground (internal).
  int coyote;

  RunPet({
    this.x = 0,
    this.y = 0,
    this.vx = 0,
    this.vy = 0,
    this.puffed = false,
    this.onGround = false,
    this.facingLeft = false,
    this.coyote = 0,
  });

  /// Standing on the floor of the level's spawn tile, horizontally centred.
  factory RunPet.spawn(Level l) => RunPet(
        x: l.spawnTx * tile + (tile - kPetSize) / 2,
        y: l.spawnTy * tile + tile - kPetSize,
        onGround: true,
        coyote: kCoyoteFrames,
      );
}

enum PetEvent { jumped, flapped, exhaled, landed, fellInPit, touchedSpike }

const double _eps = 0.001;

int _tileOf(double v) => (v / tile).floor();

/// Advances the pet one frame. Returns the events that happened.
List<PetEvent> stepPet(RunPet p, RunInput i, Level l) {
  final events = <PetEvent>[];
  final wasOnGround = p.onGround;
  final wasBelow = p.y >= l.height * tile;

  // Horizontal input: instant response, no acceleration.
  final dir = (i.right ? 1 : 0) - (i.left ? 1 : 0);
  if (dir != 0) p.facingLeft = dir < 0;
  p.vx = dir * (p.puffed ? kPuffSpeed : kWalkSpeed);

  // Actions.
  if (i.aPressed) {
    if (!p.puffed && (p.onGround || p.coyote > 0)) {
      p.vy = kJumpVy;
      p.onGround = false;
      p.coyote = 0;
      events.add(PetEvent.jumped);
    } else if (!p.onGround) {
      p.puffed = true;
      p.vy = min(p.vy, kFlapVy); // a flap never slows an ascent
      events.add(PetEvent.flapped);
    }
  } else if (i.bPressed && p.puffed) {
    p.puffed = false;
    events.add(PetEvent.exhaled);
  }

  _moveX(p, l);
  _moveY(p, l);

  // Gravity after moving, so the jump apex is the sum of the speeds.
  // Puffed gravity only once the rise is no faster than a flap; a faster
  // (jump) ascent keeps the normal gravity so it is never stretched.
  final light = p.puffed && p.vy >= kFlapVy;
  p.vy = min(p.vy + (light ? kPuffGravity : kGravity),
      p.puffed ? kPuffFallMax : kFallMax);

  if (p.onGround) {
    p.coyote = kCoyoteFrames;
    p.puffed = false;
    if (!wasOnGround) events.add(PetEvent.landed);
  } else if (p.coyote > 0) {
    p.coyote--;
  }

  if (_touchesSpike(p, l)) events.add(PetEvent.touchedSpike);
  if (!wasBelow && p.y >= l.height * tile) events.add(PetEvent.fellInPit);
  return events;
}

void _moveX(RunPet p, Level l) {
  if (p.vx == 0) return;
  p.x += p.vx;
  final top = _tileOf(p.y), bottom = _tileOf(p.y + kPetSize - _eps);
  final left = _tileOf(p.x), right = _tileOf(p.x + kPetSize - _eps);
  final tx = p.vx > 0 ? right : left;
  for (var ty = top; ty <= bottom; ty++) {
    if (l.at(tx, ty) == Tile.solid) {
      p.x = p.vx > 0 ? tx * tile - kPetSize : (tx + 1) * tile.toDouble();
      p.vx = 0;
      return;
    }
  }
}

void _moveY(RunPet p, Level l) {
  final prevBottom = p.y + kPetSize;
  p.y += p.vy;
  p.onGround = false;
  final left = _tileOf(p.x), right = _tileOf(p.x + kPetSize - _eps);
  if (p.vy > 0) {
    final ty = _tileOf(p.y + kPetSize - _eps);
    for (var tx = left; tx <= right; tx++) {
      final t = l.at(tx, ty);
      final lands = t == Tile.solid ||
          (t == Tile.platform && prevBottom <= ty * tile + _eps);
      if (lands) {
        p.y = ty * tile - kPetSize;
        p.vy = 0;
        p.onGround = true;
        return;
      }
    }
  } else if (p.vy < 0) {
    final ty = _tileOf(p.y);
    for (var tx = left; tx <= right; tx++) {
      if (l.at(tx, ty) == Tile.solid) {
        p.y = (ty + 1) * tile.toDouble();
        p.vy = 0;
        return;
      }
    }
  }
}

bool _touchesSpike(RunPet p, Level l) {
  for (var ty = _tileOf(p.y); ty <= _tileOf(p.y + kPetSize - _eps); ty++) {
    for (var tx = _tileOf(p.x); tx <= _tileOf(p.x + kPetSize - _eps); tx++) {
      // The spikes only fill the bottom half of their tile.
      if (l.at(tx, ty) == Tile.spike && p.y + kPetSize > ty * tile + tile / 2) {
        return true;
      }
    }
  }
  return false;
}
