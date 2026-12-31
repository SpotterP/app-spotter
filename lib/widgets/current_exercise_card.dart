import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/training.dart';
import '../services/rest_timer.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'chrome_card.dart';
import 'exercise_media.dart';
import 'numeric_keypad.dart';
import 'rest_timer_panel.dart';
import 'set_table.dart';
import 'superset_mark.dart';

// Lo que necesita la tabla de series de un ejercicio: lo de la última vez y qué hacer al apuntar, cambiar series o quitar el ejercicio
class ExerciseTableData {
  final List<SessionSet>? lastSets;
  final VoidCallback onSetDone;
  final VoidCallback onChanged;
  final RestTimer restTimer;
  final ValueChanged<NumericKeypadTarget?>? onKeypadTarget;
  final VoidCallback? onRemove;

  const ExerciseTableData({required this.lastSets, required this.onSetDone, required this.onChanged, required this.restTimer, this.onKeypadTarget, this.onRemove});

  Widget table(ActiveExercise exercise) => SetTable(
        exercise: exercise,
        lastSets: lastSets,
        onSetDone: onSetDone,
        onChanged: onChanged,
        onKeypadTarget: onKeypadTarget,
      );
}

// El ejercicio que toca ahora, destacado: "Toca ahora", lo previsto, Ver cómo se hace, el descanso y su tabla
class CurrentExerciseCard extends StatelessWidget {
  final ActiveExercise exercise;
  final ExerciseTableData data;

  const CurrentExerciseCard({super.key, required this.exercise, required this.data});

  @override
  Widget build(BuildContext context) {
    // La tarjeta activa se destaca con el borde del acento, que sube de color al aparecer. Va sobre la
    // chapa del tema, con un tinte muy suave del mismo acento
    final accent = context.palette.accent;
    Widget card(double lit) => ChromeCard(
          margin: const EdgeInsets.only(bottom: 12),
          tint: accent.withValues(alpha: 0.06),
          borderColor: accent.withValues(alpha: 0.55 + 0.45 * lit),
          // El borde sube de grosor a la vez que de color, como antes
          borderWidth: 1 + 0.8 * lit,
          child: Padding(padding: const EdgeInsets.all(14), child: CurrentExerciseBody(exercise: exercise, data: data)),
        );

    if (MediaQuery.disableAnimationsOf(context)) return card(1);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, lit, _) => card(lit),
    );
  }
}

// El contenido del ejercicio que toca, sin tarjeta: también va dentro de una superserie
class CurrentExerciseBody extends StatelessWidget {
  final ActiveExercise exercise;
  final ExerciseTableData data;

  const CurrentExerciseBody({super.key, required this.exercise, required this.data});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: context.palette.accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(999)),
              child: Text('Toca ahora', style: AppTheme.section(context, size: 11, color: context.palette.accent)),
            ),
            if (data.onRemove != null)
              IconButton(
                icon: Icon(Icons.delete_outline, size: 20, color: scheme.onSurfaceVariant),
                tooltip: 'Quitar ejercicio',
                visualDensity: VisualDensity.compact,
                onPressed: data.onRemove,
              ),
          ],
        ),
        const SizedBox(height: 8),
        // El nombre del ejercicio, como cifra: Spotter Display y tracking apretado
        Text(exercise.exercise.displayName(), style: AppTheme.figure(context, size: 21)),
        if (exercise.plannedSets != null)
          Text('Te toca: ${exercise.plannedSets} series de ${exercise.plannedReps}', style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        // En un móvil estrecho el descanso baja a otra línea en vez de desbordarse
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () => showExerciseMediaSheet(context, exercise),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: const Text('Ver cómo se hace'),
            ),
            RestButton(timer: data.restTimer, exerciseId: exercise.exercise.id),
          ],
        ),
        const SizedBox(height: 8),
        data.table(exercise),
      ],
    );
  }
}

// Un ejercicio plegado, en lista: los hechos ("4 de 4 series · mejor 80 kg × 8") y los pendientes
// ("3 series de 12 · pendiente"). Al tocarlo se despliega su tabla, para corregir o adelantar series.
class ExerciseRow extends StatefulWidget {
  final ActiveExercise exercise;
  final ExerciseTableData data;

  const ExerciseRow({super.key, required this.exercise, required this.data});

