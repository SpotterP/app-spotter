import 'meal.dart';

class MealEstimateItem {
  final Food food;
  final int grams;
  final int calories;
  final String estimateToken;
  final Map<String, dynamic>? source;

  const MealEstimateItem({required this.food, required this.grams, required this.calories, required this.estimateToken, this.source});

  factory MealEstimateItem.fromJson(Map<String, dynamic> json) {
    return MealEstimateItem(
      food: Food.fromJson(json['food'] as Map<String, dynamic>? ?? {}),
      grams: (json['grams'] as num? ?? 0).round(),
      calories: (json['calories'] as num? ?? 0).round(),
      estimateToken: json['estimateToken'] as String? ?? '',
      source: json['source'] as Map<String, dynamic>?,
    );
  }
}

class MealEstimate {
  final List<MealEstimateItem> items;
  final int totalCalories;

  const MealEstimate({required this.items, required this.totalCalories});

  factory MealEstimate.fromJson(Map<String, dynamic> json) {
    return MealEstimate(
      items: (json['items'] as List? ?? []).map((item) => MealEstimateItem.fromJson(item as Map<String, dynamic>)).toList(),
      totalCalories: (json['totalCalories'] as num? ?? 0).round(),
    );
  }
}
