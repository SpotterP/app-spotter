import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/pressable.dart';

// Un alimento apuntado: su nombre en letra normal (la negrita es del nombre de la franja) y sus kcal
class MealRow extends StatelessWidget {
  final String name;
  final String calories;
  final VoidCallback onTap;
  // El último de la franja no lleva raya
  final bool last;

  const MealRow({super.key, required this.name, required this.calories, required this.onTap, this.last = false});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: DecoratedBox(
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: palette.border))),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
            child: Row(
              children: [
                Expanded(child: Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: palette.ink))),
                const SizedBox(width: 12),
                Text(calories, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: palette.inkMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
