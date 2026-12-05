// El volumen (repeticiones × peso) de un músculo, el mío y el de mi amiga
class MuscleVolume {
  final String category;
  final double me;
  final double friend;

  MuscleVolume({required this.category, required this.me, required this.friend});

  factory MuscleVolume.fromJson(Map<String, dynamic> json) {
    return MuscleVolume(
        category: json['category'] ?? '',
        me: (json['me'] as num? ?? 0).toDouble(),
        friend: (json['friend'] as num? ?? 0).toDouble());
  }
}

// Lo que devuelve GET /users/me/friends/:friendId/compare: el nombre de la amiga y el volumen de cada músculo
class MuscleComparison {
  final String friendName;
  final List<MuscleVolume> muscles;

  MuscleComparison({required this.friendName, required this.muscles});

  factory MuscleComparison.fromJson(Map<String, dynamic> json) {
    final friend = json['friend'] as Map<String, dynamic>? ?? {};

    return MuscleComparison(
        friendName: friend['name'] ?? '',
        muscles: ((json['muscles'] as List?) ?? []).map((m) => MuscleVolume.fromJson(m as Map<String, dynamic>)).toList());
  }

  // Ninguna de las dos ha entrenado en el periodo: se enseña un mensaje en vez de la gráfica vacía
  bool get isEmpty => muscles.every((m) => m.me == 0 && m.friend == 0);
}
