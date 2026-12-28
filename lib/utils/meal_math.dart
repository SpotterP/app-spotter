import '../models/meal.dart';
import '../models/meal_estimate_audio.dart';

// Los gramos mínimo y máximo que acepta la API
const minGrams = 1;
const maxGrams = 5000;

// La API guarda como máximo 8 alimentos por lote (POST /users/me/meals/batch)
const maxBatchItems = 8;

// Calorías de una comida: kcal por 100 g × gramos / 100, redondeado (igual que hace la API)
int mealCalories(int caloriesPer100g, int grams) => (caloriesPer100g * grams / 100).round();

// Una décima como mucho: media décima de gramo no le sirve a nadie y así no salen decimales raros
double _round1(double value) => (value * 10).round() / 10;

// Los gramos de proteína, hidratos y grasa de un día
class MacroTotals {
  final double protein;
  final double carbs;
  final double fat;

  const MacroTotals({required this.protein, required this.carbs, required this.fat});
}

// Los macros del día: los totales de la API si vienen, y si no la suma de las comidas.
// Las comidas sin macros (las de antes y las de alimentos sin ellos) suman 0: no se inventa un valor
MacroTotals dayMacros(DayMeals day) {
  double sum(double? Function(Meal meal) pick) => _round1(day.meals.fold<double>(0, (total, meal) => total + (pick(meal) ?? 0)));

  return MacroTotals(
    protein: day.totalProtein ?? sum((meal) => meal.protein),
    carbs: day.totalCarbs ?? sum((meal) => meal.carbs),
    fat: day.totalFat ?? sum((meal) => meal.fat),
  );
}

// Qué parte del total de gramos del día es cada macro, entre 0 y 1. Es lo que llena su barra:
// los tres gramos del día repartidos, sin inventar objetivos de nutrición
double macroShare(double value, MacroTotals totals) {
  final all = totals.protein + totals.carbs + totals.fat;
  return all > 0 ? (value / all).clamp(0.0, 1.0) : 0;
}

// Los gramos con una décima como mucho y coma decimal, como se escriben en español: 46,5
String formatGrams(double value) {
  final rounded = _round1(value);
  return rounded == rounded.roundToDouble() ? rounded.round().toString() : rounded.toStringAsFixed(1).replaceAll('.', ',');
}

// Lee los gramos que escribe el usuario. Devuelve null si no es un número entero
int? parseGrams(String text) => int.tryParse(text.trim());

// Mensaje de error del campo gramos, o null si está bien
String? gramsError(String? text) {
  final grams = parseGrams(text ?? '');
  if (grams == null || grams < minGrams || grams > maxGrams) {
    return 'Escribe los gramos, entre $minGrams y $maxGrams';
  }
  return null;
}

// El día de una fecha en formato AAAA-MM-DD, con la hora local del móvil.
// Así una cena a las 23:30 cuenta para ese día aunque en UTC ya sea el siguiente.
String dayKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

// Una franja del día con sus comidas y lo que suman
class MealGroup {
  final String time;
  final List<Meal> meals;
  final int calories;

  MealGroup({required this.time, required this.meals, required this.calories});
}

// Junta las comidas por franja, en el orden desayuno, comida, cena y snack. Las franjas sin comidas no salen.
List<MealGroup> groupByMealTime(List<Meal> meals) {
  final groups = <MealGroup>[];
  for (final time in mealTimes) {
    final own = meals.where((meal) => meal.mealTime == time).toList();
    if (own.isNotEmpty) {
      groups.add(MealGroup(time: time, meals: own, calories: own.fold<int>(0, (sum, meal) => sum + meal.calories)));
    }
  }
  return groups;
}

// Trocea una lista en tandas de como máximo `size` elementos, en orden.
// Sirve para guardar una comida con más de 8 alimentos sugeridos: una llamada por tanda.
List<List<T>> chunksOf<T>(List<T> items, int size) {
  if (size <= 0) return [];
  final chunks = <List<T>>[];
  for (var start = 0; start < items.length; start += size) {
    final end = start + size;
    chunks.add(items.sublist(start, end > items.length ? items.length : end));
  }
  return chunks;
}

// Los alimentos sugeridos de una franja del día. Los índices son los que tenía cada alimento
// en la lista de la respuesta de la API, para que la pantalla sepa con qué gramos mostrarlo.
class EstimateGroup {
  final String time;
  final List<int> indexes;

  EstimateGroup({required this.time, required this.indexes});
}

// Agrupa los alimentos sugeridos a partir del audio por franja, en el orden desayuno, comida,
// cena y snack. Las franjas sin alimentos no salen.
List<EstimateGroup> groupEstimateByMealTime(List<MealEstimateAudioItem> items) {
  final groups = <EstimateGroup>[];
  for (final time in mealTimes) {
    final indexes = <int>[];
    for (var index = 0; index < items.length; index++) {
      if (items[index].mealTime == time) indexes.add(index);
    }
    if (indexes.isNotEmpty) {
      groups.add(EstimateGroup(time: time, indexes: indexes));
    }
  }
  return groups;
}
