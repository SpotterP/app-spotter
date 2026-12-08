import '../models/body_measurement.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de las medidas corporales del usuario
class BodyMeasurementService {
  // GET /users/me/body-measurements. De la más reciente a la más vieja
  static Future<List<BodyMeasurement>> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/body-measurements');

    return (data['bodyMeasurements'] as List? ?? [])
        .map((m) => BodyMeasurement.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  // POST /users/me/body-measurements. Solo se mandan las medidas rellenadas
  static Future<void> add(AuthProvider auth,
      {required Map<Measure, double> values, required String date}) async {
    await auth.authorizedRequest('/users/me/body-measurements', method: 'POST', body: {
      for (final entry in values.entries) entry.key.field: entry.value,
      'date': date,
    });
  }

  // DELETE /users/me/body-measurements/:id
  static Future<void> delete(AuthProvider auth, String id) async {
    await auth.authorizedRequest('/users/me/body-measurements/$id', method: 'DELETE');
  }
}
