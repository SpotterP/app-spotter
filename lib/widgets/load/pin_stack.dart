import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// La torre de placas de una máquina: se toca una placa o se arrastra el pasador.
// La pesa pequeña (2,5 kg) se conserva al mover el pasador
class PinStack extends StatefulWidget {
  const PinStack({super.key, required this.weight, required this.onChanged});

  final double weight;
  final ValueChanged<double> onChanged;

  @override
  State<PinStack> createState() => _PinStackState();
}

class _PinStackState extends State<PinStack> {
  static const _height = 316.0;
  static const _top = 18.0;

  // Las placas que se ven mientras se arrastra: si cambiaran bajo el dedo, el peso se escaparía
  int? _dragCount;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final weight = widget.weight;
    final onChanged = widget.onChanged;
    final load = stackLoad(weight);
    final used = (load.pin / stackStep).round();
    final count = math.max(used, _dragCount ?? math.min(24, math.max(14, used + 3)));
    final step = _height / count;

    // La placa que hay bajo el dedo
    void pick(Offset position) {
      final plate = ((position.dy - _top) / step).floor().clamp(0, count - 1) + 1;
      final next = plate * stackStep + load.extra;
      if (next != weight) onChanged(next);
    }

    String label(double kg) => '${kilos(kg)} kilos';

    return Semantics(
      container: true,
      slider: true,
      label: 'Pasador de la máquina',
      value: label(weight),
      increasedValue: label(weight + stackStep),
      decreasedValue: label(math.max(stackStep, weight - stackStep)),
      onIncrease: () => onChanged(weight + stackStep),
      onDecrease: () => onChanged(math.max(stackStep, weight - stackStep)),
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('pin_stack'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => pick(details.localPosition),
        onVerticalDragStart: (details) {
          _dragCount = count;
          pick(details.localPosition);
        },
        onVerticalDragUpdate: (details) => pick(details.localPosition),
        onVerticalDragEnd: (_) => setState(() => _dragCount = null),
        onVerticalDragCancel: () => _dragCount = null,
        child: SizedBox(
          width: 136,
          child: Padding(
            padding: const EdgeInsets.only(right: 32),
            child: DecoratedBox(
              decoration: metalDecoration(context, Metal.well, radius: 20),
              // La varilla de la que cuelgan las placas
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Container(width: 4, height: _top, color: p.borderStrong),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, _top, 10, 8),
                    child: Column(
                      children: [
                        for (var i = 0; i < count; i++)
                          SizedBox(
                            height: step,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  bottom: 2,
                                  child: DecoratedBox(
                                    decoration: metalDecoration(context, i < used ? Metal.chrome : Metal.steel, radius: 4),
                                    child: Center(
                                      child: Text(
                                        kilos((i + 1) * stackStep),
                                        textScaler: TextScaler.noScaling,
                                        style: displayStyle(context, size: math.min(12, step - 4), color: i < used ? onMetal(context, Metal.chrome) : p.inkMuted),
                                      ),
                                    ),
                                  ),
                                ),
                                // El pasador sale por la derecha de la última placa
                                if (i == used - 1)
                                  Positioned(
                                    right: -40,
                                    top: (step - 2) / 2 - 9,
                                    child: Row(
                                      children: [
                                        Container(width: 28, height: 7, decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(4))),
                                        Container(width: 18, height: 18, decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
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
}

// El asiento de la máquina o la altura de la polea, para dejarlo igual la próxima vez. El − y el + van
// de uno en uno; tocando el número se escribe (admite medios puntos) o se quita
class HeightStepper extends StatelessWidget {
  const HeightStepper({
    super.key,
    required this.label,
    required this.exerciseId,
    required this.height,
    required this.lastHeight,
    required this.onStep,
    required this.onEdit,
  });

  final String label;
  final String exerciseId;
  final double? height;
  final double? lastHeight;
  final ValueChanged<double> onStep;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final current = height;
    final last = lastHeight;
    // Sin apuntar, el − y el + parten de la altura de la última vez
    final base = current ?? last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        if (current == null && last != null)
          Text('La última vez, ${kilos(last)}', style: TextStyle(fontSize: 14, color: p.inkMuted)),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoundMetalButton(
              icon: Icons.remove,
              tooltip: '$label, uno menos',
              size: 46,
              onPressed: base == null || base <= 0 ? null : () => onStep(math.max(0, current == null ? base : base - 1)),
            ),
            Pressable(
              key: ValueKey('machine-height-$exerciseId'),
              onTap: onEdit,
              semanticLabel: '$label: ${current == null ? 'sin apuntar' : kilos(current)}. Escribir',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52, minHeight: 46),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(current == null ? '–' : kilos(current), style: displayStyle(context, size: 24)),
                ),
              ),
            ),
            RoundMetalButton(
              icon: Icons.add,
              tooltip: '$label, uno más',
              size: 46,
              onPressed: base != null && base >= 500 ? null : () => onStep(math.min(500, current == null ? (last ?? 1) : current + 1)),
            ),
          ],
        ),
      ],
    );
  }
}
