import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

class TrialStamp {
  final String kind;
  final int id;

  const TrialStamp(this.kind, this.id);

  String get key => '$kind:$id';

  Map<String, dynamic> toJson() => {'kind': kind, 'id': id};

  factory TrialStamp.fromJson(Map<String, dynamic> json) {
    return TrialStamp(json['kind'] as String, (json['id'] as num).toInt());
  }
}

class TrialPackageClock {
  final int packageId;
  int deadlineUptime;
  int lastUptime;
  final List<int> subjectIds;
  final List<int> examIds;
  final List<TrialStamp> stamps;

  TrialPackageClock({
    required this.packageId,
    required this.deadlineUptime,
    required this.lastUptime,
    required this.subjectIds,
    required this.examIds,
    required this.stamps,
  });

  Map<String, dynamic> toJson() => {
    'package_id': packageId,
    'deadline_uptime': deadlineUptime,
    'last_uptime': lastUptime,
    'subject_ids': subjectIds,
    'exam_ids': examIds,
    'stamps': stamps.map((stamp) => stamp.toJson()).toList(),
  };

  factory TrialPackageClock.fromJson(Map<String, dynamic> json) {
    return TrialPackageClock(
      packageId: (json['package_id'] as num).toInt(),
      deadlineUptime: (json['deadline_uptime'] as num).toInt(),
      lastUptime: (json['last_uptime'] as num).toInt(),
      subjectIds: (json['subject_ids'] as List<dynamic>? ?? const [])
          .map((id) => (id as num).toInt())
          .toList(),
      examIds: (json['exam_ids'] as List<dynamic>? ?? const [])
          .map((id) => (id as num).toInt())
          .toList(),
      stamps: (json['stamps'] as List<dynamic>? ?? const [])
          .map(
            (item) => TrialStamp.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
    );
  }
}

typedef TrialPurge = Future<void> Function(List<TrialStamp> stamps);

/// Counts real time with the phone uptime clock, which ignores date changes.
class TrialAccessStore {
  TrialAccessStore._();

  static const _channel = MethodChannel('vector_academy/trial_clock');
  static const _boxName = 'trialAccess';
  static const _stateKey = 'state';
  static const _rebootSlackMs = 2000;

  static TrialPurge? onPurge;
  static final Set<String> blocked = {};
  static bool rebootPending = false;
  static List<TrialStamp> _pendingPurge = [];

