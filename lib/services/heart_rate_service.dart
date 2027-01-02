import '../models/heart_rate.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de las pulsaciones del usuario. Solo se manda el número y el día, nunca el vídeo.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class HeartRateService {
  // GET /users/me/heart-rate. Las mediciones, de la más reciente a la más vieja. Sin ninguna, la lista va vacía
  static Future<List<HeartRate>> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/heart-rate');

    return (data['heartRates'] as List)
        .map((h) => HeartRate.fromJson(h as Map<String, dynamic>))
        .toList();
  }

  // POST /users/me/heart-rate. Guarda una medición en un día (AAAA-MM-DD)
  static Future<void> add(AuthProvider auth, {required int bpm, required String date}) async {
    await auth.authorizedRequest('/users/me/heart-rate', method: 'POST', body: {'bpm': bpm, 'date': date});
  }
}
