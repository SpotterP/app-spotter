// El objetivo de entrenos por semana, con el que se cuenta la racha. La API acepta de 1 a 7.

// Vacío es null: no se toca el objetivo
int? parseWeeklyGoal(String text) => int.tryParse(text.trim());

String? weeklyGoalError(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return null;

  final goal = int.tryParse(text);
  if (goal == null || goal < 1 || goal > 7) return 'Pon un número de 1 a 7';
  return null;
}
