import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/streak_pet.dart';
import '../mascot_art.dart';

// «Cómo crece»: las cinco etapas en fila. Las hechas y la de ahora se ven; las que faltan, apagadas
class PetStagesRow extends StatelessWidget {
  const PetStagesRow({super.key, required this.species, required this.stage});

  final PetSpecies species;
  final PetStage stage;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final step in PetStage.values) Expanded(child: _Step(species: species, step: step, current: stage)),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.species, required this.step, required this.current});

  final PetSpecies species;
  final PetStage step;
  final PetStage current;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final weeks = stageWeeks(step);
    final when = switch (weeks) { 0 => 'Al empezar', 1 => '1 semana', _ => '$weeks semanas' };
    final now = step == current, ahead = step.index > current.index;
    final state = now ? 'la etapa de ahora' : (ahead ? 'todavía no' : 'conseguida');
    final style = TextStyle(fontSize: 13, height: 1.3, color: now ? p.ink : p.inkMuted);

    // En pantallas estrechas o con letra grande el texto se encoge en vez de salirse
    Widget line(String text, [FontWeight? weight]) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: style.copyWith(fontWeight: weight)),
        );

    return Semantics(
      container: true,
      label: '${petNames[step]}, $when, $state',
      excludeSemantics: true,
      child: Opacity(
        key: ValueKey('pet-step-${step.name}'),
        opacity: ahead ? .45 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, box) => MascotIllustration(species: species, stage: step, size: math.min(66, box.maxWidth), animate: false),
              ),
              const SizedBox(height: 2),
              line(petNames[step]!, FontWeight.w700),
              line(when),
            ],
          ),
        ),
      ),
    );
  }
}
