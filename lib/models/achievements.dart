// Un logro que se acaba de conseguir al terminar un entrenamiento: el ejercicio y el peso del hito
class NewAchievement {
  final String name;
  final num weight;

  NewAchievement({required this.name, required this.weight});

  // Un elemento de newAchievements de POST /users/me/sessions
  factory NewAchievement.fromJson(Map<String, dynamic> json) => NewAchievement(
        name: (json['exercise']?['name'] ?? '') as String,
        weight: json['weight'] as num,
      );
}

// Un hito conseguido: el peso y el día en que se logró
class UnlockedMilestone {
  final num weight;
  final DateTime date;

  UnlockedMilestone({required this.weight, required this.date});
}

// Los logros de un ejercicio (GET /users/me/achievements): el mejor peso, los hitos conseguidos y el siguiente
class ExerciseAchievements {
  final String name;
  final num bestWeight;
  final List<UnlockedMilestone> unlocked;
  // El siguiente hito. Es null si ya los tiene todos
  final num? next;

  ExerciseAchievements({required this.name, required this.bestWeight, required this.unlocked, required this.next});

  factory ExerciseAchievements.fromJson(Map<String, dynamic> json) => ExerciseAchievements(
        name: (json['exercise']?['name'] ?? '') as String,
        bestWeight: (json['bestWeight'] ?? 0) as num,
        unlocked: [
          for (final u in (json['unlocked'] as List? ?? []))
            UnlockedMilestone(weight: u['weight'] as num, date: DateTime.parse(u['date'] as String).toLocal()),
        ],
        next: json['next'] as num?,
      );
}
