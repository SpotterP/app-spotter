import 'package:flutter/material.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/training.dart';
import 'body_figure.dart';
import 'chrome_card.dart';

// Los músculos que se van trabajando en el entrenamiento en curso: la misma figura del Progreso
// (frente y espalda, una al lado de la otra) que se va poniendo en amarillo a medida que se apuntan series.
// Sin ninguna serie apuntada, toda la figura está en gris. Al tocar un músculo se ve lo hecho de su grupo.
class SessionMusclesCard extends StatefulWidget {
  final TrainingProgress progress;

  const SessionMusclesCard({super.key, required this.progress});

  @override
  State<SessionMusclesCard> createState() => _SessionMusclesCardState();
}

class _SessionMusclesCardState extends State<SessionMusclesCard> {
  String? _selectedId;

  static String _sets(int n) => n == 1 ? '1 serie' : '$n series';

  // Lo hecho hoy del grupo de un músculo: sus series y los ejercicios que las han aportado
  void _showDetail(String muscleId) {
    final muscle = bodyMuscles[muscleId]!;
    final exercises = widget.progress.exercises.where((e) => e.exercise.category == muscle.category && e.sets.isNotEmpty).toList();
    final total = widget.progress.setsByCategory[muscle.category] ?? 0;
    final groupName = categoryNames[muscle.category] ?? muscle.category;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(groupName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              Text(muscle.name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (total == 0)
                Text('Todavía no has trabajado ${groupName.toLowerCase()} en este entrenamiento.')
              else ...[
                Text('${_sets(total)} en este entrenamiento', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                for (final e in exercises)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [Expanded(child: Text(e.exercise.displayName())), Text(_sets(e.sets.length))]),
                  ),
              ],
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _selectedId = null);
    });
  }

  // La leyenda: qué tono es cuántas series en este entrenamiento
  Widget _scale(BodyFigureColors colors) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    const steps = sessionIntensitySteps;

    Widget swatch(Color color, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontSize: 12, color: muted)),
          ],
        );

    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        swatch(colors.levelColor(0), '0'),
        for (var i = 0; i < steps.length; i++) swatch(colors.levelColor(i + 1), i < steps.length - 1 ? '${steps[i]}-${steps[i + 1] - 1}' : '${steps[i]}+'),
        Text('series hoy', style: TextStyle(fontSize: 12, color: muted)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BodyFigureColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final setsByCategory = widget.progress.setsByCategory;
    final levels = widget.progress.levelByCategory;

    // Los grupos trabajados, del que más series lleva al que menos
    final groups = setsByCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Músculos de hoy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Center(
              child: BodyFigure(
                levels: muscleLevels(levels),
                selectedId: _selectedId,
                maxWidth: 170,
                onMuscleTap: (id) {
                  setState(() => _selectedId = id);
                  _showDetail(id);
                },
              ),
            ),
            const SizedBox(height: 12),
            if (groups.isEmpty)
              Text('Apunta tu primera serie y verás aquí los músculos que trabajas.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final g in groups)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      // El cardio no tiene músculo en la figura: va con un icono en vez de un color
                      avatar: g.key == 'CARDIO'
                          ? const Icon(Icons.directions_run, size: 16)
                          : Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: colors.levelColor(levels[g.key] ?? 0),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                            ),
                      label: Text('${categoryNames[g.key] ?? g.key} · ${_sets(g.value)}'),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            _scale(colors),
          ],
        ),
      ),
    );
  }
}
