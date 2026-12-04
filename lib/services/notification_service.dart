import 'package:flutter/material.dart';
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
  void Function(String label)? onJadwalOpened;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'mengjeda_jeda',
      'Pengingat Jeda',
      channelDescription: 'Alarm dan pengingat jeda MengJeda',
      importance: Importance.max,
      priority: Priority.high,
    ),
  );

  static const NotificationDetails _jadwalDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'mengjeda_jadwal',
      'Jadwal Jeda',
      channelDescription: 'Pengingat jadwal jeda MengJeda',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      playSound: true,
      enableVibration: true,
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
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null && p.startsWith('jadwal:')) {
          onJadwalOpened?.call(p.substring(7));
        }
      },
    );
  }

  Future<String?> launchedFromJadwal() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    final p = d?.notificationResponse?.payload;
    if (d?.didNotificationLaunchApp == true &&
        p != null &&
        p.startsWith('jadwal:')) {
      return p.substring(7);
    }
    return null;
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

  tz.TZDateTime _nextInstanceOf(TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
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
    debugPrint('NOTIF: jadwal $at (now ${tz.TZDateTime.now(tz.local)})');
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
    await _zoned(
      id: _notifId(alarm.id),
      title: 'Waktunya jeda',
      body: alarm.label,
      at: _nextInstanceOf(alarm.time),
      repeat: DateTimeComponents.time,
    );
  }

  Future<void> cancelAlarm(String id) => _plugin.cancel(id: _notifId(id));

  // ---------------- Jadwal ----------------
  int _jadwalId(String id) => _notifId('jadwal_$id');

  Future<void> scheduleJadwal(
      String id, String label, TimeOfDay time, bool isActive) async {
    await _plugin.cancel(id: _jadwalId(id));
    await AppLimitService.instance.cancelJadwalNative(id);
    if (!isActive) return;
    // Alarm native: memunculkan overlay penuh saat layar menyala & tidak terkunci
    await AppLimitService.instance.scheduleJadwalNative(
        id, label, time.hour, time.minute, _jadwalId(id));
    // Notifikasi: dipakai saat layar mati / terkunci (full-screen intent)
    await _zoned(
      id: _jadwalId(id),
      title: 'Waktunya: $label',
      body: 'Ketuk untuk mulai jeda',
      at: _nextInstanceOf(time),
      details: _jadwalDetails,
      payload: 'jadwal:$label',
      repeat: DateTimeComponents.time,
    );
  }

  Future<void> cancelJadwal(String id) async {
    await _plugin.cancel(id: _jadwalId(id));
    await AppLimitService.instance.cancelJadwalNative(id);
  }

  Future<void> syncJadwal() async {
    final list = await DatabaseHelper.instance.getJadwals();
    for (final j in list) {
      try {
        await scheduleJadwal(j.id, j.label, j.time, j.isActive);
      } catch (e) {
        debugPrint('NOTIF: sync jadwal ${j.id} gagal: $e');
      }
    }
  }

  Future<void> scheduleTest(Duration delay) => _zoned(
        id: 999999,
        title: 'Tes jeda MengJeda',
        body: 'Notifikasi ini datang dari jadwal sistem.',
        at: tz.TZDateTime.now(tz.local).add(delay),
      );
}