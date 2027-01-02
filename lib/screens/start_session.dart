import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import 'training_session_screen.dart';

// Con un entrenamiento a medias no se puede empezar otro sin decidir antes qué hacer con él: se
// pregunta si continuar con ese, descartarlo o dejarlo como está. Devuelve true solo si se puede
// empezar el nuevo (no había ninguno o se ha descartado). Si se elige continuar se abre el que había
// y, al volver, se llama a onSessionCompleted: el entreno puede haber terminado y las cifras cambian
Future<bool> confirmFreeToStart(BuildContext context, {Future<void> Function()? onSessionCompleted}) async {
  final userId = context.read<AuthProvider>().user?.id;
  if (userId == null) return true;

  final draft = await TrainingDraftStore.load(userId);
  if (draft == null) return true;
  if (!context.mounted) return false;

  final choice = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ya tienes un entrenamiento en curso'),
      content: Text(draft.workoutName ?? 'Entrenamiento libre'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop('discard'), child: const Text('Descartar y empezar otro')),
        FilledButton(onPressed: () => Navigator.of(context).pop('continue'), child: const Text('Continuar')),
      ],
    ),
  );
  if (!context.mounted) return false;

  if (choice == 'discard') {
    UsageTracker.instance.workoutDiscarded();
    await TrainingDraftStore.clear();
    return true;
  }
  if (choice == 'continue') {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
    await onSessionCompleted?.call();
  }
  return false;
}
