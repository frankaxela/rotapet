import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/scene.dart';

void main() {
  test('hop arc goes up 16 px and lands', () {
    expect(hopOffset(0), 0);
    expect(hopOffset(hopFrames ~/ 2), -16);
    expect(hopOffset(hopFrames), 0);
    expect(hopOffset(hopFrames + 5), 0);
    for (var f = 0; f <= hopFrames; f++) {
      expect(hopOffset(f) <= 0, isTrue);
    }
  });

  test('hop offset is 0 for negative frames', () {
    expect(hopOffset(-3), 0);
  });
}
