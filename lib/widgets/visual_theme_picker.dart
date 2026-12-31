import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Selector del tema visual (Cromo, Neón, Pastel u Océano): una tarjeta por tema con su muestra de
/// colores, el nombre y una marca de elegido. Objetivos táctiles de >=48dp y semántica completa.
class VisualThemePicker extends StatelessWidget {
  final VisualTheme selected;
  final ValueChanged<VisualTheme> onChanged;

  const VisualThemePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 180);

    Widget card(VisualTheme theme) => Expanded(
          child: _VisualThemeCard(
            visualTheme: theme,
            isSelected: selected == theme,
            duration: duration,
            onTap: () => onChanged(theme),
          ),
        );

    return Column(
      children: [
        Row(children: [
          card(VisualTheme.cromo),
          const SizedBox(width: 8),
          card(VisualTheme.neon),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          card(VisualTheme.pastel),
          const SizedBox(width: 8),
          card(VisualTheme.oceano),
        ]),
      ],
    );
  }
}

class _VisualThemeCard extends StatelessWidget {
  final VisualTheme visualTheme;
  final bool isSelected;
  final Duration duration;
  final VoidCallback onTap;

  const _VisualThemeCard({
    required this.visualTheme,
    required this.isSelected,
    required this.duration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final radius = BorderRadius.circular(12);

    return Semantics(
      button: true,
      selected: isSelected,
      label: visualTheme.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? scheme.secondaryContainer
                  : scheme.surfaceContainer,
              borderRadius: radius,
              border: Border.all(
                color: isSelected ? palette.accent : scheme.outlineVariant,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                _ThemeSwatch(theme: visualTheme),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    visualTheme.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? scheme.onSecondaryContainer
                          : scheme.onSurface,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(Icons.check_circle, size: 18, color: palette.accent)
                else
                  Icon(Icons.circle_outlined, size: 18, color: scheme.outlineVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// La muestra del tema: sus tres colores característicos (fondo, acento y texto de acento)
class _ThemeSwatch extends StatelessWidget {
  final VisualTheme theme;

  const _ThemeSwatch({required this.theme});

  @override
  Widget build(BuildContext context) {
    final colors = theme.swatch;

    return Container(
      width: 34,
      height: 24,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 0.75),
      ),
      child: Row(
        children: [
          for (final color in colors) Expanded(child: ColoredBox(color: color)),
        ],
      ),
    );
  }
}
