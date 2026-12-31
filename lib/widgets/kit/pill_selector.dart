import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'kit_text.dart';
import 'metal_surface.dart';
import 'pressable.dart';

class PillOption<T> {
  const PillOption(this.value, this.label, {this.key});

  final T value;
  final String label;
  final Key? key;
}

// El selector de dos a cuatro opciones: una píldora de acero con un pasador que se desliza a la elegida
class PillSelector<T> extends StatelessWidget {
  const PillSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.height = 50,
  });

  final List<PillOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String? semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final selected = options.indexWhere((option) => option.value == value);
    final dark = p.brightness == Brightness.dark;
    // En oscuro el pasador es metal claro; en claro, una sombra de la tinta
    final base = dark ? Colors.white : p.ink;
    final shape = BorderRadius.circular(99);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: metalDecoration(context, Metal.steel, borderRadius: shape),
        child: MetalBevel(
          metal: Metal.steel,
          borderRadius: shape,
          child: SizedBox(
            height: height,
            child: Stack(
              children: [
                if (selected >= 0)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: AnimatedAlign(
                        duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 360),
                        curve: const Cubic(0.3, 1.3, 0.45, 1),
                        alignment: Alignment(options.length < 2 ? 0 : -1 + 2 * selected / (options.length - 1), 0),
                        child: FractionallySizedBox(
                          widthFactor: 1 / options.length,
                          heightFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: shape,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [base.withValues(alpha: dark ? 0.22 : 0.16), base.withValues(alpha: 0.08)],
                              ),
                              border: Border.all(color: base.withValues(alpha: dark ? 0.18 : 0.16)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < options.length; i++)
                          Expanded(
                            child: Pressable(
                              key: options[i].key,
                              selected: i == selected,
                              onTap: () => onChanged(options[i].value),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      options[i].label,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontFamily: 'Hanken Grotesk',
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: i == selected ? p.ink : p.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
