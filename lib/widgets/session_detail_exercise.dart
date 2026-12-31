import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../theme/app_palette.dart';
import '../utils/dumbbell_load.dart';
import 'finish/dumbbell_painter.dart';
import 'finish/muscle_thumb.dart';
import 'kit/kit.dart';
import 'session_detail_stats.dart';
import 'superset_mark.dart';

// Los ejercicios de un entrenamiento, mío o de un amigo: una fila por ejercicio y, al tocarla, sus series.
// Cada serie lleva a la izquierda su número, o una letra si es especial: C calentamiento, F al fallo, D dropset
class SessionDetailExercises extends StatefulWidget {
  final TrainingSession session;

  const SessionDetailExercises({super.key, required this.session});

  @override
  State<SessionDetailExercises> createState() => _SessionDetailExercisesState();
}

class _SessionDetailExercisesState extends State<SessionDetailExercises> {
  // Las filas abiertas, por posición: un mismo ejercicio puede salir dos veces
  final _open = <int>{};

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final load = DumbbellLoad.fromSession(session);
    final exercises = session.exercises;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (exercises.isEmpty) const Text('Este entrenamiento no tiene ejercicios'),
        for (var i = 0; i < exercises.length; i++)
          _ExerciseRow(
            session: session,
            exercise: exercises[i],
            load: load,
            last: i == exercises.length - 1,
            open: _open.contains(i),
            onTap: () => setState(() => _open.contains(i) ? _open.remove(i) : _open.add(i)),
          ),
      ],
    );
  }
}

// El resumen de una fila: "62,5 kg × 10, 10, 9, 8" si todas pesan lo mismo, o serie a serie.
// El calentamiento no sale, salvo que no haya otra cosa
String setsSummary(List<SessionSet> sets) {
  final working = sets.where((s) => s.type != 'WARMUP').toList();
  final shown = working.isEmpty ? sets : working;
  if (shown.isEmpty) return 'Sin series';

  final weight = shown.first.weight;
  if (shown.any((s) => s.weight != weight)) {
    return shown.map((s) => '${formatThousands(s.weight)} × ${s.reps}').join(', ');
  }
  final reps = shown.map((s) => s.reps).join(', ');
  if (weight > 0) return '${formatThousands(weight)} kg × $reps';
  return reps == '1' ? '1 repetición' : '$reps repeticiones';
}

class _ExerciseRow extends StatelessWidget {
  final TrainingSession session;
  final SessionExercise exercise;
  final DumbbellLoad load;
  final bool last;
  final bool open;
  final VoidCallback onTap;

  const _ExerciseRow({
    required this.session,
    required this.exercise,
    required this.load,
    required this.last,
    required this.open,
    required this.onTap,
  });

  // El disco que puso en la mancuerna, para cuando no se sabe qué músculo trabaja
  Widget _plate(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final kg = exercise.sets.where((s) => s.type != 'WARMUP').fold<double>(0, (sum, s) => sum + s.reps * s.weight);

    return ExcludeSemantics(
      child: SizedBox(
        width: thumbSize,
        height: thumbSize,
        child: Center(
          child: Container(
            width: kg > 0 ? 12 : 22,
            height: kg > 0 ? thumbSize * load.plateHeight(kg) : 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? lightSteel : darkSteel),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final muted = TextStyle(fontSize: 13, color: palette.inkMuted);
    // Solo se marca la superserie si en este entreno hizo al menos dos de ella
    final inSuperset = exercise.supersetGroup != null &&
        session.exercises.where((e) => e.supersetGroup == exercise.supersetGroup).length > 1;
    // Las series normales se numeran seguidas; las especiales llevan letra y no gastan número
    var number = 0;

    final details = Padding(
      padding: const EdgeInsets.fromLTRB(thumbSize + 16, 0, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (exercise.height != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.height, size: 14, color: palette.inkMuted),
                const SizedBox(width: 4),
                Flexible(child: Text('Altura de la máquina: ${formatThousands(exercise.height!)}', style: muted)),
              ],
            ),
          // Sin el peso del usuario no hay calorías
          if (exercise.caloriesBurned != null) Text('${exercise.caloriesBurned} kcal', style: muted),
          for (final set in exercise.sets) _SetRow(set: set, number: set.type == 'NORMAL' ? ++number : null),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: palette.border))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                child: Row(
                  children: [
                    MuscleThumb(category: exercise.category, muscle: exercise.muscle, fallback: _plate(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (inSuperset) SupersetMark(group: exercise.supersetGroup!),
                          Text(exercise.displayName(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text(setsSummary(exercise.sets), style: muted),
                        ],
                      ),
                    ),
                    Icon(open ? Icons.expand_more : Icons.chevron_right, color: palette.inkMuted),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 180),
            alignment: Alignment.topLeft,
            child: open ? details : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

// La marca de cada tipo de serie: letra, color y la palabra que sigue a las repeticiones
({String letter, Color color, String? word}) _mark(BuildContext context, String type) {
  final palette = context.palette;
  return switch (type) {
    'WARMUP' => (letter: 'C', color: palette.accentText, word: null),
    'FAILURE' => (letter: 'F', color: palette.danger, word: 'al fallo'),
    'DROPSET' => (letter: 'D', color: Theme.of(context).colorScheme.tertiary, word: 'dropset'),
    _ => (letter: '', color: palette.inkMuted, word: null),
  };
}

class _SetRow extends StatelessWidget {
  final SessionSet set;
  // null en las series especiales
  final int? number;

  const _SetRow({required this.set, required this.number});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final mark = _mark(context, set.type);
    final small = TextStyle(fontSize: 12, color: palette.inkMuted);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(number == null ? mark.letter : '$number', style: TextStyle(fontWeight: FontWeight.w700, color: mark.color)),
          ),
          Flexible(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${formatThousands(set.weight)} kg × ${set.reps}'),
              if (mark.word != null) TextSpan(text: ' ${mark.word}', style: small),
              if (set.rpe != null) TextSpan(text: ', esfuerzo ${set.rpe}', style: small),
            ])),
          ),
          // La insignia de récord, solo en las series que baten una marca
          if (set.isRecord) ...[
            const SizedBox(width: 8),
            Icon(Icons.emoji_events, size: 16, color: palette.accentText),
            const SizedBox(width: 2),
            Text('Récord', style: TextStyle(color: palette.accentText, fontWeight: FontWeight.bold)),
          ],
        ],
      ),
    );
  }
}
