import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';
import '../mascot_art.dart';

const _columns = 3;
const _gap = 8.0;

// La rejilla de una familia, de tres en tres. Cada fila mide lo que pida la frase más larga
class PetGrid extends StatelessWidget {
  const PetGrid({super.key, required this.family, required this.selected, required this.onSelected});

  final PetFamily family;
  final PetSpecies selected;
  final ValueChanged<PetSpecies> onSelected;

  @override
  Widget build(BuildContext context) {
    final pets = petFamilies[family]!;
    return LayoutBuilder(
      builder: (context, box) {
        final art = math.min(98.0, (box.maxWidth - _gap * (_columns - 1)) / _columns - 12);
        return Column(
          children: [
            for (var row = 0; row < pets.length; row += _columns) ...[
              if (row > 0) const SizedBox(height: _gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = row; i < row + _columns; i++) ...[
                      if (i > row) const SizedBox(width: _gap),
                      Expanded(
                        child: i < pets.length
                            ? _Cell(key: ValueKey('pet-${pets[i].name}'), species: pets[i], size: art, selected: pets[i] == selected, onTap: () => onSelected(pets[i]))
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.species, required this.size, required this.selected, required this.onTap});

  final PetSpecies species;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = BorderRadius.circular(24);
    final name = petSpeciesNames[species]!, phrase = petSpeciesDescriptions[species]!;

    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: '$name. $phrase',
      borderRadius: shape,
      child: DecoratedBox(
        decoration: selected ? metalDecoration(context, Metal.steel, borderRadius: shape) : BoxDecoration(borderRadius: shape),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(borderRadius: shape, border: Border.all(color: selected ? p.ink : p.border, width: selected ? 2.5 : 1)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 12),
            child: Column(
              children: [
                MascotIllustration(species: species, stage: PetStage.adult, size: size, animate: false),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name, maxLines: 1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.ink)),
                ),
                const SizedBox(height: 1),
                Text(phrase, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.25, color: p.inkMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
