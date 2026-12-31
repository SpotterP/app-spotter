import 'package:flutter/material.dart';

import '../../models/period_muscles.dart';
import '../../models/workout.dart';
import '../exercise_media.dart';
import '../kit/kit.dart';

// El nombre del grupo de un ejercicio en español. Si no lo conocemos, la clave tal cual
String groupLabel(Exercise exercise) => categoryNames[exercise.category.toUpperCase()] ?? exercise.category;

// "Ver cómo se hace": la foto o el GIF (se carga al abrir). Con [action] trae un botón para elegirlo,
// y devuelve true si se ha pulsado
Future<bool> showHowTo(BuildContext context, Exercise exercise, {String? action}) async {
  final chosen = await showKitSheet<bool>(
    context,
    title: exercise.displayName(),
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExerciseMedia(exercise: exercise),
        const SizedBox(height: 10),
        Text(groupLabel(exercise)),
        if (action != null) ...[
          const SizedBox(height: 14),
          MetalButton(label: action, kind: MetalButtonKind.gold, onPressed: () => Navigator.of(sheet).pop(true)),
        ],
      ],
    ),
  );
  return chosen ?? false;
}
