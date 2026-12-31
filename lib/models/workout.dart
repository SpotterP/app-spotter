import 'dart:ui';

import 'package:flutter/widgets.dart' show WidgetsBinding;

// Los días de la semana, de lunes a domingo. La API los guarda en inglés (la clave) y la app los
// enseña en español. Los usan el calendario y la pantalla de entrenar.
const weekDays = [
  ('MONDAY', 'Lunes'),
  ('TUESDAY', 'Martes'),
  ('WEDNESDAY', 'Miércoles'),
  ('THURSDAY', 'Jueves'),
  ('FRIDAY', 'Viernes'),
  ('SATURDAY', 'Sábado'),
  ('SUNDAY', 'Domingo'),
];

// El idioma del móvil, del que sale el nombre de los ejercicios
// Se lee del binding (es el mismo PlatformDispatcher.instance en la app y se puede cambiar en los tests)
Locale get deviceLocale => WidgetsBinding.instance.platformDispatcher.locale;

// El nombre en el idioma pedido: en -> nameEn, ca -> nameCa, cualquier otro -> name (español).
// Si falta la traducción (null o vacía) también name: nunca queda en blanco.
String localizedName(String name, String? nameEn, String? nameCa, [Locale? locale]) {
  final lang = (locale ?? deviceLocale).languageCode;
  final translated = lang == 'en' ? nameEn : (lang == 'ca' ? nameCa : null);
  return translated != null && translated.trim().isNotEmpty ? translated : name;
}

// Un ejercicio del catálogo (lo que devuelve GET /exercises)
class Exercise {
  final String id;
  final String name;
  // Traducciones del nombre. Pueden venir null (ejercicios creados a mano)
  final String? nameEn;
  final String? nameCa;
  // Categoría en inglés: CHEST, BACK, LEGS, SHOULDERS, ARMS, CORE o CARDIO
  final String category;
  // Músculo concreto si viene informado (si no, se usa la categoría)
  final String? muscle;
  // Material como lo manda el servidor (texto libre: "barbell", "polea alta"...). Puede faltar
  final String? equipment;

  // Dirección de la foto o el GIF, tal como la manda la API. null si el ejercicio no tiene imagen
  final String? mediaUrl;
  // IMAGE o GIF. null si no hay imagen
  final String? mediaType;

  Exercise({required this.id, required this.name, this.nameEn, this.nameCa, this.category = '', this.muscle, this.equipment, this.mediaUrl, this.mediaType});

  // El nombre para enseñar, en el idioma del móvil (o en el indicado)
  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);

  bool get hasMedia => mediaUrl != null && mediaUrl!.isNotEmpty;

  // La API manda el id como "_id"
  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      nameEn: json['nameEn'] as String?,
      nameCa: json['nameCa'] as String?,
      category: json['category'] ?? '',
      muscle: json['muscle'] as String?,
      equipment: json['equipment'] as String?,
      mediaUrl: json['mediaUrl'] as String?,
      mediaType: json['mediaType'] as String?,
    );
  }
}

// Un ejercicio dentro de una rutina, con sus propias series y repeticiones.
// sets y reps no son final porque la pantalla de editar los cambia.
class WorkoutExercise {
  final Exercise exercise;
  int sets;
  int reps;
  // Los ejercicios con el mismo número forman una superserie. Es null si va suelto
  int? supersetGroup;

  WorkoutExercise({required this.exercise, required this.sets, required this.reps, this.supersetGroup});
}

// Una rutina del usuario. El orden de la lista exercises es el orden de la rutina
class Workout {
  final String id;
  final String name;
  // Días de la semana en los que se hace la rutina (para el calendario).
  // La API los manda en inglés: MONDAY, TUESDAY... SUNDAY
  final List<String> days;
  final List<WorkoutExercise> exercises;

  Workout({required this.id, required this.name, required this.days, required this.exercises});

  // Convierte el JSON de la API en una Workout.
  // Cada ejercicio de la rutina llega con el ejercicio completo dentro (populate).
  // Si ya no existe en el catálogo llega como null y lo saltamos.
  factory Workout.fromJson(Map<String, dynamic> json) {
    final items = (json['exercises'] as List? ?? []).where((item) => item['exercise'] is Map);

    return Workout(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      days: (json['days'] as List? ?? []).map((d) => d.toString()).toList(),
      exercises: items
          .map((item) => WorkoutExercise(
                exercise: Exercise.fromJson(item['exercise']),
                sets: item['sets'] ?? 3,
                reps: item['reps'] ?? 10,
                supersetGroup: item['supersetGroup'] as int?,
              ))
          .toList(),
    );
  }
}

// Una plantilla de rutina (lo que devuelve GET /workout-templates): una rutina ya hecha que el usuario copia a las suyas.
// No tiene días: al copiarla se crea una rutina normal, del usuario.
class WorkoutTemplate {
  final String id;
  final String name;
  final String description;
  final List<WorkoutExercise> exercises;

  WorkoutTemplate({required this.id, required this.name, required this.description, required this.exercises});

  // Los ejercicios llegan completos (populate). Si alguno ya no existe llega como null y se salta
  factory WorkoutTemplate.fromJson(Map<String, dynamic> json) {
    final items = (json['exercises'] as List? ?? []).where((item) => item['exercise'] is Map);

    return WorkoutTemplate(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      exercises: items
          .map((item) => WorkoutExercise(
                exercise: Exercise.fromJson(item['exercise']),
                sets: item['sets'] ?? 3,
                reps: item['reps'] ?? 10,
                supersetGroup: item['supersetGroup'] as int?,
              ))
          .toList(),
    );
  }
}
