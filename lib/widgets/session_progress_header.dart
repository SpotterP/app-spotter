import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import 'kit/kit.dart';
import 'kit/pressable.dart';
import 'session/set_rows.dart';

// Los tramos de arriba: un trozo por ejercicio y una raya por serie. Las hechas van en tinta y la
// que toca en el acento. Al tocar un trozo se va a ese ejercicio
class SessionProgressHeader extends StatelessWidget {
  const SessionProgressHeader({
    super.key,
    required this.exercises,
    required this.current,
    required this.target,
    required this.onSelect,
  });

  final List<SetRows> exercises;
  // El ejercicio que se está viendo
  final SetRows? current;
  // La serie que toca: su ejercicio y su fila
  final (SetRows, int)? target;
  final ValueChanged<SetRows> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduce = reducedMotion(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          for (final rows in exercises)
            Expanded(
              flex: rows.rows.isEmpty ? 1 : rows.rows.length,
              child: Pressable(
                onTap: () => onSelect(rows),
                selected: identical(rows, current),
                semanticLabel: '${rows.exercise.exercise.displayName()}, ${rows.doneCount} de ${rows.rows.length} series',
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        for (final (i, row) in rows.rows.indexed)
                          Expanded(
                            child: AnimatedContainer(
                              duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
                              height: 6,
                              margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color: row.done
                                    ? p.ink
                                    : (identical(target?.$1, rows) && target?.$2 == i ? p.accent : p.border),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
