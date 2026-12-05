// Lee el objetivo de calorías que escribe el usuario. Devuelve null si no es un número entero.
int? parseCalorieGoal(String text) => int.tryParse(text.trim());

// Los límites que acepta la API para el objetivo de calorías al día
const minCalorieGoal = 500;
const maxCalorieGoal = 10000;

// Mensaje de error del campo objetivo, o null si está bien. Vacío es válido: significa "no tocar".
String? calorieGoalError(String? text) {
  final value = (text ?? '').trim();
  if (value.isEmpty) return null;

  final goal = parseCalorieGoal(value);
  if (goal == null || goal < minCalorieGoal || goal > maxCalorieGoal) {
    return 'Escribe un objetivo entero entre $minCalorieGoal y $maxCalorieGoal kcal';
  }
  return null;
}

// Lo que queda para llegar al objetivo del día, o lo que se ha pasado
String goalMessage(int total, int goal) {
  return total > goal
      ? 'Te has pasado ${total - goal} kcal'
      : 'Te quedan ${goal - total} kcal';
}
