import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/training.dart';
import '../theme/app_colors.dart';
import 'numeric_keypad.dart';

// Las letras que salen en la casilla de la serie según su tipo. Una serie normal enseña su número
const _typeLetters = {'WARMUP': 'C', 'FAILURE': 'F', 'DROPSET': 'D'};

// Anchos de las columnas. "Anterior" se queda con el sitio que sobra
const _setWidth = 40.0;
const _kgWidth = 62.0;
const _repsWidth = 52.0;
const _tickWidth = 48.0;

// Una fila de la tabla: lo escrito en sus casillas, el tipo y, si tiene el tick, la serie hecha
class _SetRow {
  final TextEditingController weight;
  final TextEditingController reps;
  String type;
  int? rpe;
  ActiveSet? saved;

  _SetRow({this.saved})
      : weight = TextEditingController(text: saved == null ? '' : formatWeight(saved.weight)),
        reps = TextEditingController(text: saved?.reps.toString() ?? ''),
        type = saved?.type ?? 'NORMAL',
        rpe = saved?.rpe;

  _SetRow.from(TableRowData data)
      : weight = TextEditingController(text: data.weight),
        reps = TextEditingController(text: data.reps),
        type = data.type,
        rpe = data.rpe,
        saved = data.saved;

  TableRowData get data => (weight: weight.text, reps: reps.text, type: type, rpe: rpe, saved: saved);

  void dispose() {
    weight.dispose();
    reps.dispose();
  }
}

// Las series de un ejercicio como en una tabla: Serie, Anterior, Kg, Reps y el tick.
// Solo cuentan (y se guardan) las filas con el tick: son las que quedan en exercise.sets.
// Una casilla vacía enseña en gris lo que se apuntará si se marca la fila sin escribir nada.
class SetTable extends StatefulWidget {
  final ActiveExercise exercise;
  // Las series de la última vez, para la columna "Anterior". Es null si no hay
  final List<SessionSet>? lastSets;
  // Se llama al marcar una serie como hecha
  final VoidCallback onSetDone;
  // Se llama cuando cambia lo apuntado sin marcar ninguna nueva (desmarcar, corregir, quitar)
  final VoidCallback onChanged;
  // Si la pantalla padre aloja el teclado numérico, recibe aquí la casilla activa (null para ocultarlo)
  final ValueChanged<NumericKeypadTarget?>? onKeypadTarget;

  const SetTable({
    super.key,
    required this.exercise,
    required this.lastSets,
    required this.onSetDone,
    required this.onChanged,
    this.onKeypadTarget,
  });

  @override
  State<SetTable> createState() => _SetTableState();
}

class _SetTableState extends State<SetTable> with AutomaticKeepAliveClientMixin {
  late final List<_SetRow> _rows;
  String? _error;
  NumericKeypadTarget? _inlineKeypad;

