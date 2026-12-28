// Una propuesta de ejercicio a partir de una foto: lo que la API ha propuesto de la máquina o el
// espacio que se ve en ella. La propuesta no existe en la cuenta hasta que el usuario la confirma:
// entonces se manda a POST /users/me/exercises y se crea el ejercicio propio.
// La foto solo se manda para analizarla y no se guarda en ningún momento.
class ExerciseSuggestion {
  // Nombre propuesto en español
  final String name;
  // Nombre en inglés si lo trae la propuesta (null si no)
  final String? nameEn;
  // Categoría en inglés: CHEST, BACK, LEGS, SHOULDERS, ARMS, CORE o CARDIO
  final String category;
  // Músculo concreto si se conoce (null si no)
  final String? muscle;
  // Material o máquina si se conoce (null si no)
  final String? equipment;
  // Cómo se hace, paso a paso, si la propuesta los trae
  final List<String> instructions;
  // Lo que se ve en la foto que distingue esta opción de las otras (el agarre, la posición...).
  // Solo llega cuando la máquina permite varios ejercicios
  final String? difference;

  const ExerciseSuggestion({
    required this.name,
    required this.category,
    this.nameEn,
    this.muscle,
    this.equipment,
    this.instructions = const [],
    this.difference,
  });

  factory ExerciseSuggestion.fromJson(Map<String, dynamic> json) {
    return ExerciseSuggestion(
      name: json['name'] as String? ?? '',
      nameEn: json['nameEn'] as String?,
      category: json['category'] as String? ?? '',
      muscle: json['muscle'] as String?,
      equipment: json['equipment'] as String?,
      instructions: ((json['instructions'] as List? ?? [])).cast<String>(),
      difference: json['difference'] as String?,
    );
  }
}