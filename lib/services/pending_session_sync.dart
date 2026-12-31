import '../models/pending_session.dart';
import '../providers/auth_provider.dart';
import 'health_sync_service.dart';
import 'http_client.dart';
import 'pending_session_store.dart';
import 'progress_service.dart';
import 'workout_service.dart';

// Lo que pasó al intentar subir los pendientes
class SyncResult {
  // Cuántos se subieron (o ya estaban en el servidor)
  final int uploaded;
  // true si no se pudo seguir porque no hay red o el servidor no responde bien: se reintentará más tarde
  final bool offline;

  SyncResult({required this.uploaded, required this.offline});
}

// Sube al servidor los entrenamientos que quedaron pendientes por no tener red.
// Antes de subir cada uno mira si ya está en el servidor (la petición pudo llegar aunque la respuesta se perdiera),
// para no repetirlo. Un entreno que el servidor rechaza (un 4xx) se marca con su error y no se reintenta solo.
// Cada entreno subido (o que ya estaba en el servidor) se envía también a la app de salud, como el entreno en línea.
class PendingSessionSync {
  // [health] es para los tests; en la app se usa el servicio de salud de siempre
  static Future<SyncResult> syncAll(AuthProvider auth, {HealthSyncService? health}) async {
    final user = auth.user;
    if (user == null) return SyncResult(uploaded: 0, offline: false);

    final pending = (await PendingSessionStore.list(user.id)).where((p) => p.error == null).toList();
    if (pending.isEmpty) return SyncResult(uploaded: 0, offline: false);

    final healthService = health ?? HealthSyncService();

    // Los entrenamientos más recientes del servidor, para no subir dos veces el mismo
    final onServer = <int>{};
    try {
      final page = await ProgressService.sessionsPage(auth);
      onServer.addAll(page.sessions.map((s) => s.startedAt.millisecondsSinceEpoch));
    } on ApiException {
      return SyncResult(uploaded: 0, offline: true);
    }

    var uploaded = 0;
    for (final session in pending) {
      if (onServer.contains(session.startedAt.millisecondsSinceEpoch)) {
        await PendingSessionStore.remove(session);
        await _sendToHealth(healthService, session);
        uploaded++;
        continue;
      }

      try {
        await WorkoutService.saveSession(
          auth,
          workoutId: session.workoutId,
          startedAt: session.startedAt,
          finishedAt: session.finishedAt,
          exercises: session.exercises,
          note: session.note,
          rating: session.rating,
          location: session.location,
          soreness: session.soreness,
        );
        await PendingSessionStore.remove(session);
        await _sendToHealth(healthService, session);
        uploaded++;
      } on ApiException catch (e) {
        // Sin red o con el servidor caído, se queda como está y se prueba más tarde
        if (e.status == 0 || e.status >= 500) return SyncResult(uploaded: uploaded, offline: true);
        // Cualquier otro error es que el servidor no lo acepta: se apunta y se sigue con el siguiente
        await PendingSessionStore.markError(session, e.message);
      }
    }
    return SyncResult(uploaded: uploaded, offline: false);
  }

  // Lo manda a Health Connect o Apple Salud. Usa el mismo id que el entreno en línea (la hora en que
  // empezó), así lo ya enviado no se repite. Nunca lanza: si la app de salud falla, el entreno ya está
  // en el servidor y la subida sigue igual.
  static Future<void> _sendToHealth(HealthSyncService health, PendingSession session) async {
    try {
      await health.syncWorkout(
        sessionId: session.id,
        title: session.workoutName ?? 'Entrenamiento de Spotter',
        startTime: session.startedAt,
        endTime: session.finishedAt,
      );
    } catch (_) {
      // La app de salud no es parte de la subida: el fallo no se propaga
    }
  }
}
