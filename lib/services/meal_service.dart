import 'dart:io';

import '../models/meal.dart';
import '../models/meal_estimate.dart';
import '../models/meal_estimate_audio.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de los alimentos y las comidas del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class MealService {
  // POST /users/me/meals/estimate. Devuelve alimentos sugeridos, sin guardarlos.
  static Future<MealEstimate> estimate(AuthProvider auth, String description) async {
    final data = await auth.authorizedRequest(
      '/users/me/meals/estimate',
      method: 'POST',
      body: {'description': description},
    );

    return MealEstimate.fromJson(data as Map<String, dynamic>);
  }

  // GET /foods?search=. Busca alimentos por nombre (sin mayúsculas ni tildes).
  // Sin texto, la API da los primeros por orden alfabético.
  static Future<List<Food>> foods(AuthProvider auth, String search, {int limit = 8}) async {
    final query = Uri.encodeQueryComponent(search);
    final data = await auth.authorizedRequest('/foods?search=$query&limit=$limit');

    return (data['foods'] as List).map((f) => Food.fromJson(f as Map<String, dynamic>)).toList();
  }

  // POST /users/me/meals/estimate-audio. Sube el audio grabado (multipart, campo "audio") y devuelve
  // lo que la API ha entendido: la transcripción y los alimentos sugeridos con su franja y su token.
  // No guarda nada. 422 si el audio está vacío o no se entiende, 429 si se pasa del límite y
  // 503 si el servicio de transcripción no está disponible.
  static Future<MealEstimateAudio> estimateMealAudio(AuthProvider auth, File audio) async {
    final bytes = await audio.readAsBytes();
    final data = await auth.authorizedUpload(
      '/users/me/meals/estimate-audio',
      method: 'POST',
      bytes: bytes,
      filename: 'audio.m4a',
      contentType: 'audio/m4a',
      field: 'audio',
    );

    return MealEstimateAudio.fromJson(data as Map<String, dynamic>);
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

  // POST /users/me/meals/batch. Guarda juntos los alimentos revisados por Marta.
  static Future<void> addBatch(AuthProvider auth, {required List<MealEstimateItem> items, required List<int> grams, required String date, String mealTime = 'snack'}) async {
    await auth.authorizedRequest(
      '/users/me/meals/batch',
      method: 'POST',
      body: {
        'items': [
          for (var index = 0; index < items.length; index++) {'estimateToken': items[index].estimateToken, 'grams': grams[index]},
        ],
        'date': date,
        'mealTime': mealTime,
      },
    );
  }

  // Repetir de ayer: lee las comidas de `from` y las apunta en `to`, con los mismos gramos y franja.
  // El lote de la API pide el token de una estimación, que una comida ya guardada no tiene,
  // así que se apuntan una a una con POST /users/me/meals. Las que no traen alimento del catálogo se saltan.
  // Devuelve cuántas se han copiado.
  static Future<int> repeatDay(AuthProvider auth, {required String from, required String to}) async {
    final source = await day(auth, from);
    var copied = 0;
    for (final meal in source.meals) {
      if (meal.food.id.isEmpty) continue;
      await add(auth, foodId: meal.food.id, grams: meal.grams, date: to, mealTime: meal.mealTime);
      copied++;
    }
    return copied;
  }

  // DELETE /users/me/meals/:id. Borra una comida del usuario
  static Future<void> delete(AuthProvider auth, String mealId) async {
    await auth.authorizedRequest('/users/me/meals/$mealId', method: 'DELETE');
  }
}
