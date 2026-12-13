import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// El aviso de que el descanso ha terminado: una notificación del móvil que suena y vibra
// (según el modo en que esté: sonido, vibración o silencio) y además una vibración.
// Si las notificaciones no están disponibles o no hay permiso, queda solo la vibración: nunca da error.
class RestAlert {
  static const _id = 100; // Los recordatorios de entreno usan del 1 al 7

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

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

  // Pide permiso para avisar. El móvil solo lo pregunta la primera vez
  static Future<void> prepare() async {
    if (kIsWeb) return;

    try {
      await _init();
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
    } catch (e) {
      debugPrint('No se pueden pedir los avisos del descanso: $e');
    }
  }

  static Future<void> ring() async {
    HapticFeedback.vibrate();
    if (kIsWeb) return;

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
