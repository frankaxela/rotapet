import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/run/level.dart';
import 'package:rotapet/run/physics.dart';
import 'package:rotapet/run/run_game.dart';
import 'package:rotapet/run/run_session.dart';

/// Any rotation other than the run's (the RG Rotate closed: pet screen).
const away = kRunRotation == 0 ? 1 : 0;

RunSession _session({bool canPlay = true}) =>
    RunSession(canPlay: canPlay, seed: 7, reason: 'ESTA DURMIENDO');

/// Ticks through the intro so the game is playing.
RunSession _playing() {
  final s = _session();
  for (var i = 0; i < kIntroFrames; i++) {
    s.tick(RunInput());
  }
  expect(s.game!.phase, RunPhase.playing);
  return s;
}

/// Puts the pet on the goal tile and ticks once: the game is won.
void _win(RunSession s) {
  final g = s.game!;
  g.pet
    ..x = g.level.goalTx * tile + 2.0
    ..y = g.level.goalTy * tile + 4.0;
  s.tick(RunInput());
  expect(g.phase, RunPhase.won);
}

void main() {
  test('swivel away while playing = loss sent once', () {
    final s = _playing();
    s.onRotation(away);
    final r = s.takeOutcome();
    expect(r, isNotNull);
    expect(r!.won, isFalse);
    expect(r.meals, 0);
    expect(r.clothes, isEmpty);
    expect(s.takeOutcome(), isNull);
    expect(s.active, isFalse);
    expect(s.closed, isTrue);
    s.onRotation(away);
    expect(s.takeOutcome(), isNull);
  });

  test('the run rotation itself keeps the run going', () {
    final s = _playing();
    s.onRotation(kRunRotation);
    expect(s.active, isTrue);
    expect(s.closed, isFalse);
    expect(s.takeOutcome(), isNull);
  });

  test('swivel away during the intro sends nothing', () {
    final s = _session();
    s.tick(RunInput());
    expect(s.game!.phase, RunPhase.intro);
    s.onRotation(away);
    expect(s.takeOutcome(), isNull);
    expect(s.active, isFalse);
    expect(s.closed, isTrue);
  });

  test('swivel away on the result screen does not resend', () {
    final s = _playing();
    _win(s);
    expect(s.active, isFalse);
    expect(s.closed, isFalse, reason: 'the result screen is still showing');
    final r = s.takeOutcome();
    expect(r, isNotNull);
    expect(r!.won, isTrue);
    expect(s.takeOutcome(), isNull);
    s.onRotation(away);
    expect(s.takeOutcome(), isNull);
    expect(s.closed, isTrue);
  });

  test('the outcome waits for takeOutcome even if the screen swivels first', () {
    final s = _playing();
    _win(s);
    final ended = s.game!.result!;
    s.onRotation(away); // before anyone took it: still the game's own result
    final r = s.takeOutcome();
    expect(r, same(ended));
    expect(s.takeOutcome(), isNull);
  });

  test('hidden mid-run pauses; shown at the run rotation resumes', () {
    final s = _playing();
    s.onHidden();
    expect(s.paused, isTrue);
    final f = s.game!.frame;
    s.tick(RunInput(right: true));
    expect(s.game!.frame, f, reason: 'a paused session does not advance');
    s.onShown(kRunRotation);
    expect(s.paused, isFalse);
    expect(s.game!.phase, RunPhase.playing);
    expect(s.takeOutcome(), isNull);
    s.tick(RunInput());
    expect(s.game!.frame, f + 1);
  });

  test('hidden mid-run, shown away = loss', () {
    final s = _playing();
    s.onHidden();
    s.onShown(away);
    final r = s.takeOutcome();
    expect(r, isNotNull);
    expect(r!.won, isFalse);
    expect(s.takeOutcome(), isNull);
    expect(s.closed, isTrue);
  });

  test('Start pauses and resumes; swivel while paused is still a loss', () {
    final s = _playing();
    s.togglePause();
    expect(s.paused, isTrue);
    s.togglePause();
    expect(s.paused, isFalse);
    s.togglePause();
    s.onRotation(away);
    expect(s.takeOutcome()!.won, isFalse);
  });

  test('cannot play → refusal, no game', () {
    final s = _session(canPlay: false);
    expect(s.refusal, 'NO PUEDE SALIR: ESTA DURMIENDO');
    expect(s.game, isNull);
    expect(s.active, isFalse);
    expect(s.tick(RunInput(aPressed: true)), isEmpty);
    s.onRotation(away);
    expect(s.takeOutcome(), isNull);
    expect(s.closed, isTrue);
  });

  test('refusal reasons, most final first', () {
    expect(runRefusal(dead: true, egg: true, asleep: true, sick: true), 'HA MUERTO');
    expect(runRefusal(dead: false, egg: true, asleep: false, sick: false), 'ES UN HUEVO');
    expect(runRefusal(dead: false, egg: false, asleep: true, sick: true), 'ESTA DURMIENDO');
    expect(runRefusal(dead: false, egg: false, asleep: false, sick: true), 'ESTA ENFERMO');
    expect(runRefusal(dead: false, egg: false, asleep: false, sick: false), isNull);
  });

  test('confirm closes the result screen and the refusal panel, not a live run', () {
    final s = _playing();
    s.confirm();
    expect(s.closed, isFalse);
    _win(s);
    for (var i = 0; i < kResultLockFrames; i++) {
      s.tick(RunInput());
    }
    s.confirm();
    expect(s.closed, isTrue);
    final r = _session(canPlay: false)..confirm();
    expect(r.closed, isTrue);
  });

  test('confirm right after the end is ignored; after kResultLockFrames ticks it closes', () {
    final s = _playing();
    _win(s);
    s.confirm();
    expect(s.closed, isFalse);
    for (var i = 0; i < kResultLockFrames - 1; i++) {
      s.tick(RunInput());
    }
    s.confirm();
    expect(s.closed, isFalse);
    s.tick(RunInput());
    s.confirm();
    expect(s.closed, isTrue);
  });

  test('the accepted answer is remembered for the result screen', () {
    final s = _playing();
    expect(s.accepted, isNull);
    s.onRotation(away);
    s.takeOutcome();
    s.accepted = false;
    expect(s.accepted, isFalse);
  });
}
