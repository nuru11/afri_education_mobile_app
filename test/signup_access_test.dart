import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_academy/components/ui/signup_access.dart';
import 'package:vector_academy/flavors/flavor_config.dart';

void main() {
  final initialValue = FlavorConfig.signupAllowed;
  late bool serverAllows;
  late bool online;

  setUp(() {
    serverAllows = true;
    online = true;
    FlavorConfig.signupAllowed = true;
    SignupAccess.refresh = () async {
      if (!online) return false;
      FlavorConfig.signupAllowed = serverAllows;
      return true;
    };
  });

  Widget button() => SignupAccess(
    builder: (_) =>
        FlavorConfig.signupAllowed ? const Text('Sign Up') : const Text('-'),
  );

  Widget app() => MaterialApp(home: Column(children: [button(), button()]));

  test('signup is hidden until the server confirms it', () {
    expect(initialValue, isFalse);
  });

  testWidgets('stays hidden while offline, then appears', (tester) async {
    FlavorConfig.signupAllowed = false;
    online = false;
    await tester.pumpWidget(app());
    await tester.pump(SignupAccess.retryDelay);
    expect(find.text('Sign Up'), findsNothing);

    online = true;
    await tester.pump(SignupAccess.retryDelay);
    await tester.pump();
    expect(find.text('Sign Up'), findsNWidgets(2));
  });

  testWidgets('hides a stale button as soon as it is shown', (tester) async {
    serverAllows = false;
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Sign Up'), findsNothing);
  });

  testWidgets('follows the country when the app is reopened', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Sign Up'), findsNWidgets(2));

    Future<void> reopen() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    serverAllows = false;
    await reopen();
    expect(find.text('Sign Up'), findsNothing);

    serverAllows = true;
    await reopen();
    expect(find.text('Sign Up'), findsNWidgets(2));
  });
}
