import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One reminder to show at 09:00 device-local time on [date].
class Reminder {
  const Reminder({
    required this.templateId,
    required this.date,
    required this.title,
    required this.body,
  });

  final String templateId;

  /// Calendar date (UTC midnight) the expense is due.
  final DateTime date;
  final String title;
  final String body;

  /// Payload carried by the notification and used to open the form.
  String get payload => encodeReminderPayload(templateId, date);
}

String encodeReminderPayload(String templateId, DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '$templateId|${date.year}-${two(date.month)}-${two(date.day)}';
}

/// Parses a payload from [encodeReminderPayload], or null if malformed.
({String templateId, DateTime date})? decodeReminderPayload(String? p) {
  if (p == null) return null;
  final i = p.indexOf('|');
  if (i <= 0) return null;
  final d = DateTime.tryParse(p.substring(i + 1));
  if (d == null) return null;
  return (
    templateId: p.substring(0, i),
    date: DateTime.utc(d.year, d.month, d.day),
  );
}

/// Schedules on-device reminders. No server, no ledger writes.
abstract class ReminderScheduler {
  /// Asks for the notification permission when needed. True if reminders can
  /// be shown.
  Future<bool> requestPermission();

  /// Whether reminders can currently be shown.
  Future<bool> get enabled;

  /// Replaces every scheduled reminder with [reminders].
  Future<void> replaceAll(List<Reminder> reminders);

  /// Payloads of tapped reminders. A reminder that launched the app is
  /// delivered first, then live taps.
  Stream<String> taps();
}

/// Does nothing. The default when no real scheduler is installed (tests).
class NoopReminderScheduler implements ReminderScheduler {
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<bool> get enabled async => false;
  @override
  Future<void> replaceAll(List<Reminder> reminders) async {}
  @override
  Stream<String> taps() => const Stream.empty();
}

/// Android implementation on flutter_local_notifications.
///
/// Uses inexact scheduling on purpose: a bill reminder does not need minute
/// precision, and exact alarms need a permission Play only grants to alarm and
/// calendar apps. Reminders may arrive a few minutes late under Doze.
class LocalNotificationsReminderScheduler implements ReminderScheduler {
  LocalNotificationsReminderScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<String>.broadcast();
  Future<void>? _init;
  String? _launchPayload;

  static const _channel = AndroidNotificationDetails(
    'recurring_expenses',
    'Recurring expenses',
    channelDescription: 'Reminders to log expenses that repeat',
    importance: Importance.defaultImportance,
  );

  Future<void> _ensureInit() => _init ??= _doInit();

  Future<void> _doInit() async {
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (_) {
      // Falls back to UTC: reminders then fire at 09:00 UTC.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null) _taps.add(p);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launchPayload = launch?.notificationResponse?.payload;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> get enabled async {
    await _ensureInit();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensureInit();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    await _ensureInit();
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    var id = 1;
    for (final r in reminders) {
      final at = tz.TZDateTime(
        tz.local,
        r.date.year,
        r.date.month,
        r.date.day,
        9,
      );
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: id++,
        title: r.title,
        body: r.body,
        scheduledDate: at,
        notificationDetails: const NotificationDetails(android: _channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: r.payload,
      );
    }
  }

  @override
  Stream<String> taps() async* {
    await _ensureInit();
    final launch = _launchPayload;
    _launchPayload = null;
    if (launch != null) yield launch;
    yield* _taps.stream;
  }
}
