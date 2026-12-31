import 'package:flutter/material.dart';

import '../../models/training.dart';
import '../../services/rest_timer.dart';
import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../load/load_memory.dart';
import '../numeric_keypad.dart';
import '../rest_timer_panel.dart';
import 'console.dart';
import 'session_rows.dart';
import 'set_console.dart';

// Lo que hay en el panel de abajo según cómo va el entreno: la serie que toca (oro), el descanso
// (liso), todo hecho o, con el teclado abierto, la serie que se está escribiendo
class SessionConsole extends StatelessWidget {
  const SessionConsole({
    super.key,
    required this.timer,
    required this.memory,
    required this.viewed,
    required this.target,
    required this.keypad,
    required this.editing,
    required this.saving,
    required this.lastHeight,
    required this.onDone,
    required this.onChanged,
    required this.onEdit,
    required this.onLoad,
    required this.onSet,
    required this.onEditing,
    required this.onHideKeypad,
    required this.onAddSet,
    required this.onAddExercise,
    required this.onFinish,
    this.banner,
  });

  final RestTimer timer;
  final LoadMemory memory;
  // El ejercicio que se está viendo
  final ActiveExercise viewed;
  // La serie del panel: la que toca o la que se está escribiendo. Es null si está todo hecho
  final SetPlace? target;
  final NumericKeypadTarget? keypad;
  // Durante el descanso: se está preparando la serie siguiente en vez de ver el reloj
  final bool editing;
  final bool saving;
  final double? lastHeight;
  final Widget? banner;
  final ValueChanged<SetPlace> onDone;
  final ValueChanged<SetPlace> onChanged;
  final void Function(SetPlace place, bool weight) onEdit;
  final ValueChanged<SetPlace> onLoad;
  final ValueChanged<SetPlace> onSet;
  final ValueChanged<bool> onEditing;
  final VoidCallback onHideKeypad;
  final VoidCallback onAddSet;
  final VoidCallback onAddExercise;
  final VoidCallback onFinish;

  bool get _resting => timer.state == RestTimerState.running || timer.state == RestTimerState.paused;

  @override
  Widget build(BuildContext context) {
    final place = target;
    final keys = keypad;
    // De oro lo que toca ahora (la serie o acabar). En el descanso va liso, también al escribir la siguiente
    final gold = !_resting;

    final Widget content;
    if (place == null) {
      content = _resting ? _restAfterLast() : DoneConsole(saving: saving, onFinish: onFinish, onAdd: onAddExercise);
    } else if (_resting && !editing && keys == null) {
      content = _rest(context, place);
    } else {
      content = _set(place, gold: gold);
    }

    return ConsolePanel(
      gold: gold,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (banner != null && keys == null) banner!,
          if (timer.state == RestTimerState.finished && keys == null) RestTimerPanel(timer: timer),
          content,
          if (keys != null) ...[const SizedBox(height: 8), NumericKeypad(target: keys, onHide: onHideKeypad)],
        ],
      ),
    );
  }

  Widget _set(SetPlace place, {required bool gold}) {
    final rows = place.rows;
    final sameExercise = identical(rows.exercise, viewed);
    final number = place.index + 1;
    final name = rows.exercise.exercise.displayName();
    final title = !sameExercise
        ? '$name, serie $number'
        : _resting
            ? 'Serie $number'
            : 'Serie $number de ${rows.rows.length}';

    return SetConsole(
      load: SetLoad(rows, place.index, memory, lastHeight: lastHeight),
      title: title,
      trailing: _resting
          ? ListenableBuilder(
              listenable: timer,
              builder: (context, _) => ConsoleChip(
                icon: Icons.timer_outlined,
                label: formatRest(timer.remaining),
                semanticLabel: 'Ver el reloj',
                gold: false,
                onTap: () => onEditing(false),
              ),
            )
          : ConsoleChip(
              icon: Icons.expand_more,
              label: setTypes[rows.rows[place.index].type]!,
              semanticLabel: 'Tipo de serie: ${setTypes[rows.rows[place.index].type]}',
              gold: gold,
              onTap: () => onSet(place),
            ),
      gold: gold,
      keypad: keypad != null,
      doneLabel: _resting ? 'Serie $number hecha' : 'Serie hecha',
      onDone: () => onDone(place),
      onChanged: () => onChanged(place),
      onEdit: (weight) => onEdit(place, weight),
      onLoad: () => onLoad(place),
    );
  }

  // El reloj y lo que viene después, con lo que hay que cambiar en la barra
  Widget _rest(BuildContext context, SetPlace place) {
    final rows = place.rows;
    final index = place.index;
    final exercise = rows.exercise.exercise;
    final time = timeUnitOf(exercise);
    final equipment = equipmentOf(exercise);
    final weight = rows.weight(index);
    final previous = index == 0 ? null : rows.weight(index - 1);
    final change = time != null || equipment == null || weight == null || previous == null ? '' : loadChange(equipment, previous, weight);
    final load = SetLoad(rows, index, memory);
    final another = index == 0 || !identical(rows.exercise, viewed);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RestTimerPanel(timer: timer),
        InfoRow(
          leading: load.equipment == null
              ? Icon(time == null ? Icons.fitness_center : Icons.timer_outlined, size: 30)
              : load.drawing(DefaultTextStyle.of(context).style.color!),
          heading: another ? 'Después, ${exercise.displayName().toLowerCase()}' : 'Después, serie ${index + 1}',
          title: setSummary(equipment, time, weight, rows.reps(index)),
          detail: change.isEmpty ? null : change,
          trailing: Icons.edit_outlined,
          onTap: () => onEditing(true),
        ),
        const SizedBox(height: 6),
        MetalButton(label: 'Serie ${index + 1} hecha', icon: Icons.check_rounded, height: 58, fontSize: 18, onPressed: () => onDone(place)),
      ],
    );
  }

  // En un ejercicio sin series previstas, tras la última se descansa igual: puede venir otra
  Widget _restAfterLast() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RestTimerPanel(timer: timer),
        const SizedBox(height: 8),
        MetalButton(label: 'Añadir otra serie', icon: Icons.add, onPressed: onAddSet),
        MetalButton(label: saving ? 'Guardando…' : 'Acabar entreno', kind: MetalButtonKind.text, onPressed: saving ? null : onFinish),
      ],
    );
  }
}
