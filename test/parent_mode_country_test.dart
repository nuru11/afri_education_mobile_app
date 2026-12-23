import 'package:flutter_test/flutter_test.dart';
import 'package:vector_academy/flavors/flavor_config.dart';

void main() {
  tearDown(() {
    FlavorConfig.signupAllowedNotifier.value = null;
    FlavorConfig.remoteParentModeEnabled = null;
  });

  test('country unknown: linked parents keep it, buttons stay hidden', () {
    expect(FlavorConfig.supportsParentMode, isTrue);
    expect(FlavorConfig.canStartParentMode, isFalse);
  });

  test('outside Ethiopia: parent mode is off', () {
    FlavorConfig.signupAllowed = false;
    expect(FlavorConfig.supportsParentMode, isFalse);
    expect(FlavorConfig.canStartParentMode, isFalse);
  });

  test('in Ethiopia: parent mode is on', () {
    FlavorConfig.signupAllowed = true;
    expect(FlavorConfig.supportsParentMode, isTrue);
    expect(FlavorConfig.canStartParentMode, isTrue);
  });

  test('the admin switch still turns it off in Ethiopia', () {
    FlavorConfig.signupAllowed = true;
    FlavorConfig.remoteParentModeEnabled = false;
    expect(FlavorConfig.canStartParentMode, isFalse);
  });
}
