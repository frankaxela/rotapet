import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/pixel.dart';

void main() {
  test("pixelSafe keeps '='", () {
    expect(pixelSafe('GORRO = CHUCHE'), 'GORRO = CHUCHE');
  });
}
