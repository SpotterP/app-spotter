import 'meal.dart';
import 'meal_estimate.dart';

// Un alimento sugerido a partir del audio grabado. Lleva además la franja del día
// (desayuno, comida, cena o snack) en la que la API lo ha pensado.
// Hereda de MealEstimateItem para poder guardarlo con el mismo addBatch de la estimación por texto.
class MealEstimateAudioItem extends MealEstimateItem {
  final String mealTime;

  const MealEstimateAudioItem({required this.mealTime, required super.food, required super.grams, required super.calories, required super.estimateToken, super.source});

  factory MealEstimateAudioItem.fromJson(Map<String, dynamic> json) {
    return MealEstimateAudioItem(
      mealTime: mealTimes.contains(json['mealTime']) ? json['mealTime'] as String : 'snack',
      food: Food.fromJson(json['food'] as Map<String, dynamic>? ?? {}),
      grams: (json['grams'] as num? ?? 0).round(),
      calories: (json['calories'] as num? ?? 0).round(),
      estimateToken: json['estimateToken'] as String? ?? '',
      source: json['source'] as Map<String, dynamic>?,
    );
  }

  // Copia con la franja cambiada (cuando el usuario mueve el alimento a otra comida)
  MealEstimateAudioItem copyWith({String? mealTime}) {
    return MealEstimateAudioItem(
      mealTime: mealTime ?? this.mealTime,
      food: food,
      grams: grams,
      calories: calories,
      estimateToken: estimateToken,
      source: source,
    );
  }
}

// La respuesta de POST /users/me/meals/estimate-audio: lo que la API ha entendido del audio,
// los alimentos que sugiere (con su franja y su token para guardarlos) y lo que suman.
// Nada se guarda todavía: eso lo hace el usuario al revisar la estimación.
class MealEstimateAudio {
  final String transcription;
  final List<MealEstimateAudioItem> items;
  // Lo que suma cada franja y el total del día, tal cual los manda la API (se guardan crudo:
  // la pantalla recalcula todo con los gramos que elija el usuario)
  final Map<String, dynamic> byMeal;
  final Map<String, dynamic> totals;
  final String source;
  final String attribution;

  const MealEstimateAudio({required this.transcription, required this.items, required this.byMeal, required this.totals, required this.source, required this.attribution});

  factory MealEstimateAudio.fromJson(Map<String, dynamic> json) {
    return MealEstimateAudio(
      transcription: json['transcription'] as String? ?? '',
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