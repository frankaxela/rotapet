import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/daytime.dart';

void main() {
  test('phase boundaries', () {
    expect(phaseAt(5), DayPhase.night);
    expect(phaseAt(6), DayPhase.sunrise);
    expect(phaseAt(7), DayPhase.sunrise);
    expect(phaseAt(8), DayPhase.day);
    expect(phaseAt(18), DayPhase.day);
    expect(phaseAt(19), DayPhase.sunset);
    expect(phaseAt(20), DayPhase.sunset);
    expect(phaseAt(21), DayPhase.night);
    expect(phaseAt(0), DayPhase.night);
    expect(phaseAt(23), DayPhase.night);
  });
}
