import '../models/body_weight.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API del peso corporal del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class BodyWeightService {
  // GET /users/me/body-weights. Los pesos apuntados, del más reciente al más viejo. Sin ninguno, la lista va vacía
  static Future<List<BodyWeight>> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/body-weights');

    return (data['bodyWeights'] as List)
        .map((w) => BodyWeight.fromJson(w as Map<String, dynamic>))
        .toList();
  }

  // POST /users/me/body-weights. Apunta un peso en kg en un día (AAAA-MM-DD). 422 si el peso no vale
  static Future<BodyWeight> add(AuthProvider auth,
      {required double weightKg, required String date}) async {
    final data = await auth.authorizedRequest('/users/me/body-weights',
        method: 'POST', body: {'weightKg': weightKg, 'date': date});

    return BodyWeight.fromJson(data['bodyWeight'] as Map<String, dynamic>);
  }

  // DELETE /users/me/body-weights/:id. Borra un peso apuntado por error
  static Future<void> delete(AuthProvider auth, String id) async {
    await auth.authorizedRequest('/users/me/body-weights/$id',
        method: 'DELETE');
  }
}
