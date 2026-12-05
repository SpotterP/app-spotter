import '../models/meal.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de los alimentos y las comidas del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class MealService {
  // GET /foods?search=. Busca alimentos por nombre (sin mayúsculas ni tildes).
  // Sin texto, la API da los primeros por orden alfabético.
  static Future<List<Food>> foods(AuthProvider auth, String search, {int limit = 8}) async {
    final query = Uri.encodeQueryComponent(search);
    final data = await auth.authorizedRequest('/foods?search=$query&limit=$limit');

    return (data['foods'] as List).map((f) => Food.fromJson(f as Map<String, dynamic>)).toList();
  }

  // GET /users/me/meals?date=. Las comidas de un día (AAAA-MM-DD) con el total de calorías
  static Future<DayMeals> day(AuthProvider auth, String date) async {
    final data = await auth.authorizedRequest('/users/me/meals?date=${Uri.encodeQueryComponent(date)}');

    return DayMeals.fromJson(data as Map<String, dynamic>);
  }

  // POST /users/me/meals. Apunta una comida en una franja (por defecto snack): la API calcula las calorías.
  // 404 si el alimento no existe y 422 si los gramos no valen
  static Future<Meal> add(AuthProvider auth, {required String foodId, required int grams, required String date, String mealTime = 'snack'}) async {
    final data = await auth.authorizedRequest(
      '/users/me/meals',
      method: 'POST',
      body: {'food': foodId, 'grams': grams, 'date': date, 'mealTime': mealTime},
    );

    return Meal.fromJson(data['meal'] as Map<String, dynamic>);
  }

  // DELETE /users/me/meals/:id. Borra una comida del usuario
  static Future<void> delete(AuthProvider auth, String mealId) async {
    await auth.authorizedRequest('/users/me/meals/$mealId', method: 'DELETE');
  }
}