  // La serie de más peso (a igualdad, más repeticiones) de un ejercicio, o null si no tiene series
  static ActiveSet? bestSet(ActiveExercise exercise) {
    ActiveSet? best;
    for (final s in exercise.sets) {
      if (best == null || s.weight > best.weight || (s.weight == best.weight && s.reps > best.reps)) best = s;
    }
    return best;
  }

  @override
  State<ExerciseRow> createState() => _ExerciseRowState();
}

class _ExerciseRowState extends State<ExerciseRow> {
  bool _open = false;

  String _summary() {
    final e = widget.exercise;
    if (e.isDone) {
      final best = ExerciseRow.bestSet(e);
      final total = e.plannedSets ?? e.sets.length;
      return '${e.sets.length} de $total series${best == null ? '' : ' · mejor ${formatWeight(best.weight)} kg × ${best.reps}'}';
    }
    final planned = e.plannedSets == null ? '' : '${e.plannedSets} series de ${e.plannedReps} · ';
    return '${planned}pendiente';
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise;
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    const fold = Duration(milliseconds: 240);

    final chevron = Icon(Icons.expand_more, color: scheme.onSurfaceVariant);
    final body = _open
        ? Column(
            key: const ValueKey('exercise_row_open'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showExerciseMediaSheet(context, e),
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: const Text('Ver cómo se hace'),
                ),
              ),
              widget.data.table(e),
            ],
          )
        : const SizedBox(key: ValueKey('exercise_row_closed'), width: double.infinity, height: 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                if (e.isDone) ...[
                  CircleAvatar(radius: 14, backgroundColor: context.palette.accent, child: Icon(Icons.check, size: 18, color: context.palette.onAccent)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.exercise.displayName(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(_summary(), style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (widget.data.onRemove != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 20, color: scheme.onSurfaceVariant),
                    tooltip: 'Quitar ejercicio',
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.data.onRemove,
                  ),
                // El chevron gira al plegar y desplegar en vez de cambiar de icono
                if (reduce)
                  Transform.rotate(angle: _open ? math.pi : 0, child: chevron)
                else
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: fold,
                    curve: Curves.easeOutCubic,
                    child: chevron,
                  ),
              ],
            ),
          ),
        ),
        // La tabla se despliega y se recoge suave, con su fundido
        if (reduce)
          body
        else
          AnimatedSize(
            duration: fold,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: fold,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => SizeTransition(
                sizeFactor: animation,
                alignment: AlignmentDirectional.topStart,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: body,
            ),
          ),
      ],
    );
  }
}

// Un ejercicio suelto en su tarjeta: el que toca, destacado, y los demás plegados
class SessionExerciseItem extends StatelessWidget {
  final ActiveExercise exercise;
  final bool isCurrent;
  final ExerciseTableData data;

  const SessionExerciseItem({super.key, required this.exercise, required this.isCurrent, required this.data});

  @override
  Widget build(BuildContext context) {
    if (isCurrent) return CurrentExerciseCard(exercise: exercise, data: data);

    return ChromeCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: ExerciseRow(exercise: exercise, data: data)),
    );
  }
}

// Los ejercicios de una misma superserie, juntos en una tarjeta: se descansa al acabar el grupo.
// El que toca va desplegado y los demás plegados, con una franja amarilla a la izquierda.
class SupersetGroupCard extends StatelessWidget {
  final int group;
  final List<ActiveExercise> exercises;
  final ActiveExercise? current;
  final ExerciseTableData Function(ActiveExercise) dataFor;

  const SupersetGroupCard({super.key, required this.group, required this.exercises, required this.current, required this.dataFor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SupersetMark(group: group),
                const SizedBox(width: 8),
                Expanded(child: Text('descanso al acabar el grupo', textAlign: TextAlign.end, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))),
              ],
            ),
            for (final e in exercises)
              Container(
                decoration: BoxDecoration(border: Border(left: BorderSide(color: context.palette.accent, width: 3))),
                padding: const EdgeInsets.only(left: 10),
                child: identical(e, current)
                    ? Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: CurrentExerciseBody(exercise: e, data: dataFor(e)))
                    : ExerciseRow(exercise: e, data: dataFor(e)),
              ),
          ],
        ),
      ),
    );
  }
}
