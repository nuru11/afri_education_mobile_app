import 'package:vector_academy/models/models.dart';
import 'package:hive_flutter/hive_flutter.dart';

class NotificationStorage {
  static const String key = 'notifications';
  static const String announcedKey = 'announced_ids';

  static Box<List<dynamic>>? _box;

  static Future<void> init() async {
    await _openBox();
  }

  /// Opens the box on first use, so nothing is lost if [init] was skipped.
  static Future<Box<List<dynamic>>> _openBox() async {
    final box = _box;
    if (box != null && box.isOpen) return box;
    final adapter = NotificationTypeAdapter();
    if (!Hive.isAdapterRegistered(adapter.typeId)) {
      Hive.registerAdapter<Notification>(adapter);
    }
    _box = Hive.isBoxOpen(key)
        ? Hive.box<List<dynamic>>(key)
        : await Hive.openBox<List<dynamic>>(key);
    return _box!;
  }

  Future<List<Notification>> getNotifications() async {
    final box = await _openBox();
    final notifications = box.get(key) ?? [];
    return notifications.cast<Notification>();
  }

  Future<void> setAsRead(int id) async {
    final box = await _openBox();
    final notifications = box.get(key) ?? [];
    final index = notifications.indexWhere((element) => element.id == id);
    if (index == -1) return;
    notifications[index].isRead = true;
    await box.put(key, notifications);
  }

  Future<void> setNotifications(List<Notification> notifications) async {
    final box = await _openBox();
    await box.put(key, notifications);
  }

  /// Notifications already shown as an alert on this phone.
  Future<Set<int>> getAnnouncedIds() async {
    final box = await _openBox();
    final ids = box.get(announcedKey) ?? [];
    return ids.cast<int>().toSet();
  }

  Future<void> addAnnouncedIds(Iterable<int> ids) async {
    final box = await _openBox();
    final announced = await getAnnouncedIds()..addAll(ids);
    await box.put(announcedKey, announced.toList());
  }
}
