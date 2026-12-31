import 'package:flutter/material.dart';

import '../../models/achievements.dart';
import '../../models/progress.dart';
import '../../theme/app_palette.dart';

// Las preguntas y avisos que salen después de guardar el entreno

// Pregunta qué hacer con la rutina de la que venía el entreno: mantenerla como estaba o dejarla
// con los ejercicios que se hicieron hoy. true: guardarlos; false o cerrar sin elegir: mantenerla
Future<bool?> askUpdateRoutine(BuildContext context, String workoutName) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Row(children: [Icon(Icons.fitness_center, color: dialogContext.palette.accent), const SizedBox(width: 8), const Flexible(child: Text('¿Y la rutina?'))]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('El entrenamiento ya está guardado. ¿Quieres que «$workoutName» se quede con los ejercicios que hiciste hoy?'),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Guardar los ejercicios que hice en la rutina')),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Mantener la rutina original')),
        ],
      ),
    ),
  );
}

// Avisa de los logros de peso que ha conseguido: el ejercicio y el peso del hito
Future<void> showAchievements(BuildContext context, List<NewAchievement> achievements) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(children: [Icon(Icons.military_tech, color: context.palette.accent), const SizedBox(width: 8), const Flexible(child: Text('¡Nuevo logro!'))]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final a in achievements) Text('${formatWeight(a.weight)} kg en ${a.name}')],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Genial'))],
    ),
  );
}

// Avisa de los récords que ha batido: el ejercicio y la serie
Future<void> showRecords(BuildContext context, List<NewRecord> records) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(children: [Icon(Icons.emoji_events, color: context.palette.accent), const SizedBox(width: 8), const Flexible(child: Text('¡Nuevo récord!'))]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final r in records) Text('${r.name}: ${r.reps} x ${formatWeight(r.weight)} kg')],
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Genial'))],
    ),
  );
}
