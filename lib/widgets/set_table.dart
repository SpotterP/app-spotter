import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/app_palette.dart';
import '../utils/equipment.dart';
import '../utils/weight_load.dart';
import 'kit/kit.dart';
import 'kit/pressable.dart';
import 'session/set_rows.dart';

// Las letras que salen en vez del número según el tipo de la serie
const setTypeLetters = {'WARMUP': 'C', 'FAILURE': 'F', 'DROPSET': 'D'};

// Las series de un ejercicio: lo de hoy, lo de la última vez y el círculo para marcarla.
// La que toca va en acero con su marca de oro y las hechas en cromo. Deslizando a la izquierda se borran
class SetTable extends StatelessWidget {
  const SetTable({
    super.key,
    required this.rows,
    required this.current,
    required this.onOpen,
    required this.onToggle,
    required this.onDelete,
    required this.onAdd,
    this.onWarmup,
    this.peek = false,
  });

  // La clave de cada fila: sirve también para llevar la vista hasta ella
  static GlobalKey rowKey(SetRow row) => GlobalObjectKey(row);

  final SetRows rows;
  // La fila que toca. Es null si la que toca es de otro ejercicio
  final int? current;
  final ValueChanged<int> onOpen;
  final ValueChanged<int> onToggle;
  final ValueChanged<int> onDelete;
  final VoidCallback onAdd;
  // Se piden las dos series de calentamiento. Sin esto no se ofrece añadirlas
  final VoidCallback? onWarmup;
  // La fila que toca se asoma una vez para enseñar que se desliza
  final bool peek;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = TextStyle(fontSize: 13, color: p.inkMuted);
    final hasPrevious = [for (var i = 0; i < rows.rows.length; i++) rows.previous(i)].any((set) => set != null);

    // El calentamiento no cuenta para el número de las series
    var number = 0;
    final labels = <String>[];
    for (final row in rows.rows) {
      if (row.type != 'WARMUP') number++;
      labels.add(setTypeLetters[row.type] ?? '$number');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 0, 48, 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Hoy', style: muted),
              if (hasPrevious) Flexible(child: Text('La última vez', textAlign: TextAlign.end, style: muted)),
            ],
          ),
        ),
        // La propuesta de calentamiento va antes de las series: se ponen delante de las de trabajo
        if (onWarmup != null && rows.canAddWarmup) _warmup(context),
        for (final (i, row) in rows.rows.indexed)
          SwipeToDelete(
            key: rowKey(row),
            peek: peek && i == current,
            // Por la fila y no por su número: al borrar tarda un momento y puede haber cambiado
            onDelete: () => onDelete(rows.rows.indexOf(row)),
            child: _row(context, i, labels[i]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 26),
            child: Pressable(
              onTap: onAdd,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 20, color: p.accentText),
                      const SizedBox(width: 8),
                      Flexible(child: Text('Añadir serie', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accentText))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // La propuesta de calentamiento: dos series con la mitad y el 70 % de la primera de trabajo.
  // Solo sale mientras el ejercicio no tenga calentamiento y esa serie ya tenga peso
  Widget _warmup(BuildContext context) {
    final p = context.palette;
    final weights = rows.warmupPreview;

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 26, bottom: 2),
        child: Pressable(
          onTap: onWarmup,
          semanticLabel: 'Añadir calentamiento',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.whatshot, size: 20, color: p.accentText),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Añadir calentamiento', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accentText)),
                        if (weights.isNotEmpty)
                          Text('${kilos(weights.first)} y ${kilos(weights.last)} kg', style: TextStyle(fontSize: 13, color: p.inkMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int i, String label) {
    final p = context.palette;
    final row = rows.rows[i];
    final gold = i == current;
    final equipment = equipmentOf(rows.exercise.exercise);
    final time = timeUnitOf(rows.exercise.exercise);
    final weight = rows.weight(i);
    final reps = rows.reps(i);
    final previous = rows.previous(i);
    final ink = row.done || gold ? p.ink : p.inkMuted;
    // Debajo del nombre del tipo no hace falta el esfuerzo: se ve al abrir la serie
    final detail = row.type != 'NORMAL' ? setTypes[row.type]! : (row.rpe == null ? null : 'Esfuerzo ${row.rpe}');
    final reduce = reducedMotion(context);

    return AnimatedContainer(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: gold ? metalDecoration(context, Metal.steel, radius: 99) : BoxDecoration(borderRadius: BorderRadius.circular(99)),
      padding: const EdgeInsets.only(left: 10, right: 2),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: 'Opciones de la serie',
              excludeFromSemantics: true,
              child: Pressable(
                onTap: () => onOpen(i),
                semanticLabel: 'Serie ${i + 1}: ${setSummary(equipment, time, weight, reps)}${row.done ? ', hecha' : ''}. Opciones de la serie',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 26,
                        child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: gold ? p.ink : p.inkMuted)),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Wrap(
                            spacing: 7,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                setSummary(equipment, time, weight, reps),
                                key: const ValueKey('set-row'),
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink),
                              ),
                              if (detail != null) Text(detail, style: TextStyle(fontSize: 13, color: p.inkMuted)),
                            ],
                          ),
                        ),
                      ),
                      if (previous != null)
                        Text(
                          time != null || previous.weight == 0 ? '${previous.reps}' : '${kilos(previous.weight)} × ${previous.reps}',
                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                          style: TextStyle(fontSize: 14, color: p.inkMuted),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _SetTick(done: row.done, current: gold, onPressed: () => onToggle(i)),
        ],
      ),
    );
  }
}

// El círculo de la serie: hueco si falta, de oro si toca y de cromo con su marca si está hecha.
// Al marcar o desmarcar da un salto corto; con "reducir movimiento" cambia sin más
class _SetTick extends StatefulWidget {
  const _SetTick({required this.done, required this.current, required this.onPressed});

  final bool done;
  final bool current;
  final VoidCallback onPressed;

  @override
  State<_SetTick> createState() => _SetTickState();
}

class _SetTickState extends State<_SetTick> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void didUpdateWidget(covariant _SetTick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done != oldWidget.done && !reducedMotion(context)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = widget.done ? 'Desmarcar serie' : 'Serie hecha';
    final shape = BorderRadius.circular(99);
    final decoration = widget.done
        ? metalDecoration(context, Metal.chrome, borderRadius: shape)
        : widget.current
            ? metalDecoration(context, Metal.gold, borderRadius: shape)
            : BoxDecoration(borderRadius: shape, border: Border.all(color: p.borderStrong, width: 2));

    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Pressable(
        onTap: widget.onPressed,
        semanticLabel: label,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: AnimatedBuilder(
              animation: _pop,
              builder: (context, child) {
                final t = Curves.easeOutBack.transform(_pop.value).clamp(0.0, 1.0);
                return Transform.scale(scale: 1 + 0.18 * math.sin(math.pi * t), child: child);
              },
              child: AnimatedContainer(
                duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
                width: 27,
                height: 27,
                decoration: decoration,
                child: widget.done ? Icon(Icons.check_rounded, size: 18, color: onMetal(context, Metal.chrome)) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
