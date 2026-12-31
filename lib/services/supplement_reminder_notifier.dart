import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/supplement.dart';

// Contrato de los recordatorios diarios de suplementos, separable en tests sin tocar el plugin real.
abstract class SupplementReminderNotifier {
  // Sincroniza los avisos locales con la lista actual de suplementos. Devuelve false si no hay soporte o permiso.
  Future<bool> sync(List<Supplement> supplements);
}

// Próxima ocurrencia diaria de hour:minute a partir de "now". Si hoy ya pasó, toca mañana.
tz.TZDateTime nextDailyOccurrence(tz.TZDateTime now, int hour, int minute) {
  final today = tz.TZDateTime(now.location, now.year, now.month, now.day, hour, minute);
  if (today.isAfter(now)) return today;
  return tz.TZDateTime(now.location, now.year, now.month, now.day + 1, hour, minute);
}

// Programa avisos diarios locales para los suplementos que tienen reminderTime.
// Usa los ids 200..299 para no pisar los recordatorios de entreno (1..7) ni el aviso de descanso (100).
class LocalSupplementReminderNotifier implements SupplementReminderNotifier {
  static const _baseId = 200;
  static const _maxSlots = 100;
  static const _idsKey = 'supplement_reminder_ids';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;

    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _ready = true;
  }

  Future<bool> _requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? true;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    return true;
  }

  @override
  Future<bool> sync(List<Supplement> supplements) async {
    if (kIsWeb) return false;

    final withTime = [
      for (final s in supplements)
        if (parseReminderTime(s.reminderTime) != null) s,
    ];

    try {
      await _init();
      final prefs = await SharedPreferences.getInstance();
      final prevIds = prefs.getStringList(_idsKey)?.map(int.tryParse).whereType<int>().toList() ?? const [];
      for (final id in prevIds) {
        await _plugin.cancel(id: id);
      }

      if (withTime.isEmpty) {
        await prefs.remove(_idsKey);
        return true;
      }

      final allowed = await _requestPermission();
      if (!allowed) {
        await prefs.remove(_idsKey);
        return false;
      }

      final now = tz.TZDateTime.now(tz.local);
      final scheduledIds = <String>[];
      final count = withTime.length > _maxSlots ? _maxSlots : withTime.length;

      for (var i = 0; i < count; i++) {
        final s = withTime[i];
        final parsed = parseReminderTime(s.reminderTime)!;
        final id = _baseId + i;
        final body = s.dose != null ? '${s.name} (${s.dose})' : s.name;

        await _plugin.zonedSchedule(
          id: id,
          title: 'Hora de tu suplemento',
          body: body,
          scheduledDate: nextDailyOccurrence(now, parsed.hour, parsed.minute),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'supplement_reminders',
              'Recordatorios de suplementos',
              channelDescription: 'Te avisa a la hora elegida para cada suplemento',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBanner: true,
              presentList: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
        scheduledIds.add('$id');
      }

      await prefs.setStringList(_idsKey, scheduledIds);
      return true;
    } catch (e) {
      debugPrint('No se pueden programar los recordatorios de suplementos: $e');
      return false;
    }
  }
}