  // Así lo escrito en filas sin marcar no se pierde al desplazar la lista
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Al volver a un entreno minimizado, la tabla sale como se dejó
    final kept = widget.exercise.tableRows;
    if (kept != null) {
      _rows = [for (final data in kept) _SetRow.from(data)];
      return;
    }
    // Primero las ya hechas (al continuar un borrador) y después filas vacías hasta las previstas
    _rows = [for (final set in widget.exercise.sets) _SetRow(saved: set)];
    final planned = widget.exercise.plannedSets ?? 1;
    while (_rows.length < planned) {
      _rows.add(_SetRow());
    }
  }

  @override
  void dispose() {
    widget.exercise.tableRows = [for (final row in _rows) row.data];
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  SessionSet? _previous(int i) {
    final last = widget.lastSets;
    return last != null && i < last.length ? last[i] : null;
  }

  double? _parseWeight(String text) {
    final weight = double.tryParse(text.trim().replaceAll(',', '.'));
    return weight == null || weight < 0 ? null : weight;
  }

  // El último peso escrito en una fila de arriba (la más cercana con kg anotado).
  // Es la base del ±2,5 en un campo kg vacío; lo gris de "Anterior" no cuenta
  double? _lastWeightBefore(int i) {
    for (var j = i - 1; j >= 0; j--) {
      final weight = _parseWeight(_rows[j].weight.text);
      if (weight != null) return weight;
    }
    return null;
  }

  int? _parseReps(String text) {
    final reps = int.tryParse(text.trim());
    return reps == null || reps < 1 ? null : reps;
  }

  // El peso en gris de una fila: el de la última vez o, si no hay, el de la fila de arriba
  double? _weightHint(int i) {
    final saved = _rows[i].saved;
    if (saved != null) return saved.weight;
    final previous = _previous(i);
    if (previous != null) return previous.weight.toDouble();
    if (i == 0) return null;
    return _parseWeight(_rows[i - 1].weight.text) ?? _weightHint(i - 1);
  }

  // Las repeticiones en gris: las de la última vez, las previstas o las de la fila de arriba
  int? _repsHint(int i) {
    final saved = _rows[i].saved;
    if (saved != null) return saved.reps;
    final hint = _previous(i)?.reps ?? widget.exercise.plannedReps;
    if (hint != null) return hint;
    if (i == 0) return null;
    return _parseReps(_rows[i - 1].reps.text) ?? _repsHint(i - 1);
  }

  // La serie que sale de una fila. Es null si falta un dato o no vale
  ActiveSet? _read(int i) {
    final row = _rows[i];
    final weight = row.weight.text.trim().isEmpty ? _weightHint(i) : _parseWeight(row.weight.text);
    final reps = row.reps.text.trim().isEmpty ? _repsHint(i) : _parseReps(row.reps.text);
    if (weight == null || reps == null) return null;
    return ActiveSet(reps: reps, weight: weight, type: row.type, rpe: row.rpe);
  }

  // Deja en el ejercicio las filas marcadas, en el orden de la tabla
  void _sync() {
    widget.exercise.sets
      ..clear()
      ..addAll([for (final row in _rows) if (row.saved != null) row.saved!]);
  }

  // Marca o desmarca una serie
  void _toggle(int i) {
    final row = _rows[i];

    if (row.saved != null) {
      setState(() {
        row.saved = null;
        _error = null;
        _sync();
      });
      widget.onChanged();
      return;
    }

    final set = _read(i);
    if (set == null) {
      setState(() => _error = 'Escribe las repeticiones (1 o más) y el peso en kg (0 o más)');
      return;
    }

    setState(() {
      row.saved = set;
      // Si se ha usado lo que salía en gris, queda escrito en la casilla
      row.weight.text = formatWeight(set.weight);
      row.reps.text = set.reps.toString();
      _error = null;
      _sync();
    });
    // Al marcar la serie se cierra el teclado para dejar visible el temporizador y el resto de series
    _setKeypad(null);
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onSetDone();
  }

  // Al escribir en una fila ya marcada se corrige la serie. Si lo escrito no vale, se queda la anterior
  void _onTyped(int i) {
    final row = _rows[i];
    final changed = row.saved == null ? null : _read(i);

    setState(() {
      _error = null;
      if (changed != null) {
        row.saved = changed;
        _sync();
      }
    });
    if (changed != null) widget.onChanged();
  }

  // El menú de la casilla de la serie: elegir su tipo, su RPE o quitarla
  Future<void> _openSetMenu(int i) async {
    final row = _rows[i];

    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final type in setTypes.entries)
                ListTile(
                  leading: Text(_typeLetters[type.key] ?? '1', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  title: Text(type.value),
                  trailing: row.type == type.key ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(sheetContext).pop(type.key),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(alignment: Alignment.centerLeft, child: Text('Esfuerzo (RPE), de 1 a 10')),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (var rpe = 1; rpe <= 10; rpe++)
                      ChoiceChip(
                        key: ValueKey('rpe-$rpe'),
                        label: Text('$rpe'),
                        selected: row.rpe == rpe,
                        // Pulsar el que ya está elegido lo quita
                        onSelected: (_) => Navigator.of(sheetContext).pop(row.rpe == rpe ? 'RPE:' : 'RPE:$rpe'),
                      ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Quitar serie'),
                onTap: () => Navigator.of(sheetContext).pop('REMOVE'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == null || !mounted) return;

    setState(() {
      if (choice == 'REMOVE') {
        _rows.remove(row);
        // Se liberan cuando la fila ya no está en pantalla
        WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
      } else if (choice.startsWith('RPE:')) {
        row.rpe = int.tryParse(choice.substring(4));
        final saved = row.saved;
        if (saved != null) row.saved = ActiveSet(reps: saved.reps, weight: saved.weight, type: saved.type, rpe: row.rpe);
      } else {
        row.type = choice;
        final saved = row.saved;
        if (saved != null) row.saved = ActiveSet(reps: saved.reps, weight: saved.weight, type: choice, rpe: saved.rpe);
      }
      _error = null;
      _sync();
    });
    widget.onChanged();
  }

  void _selectField(int rowIndex, {required bool isKg}) {
    if (rowIndex < 0 || rowIndex >= _rows.length) {
      _setKeypad(null);
      return;
    }
    final row = _rows[rowIndex];
    final target = NumericKeypadTarget(
      controller: isKg ? row.weight : row.reps,
      decimal: isKg,
      label: isKg
          ? 'Kg de la serie ${rowIndex + 1} · «Siguiente» pasa a reps'
          : 'Reps de la serie ${rowIndex + 1} · «Siguiente» pasa a la siguiente',
      onChanged: () => _onTyped(rowIndex),
      baseWeight: () => _lastWeightBefore(rowIndex),
      onNext: () {
        if (isKg) {
          _selectField(rowIndex, isKg: false);
        } else if (rowIndex + 1 < _rows.length) {
          _selectField(rowIndex + 1, isKg: true);
        } else {
          _setKeypad(null);
        }
      },
    );
    _setKeypad(target);
  }

  void _setKeypad(NumericKeypadTarget? target) {
    if (widget.onKeypadTarget != null) {
      widget.onKeypadTarget!(target);
    } else {
      setState(() => _inlineKeypad = target);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final header = TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: scheme.onSurfaceVariant);

    // El calentamiento no cuenta para el número de las series
    var number = 0;
    final labels = <String>[];
    for (final row in _rows) {
      if (row.type != 'WARMUP') number++;
      labels.add(_typeLetters[row.type] ?? '$number');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(width: _setWidth, child: Text('SERIE', textAlign: TextAlign.center, style: header)),
            Expanded(child: Text('ANTERIOR', textAlign: TextAlign.center, style: header)),
            SizedBox(width: _kgWidth, child: Text('KG', textAlign: TextAlign.center, style: header)),
            SizedBox(width: _repsWidth, child: Text('REPS', textAlign: TextAlign.center, style: header)),
            SizedBox(width: _tickWidth, child: Icon(Icons.check, size: 16, color: scheme.onSurfaceVariant)),
          ],
        ),
        for (var i = 0; i < _rows.length; i++) _buildRow(context, i, labels[i]),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: scheme.error)),
          ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => setState(() => _rows.add(_SetRow())),
          icon: const Icon(Icons.add),
          label: const Text('Agregar serie'),
        ),
        if (_inlineKeypad != null) ...[
          const SizedBox(height: 8),
          NumericKeypad(target: _inlineKeypad!, onHide: () => setState(() => _inlineKeypad = null)),
        ],
      ],
    );
  }

  Widget _buildRow(BuildContext context, int i, String label) {
    final row = _rows[i];
    final done = row.saved != null;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final success = dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final previous = _previous(i);
    final weightHint = _weightHint(i);
    final reduce = MediaQuery.disableAnimationsOf(context);

    return AnimatedContainer(
      key: ObjectKey(row),
      // La fila hecha se tiñe del color de "conseguido" con un fundido corto
      duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: done ? success.withValues(alpha: 0.18) : success.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: _setWidth,
            child: IconButton(
              tooltip: 'Opciones de la serie',
              padding: EdgeInsets.zero,
              onPressed: () => _openSetMenu(i),
              icon: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: row.type == 'NORMAL' ? scheme.onSurface : scheme.primary)),
                  // Si tiene RPE, sale debajo del número de la serie
                  if (row.rpe != null) Text('RPE ${row.rpe}', style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                previous == null ? '-' : '${formatWeight(previous.weight)}kg x ${previous.reps}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          _buildField(const ValueKey('kg'), row.weight, _kgWidth, weightHint == null ? '-' : formatWeight(weightHint), true, () => _onTyped(i), () => _selectField(i, isKg: true)),
          _buildField(const ValueKey('reps'), row.reps, _repsWidth, _repsHint(i)?.toString() ?? '-', false, () => _onTyped(i), () => _selectField(i, isKg: false)),
          SizedBox(
            width: _tickWidth,
            child: _SetTickButton(done: done, onPressed: () => _toggle(i)),
          ),
        ],
      ),
    );
  }

  Widget _buildField(Key key, TextEditingController controller, double width, String hint, bool decimal, VoidCallback onChanged, VoidCallback onTap) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: TextField(
          key: key,
          controller: controller,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.none,
          onTap: onTap,
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            filled: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          ),
        ),
      ),
    );
  }
}

