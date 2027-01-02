import 'package:flutter/material.dart';

import '../../models/training.dart';
import '../../theme/app_palette.dart';
import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';
import 'set_rows.dart';

// Para qué se cierra la hoja de una serie además de para volver
enum SetSheetAction { editWeight, editReps, delete }

// Qué significa cada tipo de serie
const _typeHints = {
  'NORMAL': 'Cuenta para tu volumen y tus récords.',
  'WARMUP': 'Con poco peso. No suma al volumen.',
  'FAILURE': 'Hasta que no salga ni una más.',
  'DROPSET': 'Bajas el peso y sigues sin descansar.',
};

// El esfuerzo del 1 al 10 contado con palabras
const _efforts = ['', 'casi nada', 'muy fácil', 'muy fácil', 'fácil', 'cómodo', 'me quedaban 4', 'me quedaban 3', 'me quedaban 2', 'me quedaba 1', 'no podía más'];

String effortText(int? rpe) {
  if (rpe == null || rpe < 1 || rpe > 10) return '1 es casi nada y 10, no poder más. Es opcional.';
  final reps = rpe > 5 && rpe < 10 ? (rpe == 9 ? ' repetición' : ' repeticiones') : '';
  return '$rpe de 10: ${_efforts[rpe]}$reps';
}

// La hoja de una serie: su tipo y su esfuerzo y, si no es la del panel, su peso y sus repeticiones.
// Devuelve null al cerrarla sin más
Future<SetSheetAction?> showSetSheet(
  BuildContext context, {
  required SetRows rows,
  required int index,
  required VoidCallback onChanged,
  // Con los − y + del peso y las repeticiones
  bool figures = true,
}) {
  final row = rows.rows[index];

  return showKitSheet<SetSheetAction>(
    context,
    title: 'Serie ${index + 1}',
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheet) {
        final p = context.palette;
        final muted = TextStyle(fontSize: 14, color: p.inkMuted);
        final time = timeUnitOf(rows.exercise.exercise);
        final weight = rows.weight(index);

        void change(VoidCallback action) {
          action();
          setSheet(() {});
          onChanged();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(rows.exercise.exercise.displayName(), style: muted),
            const SizedBox(height: 14),
            if (figures) ...[
              if (time == null)
                _Stepper(
                  value: _weightLabel(equipmentOf(rows.exercise.exercise), weight),
                  what: 'kilos',
                  onStep: (direction) => change(() => rows.stepWeight(index, direction)),
                  onEdit: () => Navigator.of(sheetContext).pop(SetSheetAction.editWeight),
                ),
              _Stepper(
                value: setSummary(null, time, null, rows.reps(index)).replaceFirst('– kg × ', ''),
                what: 'repeticiones',
                onStep: (direction) => change(() => rows.stepReps(index, time == TimeUnit.seconds ? 5 * direction : direction)),
                onEdit: () => Navigator.of(sheetContext).pop(SetSheetAction.editReps),
              ),
              const SizedBox(height: 10),
            ],
            _question(context, '¿Qué tipo de serie es?'),
            for (final type in setTypes.entries)
              Semantics(
                selected: row.type == type.key,
                child: KitRow(
                  title: type.value,
                  subtitle: _typeHints[type.key],
                  trailing: _Radio(on: row.type == type.key),
                  last: type.key == setTypes.keys.last,
                  onTap: () => change(() => rows.setType(index, type.key)),
                ),
              ),
            const SizedBox(height: 10),
            _question(context, '¿Cuánto te ha costado?'),
            _Efforts(selected: row.rpe, onSelect: (rpe) => change(() => rows.setRpe(index, rpe))),
            const SizedBox(height: 8),
            ConstrainedBox(constraints: const BoxConstraints(minHeight: 22), child: Text(effortText(row.rpe), style: muted)),
            const SizedBox(height: 14),
            MetalButton(label: 'Listo', kind: MetalButtonKind.gold, onPressed: () => Navigator.of(sheetContext).pop()),
            if (row.done)
              MetalButton(
                label: 'No la he hecho',
                kind: MetalButtonKind.text,
                onPressed: () {
                  change(() => rows.unmark(index));
                  Navigator.of(sheetContext).pop();
                },
              ),
            MetalButton(label: 'Borrar esta serie', kind: MetalButtonKind.danger, onPressed: () => Navigator.of(sheetContext).pop(SetSheetAction.delete)),
          ],
        );
      },
    ),
  );
}

Widget _question(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
    );

// Con peso corporal la cifra es el lastre
String _weightLabel(Equipment? equipment, double? weight) {
  if (equipment == Equipment.bodyweight) return (weight ?? 0) == 0 ? 'Sin lastre' : '+${kilos(weight!)} kg';
  return weight == null ? '– kg' : '${kilos(weight)} kg';
}

// El redondel de la opción elegida
class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final ring = BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.palette.borderStrong, width: 2));
    return Container(
      width: 26,
      height: 26,
      decoration: on ? metalDecoration(context, Metal.chrome, radius: 99) : ring,
      child: on ? Icon(Icons.check_rounded, size: 17, color: onMetal(context, Metal.chrome)) : null,
    );
  }
}

// Los diez esfuerzos en dos filas
class _Efforts extends StatelessWidget {
  const _Efforts({required this.selected, required this.onSelect});

  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget button(int rpe) {
      final on = selected == rpe;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Pressable(
            key: ValueKey('rpe-$rpe'),
            onTap: () => onSelect(rpe),
            semanticLabel: 'Esfuerzo $rpe',
            selected: on,
            borderRadius: BorderRadius.circular(14),
            child: MetalSurface(
              metal: on ? Metal.chrome : Metal.steel,
              radius: 14,
              child: SizedBox(
                height: 44,
                child: Center(child: ExcludeSemantics(child: Text('$rpe', style: const TextStyle(fontWeight: FontWeight.w700)))),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final start in [1, 6]) Row(children: [for (var rpe = start; rpe < start + 5; rpe++) button(rpe)]),
      ],
    );
  }
}

// Una cifra con su − y su +; tocándola se escribe con el teclado
class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.what, required this.onStep, required this.onEdit});

  final String value;
  final String what;
  final ValueChanged<int> onStep;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          RoundMetalButton(icon: Icons.remove, tooltip: 'Menos $what', onPressed: () => onStep(-1)),
          Expanded(
            child: Pressable(
              onTap: onEdit,
              semanticLabel: '$value. Escribir $what',
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 54,
                child: Center(
                  child: ExcludeSemantics(
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: displayStyle(context, size: 31))),
                  ),
                ),
              ),
            ),
          ),
          RoundMetalButton(icon: Icons.add, tooltip: 'Más $what', onPressed: () => onStep(1)),
        ],
      ),
    );
  }
}
