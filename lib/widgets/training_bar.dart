import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/training.dart';
import '../models/training_draft.dart';
import '../providers/auth_provider.dart';
import '../screens/training_session_screen.dart';
import '../services/training_draft_store.dart';
import '../theme/app_colors.dart';
import 'elapsed_time.dart';

// La barra del entrenamiento minimizado (o que quedó a medias): cuánto lleva y el ejercicio que toca.
// Al pulsarla se vuelve al entreno; la papelera lo descarta. Sin entreno a medias no ocupa nada.
class TrainingBar extends StatefulWidget {
  const TrainingBar({super.key});

  @override
  State<TrainingBar> createState() => _TrainingBarState();
}

class _TrainingBarState extends State<TrainingBar> {
  @override
  void initState() {
    super.initState();
    // Si la app se cerró a medias, el entreno está guardado en el móvil
    final userId = context.read<AuthProvider>().user?.id;
    if (userId != null) TrainingDraftStore.load(userId);
  }

  void _open(TrainingDraft draft) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
  }

  // Pide confirmación y, si acepta, borra el entreno
  Future<void> _discard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Descartar entrenamiento'),
        content: const Text('Se perderá lo que habías apuntado. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Volver')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Descartar')),
        ],
      ),
    );

    if (confirmed == true) await TrainingDraftStore.clear();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final success = Theme.of(context).brightness == Brightness.dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final userId = context.watch<AuthProvider>().user?.id;

    return ValueListenableBuilder<TrainingDraft?>(
      valueListenable: TrainingDraftStore.current,
      builder: (context, draft, _) {
        if (draft == null || draft.userId != userId) return const SizedBox.shrink();

        // El ejercicio que toca o, si ya están todos hechos, el último
        final exercise = TrainingProgress(draft.exercises).current ?? (draft.exercises.isEmpty ? null : draft.exercises.last);

        return Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: InkWell(
            onTap: () => _open(draft),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                children: [
                  IconButton(icon: const Icon(Icons.keyboard_arrow_up), tooltip: 'Abrir entrenamiento', onPressed: () => _open(draft)),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // En un móvil estrecho o con la letra grande, se encoge en vez de salirse
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Icon(Icons.circle, size: 10, color: success),
                              const SizedBox(width: 6),
                              const Text('Entrenamiento ', style: TextStyle(fontWeight: FontWeight.bold)),
                              ElapsedTime(since: draft.startedAt),
                            ],
                          ),
                        ),
                        Text(
                          exercise?.exercise.displayName() ?? 'Sin ejercicios todavía',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(icon: Icon(Icons.delete_outline, color: scheme.error), tooltip: 'Descartar entrenamiento', onPressed: _discard),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
