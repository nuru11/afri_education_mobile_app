import 'package:vector_academy/models/models.dart';
import 'package:hive_flutter/hive_flutter.dart';

class NotificationStorage {
  static const String key = 'notifications';
  static const String announcedKey = 'announced_ids';

  static Box<List<dynamic>>? _box;

  static Future<void> init() async {
    Hive.registerAdapter<Notification>(NotificationTypeAdapter());
    if (!Hive.isBoxOpen(key)) {
      _box = await Hive.openBox<List<dynamic>>(key);
    } else {
      _box = Hive.box<List<dynamic>>(key);
    }
  }

  Future<List<Notification>> getNotifications() async {
    final notifications = _box?.get(key) ?? [];
    return notifications.cast<Notification>();
  }

  Future<void> setAsRead(int id) async {
    final notifications = _box?.get(key) ?? [];
    notifications.firstWhere((element) => element.id == id).isRead = true;
    _box?.put(key, notifications);
  }

  Future<void> setNotifications(List<Notification> notifications) async {
    _box?.put(key, notifications);
  }

  /// Notifications already shown as an alert on this phone.
  Future<Set<int>> getAnnouncedIds() async {
    final ids = _box?.get(announcedKey) ?? [];
    return ids.cast<int>().toSet();
  }

  Future<void> addAnnouncedIds(Iterable<int> ids) async {
    final announced = await getAnnouncedIds()..addAll(ids);
    await _box?.put(announcedKey, announced.toList());
  }
}
