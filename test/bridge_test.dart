import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rotapet/bridge.dart';
import 'package:rotapet/run/run_game.dart';
import 'package:rotapet/run/run_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('runFinished completes with false when the platform call throws', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('rotapet/commands'), (call) async {
      throw PlatformException(code: 'boom');
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('rotapet/commands'), null));
    expect(await PetBridge().runFinished(const RunResult(won: true)), isFalse);
  });

  test('runFinished completes with false when the plugin is missing', () async {
    expect(await PetBridge().runFinished(const RunResult(won: false)), isFalse);
  });

  test('an empty snapshot has an unknown rotation, never the run rotation', () {
    expect(PetView(const {}).screenRotation, isNot(kRunRotation));
    expect(PetView(const {}).screenRotation, -1);
  });
}
