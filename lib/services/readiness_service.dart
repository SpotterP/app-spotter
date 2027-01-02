import '../models/readiness.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de la readiness del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class ReadinessService {
  // GET /users/me/readiness/today?date=. La readiness del día, con la fecha local de Marta
  static Future<Readiness> today(AuthProvider auth, String date) async {
    final data = await auth.authorizedRequest('/users/me/readiness/today?date=$date');

    return Readiness.fromJson(Map<String, dynamic>.from(data['readiness'] as Map));
  }

  // POST /users/me/readiness/signals. Guarda el ánimo (1 a 5), las horas de sueño y/o el HRV de un día.
  // source dice de dónde vienen: MANUAL, HEALTH_CONNECT o APPLE_HEALTH.
  // Si ya había datos de ese día se actualizan solo los que se mandan
  static Future<void> saveSignals(AuthProvider auth, String date, {int? mood, double? sleepHours, int? hrvMs, String source = 'MANUAL'}) async {
    await auth.authorizedRequest(
      '/users/me/readiness/signals',
      method: 'POST',
      body: {
        'date': date,
        'source': source,
        if (mood != null) 'mood': mood,
        if (sleepHours != null) 'sleepHours': sleepHours,
        if (hrvMs != null) 'hrvMs': hrvMs,
      },
    );
  }
}
