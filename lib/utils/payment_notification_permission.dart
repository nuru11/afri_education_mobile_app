import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_academy/services/notification_service.dart';
import 'package:vector_academy/utils/utils.dart';

/// Asks for notification access after a receipt upload, so the student hears
/// when the payment is approved.
class PaymentNotificationPermission {
  PaymentNotificationPermission._();

  static bool _asking = false;

  /// Waits for the screen change after upload, then prompts if notifications
  /// are off. Does nothing when they are already allowed.
  static Future<void> askAfterReceiptUpload() async {
    if (_asking || !Get.isRegistered<LocalNotificationService>()) return;
    _asking = true;
    try {
      await Future.delayed(const Duration(milliseconds: 600));
      final notif = Get.find<LocalNotificationService>();
      if (await notif.isNotificationAllowed()) return;

      final allow = await _ask(
        title: 'Get notified when approved',
        message:
            'Turn on notifications so we can tell you as soon as your payment '
            'is approved and the course is ready to use.',
        confirmLabel: 'Turn on',
      );
      if (!allow) return;

      await notif.ensureNotificationPermission();
      if (await notif.isNotificationAllowed()) return;

      final openSettings = await _ask(
        title: 'Notifications are off',
        message:
            'Open settings and allow notifications for this app so we can tell '
            'you when your payment is approved.',
        confirmLabel: 'Open settings',
      );
      if (openSettings) await openAppSettings();
    } catch (e) {
      logger.e('Payment notification permission prompt failed: $e');
    } finally {
      _asking = false;
    }
  }

  static Future<bool> _ask({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final ctx = Get.overlayContext ?? Get.context;
    if (ctx == null || !ctx.mounted) return false;
    final result = await showDialog<bool>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
