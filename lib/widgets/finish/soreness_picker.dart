import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/soreness.dart';
import '../../theme/app_palette.dart';
import '../body_figure.dart';
import '../kit/kit.dart';
import 'choice_pill.dart';

// ¿Te molesta algo? Se toca la zona en el cuerpo (o su nombre) y se elige cuánto, de 1 a 5
class SorenessPicker extends StatefulWidget {
  // El nivel de cada grupo. El que no sale es 0 (ninguna)
  final Map<String, int> levels;
  final void Function(String category, int level) onChanged;

  const SorenessPicker({super.key, required this.levels, required this.onChanged});

  @override
  State<SorenessPicker> createState() => _SorenessPickerState();
}

class _SorenessPickerState extends State<SorenessPicker> {
  // El grupo del que se está eligiendo el nivel
  String? _open;

  void _toggle(String category) => setState(() => _open = _open == category ? null : category);

  void _choose(int level) {
    widget.onChanged(_open!, level);
    setState(() => _open = null);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final marked = [for (final (category, name) in sorenessGroups) if ((widget.levels[category] ?? 0) > 0) (category, name)];
    // En la figura hay cuatro tonos para los cinco niveles
    final tones = {for (final (category, _) in marked) category: (widget.levels[category]! * 4 / maxSorenessLevel).ceil()};

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          BodyFigure(
            levels: muscleLevels(tones),
            maxWidth: 110,
            showLabels: false,
            onMuscleTap: (id) => _toggle(bodyMuscles[id]!.category),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final (category, name) in sorenessGroups)
                ChoicePill(
                  key: ValueKey('soreness-$category'),
                  label: (widget.levels[category] ?? 0) > 0 ? '$name ${widget.levels[category]}' : name,
                  semanticLabel: '$name, molestia ${widget.levels[category] ?? 0} de $maxSorenessLevel',
                  selected: (widget.levels[category] ?? 0) > 0 || _open == category,
                  onTap: () => _toggle(category),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_open != null) ...[
            Text('${sorenessGroupName(_open!)}: ¿cuánto?', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var level = 0; level <= maxSorenessLevel; level++)
                  ChoicePill(
                    label: level == 0 ? 'Ninguna' : '$level',
                    selected: (widget.levels[_open] ?? 0) == level,
                    onTap: () => _choose(level),
                  ),
              ],
            ),
          ] else
            Text(
              marked.isEmpty
                  ? 'Toca la zona del cuerpo que te moleste. Si no, sigue.'
                  : 'Apuntado: ${marked.map((g) => '${g.$2.toLowerCase()}, ${widget.levels[g.$1]} de $maxSorenessLevel').join('; ')}.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.inkMuted),
            ),
        ],
      ),
    );
  }
}