  static Future<int?> uptimeMillis() async {
    try {
      final value = await _channel.invokeMethod<num>('uptimeMillis');
      return value?.toInt();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<Box<String>> _open() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  static Future<List<TrialPackageClock>> _read() async {
    final box = await _open();
    final raw = box.get(_stateKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .map(
          (item) => TrialPackageClock.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  static Future<void> _write(List<TrialPackageClock> packages) async {
    final box = await _open();
    await box.put(
      _stateKey,
      jsonEncode(packages.map((item) => item.toJson()).toList()),
    );
  }

  static void bindPurge(TrialPurge handler) {
    onPurge = handler;
    if (_pendingPurge.isEmpty) return;
    final pending = List<TrialStamp>.from(_pendingPurge);
    _pendingPurge = [];
    handler(pending);
  }

  static bool isBlocked(String kind, int id) => blocked.contains('$kind:$id');

  static Future<void> _purge(List<TrialStamp> stamps) async {
    if (stamps.isEmpty) return;
    for (final stamp in stamps) {
      blocked.add(stamp.key);
    }
    if (onPurge == null) {
      _pendingPurge.addAll(stamps);
      return;
    }
    await onPurge!(stamps);
  }

  /// Header from a response the app already made. Empty list ends the trial.
  static Future<void> applyServerPayload(String header) async {
    final decoded = jsonDecode(header);
    if (decoded is! List) return;
    final uptime = await uptimeMillis();
    final previous = await _read();
    final stampsByPackage = {
      for (final item in previous) item.packageId: item.stamps,
    };
    if (uptime == null) {
      if (decoded.isEmpty) {
        await _purge(previous.expand((item) => item.stamps).toList());
        await _write([]);
      }
      return;
    }

    rebootPending = false;
    final next = <TrialPackageClock>[];
    final seen = <int>{};
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final json = Map<String, dynamic>.from(raw);
      final packageId = (json['package_id'] as num).toInt();
      seen.add(packageId);
      final seconds = (json['seconds_remaining'] as num?)?.toInt() ?? 0;
      next.add(
        TrialPackageClock(
          packageId: packageId,
          deadlineUptime: uptime + seconds * 1000,
          lastUptime: uptime,
          subjectIds: (json['subject_ids'] as List<dynamic>? ?? const [])
              .map((id) => (id as num).toInt())
              .toList(),
          examIds: (json['exam_ids'] as List<dynamic>? ?? const [])
              .map((id) => (id as num).toInt())
              .toList(),
          stamps: stampsByPackage[packageId] ?? [],
        ),
      );
    }

    final dropped = previous
        .where((item) => !seen.contains(item.packageId))
        .expand((item) => item.stamps)
        .toList();
    await _write(next);
    await _purge(dropped);
  }

  static Future<void> stamp({
    required String kind,
    required int id,
    int? subjectId,
    int? examId,
  }) async {
    final packages = await _read();
    var changed = false;
    for (final package in packages) {
      final matchesSubject =
          subjectId != null && package.subjectIds.contains(subjectId);
      final matchesExam = examId != null && package.examIds.contains(examId);
      if (!matchesSubject && !matchesExam) continue;
      final already = package.stamps.any(
        (stamp) => stamp.kind == kind && stamp.id == id,
      );
      if (already) continue;
      package.stamps.add(TrialStamp(kind, id));
      changed = true;
    }
    if (changed) await _write(packages);
  }

  static Future<void> _expireReboot() async {
    final packages = await _read();
    final stamps = packages.expand((item) => item.stamps).toList();
    rebootPending = false;
    await _write([]);
    await _purge(stamps);
  }

  /// Compare uptime with the saved deadline. Does not call the server.
  static Future<void> evaluate() async {
    final packages = await _read();
    if (packages.isEmpty) return;
    final uptime = await uptimeMillis();
    if (uptime == null) {
      await _expireReboot();
      return;
    }

    final expired = <TrialStamp>[];
    final kept = <TrialPackageClock>[];
    for (final package in packages) {
      if (uptime + _rebootSlackMs < package.lastUptime) {
        rebootPending = true;
        kept.add(package);
        continue;
      }
      if (rebootPending) {
        kept.add(package);
        continue;
      }
      if (uptime >= package.deadlineUptime) {
        expired.addAll(package.stamps);
        continue;
      }
      package.lastUptime = uptime;
      kept.add(package);
    }
    await _write(kept);
    await _purge(expired);
  }

  /// False when this downloaded item belongs to a trial that has ended.
  static Future<bool> ensureOpen(String kind, int id) async {
    await evaluate();
    if (rebootPending && await _owns(kind, id)) {
      await _expireReboot();
      return false;
    }
    return !isBlocked(kind, id);
  }

  static Future<bool> _owns(String kind, int id) async {
    final packages = await _read();
    return packages.any(
      (package) =>
          package.stamps.any((stamp) => stamp.kind == kind && stamp.id == id),
    );
  }

  static Future<Duration?> playbackLimit(String kind, int id) async {
    final uptime = await uptimeMillis();
    if (uptime == null) return null;
    final packages = await _read();
    int? remainingMs;
    for (final package in packages) {
      final owns = package.stamps.any(
        (stamp) => stamp.kind == kind && stamp.id == id,
      );
      if (!owns) continue;
      final left = package.deadlineUptime - uptime;
      if (remainingMs == null || left < remainingMs) remainingMs = left;
    }
    if (remainingMs == null) return null;
    if (remainingMs <= 0) return Duration.zero;
    return Duration(milliseconds: remainingMs);
  }
}
