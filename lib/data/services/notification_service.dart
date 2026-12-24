import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models/date_utils.dart';
import '../../domain/models/quest.dart';

class NotificationService {
  NotificationService({bool enabled = true}) : _serviceEnabled = enabled;

  static const int _dailyReminderId = 1000;
  static const int _questReminderBaseId = 2000;
  static const int _maxScheduledNotifications = 60; // Safe under iOS 64 cap.

  final bool _serviceEnabled;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<void> _syncChain = Future<void>.value();

  bool get _isMobilePlatform =>
      _serviceEnabled &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (_initialized || !_isMobilePlatform) return;
    try {
      tz_data.initializeTimeZones();
      try {
        final timezoneInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
      } catch (_) {
        // Fallback safely to UTC if OEM/device timezone ID is unrecognized.
        tz.setLocalLocation(tz.UTC);
      }

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      );

      await _plugin.initialize(settings: settings);
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless tests or unsupported platforms.
    }
  }

  Future<bool> requestPermissions() async {
    if (!_isMobilePlatform) return true;
    await initialize();
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await android?.requestNotificationsPermission();
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> cancelAll() {
    if (!_isMobilePlatform) return Future<void>.value();
    _syncChain = _syncChain.then((_) async {
      await initialize();
      if (!_initialized) return;
      try {
        await _plugin.cancelAll();
      } catch (_) {}
    });
    return _syncChain;
  }

  Future<void> syncReminders({
    required bool enabled,
    required int dailyReminderMinutes,
    required List<Quest> activeQuests,
    required int remainingTodayCount,
  }) {
    if (!_isMobilePlatform) return Future<void>.value();
    _syncChain = _syncChain.then((_) async {
      await initialize();
      if (!_initialized) return;

      try {
        await _plugin.cancelAllPendingNotifications();
        if (!enabled) return;

        final hour = dailyReminderMinutes ~/ 60;
        final minute = dailyReminderMinutes % 60;
        final scheduled = _nextInstanceOfTime(hour, minute);

        await _plugin.zonedSchedule(
          id: _dailyReminderId,
          title: '[SYSTEM] Daily Quest Briefing',
          body:
              'Check your remaining quests and protect your rolling consistency before midnight.',
          scheduledDate: scheduled,
          notificationDetails: _systemNotificationDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );

        var scheduledCount = 1;
        var nextId = _questReminderBaseId;

        for (final quest in activeQuests) {
          if (scheduledCount >= _maxScheduledNotifications) break;
          final reminder = quest.reminderMinutes;
          if (reminder == null || quest.isArchived) continue;
          final qHour = reminder ~/ 60;
          final qMin = reminder % 60;

          if (quest.scheduleType == QuestScheduleType.weekdays) {
            final weekdays = SystemDateUtils.maskToWeekdays(quest.weekdaysMask);
            for (final weekday in weekdays) {
              if (scheduledCount >= _maxScheduledNotifications) break;
              nextId++;
              scheduledCount++;
              await _plugin.zonedSchedule(
                id: nextId,
                title: '[SYSTEM] Quest Ready: ${quest.title}',
                body:
                    'Maintain >=${(quest.minThreshold * 100).round()}% consistency to avoid Penalty Zone.',
                scheduledDate: _nextInstanceOfWeekdayTime(weekday, qHour, qMin),
                notificationDetails: _systemNotificationDetails(),
                androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
                matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
              );
            }
          } else {
            nextId++;
            scheduledCount++;
            await _plugin.zonedSchedule(
              id: nextId,
              title: '[SYSTEM] Quest Ready: ${quest.title}',
              body:
                  'Maintain >=${(quest.minThreshold * 100).round()}% consistency to avoid Penalty Zone.',
              scheduledDate: _nextInstanceOfTime(qHour, qMin),
              notificationDetails: _systemNotificationDetails(),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              matchDateTimeComponents: DateTimeComponents.time,
            );
          }
        }
      } catch (_) {
        // Ignore platform scheduling errors in unsupported environments.
      }
    });
    return _syncChain;
  }

  Future<void> sendTestNotification() async {
    if (!_isMobilePlatform) return;
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.show(
        id: 9999,
        title: '[SYSTEM] Connection Verified',
        body: 'ARISE System notifications are online, Player.',
        notificationDetails: _systemNotificationDetails(),
      );
    } catch (_) {}
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  tz.TZDateTime _nextInstanceOfWeekdayTime(int weekday, int hour, int minute) {
    var scheduled = _nextInstanceOfTime(hour, minute);
    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  NotificationDetails _systemNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      'arise_system_channel',
      'ARISE System Alerts',
      channelDescription: 'Daily quest reminders and consistency warnings.',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFF00E5FF),
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
  }
}
