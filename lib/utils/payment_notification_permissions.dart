import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_academy/components/ui/dialog/payment_notification_permission_dialogs.dart';
import 'package:vector_academy/services/notification_service.dart';
import 'package:vector_academy/utils/utils.dart';

/// Asks for notifications after a receipt upload so the approval can reach
/// the student when the app is closed.
class PaymentNotificationPermissions {
  PaymentNotificationPermissions._();

  /// Prompts only while notifications are off; does nothing otherwise.
  static Future<void> promptAfterReceiptUpload() async {
    try {
      if (!Get.isRegistered<LocalNotificationService>()) return;
      final notif = Get.find<LocalNotificationService>();
      if (await notif.isNotificationAllowed()) return;

      var ctx = Get.overlayContext ?? Get.context;
      if (ctx == null || !ctx.mounted) return;
      final proceed =
          await PaymentNotificationPermissionDialogs.showNotificationRationale(
            ctx,
          );
      if (!proceed) return;

      final granted = await notif.ensureNotificationPermission();
      if (granted || await notif.isNotificationAllowed()) return;

      ctx = Get.overlayContext ?? Get.context;
      if (ctx == null || !ctx.mounted) return;
      final openSettings =
          await PaymentNotificationPermissionDialogs.showNotificationSettingsPrompt(
            ctx,
          );
      if (openSettings) {
        await openAppSettings();
      }
    } catch (e) {
      logger.w('Payment notification prompt failed: $e');
    }
  }
}
