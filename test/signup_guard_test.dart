import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/utils/signup_guard.dart';
import 'package:vector_academy/views/views.dart';

void main() {
  Widget app() => GetMaterialApp(
    initialRoute: '/start',
    getPages: [
      GetPage(name: '/start', page: () => const Text('start')),
      GetPage(name: VIEWS.login.path, page: () => const Text('login screen')),
      GetPage(
        name: VIEWS.register.path,
        page: () => const Text('register screen'),
        middlewares: [SignupGuard()],
      ),
    ],
  );

  tearDown(() {
    FlavorConfig.signupAllowed = true;
    Get.reset();
  });

  testWidgets('register opens when signup is allowed', (tester) async {
    FlavorConfig.signupAllowed = true;
    await tester.pumpWidget(app());
    Get.toNamed(VIEWS.register.path);
    await tester.pumpAndSettle();
    expect(find.text('register screen'), findsOneWidget);
  });

  testWidgets('register redirects to login when blocked', (tester) async {
    FlavorConfig.signupAllowed = false;
    await tester.pumpWidget(app());
    Get.toNamed(VIEWS.register.path);
    await tester.pumpAndSettle();
    expect(find.text('register screen'), findsNothing);
    expect(find.text('login screen'), findsOneWidget);
  });
}
