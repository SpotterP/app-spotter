import 'package:flutter/material.dart';

import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../load/load_drawing.dart';
import '../load/load_memory.dart';
import 'console.dart';
import 'set_rows.dart';

// Lo que se prepara para una serie: el dibujo del material, la frase y el detalle
class SetLoad {
  SetLoad(this.rows, this.index, this.memory, {this.lastHeight});

  final SetRows rows;
  final int index;
  final LoadMemory memory;
  final double? lastHeight;

  Equipment? get equipment => timeUnitOf(rows.exercise.exercise) == null ? equipmentOf(rows.exercise.exercise) : null;

  String get _id => rows.exercise.exercise.id;

  double get _bar => equipment == Equipment.barbell ? memory.bar(_id) : 20;

  ({String title, String detail}) get summary {
    final weight = rows.weight(index);
    if (weight == null) return (title: 'Elige el peso', detail: 'Toca para ponerlo');
    return loadSummary(equipment!, weight, bar: _bar, chosen: memory.plates[_id], height: rows.exercise.height, lastHeight: lastHeight);
  }

  Widget drawing(Color color) {
    final weight = rows.weight(index) ?? 0;
    return LoadDrawing(
      equipment: equipment!,
      weight: weight,
      plates: loadsPlates(equipment) ? platesFor(equipment!, weight, bar: _bar, chosen: memory.plates[_id]).plates : const [],
      color: color,
    );
  }
}

// El panel de la serie que toca: el peso y las repeticiones con su − y su +, qué hay que cargar
// y el botón de «Serie hecha». Con el teclado abierto quedan solo las cifras
class SetConsole extends StatelessWidget {
  const SetConsole({
    super.key,
    required this.load,
    required this.title,
    required this.gold,
    required this.keypad,
    required this.doneLabel,
    required this.onDone,
    required this.onChanged,
    required this.onEdit,
    required this.onLoad,
    this.trailing,
  });

  final SetLoad load;
  final String title;
  final Widget? trailing;
  final bool gold;
  // El teclado está abierto: se quitan los botones y la fila de la carga
  final bool keypad;
  final String doneLabel;
  final VoidCallback onDone;
  // Ha cambiado el peso o las repeticiones
  final VoidCallback onChanged;
  // Se toca una cifra para escribirla: true el peso, false las repeticiones
  final ValueChanged<bool> onEdit;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    final rows = load.rows;
    final index = load.index;
    final equipment = equipmentOf(rows.exercise.exercise);
    final time = timeUnitOf(rows.exercise.exercise);
    final row = rows.rows[index];
    final ink = DefaultTextStyle.of(context).style.color!;

    final weight = rows.weight(index);
    // Con el propio peso no hay cifra que enseñar hasta que se cuelgue lastre
    final ownWeight = equipment == Equipment.bodyweight && row.weight.text.isEmpty && (weight ?? 0) == 0;
    final weightHint = rows.weightHint(index);
    final reps = rows.reps(index) ?? 0;
    final repsStep = time == TimeUnit.seconds ? 5 : 1;
    final repsUnit = switch (time) {
      TimeUnit.seconds => 's',
      TimeUnit.minutes => 'min',
      null => reps == 1 ? 'rep' : 'reps',
    };
    final repsName = switch (time) { TimeUnit.seconds => 'segundos', TimeUnit.minutes => 'minutos', null => 'repeticiones' };

    void stepWeight(int direction) {
      rows.stepWeight(index, direction);
      onChanged();
    }

    void stepReps(int delta) {
      rows.stepReps(index, delta);
      onChanged();
    }

    void typed() {
      rows.typed(index);
      onChanged();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsoleTop(title: title, trailing: trailing),
        if (time == null)
          FigureRow(
            fieldKey: const ValueKey('kg'),
            controller: row.weight,
            hint: ownWeight ? 'Tu peso' : (weightHint == null ? '–' : kilos(weightHint)),
            small: ownWeight,
            unit: ownWeight ? '' : 'kg',
            detail: ownWeight
                ? null
                : switch (equipment) {
                    Equipment.barbell => 'en total',
                    Equipment.plateMachine => 'en discos',
                    Equipment.dumbbell => 'cada una',
                    Equipment.bodyweight => 'de lastre',
                    Equipment.stack || Equipment.cable || null => null,
                  },
            semanticLabel: 'Kilos',
            onTap: () => onEdit(true),
            onTyped: typed,
            minus: keypad
                ? null
                : HoldButton(
                    key: const ValueKey('kg-minus'),
                    icon: Icons.remove,
                    label: 'Bajar a ${kilos(nextWeight(equipment, weight, -1))} kilos',
                    gold: gold,
                    onStep: equipment == Equipment.bodyweight && (weight ?? 0) <= 0 ? null : () => stepWeight(-1),
                  ),
            plus: keypad
                ? null
                : HoldButton(
                    key: const ValueKey('kg-plus'),
                    icon: Icons.add,
                    label: 'Subir a ${kilos(nextWeight(equipment, weight, 1))} kilos',
                    gold: gold,
                    onStep: () => stepWeight(1),
                  ),
          ),
        FigureRow(
          fieldKey: const ValueKey('reps'),
          controller: row.reps,
          hint: rows.repsHint(index)?.toString() ?? '–',
          unit: repsUnit,
          semanticLabel: repsName[0].toUpperCase() + repsName.substring(1),
          onTap: () => onEdit(false),
          onTyped: typed,
          minus: keypad
              ? null
              : HoldButton(
                  key: const ValueKey('reps-minus'),
                  icon: Icons.remove,
                  label: repsStep == 1 ? '1 repetición menos' : '$repsStep $repsName menos',
                  gold: gold,
                  onStep: () => stepReps(-repsStep),
                ),
          plus: keypad
              ? null
              : HoldButton(
                  key: const ValueKey('reps-plus'),
                  icon: Icons.add,
                  label: repsStep == 1 ? '1 repetición más' : '$repsStep $repsName más',
                  gold: gold,
                  onStep: () => stepReps(repsStep),
                ),
        ),
        if (!keypad) ...[
          if (load.equipment != null)
            InfoRow(
              leading: load.drawing(ink),
              title: load.summary.title,
              detail: load.summary.detail,
              trailing: Icons.chevron_right,
              onTap: onLoad,
            ),
          const SizedBox(height: 6),
          MetalButton(
            label: doneLabel,
            icon: Icons.check_rounded,
            kind: gold ? MetalButtonKind.dark : MetalButtonKind.steel,
            height: 58,
            fontSize: 18,
            onPressed: onDone,
          ),
        ],
      ],
    );
  }
}
