import 'dart:async';

import 'package:get/get.dart';
import 'package:vector_academy/controllers/home/home_dashboard_controller.dart';
import 'package:vector_academy/controllers/misc/payment_controller.dart';
import 'package:vector_academy/models/models.dart';
import 'package:vector_academy/utils/storages/notification.dart';
import 'package:vector_academy/services/services.dart';
import 'package:vector_academy/services/push_service.dart';
import 'package:vector_academy/utils/utils.dart';

class NotificationsController extends GetxController {
  /// Approvals older than this are listed but not announced again, so a new
  /// login does not replay old alerts.
  static const Duration _announceWindow = Duration(days: 2);
  static const Duration _refreshInterval = Duration(minutes: 2);

  List<Notification> _notifications = [];
  List<Notification> get notifications => _notifications;

  final NotificationStorage _notificationStorage = NotificationStorage();
  final NotificationService _notificationService = NotificationService();
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  int _unreadCount = 0;
  int get unreadCount => _unreadCount;

  Timer? _refreshTimer;

  /// Guards against two overlapping refreshes alerting the same approval.
  static final Set<int> _announcedThisRun = <int>{};

  @override
  void onInit() {
    super.onInit();
    loadNotifications();
    _refreshTimer = Timer.periodic(
      _refreshInterval,
      (_) => loadNotifications(silent: true),
    );
  }

  @override
  void onClose() {
    _refreshTimer?.cancel();
    super.onClose();
  }

  Future<void> loadNotifications({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      update();
    }

    if (!isCurrentUserAuthenticated) {
      _notifications = [];
      _unreadCount = 0;
      _isLoading = false;
      update();
      return;
    }

    try {
      final fresh = await _notificationService.getNotifications();
      // Read state is kept on this phone, so carry it over the server copy.
      final stored = await _notificationStorage.getNotifications();
      final readIds = stored.where((n) => n.isRead).map((n) => n.id).toSet();
      for (final notification in fresh) {
        if (readIds.contains(notification.id)) notification.isRead = true;
      }
      _notifications = fresh;

      _unreadCount = _notifications.where((n) => !n.isRead).length;
      await _notificationStorage.setNotifications(_notifications);
      await _announcePaymentApprovals();
    } catch (e) {
      logger.e(e);
      if (!silent) Get.snackbar('Error', 'Failed to load notifications');
    } finally {
      _isLoading = false;
      update();
    }
  }

  /// Alert the student once per approved payment and reload what it unlocked.
  Future<void> _announcePaymentApprovals() async {
    final announced = await _notificationStorage.getAnnouncedIds();
    final cutoff = DateTime.now().subtract(_announceWindow);
    final approvals = _notifications
        .where(
          (n) =>
              n.type == 'payment' &&
              !n.isRead &&
              !announced.contains(n.id) &&
              !_announcedThisRun.contains(n.id) &&
              n.createdAt.isAfter(cutoff),
        )
        .toList();
    if (approvals.isEmpty) return;

    _announcedThisRun.addAll(approvals.map((n) => n.id));
    await _notificationStorage.addAnnouncedIds(approvals.map((n) => n.id));

    final latest = approvals.first;
    AppSnackbar.showSuccess(
      latest.title,
      latest.message,
      duration: const Duration(seconds: 6),
    );
    // With push on, the server already put it in the notification tray.
    if (!PushService.deliversInBackground &&
        Get.isRegistered<LocalNotificationService>()) {
      final local = Get.find<LocalNotificationService>();
      for (final approval in approvals) {
        await local.showPaymentApproved(
          notificationId: approval.id,
          title: approval.title,
          body: approval.message,
        );
      }
    }
    await _refreshUnlockedAccess();
  }

  Future<void> _refreshUnlockedAccess() async {
    try {
      if (Get.isRegistered<PremiumService>()) {
        await Get.find<PremiumService>().refreshFromServer();
      }
      if (Get.isRegistered<HomeDashboardController>()) {
        Get.find<HomeDashboardController>().loadSubjects();
      }
      if (Get.isRegistered<PaymentController>()) {
        Get.find<PaymentController>().loadUserPayments();
      }
    } catch (e) {
      logger.e('Failed to refresh access after payment approval: $e');
    }
  }

  void markAsRead(int notificationId) {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1) {
      _notifications[index].isRead = true;
      _unreadCount = _notifications.where((n) => !n.isRead).length;
      _notificationStorage.setAsRead(notificationId);
      update();
    }
  }

  void markAllAsRead() {
    for (var notification in _notifications) {
      notification.isRead = true;
      _notificationStorage.setAsRead(notification.id);
    }
    _unreadCount = 0;
    update();
  }

  void deleteNotification(int notificationId) {
    _notifications.removeWhere((n) => n.id == notificationId);
    _unreadCount = _notifications.where((n) => !n.isRead).length;
    _notificationStorage.setAsRead(notificationId);
    update();
  }

  void clearAllNotifications() {
    _notifications.clear();
    _unreadCount = 0;
    update();
  }
}
