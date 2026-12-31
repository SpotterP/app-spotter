import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../mascot_art.dart';
import 'pet_texts.dart';

// La tarjeta de arriba: la mascota grande (se toca y salta), quién es y lo que le falta para crecer
class PetHero extends StatelessWidget {
  const PetHero({super.key, required this.species, required this.summary, this.cheer = 0});

  final PetSpecies species;
  final ProgressSummary summary;
  final int cheer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = petSpeciesNames[species]!;

    return MetalSurface(
      metal: Metal.steel,
      radius: 32,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            MascotIllustration(
              species: species,
              stage: petStage(summary.weeklyStreak),
              size: 196,
              cheer: cheer,
              semanticLabel: petSemanticLabel(species, summary),
            ),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text(name.toUpperCase(), semanticsLabel: name, textAlign: TextAlign.center, style: displayStyle(context, size: 33)),
            ),
            const SizedBox(height: 6),
            Text(petSpeciesDescriptions[species]!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            Text(petStageLine(summary), textAlign: TextAlign.center, style: TextStyle(color: p.inkMuted)),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(petNextLine(summary), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
