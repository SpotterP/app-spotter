// Los músculos que ha trabajado el usuario en un periodo (semana o mes).
// Lo calcula el backend con GET /users/me/progress/muscles; aquí solo se leen los datos,
// se calcula el periodo en hora local y se decide el tono de cada grupo.

import 'dart:ui';

import 'workout.dart';

// Los dos periodos que se pueden ver: el actual, semana o mes
enum MusclePeriod { week, month }

// Un periodo con su principio (incluido) y su fin (excluido), en hora local
class PeriodRange {
  final DateTime from;
  final DateTime to;

  PeriodRange(this.from, this.to);
}

// El periodo en curso. La semana va de lunes 00:00 al lunes siguiente 00:00, y el mes es el mes natural.
// Se construye con DateTime(año, mes, día) y no sumando 7 días, para que un cambio de hora no lo desplace.
// Como `to` no entra, un entrenamiento del domingo a las 23:50 cuenta en la semana que acaba
// y el del lunes a las 00:10 en la siguiente.
PeriodRange periodRange(MusclePeriod period, DateTime now) {
  if (period == MusclePeriod.week) {
    // weekday: lunes = 1 ... domingo = 7
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    return PeriodRange(monday, DateTime(monday.year, monday.month, monday.day + 7));
  }

  return PeriodRange(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
}

// Series que hacen falta para llegar a cada tono (1 a 4). El mes pide más porque tiene más entrenamientos
const intensitySteps = {
  MusclePeriod.week: [1, 4, 7, 10],
  MusclePeriod.month: [1, 9, 17, 25],
};

// Tono de un grupo según sus series: 0 (sin entrenar, gris) y de 1 (suave) a 4 (fuerte)
int intensityLevel(int sets, MusclePeriod period) {
  var level = 0;
  final steps = intensitySteps[period]!;

  for (var i = 0; i < steps.length; i++) {
    if (sets >= steps[i]) level = i + 1;
  }

  return level;
}

// Los grupos musculares del backend (EXERCISE_CATEGORIES) con su nombre en español
const categoryNames = {
  'CHEST': 'Pecho',
  'BACK': 'Espalda',
  'LEGS': 'Pierna',
  'SHOULDERS': 'Hombro',
  'ARMS': 'Brazo',
  'CORE': 'Core',
  'CARDIO': 'Cardio',
};

// Un ejercicio que ha aportado series a un grupo
class MuscleExercise {
  final String id;
  final String name;
  final String? nameEn;
  final String? nameCa;
  final int sets;

  MuscleExercise({required this.id, required this.name, this.nameEn, this.nameCa, required this.sets});

  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);

  factory MuscleExercise.fromJson(Map<String, dynamic> json) {
    return MuscleExercise(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      nameEn: json['nameEn'] as String?,
      nameCa: json['nameCa'] as String?,
      sets: (json['sets'] as num?)?.toInt() ?? 0,
    );
  }
}

// Un grupo muscular entrenado en el periodo. Cada grupo sale una sola vez, aunque se hayan hecho
// varios ejercicios de él
class MuscleGroup {
  final String category;
  final int sets;
  // Volumen: repeticiones × peso, en kg
  final num volume;
  // Última vez que se entrenó, en hora local
  final DateTime? lastDate;
  final List<MuscleExercise> exercises;

  MuscleGroup({required this.category, required this.sets, required this.volume, required this.lastDate, required this.exercises});

  factory MuscleGroup.fromJson(Map<String, dynamic> json) {
    final last = json['lastDate'];

    return MuscleGroup(
      category: json['category'] ?? '',
      sets: (json['sets'] as num?)?.toInt() ?? 0,
      volume: json['volume'] ?? 0,
      lastDate: last is String ? DateTime.tryParse(last)?.toLocal() : null,
      exercises: (json['exercises'] as List? ?? []).map((e) => MuscleExercise.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

// Lo que devuelve GET /users/me/progress/muscles (la parte "muscles")
class PeriodMuscles {
  final DateTime from;
  final DateTime to;
  final int totalSessions;
  final List<MuscleGroup> groups;

  PeriodMuscles({required this.from, required this.to, required this.totalSessions, required this.groups});

  // Sin entrenamientos en el periodo: la figura va toda en gris y se avisa
  bool get isEmpty => totalSessions == 0;

  factory PeriodMuscles.fromJson(Map<String, dynamic> json) {
    return PeriodMuscles(
      from: DateTime.parse(json['from']).toLocal(),
      to: DateTime.parse(json['to']).toLocal(),
      totalSessions: (json['totalSessions'] as num?)?.toInt() ?? 0,
      groups: (json['groups'] as List? ?? []).map((g) => MuscleGroup.fromJson(g as Map<String, dynamic>)).toList(),
    );
  }

  // El grupo de una categoría, o null si no se ha entrenado
  MuscleGroup? group(String category) {
    for (final g in groups) {
      if (g.category == category) return g;
    }
    return null;
  }

  // Series de una categoría (0 si no se ha entrenado)
  int setsOf(String category) => group(category)?.sets ?? 0;
}
