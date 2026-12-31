import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Tactile 3-option visual theme picker (Sistema / Claro / Oscuro) with
/// mini-UI surface previews, Spotter yellow active highlight, >=48dp touch
/// targets, and complete accessibility semantics.
class ThemeModePicker extends StatelessWidget {
  final ThemeMode selected;
  final ValueChanged<ThemeMode> onChanged;

  const ThemeModePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  static const _options = <(ThemeMode, String)>[
    (ThemeMode.system, 'Sistema'),
    (ThemeMode.light, 'Claro'),
    (ThemeMode.dark, 'Oscuro'),
  ];

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 180);

    return Row(
      children: [
        for (var i = 0; i < _options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _ThemeOptionCard(
              mode: _options[i].$1,
              label: _options[i].$2,
              isSelected: selected == _options[i].$1,
              duration: duration,
              onTap: () => onChanged(_options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  final ThemeMode mode;
  final String label;
  final bool isSelected;
  final Duration duration;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.mode,
    required this.label,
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
      label: label,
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
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniThemePreview(mode: mode),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniThemePreview extends StatelessWidget {
  final ThemeMode mode;

  const _MiniThemePreview({required this.mode});

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    final palette = context.palette;
    final light = palette.brightness == Brightness.light ? palette : palette.oppositeBrightness;
    final dark = palette.brightness == Brightness.dark ? palette : palette.oppositeBrightness;

    return AspectRatio(
      aspectRatio: 1.55,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: borderColor, width: 0.75),
            borderRadius: BorderRadius.circular(7),
          ),
          child: switch (mode) {
            ThemeMode.light => _surface(
                bg: light.bg,
                card: light.surface,
                ink: light.ink.withValues(alpha: 0.7),
                muted: light.border,
                accent: light.accent,
              ),
            ThemeMode.dark => _surface(
                bg: dark.bg,
                card: dark.surfaceRaised,
                ink: dark.ink.withValues(alpha: 0.8),
                muted: dark.border,
                accent: dark.accent,
              ),
            ThemeMode.system => Row(
                children: [
                  Expanded(
                    child: _surface(
                      bg: light.bg,
                      card: light.surface,
                      ink: light.ink.withValues(alpha: 0.7),
                      muted: light.border,
                      accent: light.accent,
                      half: true,
                    ),
                  ),
                  Expanded(
                    child: _surface(
                      bg: dark.bg,
                      card: dark.surfaceRaised,
                      ink: dark.ink.withValues(alpha: 0.8),
                      muted: dark.border,
                      accent: dark.accent,
                      half: true,
                    ),
                  ),
                ],
              ),
          },
        ),
      ),
    );
  }

  Widget _surface({
    required Color bg,
    required Color card,
    required Color ink,
    required Color muted,
    required Color accent,
    bool half = false,
  }) {
    return ColoredBox(
      color: bg,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: half ? 4 : 6, vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: half ? 12 : 20,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Spacer(),
                Container(
                  width: half ? 6 : 10,
                  height: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: half ? 14 : 30,
                      height: 3,
                      decoration: BoxDecoration(
                        color: ink.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: half ? 10 : 20,
                      height: 3,
                      decoration: BoxDecoration(
                        color: muted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
