import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import 'kit/kit.dart';

// Los temas (Cromo, Neón, Pastel y Océano) en una fila de muestras; el elegido lleva el aro y la marca
class VisualThemePicker extends StatelessWidget {
  final VisualTheme selected;
  final ValueChanged<VisualTheme> onChanged;

  const VisualThemePicker({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final theme in VisualTheme.values)
          Expanded(
            child: _Swatch(theme: theme, isSelected: theme == selected, onTap: () => onChanged(theme)),
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.theme, required this.isSelected, required this.onTap});

  final VisualTheme theme;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Semantics(
      button: true,
      selected: isSelected,
      label: theme.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 180),
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: isSelected ? p.accent : p.border, width: isSelected ? 2 : 1),
                  ),
                  child: ClipOval(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [for (final color in theme.swatch) Expanded(child: ColoredBox(color: color))],
                        ),
                        if (isSelected)
                          const DecoratedBox(
                            decoration: BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                            child: Padding(padding: EdgeInsets.all(2), child: Icon(Icons.check, size: 16, color: Colors.white)),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    theme.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? p.ink : p.inkMuted,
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
