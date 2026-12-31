import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// Píldoras para elegir una opción cuando hay muchas: van saltando de línea y la elegida queda en cromo
class ChoicePills<T> extends StatelessWidget {
  const ChoicePills({super.key, required this.options, required this.value, required this.onChanged});

  final List<PillOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(99);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          Pressable(
            key: option.key,
            selected: option.value == value,
            borderRadius: shape,
            onTap: () => onChanged(option.value),
            child: MetalSurface(
              metal: option.value == value ? Metal.chrome : Metal.steel,
              borderRadius: shape,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      option.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: option.value == value ? onMetal(context, Metal.chrome) : context.palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
