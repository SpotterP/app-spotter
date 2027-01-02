import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../../utils/supersets.dart';
import '../kit/kit.dart';
import 'how_to.dart';
import 'routine_info.dart';

// La hoja de un ejercicio de la rutina: series, repeticiones, superserie, moverlo, ver cómo se hace y
// quitarlo. Trabaja sobre la lista de la rutina y avisa con onChanged; el ejercicio se sigue por el
// objeto, no por la posición, porque se puede mover
Future<void> showExerciseOptions(
  BuildContext context, {
  required WorkoutExercise row,
  required List<WorkoutExercise> Function() rows,
  required void Function(VoidCallback change) onChanged,
  required VoidCallback onRemove,
}) {
  return showKitSheet<void>(
    context,
    title: row.exercise.displayName(),
    builder: (sheet) => StatefulBuilder(
      builder: (context, setSheet) {
        void change(VoidCallback action) {
          onChanged(action);
          setSheet(() {});
        }

        final list = rows();
        final index = list.indexOf(row);
        // Al quitarlo, la hoja se cierra y deja de estar en la lista
        if (index < 0) return const SizedBox.shrink();
        final links = supersetLinks([for (final r in list) r.supersetGroup]);
        final next = index + 1 < list.length ? list[index + 1] : null;

        void move(int step) => change(() {
              list
                ..removeAt(index)
                ..insert(index + step, row);
              renumberSupersets(list);
            });

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Stepper(
              value: countLabel(row.sets, 'serie', 'series'),
              less: 'Una serie menos',
              more: 'Una serie más',
              onLess: row.sets > 1 ? () => change(() => row.sets--) : null,
              onMore: () => change(() => row.sets++),
            ),
            const SizedBox(height: 8),
            _Stepper(
              value: countLabel(row.reps, 'repetición', 'repeticiones'),
              less: 'Una repetición menos',
              more: 'Una repetición más',
              onLess: row.reps > 1 ? () => change(() => row.reps--) : null,
              onMore: () => change(() => row.reps++),
            ),
            const SizedBox(height: 10),
            if (next != null && (links[index] || canLinkSuperset(links, index)))
              MergeSemantics(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Superserie con ${next.exercise.displayName()}'),
                  subtitle: const Text('Los haces seguidos y descansas al final (máximo $maxSupersetSize)'),
                  value: links[index],
                  onChanged: (_) => change(() {
                    links[index] = !links[index];
                    renumberSupersets(list, links);
                  }),
                ),
              ),
            KitRow(leading: const Icon(Icons.play_arrow_rounded), title: 'Ver cómo se hace', trailing: const Icon(Icons.chevron_right), onTap: () => showHowTo(context, row.exercise), last: true),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: MetalButton(label: 'Subir', icon: Icons.arrow_upward, onPressed: index > 0 ? () => move(-1) : null)),
                const SizedBox(width: 10),
                Expanded(child: MetalButton(label: 'Bajar', icon: Icons.arrow_downward, onPressed: next != null ? () => move(1) : null)),
              ],
            ),
            const SizedBox(height: 10),
            MetalButton(label: 'Listo', kind: MetalButtonKind.gold, onPressed: () => Navigator.of(sheet).pop()),
            MetalButton(
              label: 'Quitar de la rutina',
              kind: MetalButtonKind.danger,
              onPressed: () {
                Navigator.of(sheet).pop();
                onRemove();
              },
            ),
          ],
        );
      },
    ),
  );
}

// Rehace los números de las superseries: solo siguen juntos los que están seguidos
void renumberSupersets(List<WorkoutExercise> rows, [List<bool>? links]) {
  final groups = supersetGroups(links ?? supersetLinks([for (final r in rows) r.supersetGroup]));
  for (var i = 0; i < rows.length; i++) {
    rows[i].supersetGroup = groups[i];
  }
}

class _Stepper extends StatelessWidget {
  final String value;
  final String less;
  final String more;
  final VoidCallback? onLess;
  final VoidCallback onMore;

  const _Stepper({required this.value, required this.less, required this.more, required this.onLess, required this.onMore});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundMetalButton(icon: Icons.remove, tooltip: less, onPressed: onLess),
        Expanded(
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(value.toUpperCase(), semanticsLabel: value, style: displayStyle(context, size: 24))),
        ),
        RoundMetalButton(icon: Icons.add, tooltip: more, onPressed: onMore),
      ],
    );
  }
}
