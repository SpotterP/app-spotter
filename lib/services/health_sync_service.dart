import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'health_platform_adapter.dart';

// Lo que pasó al pedir conectar la app de salud
enum HealthConnectResult {
  // Conectada: los entrenamientos nuevos se envían
  connected,
  // La persona no dio permiso: sigue desconectada y Spotter funciona igual
  denied,
  // Health Connect no está instalada o el móvil no la puede usar
  unavailable,
  // Algo falló al hablar con la app de salud
  error,
}

// Lo que pasó al intentar enviar un entrenamiento
enum HealthSyncResult {
  // Se guardó en la app de salud
  sent,
  // Ya se había enviado antes: no se repite
  alreadySent,
  // Está desconectada o la app de salud no está lista: no se envía
  notConnected,
  // La app de salud no lo guardó: se puede reintentar más tarde
  failed,
}

// Cómo está la app de salud en este móvil y si Spotter está conectada a ella
class HealthStatus {
  final HealthAvailability availability;
  final bool connected;

  const HealthStatus({required this.availability, required this.connected});
}

// Si Spotter puede leer el sueño y el HRV de este móvil
enum RestAccess { unavailable, notAllowed, allowed }

// El descanso de la última noche. Lo que no hay se queda a null: no se inventa ningún valor
class NightRest {
  final double? sleepHours;
  final int? hrvMs;

  const NightRest({this.sleepHours, this.hrvMs});
}

// Conecta Spotter con Health Connect (Android) o Apple Salud (iPhone).
// Si la app de salud falla, no se lanza ningún error hacia fuera: Spotter sigue igual.
class HealthSyncService {
  // Lo que se guarda en el móvil: si está conectada y qué entrenamientos ya se han enviado
  static const _connectedKey = 'healthSyncConnected';
  static const _sentKey = 'healthSyncSentSessions';

  final HealthPlatformAdapter _adapter;

  HealthSyncService({HealthPlatformAdapter? adapter}) : _adapter = adapter ?? HealthPackageAdapter();

  // Si la app de salud no responde, se trata como no disponible
  Future<HealthAvailability> _availability() async {
    try {
      return await _adapter.availability();
    } catch (_) {
      return HealthAvailability.unsupported;
    }
  }

  // Cómo está todo ahora, para la tarjeta del Perfil
  Future<HealthStatus> status() async {
    final prefs = await SharedPreferences.getInstance();
    final availability = await _availability();
    // Si la app de salud ya no está lista, no se dice que esté conectada
    final connected = (prefs.getBool(_connectedKey) ?? false) && availability == HealthAvailability.available;
    return HealthStatus(availability: availability, connected: connected);
  }

  // Pide permiso para escribir entrenamientos. Si la persona lo da, la conexión queda activa
  Future<HealthConnectResult> connect() async {
    if (await _availability() != HealthAvailability.available) return HealthConnectResult.unavailable;

    final bool granted;
    try {
      granted = await _adapter.requestWorkoutPermission();
    } catch (_) {
      return HealthConnectResult.error;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_connectedKey, granted);
    return granted ? HealthConnectResult.connected : HealthConnectResult.denied;
  }

  // Desconecta: los entrenamientos nuevos ya no se envían. Lo ya enviado se queda anotado
  Future<void> disconnect() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_connectedKey, false);
  }

  // Envía un entreno terminado como entrenamiento de fuerza, con su fecha y su duración.
  // sessionId identifica el entreno: si ya se envió antes, no se repite.
  Future<HealthSyncResult> syncWorkout({
    required String sessionId,
    required String title,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_connectedKey) ?? false)) return HealthSyncResult.notConnected;
      if (await _availability() != HealthAvailability.available) return HealthSyncResult.notConnected;

      final sent = prefs.getStringList(_sentKey) ?? [];
      if (sent.contains(sessionId)) return HealthSyncResult.alreadySent;

      final saved = await _adapter.writeStrengthWorkout(title: title, start: startTime, end: endTime);
      if (!saved) return HealthSyncResult.failed;

      // Solo se anota cuando la app de salud ya lo tiene; si falla antes, se reintenta sin duplicar
      await prefs.setStringList(_sentKey, [...sent, sessionId]);
      return HealthSyncResult.sent;
    } catch (_) {
      return HealthSyncResult.failed;
    }
  }

  // Si se puede leer el descanso. De momento solo en Android (Health Connect)
  Future<RestAccess> restAccess() => _restAccess(() => _adapter.hasRestPermission());

  // Pide permiso para leer el sueño y el HRV
  Future<RestAccess> requestRest() => _restAccess(() => _adapter.requestRestPermission());

  Future<RestAccess> _restAccess(Future<bool> Function() allowed) async {
    if (defaultTargetPlatform != TargetPlatform.android) return RestAccess.unavailable;
    if (await _availability() != HealthAvailability.available) return RestAccess.unavailable;
    try {
      return await allowed() ? RestAccess.allowed : RestAccess.notAllowed;
    } catch (_) {
      return RestAccess.notAllowed;
    }
  }

  // Lee solo la última noche: desde ayer a las 18:00 hasta hoy a las 12:00, para no contar las siestas
  Future<NightRest> lastNight(DateTime now) async {
    final from = DateTime(now.year, now.month, now.day - 1, 18);
    final noon = DateTime(now.year, now.month, now.day, 12);
    final to = now.isBefore(noon) ? now : noon;

    final hrv = await _adapter.readHrv(from, to);
    return NightRest(
      sleepHours: _hoursSlept(await _adapter.readSleep(from, to)),
      hrvMs: hrv.isEmpty ? null : (hrv.reduce((a, b) => a + b) / hrv.length).round(),
    );
  }

  // Las horas dormidas, sin los ratos despierto. Si dos apps guardan la misma noche (reloj y móvil)
  // no se suman: se queda la que más horas tiene
  double? _hoursSlept(List<SleepPiece> pieces) {
    final minutes = <String, int>{};
    for (final p in pieces.where((p) => !p.awake)) {
      minutes[p.app] = (minutes[p.app] ?? 0) + p.end.difference(p.start).inMinutes;
    }
    for (final p in pieces.where((p) => p.awake && minutes.containsKey(p.app))) {
      minutes[p.app] = minutes[p.app]! - p.end.difference(p.start).inMinutes;
    }

    final best = minutes.values.fold(0, (a, b) => a > b ? a : b);
    if (best == 0) return null;
    // Con un decimal, que es como se enseña
    return (best / 6).round() / 10;
  }
}

// El texto que explica qué hace falta cuando la app de salud no se puede usar
String healthUnavailableMessage(HealthAvailability availability, {required bool ios}) {
  if (ios) {
    return 'Apple Salud no está disponible en este dispositivo, así que no se pueden enviar los entrenamientos.';
  }
  if (availability == HealthAvailability.healthConnectMissing) {
    return 'Para enviar tus entrenamientos necesitas instalar Health Connect desde Google Play. Ábrela una vez y vuelve a Spotter.';
  }
  return 'Health Connect no está disponible en este móvil, así que no se pueden enviar los entrenamientos.';
}
