import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vector_academy/flavors/flavor_config.dart';
import 'package:vector_academy/services/auth.dart';
import 'package:vector_academy/utils/constants/constants.dart';
import 'package:vector_academy/utils/home_tab_controllers.dart';
import 'package:vector_academy/utils/storages/config.dart';
import 'package:vector_academy/views/views.dart';

const String authReturnRouteKey = 'returnRoute';
const String authCheckoutArgsKey = 'checkoutArgs';
const String giftPhoneArgKey = 'giftPhone';
const String lockRecipientArgKey = 'lockRecipient';

bool get isCurrentUserAuthenticated =>
    Get.isRegistered<AuthService>() &&
    Get.find<AuthService>().isAuthenticated;

const String loginToUnlockLabel = 'Login to unlock';
const IconData loginToUnlockIcon = Icons.login_rounded;

IconData lockedAccessIcon({IconData lockedIcon = Icons.lock}) {
  return isCurrentUserAuthenticated ? lockedIcon : loginToUnlockIcon;
}

String lockedAccessLabel(String loggedInLabel) {
  return isCurrentUserAuthenticated ? loggedInLabel : loginToUnlockLabel;
}

String lockedAccessBadgeLabel({String loggedInLabel = 'LOCKED'}) {
  return isCurrentUserAuthenticated ? loggedInLabel : 'LOGIN';
}

void showLockedAccessSnackbar({
  required String title,
  required String message,
  Color? backgroundColor,
  Color? colorText,
  SnackPosition snackPosition = SnackPosition.BOTTOM,
}) {
  if (!isCurrentUserAuthenticated) {
    Get.snackbar(
      'Login required',
      loginToUnlockLabel,
      backgroundColor: backgroundColor ?? Colors.orange,
      colorText: colorText ?? Colors.white,
      snackPosition: snackPosition,
    );
    requireAuth();
    return;
  }

  Get.snackbar(
    title,
    message,
    backgroundColor: backgroundColor,
    colorText: colorText,
    snackPosition: snackPosition,
  );
}

String get startupRoute {
  if (FlavorConfig.supportsParentMode) {
    final audience = ConfigPreference.getAppAudience();
    if (audience == null && FlavorConfig.canStartParentMode) {
      return VIEWS.audience.path;
    }
    if (audience == AppAudience.parent) {
      return VIEWS.home.path;
    }
  }
  if (is_ios && !isCurrentUserAuthenticated) {
    return VIEWS.login.path;
  }
  return VIEWS.home.path;
}

void openParentRegistration({bool replace = false}) {
  final arguments = {authReturnRouteKey: VIEWS.home.path};
  if (replace) {
    Get.offAllNamed(VIEWS.register.path, arguments: arguments);
  } else {
    Get.toNamed(VIEWS.register.path, arguments: arguments);
  }
}

void openLockedGiftCheckout(String phone) {
  Get.toNamed(
    VIEWS.payments.path,
    arguments: {
      giftPhoneArgKey: phone,
      lockRecipientArgKey: true,
    },
  );
}

void goToStartupRoute() {
  final route = startupRoute;
  if (route == VIEWS.login.path || route == VIEWS.audience.path) {
    Get.offAllNamed(route);
    Future.microtask(clearHomeTabControllers);
    return;
  }

  Get.offAll(() => const Scaffold(body: SizedBox.shrink()));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    clearHomeTabControllers();
    Get.offAllNamed(VIEWS.home.path);
  });
}

bool requireAuth({
  String? returnRoute,
  Map<String, dynamic>? returnArgs,
  bool replace = false,
}) {
  if (Get.isRegistered<AuthService>() &&
      Get.find<AuthService>().isAuthenticated) {
    return true;
  }

  final arguments = {
    authReturnRouteKey: returnRoute,
    authCheckoutArgsKey: returnArgs,
  };
  if (replace) {
    Get.offNamed(VIEWS.login.path, arguments: arguments);
  } else {
    Get.toNamed(VIEWS.login.path, arguments: arguments);
  }
  return false;
}

bool requireAuthForPurchase({
  Map<String, dynamic>? checkoutArgs,
  bool replace = false,
}) {
  return requireAuth(
    returnRoute: VIEWS.payments.path,
    returnArgs: checkoutArgs,
    replace: replace,
  );
}

Map<String, dynamic>? captureAuthRedirectArgs([dynamic rawArgs]) {
  final args = rawArgs ?? Get.arguments;
  if (args is Map) {
    return Map<String, dynamic>.from(args);
  }
  return null;
}

void navigateAfterAuth([Map<String, dynamic>? redirectArgs]) {
  clearHomeTabControllers();
  Get.offAllNamed(VIEWS.home.path);
}
