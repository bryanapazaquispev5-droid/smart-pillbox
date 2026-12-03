import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'medication.dart';

class ReminderService {
  ReminderService._();
  static final instance = ReminderService._();
  final plugin = FlutterLocalNotificationsPlugin();
  bool ready = false;

  Future<void> initialize() async {
    if (ready) return;
    tzdata.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    ready = true;
  }

  Future<void> requestPermissions() async {
    await initialize();
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestExactAlarmsPermission();
    await plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> rebuild(
    List<Medication> medications, {
    required String locale,
  }) async {
    await initialize();
    await plugin.cancelAll();
    final now = DateTime.now();
    for (final med in medications) {
      final count = med.wholeDosesLeft.clamp(0, 60);
      if (count == 0) continue;
      final interval = Duration(hours: med.intervalHours);
      var first = med.firstDose;
      if (first.isBefore(now)) {
        final elapsed = now.difference(first).inSeconds;
        final steps = (elapsed / interval.inSeconds).ceil();
        first = first.add(interval * steps);
      }
      for (var i = 0; i < count; i++) {
        final at = first.add(interval * i);
        if (!at.isAfter(now)) continue;
        final spanish = locale == 'es';
        final title = spanish ? 'Hora de tu toma' : 'Medication time';
        final body = spanish
            ? '${med.name}: ${med.doseLabelFor(locale)}. Sección ${med.slot}.'
            : '${med.name}: ${med.doseLabelFor(locale)}. Compartment ${med.slot}.';
        await plugin.zonedSchedule(
          id: med.slot * 1000 + i,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'medication_times',
              spanish ? 'Tomas de medicamentos' : 'Medication reminders',
              channelDescription: spanish
                  ? 'Avisos de tus tomas programadas'
                  : 'Reminders for scheduled doses',
              importance: Importance.max,
              priority: Priority.high,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: '${med.slot}|${at.millisecondsSinceEpoch}',
        );
      }
    }
  }

  /// Schedules a single 5-minute postponement reminder for one missed dose.
  Future<void> scheduleSnoozeReminder({
    required int slot,
    required String medName,
    required String doseLabel,
    required DateTime at,
    required String locale,
  }) async {
    await initialize();
    if (!at.isAfter(DateTime.now())) return;
    final spanish = locale == 'es';
    final title = spanish
        ? 'Recordatorio: toma pendiente'
        : 'Reminder: pending dose';
    final body = spanish
        ? '$medName ($doseLabel) · Sección $slot. El pastillero se abrirá ahora.'
        : '$medName ($doseLabel) · Compartment $slot. Opening dispenser now.';
    await plugin.zonedSchedule(
      id: 9000 + slot,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'medication_times',
          spanish ? 'Tomas de medicamentos' : 'Medication reminders',
          channelDescription: spanish
              ? 'Avisos de tus tomas programadas'
              : 'Reminders for scheduled doses',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: 'snooze|$slot|${at.millisecondsSinceEpoch}',
    );
  }

  Future<void> cancelSnoozeReminder(int slot) async {
    await initialize();
    await plugin.cancel(id: 9000 + slot);
  }
}
