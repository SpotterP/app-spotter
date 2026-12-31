import 'package:flutter/material.dart';

import 'kit/kit.dart';

// El modo de la app: el del móvil, claro u oscuro
class ThemeModePicker extends StatelessWidget {
  final ThemeMode selected;
  final ValueChanged<ThemeMode> onChanged;

  const ThemeModePicker({super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PillSelector<ThemeMode>(
      semanticLabel: 'Aspecto de la app',
      value: selected,
      onChanged: onChanged,
      options: const [
        PillOption(ThemeMode.system, 'Automático'),
        PillOption(ThemeMode.light, 'Claro'),
        PillOption(ThemeMode.dark, 'Oscuro'),
      ],
    );
  }
}
