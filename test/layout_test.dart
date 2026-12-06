import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/pixel.dart';
import 'package:rotapet/scene.dart';

void main() {
  test('every icon centre hits its own icon', () {
    for (var i = 0; i < 8; i++) {
      final (x, y) = iconPos(i);
      expect(iconAt(x + 9.0, y + 9.0), i);
    }
  });
  test('icons, rows and panels fit inside the grid', () {
    for (var i = 0; i < 8; i++) {
      final (x, y) = iconPos(i);
      expect(x + 18 <= kGrid && y + 18 <= kGrid, isTrue);
    }
    for (final y in [...foodRowsY, ...settingsRowsY]) {
      expect(inPanel(120, y.toDouble(), settingsPanelH), isTrue);
    }
  });
  test('row bands do not overlap', () {
    expect(rowAt(settingsRowsY, 120, settingsRowsY[1] - 4.0), 1);
    expect(rowAt(settingsRowsY, 120, settingsRowsY[0] + 7.0), 0);
  });
  test('scene band sits between the bars', () {
    expect(inScene(sceneTop.toDouble()), isTrue);
    expect(inScene(sceneBottom.toDouble()), isFalse);
  });
  test('grid is 240 and pet stands on the floor', () {
    expect(kGrid, 240);
    expect(petGroundY + 48 <= sceneBottom, isTrue);
  });
}
