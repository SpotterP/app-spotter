// Un alimento del catálogo (GET /foods), con sus calorías y sus macros por cada 100 g
class Food {
  final String id;
  final String name;
  final int caloriesPer100g;
  // Gramos de proteína, hidratos y grasa por cada 100 g. Faltan en el catálogo antiguo (solo calorías)
  final double? proteinPer100g;
  final double? carbsPer100g;
  final double? fatPer100g;

  Food({required this.id, required this.name, required this.caloriesPer100g, this.proteinPer100g, this.carbsPer100g, this.fatPer100g});

  factory Food.fromJson(Map<String, dynamic> json) {
    return Food(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      caloriesPer100g: (json['caloriesPer100g'] as num? ?? 0).round(),
      proteinPer100g: (json['proteinPer100g'] as num?)?.toDouble(),
      carbsPer100g: (json['carbsPer100g'] as num?)?.toDouble(),
      fatPer100g: (json['fatPer100g'] as num?)?.toDouble(),
    );
  }
}

// Las franjas del día en las que se apunta una comida, en el orden en que se enseñan
const mealTimes = ['desayuno', 'comida', 'cena', 'snack'];

// El nombre de una franja para enseñarlo
String mealTimeLabel(String time) {
  switch (time) {
    case 'desayuno':
      return 'Desayuno';
    case 'comida':
      return 'Comida';
    case 'cena':
      return 'Cena';
    default:
      return 'Snack';
  }
}

// Una comida que el usuario ha apuntado (POST y GET /users/me/meals)
class Meal {
  final String id;
  final Food food;
  final int grams;
  // Día en el que la comió (AAAA-MM-DD)
  final String date;
  // Calorías ya calculadas por la API
  final int calories;
  // Franja del día. Una comida sin franja (apuntada antes de que existieran) cuenta como snack
  final String mealTime;
  final String? source;
  // Gramos de proteína, hidratos y grasa ya calculados por la API. Faltan en las comidas apuntadas
  // antes de que existieran y en los alimentos que no los tienen: no se les inventa un valor
  final double? protein;
  final double? carbs;
  final double? fat;

  Meal({
    required this.id,
    required this.food,
    required this.grams,
    required this.date,
    required this.calories,
    this.mealTime = 'snack',
    this.source,
    this.protein,
    this.carbs,
    this.fat,
  });

  factory Meal.fromJson(Map<String, dynamic> json) {
    final foodData = json['food'] as Map<String, dynamic>? ?? {
      'name': json['foodName'] ?? '',
      'caloriesPer100g': json['caloriesPer100g'] ?? 0,
    };
    return Meal(
      id: json['_id'] ?? '',
      food: Food.fromJson(foodData),
      grams: (json['grams'] as num? ?? 0).round(),
      date: json['date'] ?? '',
      calories: (json['calories'] as num? ?? 0).round(),
      mealTime: mealTimes.contains(json['mealTime']) ? json['mealTime'] as String : 'snack',
      source: json['source'] as String?,
      protein: (json['protein'] as num?)?.toDouble(),
      carbs: (json['carbs'] as num?)?.toDouble(),
      fat: (json['fat'] as num?)?.toDouble(),
    );
  }
}

// Las comidas de un día con los totales de calorías y de macros
class DayMeals {
  final String date;
  final List<Meal> meals;
  final int totalCalories;
  // Totales del día. Pueden faltar si la API es anterior a los macros: entonces se suman las comidas
  final double? totalProtein;
  final double? totalCarbs;
  final double? totalFat;

  DayMeals({required this.date, required this.meals, required this.totalCalories, this.totalProtein, this.totalCarbs, this.totalFat});

  factory DayMeals.fromJson(Map<String, dynamic> json) {
    return DayMeals(
      date: json['date'] ?? '',
      meals: (json['meals'] as List? ?? []).map((m) => Meal.fromJson(m as Map<String, dynamic>)).toList(),
      totalCalories: (json['totalCalories'] as num? ?? 0).round(),
      totalProtein: (json['totalProtein'] as num?)?.toDouble(),
      totalCarbs: (json['totalCarbs'] as num?)?.toDouble(),
      totalFat: (json['totalFat'] as num?)?.toDouble(),
    );
  }
}
