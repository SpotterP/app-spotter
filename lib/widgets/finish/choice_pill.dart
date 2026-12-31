import 'package:flutter/material.dart';

import '../kit/kit.dart';

// Una pastilla: de acero, y de cromo cuando está elegida
class ChoicePill extends StatelessWidget {
  final String label;
  final String? semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  const ChoicePill({super.key, required this.label, required this.selected, required this.onTap, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: MetalSurface(
        metal: selected ? Metal.chrome : Metal.steel,
        radius: 99,
        onTap: onTap,
        semanticLabel: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
          ),
        ),
      ),
    );
  }
}
