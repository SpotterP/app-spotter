import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

// Las preguntas que salen después de guardar el entreno.
// Los avisos de récord y logro ya no viven aquí: van dentro de la pantalla de marcas
// (SavedMarksScreen en session_summary_screen.dart), no en diálogos seguidos (#354)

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