import 'package:flutter/foundation.dart';

import '../../providers/auth_provider.dart';
import '../../services/health_sync_service.dart';
import '../../services/readiness_service.dart';
import '../../utils/meal_math.dart';

// El nombre de la app de salud del móvil
String get healthAppName => defaultTargetPlatform == TargetPlatform.iOS ? 'Apple Salud' : 'Health Connect';

// Trae de la app de salud el sueño y el HRV de anoche y los guarda. Solo lo que falte hoy, para no
// cambiar lo apuntado a mano. Devuelve lo que hay que contar y si ha llegado algo nuevo
Future<({String notice, bool found})> importLastNight(
  AuthProvider auth,
  HealthSyncService health,
  String date, {
  required bool needsSleep,
  required bool needsHrv,
}) async {
  final ios = defaultTargetPlatform == TargetPlatform.iOS;

  try {
    final night = await health.lastNight(DateTime.now());
    final sleep = needsSleep ? night.sleepHours : null;
    final hrv = needsHrv ? night.hrvMs : null;
    final found = [if (sleep != null) '${formatGrams(sleep)} h de sueño', if (hrv != null) 'HRV de $hrv ms'];
    final notFound = [if (needsSleep && sleep == null) 'sueño', if (needsHrv && hrv == null) 'HRV'];

    if (found.isNotEmpty) {
      await ReadinessService.saveSignals(auth, date, sleepHours: sleep, hrvMs: hrv, source: ios ? 'APPLE_HEALTH' : 'HEALTH_CONNECT');
    }
    final notice = [
      if (found.isNotEmpty) 'Importado de $healthAppName: ${found.join(' y ')}.',
      if (notFound.isNotEmpty) '$healthAppName no tiene ${notFound.join(' ni ')} de anoche.',
      // Apple no dice si el permiso está quitado: solo se ve que no llega el dato
      if (notFound.isNotEmpty && ios) 'Si no has dado permiso a Spotter, puedes cambiarlo en la app Salud.',
    ].join(' ');
    return (notice: notice, found: found.isNotEmpty);
  } catch (_) {
    return (notice: 'No se ha podido importar tu descanso de $healthAppName. Puedes apuntar tus horas a mano.', found: false);
  }
}
