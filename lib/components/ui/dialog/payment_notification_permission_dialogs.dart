import 'package:flutter/material.dart';

/// In-app rationale before asking for notifications after a payment upload.
class PaymentNotificationPermissionDialogs {
  PaymentNotificationPermissionDialogs._();

  /// `true` if the user chose **Turn on** (proceed to OS notification prompt).
  static Future<bool> showNotificationRationale(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Get notified when approved'),
        content: const Text(
          'Turn on notifications so we can tell you as soon as your payment is '
          'approved, even if the app is closed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Turn on'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// `true` if the user chose **Open settings** (app notification settings).
  static Future<bool> showNotificationSettingsPrompt(
    BuildContext context,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enable notifications'),
        content: const Text(
          'Notifications are still off. Open settings to enable them so we can '
          'tell you when your payment is approved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
