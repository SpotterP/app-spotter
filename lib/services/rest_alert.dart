import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// El aviso de que el descanso ha terminado: una notificación del móvil que suena y vibra
// (según el modo en que esté: sonido, vibración o silencio) y además una vibración.
// En la web no hay notificaciones y si el plugin falla no se puede avisar: prepare() lo dice
// devolviendo false y la pantalla del entrenamiento enseña un aviso para poder poner otra alarma.
class RestAlert {
  static const _id = 100; // Los recordatorios de entreno usan del 1 al 7

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  // Costura de pruebas: si no es null, la sustituye y pregunta esto si el aviso puede sonar.
  // Los tests la usan para simular avisos disponibles o no sin tocar el plugin de verdad
  static Future<bool> Function()? availabilityOverride;

  static Future<void> _init() async {
    if (_ready) return;

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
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
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
      return true;
    } catch (e) {
      debugPrint('No se pueden pedir los avisos del descanso: $e');
      return false;
    }
  }

  static Future<void> ring() async {
    HapticFeedback.vibrate();
    if (kIsWeb) return;

    // Si las pruebas dicen que el aviso no está disponible, no se toca el plugin
    final override = availabilityOverride;
    if (override != null && !await override()) return;

    try {
      await _init();
      await _plugin.show(
        id: _id,
        title: '¡Descanso terminado!',
        body: 'A por la siguiente serie',
        notificationDetails: NotificationDetails(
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
          iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
      );
    } catch (e) {
      debugPrint('No se puede avisar del fin del descanso: $e');
    }
  }
}
