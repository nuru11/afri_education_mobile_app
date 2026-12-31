import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';
import 'package:vector_academy/controllers/misc/notifications_controller.dart';
import 'package:vector_academy/services/api/device.dart';
import 'package:vector_academy/services/auth.dart';
import 'package:vector_academy/utils/utils.dart';

/// Firebase push, so approvals reach the student while the app is closed.
///
/// The phone shows pushes itself when the app is in the background or closed.
/// Without google-services.json / GoogleService-Info.plist, push stays off
/// and the app falls back to checking while it is open.
///
/// Uses the FCM token API. firebase_messaging 17 deprecates it in favour of
/// opt-in installation-id registration, but tokens stay the default on
/// Android and iOS and are what the server sends to.
// ignore_for_file: deprecated_member_use
class PushService {
  PushService._();

  static bool _ready = false;
  static String? _registeredKey;

  /// True once this phone's push token is saved on the server for the
  /// signed-in user. The server then delivers the system notification.
  static bool get deliversInBackground => _registeredKey != null;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      logger.w('Firebase is not configured; push notifications are off: $e');
      return;
    }
    _ready = true;

    final messaging = FirebaseMessaging.instance;
    messaging.onTokenRefresh.listen(_register);
    FirebaseMessaging.onMessage.listen((_) => _refreshNotifications());
    FirebaseMessaging.onMessageOpenedApp.listen((_) => _refreshNotifications());

    // Login sends the token; logout drops it so the next user gets their own.
    ever(Get.find<AuthService>().user, (_) => syncToken());
    unawaited(syncToken());
  }

  static Future<void> syncToken() async {
    if (!_ready) return;
    final messaging = FirebaseMessaging.instance;
    try {
      if (!Get.find<AuthService>().isAuthenticated) {
        if (_registeredKey != null) {
          _registeredKey = null;
          await messaging.deleteToken();
        }
        return;
      }
      final token = await messaging.getToken();
      if (token != null) await _register(token);
    } catch (e) {
      logger.w('Could not sync push token: $e');
    }
  }

  static Future<void> _register(String token) async {
    final auth = Get.find<AuthService>();
    final user = auth.user.value;
    if (user == null || !auth.isAuthenticated) return;
    final key = '${user.phoneNumber}:$token';
    if (key == _registeredKey) return;
    try {
      await DeviceService().registerDevice(user.phoneNumber, fcmToken: token);
      _registeredKey = key;
    } catch (e) {
      logger.w('Could not save push token: $e');
    }
  }

  /// A push arrived or was tapped: reload so the app shows it and unlocks.
  static void _refreshNotifications() {
    if (Get.isRegistered<NotificationsController>()) {
      Get.find<NotificationsController>().loadNotifications(silent: true);
    }
  }
}