// El tick de la serie: al marcar o desmarcar da un salto elástico (1.0 -> 1.18 -> 1.0)
// y el color pasa suave del gris de la casilla vacía al color de "conseguido".
// Con `MediaQuery.disableAnimationsOf` ni salta ni hace fundidos.
class _SetTickButton extends StatefulWidget {
  final bool done;
  final VoidCallback onPressed;

  const _SetTickButton({required this.done, required this.onPressed});

  @override
  State<_SetTickButton> createState() => _SetTickButtonState();
}

class _SetTickButtonState extends State<_SetTickButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void didUpdateWidget(covariant _SetTickButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done != oldWidget.done && !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final success = dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 220);

    // 1.0 en reposo, 1.18 en el pico del salto y otra vez 1.0 al final
    Widget button(double done) => IconButton.filled(
          tooltip: widget.done ? 'Desmarcar serie' : 'Serie hecha',
          visualDensity: VisualDensity.compact,
          onPressed: widget.onPressed,
          icon: const Icon(Icons.check, size: 20),
          style: IconButton.styleFrom(
            backgroundColor: Color.lerp(scheme.surfaceContainerHighest, success, done)!,
            foregroundColor: Color.lerp(scheme.onSurfaceVariant, scheme.surface, done)!,
          ),
        );

    final colors = reduce
        ? button(widget.done ? 1 : 0)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: widget.done ? 1 : 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, done, _) => button(done),
          );

    return AnimatedBuilder(
      animation: _pop,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_pop.value).clamp(0.0, 1.0);
        return Transform.scale(scale: reduce ? 1.0 : 1.0 + 0.18 * math.sin(math.pi * t), child: child);
      },
      child: colors,
    );
  }
}
