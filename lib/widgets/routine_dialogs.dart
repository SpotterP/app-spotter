import 'package:flutter/material.dart';

import '../models/workout.dart';

// Los diálogos de gestionar rutinas, compartidos por Entrenar (RoutinesSection) y Plan (PlanScreen)

// Pide el nombre de una rutina nueva. Devuelve null si se cancela o se deja en blanco
Future<String?> askRoutineName(BuildContext context) async {
  var typed = '';
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Nueva rutina'),
      content: TextField(
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Por ejemplo, Pierna'),
        onChanged: (value) => typed = value,
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.of(context).pop(typed), child: const Text('Crear')),
      ],
    ),
  );

  return name == null || name.trim().isEmpty ? null : name.trim();
}

// Pide confirmación para borrar una rutina. Devuelve true si el usuario acepta
Future<bool> confirmDeleteRoutine(BuildContext context, Workout workout) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Borrar rutina'),
      content: Text('¿Seguro que quieres borrar «${workout.name}»?'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('Borrar', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      ],
    ),
  );

  return confirmed == true;
}
