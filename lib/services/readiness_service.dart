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

  // POST /users/me/readiness/signals. Guarda el ánimo (1 a 5) y/o las horas de sueño de un día, con fuente manual.
  // Si ya había datos de ese día se actualizan solo los que se mandan
  static Future<void> saveSignals(AuthProvider auth, String date, {int? mood, double? sleepHours}) async {
    await auth.authorizedRequest(
      '/users/me/readiness/signals',
      method: 'POST',
      body: {
        'date': date,
        'source': 'MANUAL',
        if (mood != null) 'mood': mood,
        if (sleepHours != null) 'sleepHours': sleepHours,
      },
    );
  }
}
