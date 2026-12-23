import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_academy/components/ui/signup_access.dart';
import 'package:vector_academy/flavors/flavor_config.dart';

void main() {
  late bool serverAllows;
  late int requests;

  setUp(() {
    serverAllows = true;
    requests = 0;
    FlavorConfig.signupAllowed = true;
    SignupAccess.refresh = () async {
      requests++;
      FlavorConfig.signupAllowed = serverAllows;
    };
  });

  Widget button() => SignupAccess(
    builder: (_) =>
        FlavorConfig.signupAllowed ? const Text('Sign Up') : const Text('-'),
  );

  Widget app() => MaterialApp(home: Column(children: [button(), button()]));

  testWidgets('hides a stale button as soon as it is shown', (tester) async {
    serverAllows = false;
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Sign Up'), findsNothing);
    expect(requests, 1);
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
