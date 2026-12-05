// Los gramos mínimo y máximo que acepta la API
const minGrams = 1;
const maxGrams = 5000;

// Calorías de una comida: kcal por 100 g × gramos / 100, redondeado (igual que hace la API)
int mealCalories(int caloriesPer100g, int grams) => (caloriesPer100g * grams / 100).round();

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
