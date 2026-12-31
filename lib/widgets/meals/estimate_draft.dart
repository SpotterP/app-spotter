import 'package:flutter/material.dart';

import '../../models/meal_estimate_audio.dart';
import '../../utils/meal_math.dart';

// Una estimación por voz o por foto que se revisa antes de guardar:
// cada alimento lleva su franja y sus gramos, y los dos se pueden cambiar
class EstimateDraft {
  final String title;
  final String understood;
  final List<MealEstimateAudioItem> items;
  final List<TextEditingController> gramControllers;

  EstimateDraft({required this.title, required this.understood, required List<MealEstimateAudioItem> items})
      : items = List.of(items),
        gramControllers = [for (final item in items) TextEditingController(text: '${item.grams}')];

  // Los gramos que se enseñan: los escritos, o los sugeridos si no hay un número válido
  int grams(int index) => parseGrams(gramControllers[index].text) ?? items[index].grams;

  int calories(int index) => mealCalories(items[index].food.caloriesPer100g, grams(index));

  int get totalCalories => [for (var index = 0; index < items.length; index++) calories(index)].fold(0, (sum, kcal) => sum + kcal);

  void dispose() {
    for (final controller in gramControllers) {
      controller.dispose();
    }
  }
}
