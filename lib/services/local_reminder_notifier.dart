import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../utils/reminder_plan.dart';
import 'reminder_service.dart';

// Los avisos de verdad, con las notificaciones locales del móvil (sin servidor).
// En el navegador no se puede programar un aviso para dentro de días, así que ahí isSupported es false
class LocalReminderNotifier implements ReminderNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  @override
  bool get isSupported => !kIsWeb;

  // Prepara el plugin y la zona horaria del móvil, para que "18:00" sea la hora de Marta. Solo la primera vez
  Future<void> _init() async {
    if (_ready) return;

    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // El permiso en iOS se pide al activar el recordatorio, no al abrir la app
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false),
      ),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    await _init();

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }

    return false;
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  @override
  Future<void> scheduleWeekly(
      {required ReminderSlot slot,
      required int hour,
      required int minute}) async {
    await _init();

    await _plugin.zonedSchedule(
      id: slot.weekday,
      title: slot.title,
      body: slot.body,
      scheduledDate:
          nextWeekday(tz.TZDateTime.now(tz.local), slot.weekday, hour, minute),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
            'training_reminder', 'Recordatorio de entreno',
            channelDescription: 'Te avisa los días que tienes rutina'),
        iOS: DarwinNotificationDetails(),
      ),
      // Sin alarma exacta: el aviso puede llegar unos minutos tarde, pero no hace falta pedir otro permiso
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // Se repite cada semana el mismo día a la misma hora
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}

// La próxima vez que sea ese día de la semana a esa hora, contando desde "now". Si hoy es ese día pero la hora
// ya pasó, es el de la semana que viene
tz.TZDateTime nextWeekday(
    tz.TZDateTime now, int weekday, int hour, int minute) {
  for (var offset = 0; offset <= 7; offset++) {
    final date = tz.TZDateTime(
        now.location, now.year, now.month, now.day + offset, hour, minute);
    if (date.weekday == weekday && date.isAfter(now)) return date;
  }
  throw StateError('Día de la semana no válido: $weekday');
}
