import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/database_helper.dart';
import '../models/alarm_model.dart';
import 'app_limit_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'mengjeda_jeda',
      'Pengingat Jeda',
      channelDescription: 'Alarm dan pengingat jeda MengJeda',
      importance: Importance.max,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
    );
    await _plugin.initialize(
      settings: settings,
    );
  }

  Future<void> requestPermissions() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
    await android?.requestFullScreenIntentPermission();
  }

  int _notifId(String id) {
    var hash = 0;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  tz.TZDateTime _nextInstanceOf(TimeOfDay time, {DateTime? after}) {
    var now = tz.TZDateTime.now(tz.local);
    if (after != null) {
      final a = tz.TZDateTime.from(after, tz.local);
      if (a.isAfter(now)) now = a;
    }
    var scheduled = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, time.hour, time.minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> _zoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime at,
    NotificationDetails? details,
    String? payload,
    DateTimeComponents? repeat,
  }) async {
    Future<void> go(AndroidScheduleMode mode) => _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: at,
          notificationDetails: details ?? _details,
          androidScheduleMode: mode,
          matchDateTimeComponents: repeat,
          payload: payload,
        );
    debugPrint('NOTIF: jadwalkan $at (now ${tz.TZDateTime.now(tz.local)})');
    try {
      await go(AndroidScheduleMode.exactAllowWhileIdle);
      debugPrint('NOTIF: exact OK');
    } catch (e, st) {
      debugPrint('NOTIF: exact GAGAL: $e\n$st');
      try {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
        debugPrint('NOTIF: inexact OK');
      } catch (e2, st2) {
        debugPrint('NOTIF: inexact GAGAL: $e2\n$st2');
        rethrow;
      }
    }
    final p = await _plugin.pendingNotificationRequests();
    debugPrint('NOTIF: pending=${p.length}');
  }

  // ---------------- Alarm ----------------
  Future<void> scheduleAlarm(AlarmModel alarm) async {
    await cancelAlarm(alarm.id);
    if (!alarm.isActive) return;
    final pause = await pausedUntil();
    if (pause != null && pause == _forever) return;
    await _zoned(
      id: _notifId(alarm.id),
      title: 'Waktunya jeda',
      body: alarm.label,
      at: _nextInstanceOf(alarm.time, after: pause),
      repeat: DateTimeComponents.time,
    );
  }

  Future<void> cancelAlarm(String id) => _plugin.cancel(id: _notifId(id));

  Future<void> syncAlarms() async {
    final list = await DatabaseHelper.instance.getAlarms();
    for (final a in list) {
      try {
        await scheduleAlarm(a);
      } catch (e) {
        debugPrint('NOTIF: sync alarm ${a.id} gagal: $e');
      }
    }
  }

  // ---------------- Jeda notifikasi manual ----------------
  static const _pauseKey = 'notif_paused_until_ms';
  static final DateTime _forever = DateTime.fromMillisecondsSinceEpoch(
      8640000000000000,
      isUtc: true);

  Future<DateTime?> pausedUntil() async {
    final p = await SharedPreferences.getInstance();
    final ms = p.getInt(_pauseKey);
    if (ms == null) return null;
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    if (ms >= _forever.millisecondsSinceEpoch) return _forever;
    if (!t.isAfter(DateTime.now())) {
      await p.remove(_pauseKey);
      return null;
    }
    return t;
  }

  bool isForever(DateTime t) => t == _forever;

  /// [lama] null = jeda tanpa batas sampai [lanjutkan] dipanggil.
  Future<void> jedakan({Duration? lama}) async {
    final p = await SharedPreferences.getInstance();
    final until = lama == null ? _forever : DateTime.now().add(lama);
    await p.setInt(_pauseKey, until.millisecondsSinceEpoch);
    await syncAlarms();
  }

  Future<void> lanjutkan() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_pauseKey);
    await syncAlarms();
  }

  Future<void> bersihkanJadwalLama() async {
    try {
      final ids = await DatabaseHelper.instance.takeLegacyJadwalIds();
      for (final id in ids) {
        await _plugin.cancel(id: _notifId('jadwal_$id'));
        try {
          await AppLimitService.instance.cancelJadwalNative(id);
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('NOTIF: bersihkan jadwal lama gagal: $e');
    }
  }

  Future<void> scheduleTest(Duration delay) => _zoned(
        id: 999999,
        title: 'Tes jeda MengJeda',
        body: 'Notifikasi ini datang dari jadwal sistem.',
        at: tz.TZDateTime.now(tz.local).add(delay),
      );
}