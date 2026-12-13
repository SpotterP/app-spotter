import 'meal_estimate_audio.dart';

// La respuesta de POST /users/me/meals/estimate-photo: lo que la API ha entendido de la foto,
// los alimentos que sugiere (con su franja y su token para guardarlos) y lo que suman.
// Reutiliza los mismos elementos que la estimación por audio, porque la respuesta tiene la misma
// forma: una descripción (aquí, lo que se ve en la foto), los alimentos por franja y los totales.
// La foto no se guarda en ningún momento: eso lo decide el usuario al revisar la estimación.
class MealEstimatePhoto {
  final String description;
  final List<MealEstimateAudioItem> items;
  // Lo que suma cada franja y el total del día, tal cual los manda la API (se guardan crudo:
  // la pantalla recalcula todo con los gramos que elija el usuario)
  final Map<String, dynamic> byMeal;
  final Map<String, dynamic> totals;
  final String source;
  final String attribution;

  const MealEstimatePhoto({required this.description, required this.items, required this.byMeal, required this.totals, required this.source, required this.attribution});

  factory MealEstimatePhoto.fromJson(Map<String, dynamic> json) {
    return MealEstimatePhoto(
      description: json['description'] as String? ?? '',
      items: (json['items'] as List? ?? []).map((item) => MealEstimateAudioItem.fromJson(item as Map<String, dynamic>)).toList(),
      byMeal: json['byMeal'] as Map<String, dynamic>? ?? {},
      totals: json['totals'] as Map<String, dynamic>? ?? {},
      source: json['source'] as String? ?? '',
      attribution: json['attribution'] as String? ?? '',
    );
  }

  // Las calorías totales del día que calcula la API con la estimación tal cual (totals.day)
  int get totalDayCalories => (totals['day'] as num? ?? 0).round();
}