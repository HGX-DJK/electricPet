import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// 一条每日提醒。
class ReminderItem {
  ReminderItem({
    required this.id,
    required this.emoji,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    this.enabled = false,
  });

  final int id;
  final String emoji;
  final String title;
  final String body;
  int hour;
  int minute;
  bool enabled;

  String get timeText =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
      };
}

/// 每日照顾提醒（本地通知）。
///
/// 只做「每天固定时刻提醒一次」这一件事：喂食、喝水、睡觉。
/// 不用精确闹钟权限（Android 14 上要额外授权），改用系统允许的模糊调度。
class ReminderService {
  ReminderService._();

  static final ReminderService instance = ReminderService._();

  static const String _storageKey = 'poko_reminders_v1';
  static const String _channelId = 'poko_care_reminders';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get isReady => _ready;

  /// 默认三条提醒（默认全关 —— 没问过用户就弹通知是最讨人嫌的行为）
  static List<ReminderItem> defaults() => <ReminderItem>[
        ReminderItem(
          id: 1,
          emoji: '🍱',
          title: '该喂波可啦',
          body: '波可的小肚子在咕咕叫，回来喂它一口吧~',
          hour: 8,
          minute: 0,
        ),
        ReminderItem(
          id: 2,
          emoji: '💧',
          title: '喝口水歇一歇',
          body: '坐太久啦，起来接杯水，顺便摸摸波可~',
          hour: 15,
          minute: 0,
        ),
        ReminderItem(
          id: 3,
          emoji: '🌙',
          title: '该休息了',
          body: '波可已经打哈欠了，今晚早点睡吧~',
          hour: 22,
          minute: 30,
        ),
      ];

  Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        // 拿不到本机时区就退回默认时区：提醒时间会偏，但不该因此崩掉
      }
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: ios),
      );
      _ready = true;
    } catch (e) {
      debugPrint('提醒服务初始化失败：$e');
    }
  }

  /// 申请通知权限。返回是否已授权。
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    if (!_ready) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final androidGranted = await android?.requestNotificationsPermission();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
      return androidGranted ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> scheduleDaily(ReminderItem item) async {
    if (kIsWeb) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.zonedSchedule(
        id: item.id,
        title: '${item.emoji} ${item.title}',
        body: item.body,
        scheduledDate: _nextOccurrence(item.hour, item.minute),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            '照顾提醒',
            channelDescription: '喂食、喝水、休息的每日提醒',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('提醒排期失败：$e');
    }
  }

  Future<void> cancel(int id) async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  tz.TZDateTime _nextOccurrence(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  Future<List<ReminderItem>> load() async {
    final items = defaults();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return items;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      for (final item in items) {
        final m = saved[item.id.toString()];
        if (m is Map) {
          item.hour = (m['hour'] as num?)?.toInt() ?? item.hour;
          item.minute = (m['minute'] as num?)?.toInt() ?? item.minute;
          item.enabled = (m['enabled'] as bool?) ?? false;
        }
      }
    } catch (_) {
      // 读不到就退回默认配置
    }
    return items;
  }

  Future<void> save(List<ReminderItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          for (final item in items) item.id.toString(): item.toMap(),
        }),
      );
    } catch (_) {}
  }
}
