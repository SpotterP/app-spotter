import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// El aviso de que el descanso ha terminado: una notificación del móvil que suena y vibra
// (según el modo en que esté: sonido, vibración o silencio) y además una vibración.
// Al empezar un descanso se programa una notificación local para cuando acabe el tiempo:
// así suena también en iPhone si Marta bloquea la pantalla o cambia de app.
// En la web no hay notificaciones y si el plugin falla o falta permiso, prepare()/schedule()
// devuelven false y la pantalla del entrenamiento enseña un aviso para poder poner otra alarma.
class RestAlert {
  static const _id = 100; // Los recordatorios de entreno usan del 1 al 7

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static bool _tzReady = false;
  // Hora aproximada para la que se programó el aviso en segundo plano, para no sonar dos veces
  // si el sistema ya avisó con la app cerrada y Marta vuelve más tarde
  static DateTime? _scheduledFor;

  // Costura de pruebas: si no es null, la sustituye y pregunta esto si el aviso puede sonar.
  // Los tests la usan para simular avisos disponibles o no sin tocar el plugin de verdad
  static Future<bool> Function()? availabilityOverride;

  // Configuración iOS expuesta para verificar en tests que suena tanto abierta como en segundo plano
  static const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBanner: true,
    presentList: true,
    presentSound: true,
    interruptionLevel: InterruptionLevel.timeSensitive,
  );

  static NotificationDetails _details() => NotificationDetails(
        android: AndroidNotificationDetails(
          'rest_timer',
          'Descanso entre series',
          channelDescription: 'Suena y vibra cuando termina el descanso',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 500, 200, 500]),
          // El aviso se quita solo al cabo de un rato
          timeoutAfter: 15000,
        ),
        iOS: iosDetails,
      );

  static Future<void> _init() async {
    if (!_tzReady) {
      tz_data.initializeTimeZones();
      _tzReady = true;
    }
    if (_ready) return;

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

  // Pide permiso para avisar y devuelve si el aviso podrá sonar.
  // En la web no hay soporte de notificaciones, así que devuelve false
  static Future<bool> prepare() async {
    final override = availabilityOverride;
    if (override != null) return override();
    if (kIsWeb) return false;

    try {
      await _init();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true) ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('No se pueden pedir los avisos del descanso: $e');
      return false;
    }
  }

  // Programa el aviso del descanso para dentro de "delay", para que suene aunque la app esté
  // en segundo plano o el iPhone bloqueado. Devuelve si el aviso se ha podido dejar listo.
  static Future<bool> schedule(Duration delay) async {
    final override = availabilityOverride;
    if (override != null) return override();
    if (kIsWeb) return false;
    if (delay <= Duration.zero) return true;

    try {
      final allowed = await prepare();
      if (!allowed) return false;

      await _plugin.cancel(id: _id);
      final target = tz.TZDateTime.now(tz.UTC).add(delay);
      await _plugin.zonedSchedule(
        id: _id,
        title: '¡Descanso terminado!',
        body: 'A por la siguiente serie',
        scheduledDate: target,
        notificationDetails: _details(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      _scheduledFor = DateTime.now().add(delay);
      return true;
    } catch (e) {
      debugPrint('No se puede programar el aviso del descanso: $e');
      return false;
    }
  }

  // Cancela cualquier aviso de descanso pendiente (al pausar, cancelar o reiniciar)
  static Future<void> cancel() async {
    _scheduledFor = null;
    if (kIsWeb || availabilityOverride != null) return;

    try {
      await _init();
      await _plugin.cancel(id: _id);
    } catch (e) {
      debugPrint('No se puede cancelar el aviso del descanso: $e');
    }
  }

  static Future<void> ring() async {
    HapticFeedback.vibrate();
    if (kIsWeb) return;

    // Si las pruebas dicen que el aviso no está disponible, no se toca el plugin
    final override = availabilityOverride;
    if (override != null && !await override()) return;

    // Si el aviso programado ya debió sonar hace varios segundos mientras la app estaba cerrada,
    // no repetimos el sonido al volver a abrirla
    final scheduledFor = _scheduledFor;
    _scheduledFor = null;
    if (scheduledFor != null && DateTime.now().difference(scheduledFor) > const Duration(seconds: 3)) {
      return;
    }

    try {
      await _init();
      // Quitamos el aviso programado para que no suene dos veces si acaba con la app abierta
      await _plugin.cancel(id: _id);
      await _plugin.show(
        id: _id,
        title: '¡Descanso terminado!',
        body: 'A por la siguiente serie',
        notificationDetails: _details(),
      );
    } catch (e) {
      debugPrint('No se puede avisar del fin del descanso: $e');
    }
  }
}
