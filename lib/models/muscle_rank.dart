import 'dart:ui';

import 'period_muscles.dart';

// El rango de fuerza relativa de un grupo muscular (GET /users/me/progress/muscle-ranks).
// La fuerza relativa es el 1RM estimado entre el peso corporal. El backend calcula el rango y cuánto falta;
// aquí solo se leen los datos y se pintan.

// Rangos de menor a mayor, con su color. El nombre se escribe siempre al lado para no depender solo del color
const rankColors = {
  'Principiante': Color(0xFF8B8A80),
  'Bronce': Color(0xFFCD7F32),
  'Plata': Color(0xFFC0C4CC),
  'Oro': Color(0xFFFFD012),
  'Platino': Color(0xFF7FE3D8),
  'Diamante': Color(0xFF6CB6FF),
};

// Fuerza relativa mínima de cada rango (la misma que en la API), para la barra hacia el siguiente
const rankMinimums = {
  'Principiante': 0.0,
  'Bronce': 0.5,
  'Plata': 0.75,
  'Oro': 1.0,
  'Platino': 1.5,
  'Diamante': 2.0,
};

// Los grupos que se enseñan, en orden (la API también devuelve cardio, que no tiene rango útil)
const rankCategories = ['CHEST', 'BACK', 'LEGS', 'SHOULDERS', 'ARMS', 'CORE'];

class NextRank {
  final String name;
  final double minimum;

  NextRank({required this.name, required this.minimum});
}

class MuscleRank {
  final String category;
  // ready: hay rango; missing_body_weight: falta apuntar el peso; missing_valid_sets: faltan series válidas
  final String status;
  final double? relativeStrength;
  final String? rank;
  final NextRank? nextRank;

  MuscleRank({required this.category, required this.status, this.relativeStrength, this.rank, this.nextRank});

  factory MuscleRank.fromJson(Map<String, dynamic> json) {
    final next = json['nextRank'] as Map<String, dynamic>?;

    return MuscleRank(
      category: json['category'] as String,
      status: json['status'] as String,
      relativeStrength: (json['relativeStrength'] as num?)?.toDouble(),
      rank: json['rank'] as String?,
      nextRank: next == null ? null : NextRank(name: next['name'] as String, minimum: (next['minimum'] as num).toDouble()),
    );
  }

  bool get isReady => status == 'ready' && rank != null && relativeStrength != null;

  String get categoryName => categoryNames[category] ?? category;

  // Lo que falta para el siguiente rango, en veces el peso corporal (por ejemplo 0,25). null si no hay siguiente
  double? get missing {
    final next = nextRank;
    final strength = relativeStrength;
    if (!isReady || next == null || strength == null) return null;
    return ((next.minimum - strength) * 100).round() / 100;
  }

  // Cuánto de la barra se llena hacia el siguiente rango, de 0 a 1. Con el rango máximo, llena
  double get progress {
    final next = nextRank;
    final strength = relativeStrength;
    if (!isReady || strength == null) return 0;
    if (next == null) return 1;
    final current = rankMinimums[rank] ?? 0;
    return ((strength - current) / (next.minimum - current)).clamp(0.0, 1.0);
  }
}

class MuscleRanks {
  final double? bodyWeightKg;
  final List<MuscleRank> muscles;

  MuscleRanks({this.bodyWeightKg, required this.muscles});

  factory MuscleRanks.fromJson(Map<String, dynamic> json) {
    final all = [for (final item in (json['muscles'] as List? ?? [])) MuscleRank.fromJson(item as Map<String, dynamic>)];

    return MuscleRanks(
      bodyWeightKg: (json['bodyWeightKg'] as num?)?.toDouble(),
      // Solo los grupos de la figura y en su orden
      muscles: [for (final category in rankCategories) ...all.where((m) => m.category == category)],
    );
  }
}
