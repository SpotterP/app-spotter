import 'package:flutter/material.dart';

import '../../models/music.dart';
import '../../models/training.dart';
import '../../services/rest_timer.dart';
import '../../theme/app_palette.dart';
import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';
import '../load/height_dialog.dart';
import '../rest_timer_panel.dart';
import '../session_muscles_card.dart';
import 'mini_figure.dart';
import 'session_rows.dart';

// Cómo va un ejercicio, para la rutina completa
String _progressText(SessionRows rows, ActiveExercise exercise) {
  final table = rows.of(exercise);
  final total = table.rows.length;
  final done = table.doneCount;
  final reps = exercise.plannedReps;
  final unit = timeUnitOf(exercise.exercise) == TimeUnit.seconds ? ' s' : '';
  final text = done == total && total > 0
      ? 'Hecho'
      : done > 0
          ? '$done de $total series'
          : '${total == 1 ? '1 serie' : '$total series'}${reps == null ? '' : ' de $reps$unit'}';
  return exercise.supersetGroup == null ? text : '$text, superserie';
}

// Todos los ejercicios del entreno y la figura con lo trabajado. Devuelve el elegido, o
// «añadir» si se pide uno nuevo
Future<({ActiveExercise? exercise, bool add})?> showExercisesSheet(
  BuildContext context, {
  required String name,
  required List<ActiveExercise> exercises,
  required SessionRows rows,
}) {
  return showKitSheet(
    context,
    title: name,
    builder: (context) {
      final p = context.palette;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final exercise in exercises)
            KitRow(
              leading: MetalSurface(
                metal: Metal.plain,
                radius: 16,
                child: MiniFigure(exercise: exercise.exercise, size: 50),
              ),
              title: exercise.exercise.displayName(),
              subtitle: _progressText(rows, exercise),
              trailing: _progressText(rows, exercise).startsWith('Hecho')
                  ? Icon(Icons.check_rounded, color: p.accentText)
                  : const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).pop((exercise: exercise, add: false)),
            ),
          const SizedBox(height: 14),
          MetalButton(label: 'Añadir ejercicio', icon: Icons.add, onPressed: () => Navigator.of(context).pop((exercise: null, add: true))),
          if (exercises.isNotEmpty) ...[
            const SizedBox(height: 14),
            SessionMusclesCard(progress: TrainingProgress(exercises)),
          ],
        ],
      );
    },
  );
}

enum ExerciseOption { howTo, replace, add, remove }

// Lo que se puede hacer con el ejercicio que se está viendo: su descanso, cómo se hace, la altura
// de la máquina, sustituirlo, añadir otro o quitarlo
Future<ExerciseOption?> showOptionsSheet(
  BuildContext context, {
  required ActiveExercise exercise,
  required RestTimer timer,
  required VoidCallback onHeight,
  double? lastHeight,
}) {
  final equipment = timeUnitOf(exercise.exercise) == null ? equipmentOf(exercise.exercise) : null;
  // En las máquinas de placas y de discos la altura ya está junto a lo que se carga
  final heightElsewhere = equipment == Equipment.plateMachine || equipment == Equipment.stack || equipment == Equipment.cable;

  return showKitSheet<ExerciseOption>(
    context,
    title: exercise.exercise.displayName(),
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheet) {
        final height = exercise.height;
        void pop(ExerciseOption option) => Navigator.of(sheetContext).pop(option);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RestTimerSettings(
              timer: timer,
              exerciseId: exercise.exercise.id,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KitRow(leading: const Icon(Icons.play_arrow_rounded), title: 'Ver cómo se hace', onTap: () => pop(ExerciseOption.howTo)),
                  KitRow(leading: const Icon(Icons.swap_horiz_rounded), title: 'Sustituir ejercicio', onTap: () => pop(ExerciseOption.replace)),
                  KitRow(leading: const Icon(Icons.add), title: 'Añadir otro ejercicio', onTap: () => pop(ExerciseOption.add)),
                  _RemoveRow(onTap: () => pop(ExerciseOption.remove)),
                ],
              ),
            ),
            if (!heightElsewhere)
              KitRow(
                key: ValueKey('machine-height-${exercise.exercise.id}'),
                leading: const Icon(Icons.height),
                title: 'Altura de la máquina',
                subtitle: height != null
                    ? 'En el ${kilos(height)}'
                    : lastHeight != null
                        ? 'La última vez, ${kilos(lastHeight)}'
                        : 'Toca para apuntarla',
                last: true,
                onTap: () async {
                  if (!await editMachineHeight(context, exercise, lastHeight: lastHeight)) return;
                  onHeight();
                  if (context.mounted) setSheet(() {});
                },
              ),
          ],
        );
      },
    ),
  );
}

// La fila de quitar el ejercicio, en rojo
class _RemoveRow extends StatelessWidget {
  const _RemoveRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Pressable(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded, color: p.danger),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Quitar de este entreno', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.danger)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum FinishChoice { finish, discard }

// Al acabar con series sin hacer: qué se guarda y la opción de descartar
Future<FinishChoice?> showFinishSheet(BuildContext context, {required int done, required int total}) {
  final left = total - done;
  final text = done == 0
      ? 'Apunta al menos una serie antes de acabar.'
      : '${left == 1 ? 'Te queda 1 serie' : 'Te quedan $left series'}. ${done == 1 ? 'Se guarda la que has hecho' : 'Se guardan las $done que has hecho'}.';

  return showKitSheet<FinishChoice>(
    context,
    title: done == 0 ? 'Aún no hay nada que guardar' : '¿Acabas aquí?',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text, style: TextStyle(fontSize: 16, color: context.palette.inkMuted)),
        const SizedBox(height: 18),
        MetalButton(
          label: done == 0 ? 'Seguir entrenando' : 'Sí, acabar',
          kind: MetalButtonKind.gold,
          onPressed: () => Navigator.of(context).pop(done == 0 ? null : FinishChoice.finish),
        ),
        if (done > 0) ...[
          const SizedBox(height: 8),
          MetalButton(label: 'Seguir entrenando', onPressed: () => Navigator.of(context).pop()),
        ],
        MetalButton(label: 'Descartar el entreno', kind: MetalButtonKind.danger, onPressed: () => Navigator.of(context).pop(FinishChoice.discard)),
      ],
    ),
  );
}

// La playlist elegida para este entreno
void showMusicSheet(BuildContext context, {required MusicPlaylist playlist, String? routineName}) {
  showKitSheet<void>(
    context,
    title: 'Música',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(routineName == null ? 'La lista que has puesto para entrenar.' : 'La lista que has puesto a $routineName.'),
        const SizedBox(height: 8),
        KitRow(
          leading: const Icon(Icons.music_note),
          title: playlist.name,
          subtitle: playlist.tracks > 0 ? '${playlist.tracks} canciones' : 'Playlist del entreno',
          last: true,
        ),
      ],
    ),
  );
}
