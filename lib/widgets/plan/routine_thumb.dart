import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../home/hero_figure.dart';
import '../kit/kit.dart';

// Por dónde se recorta la figura según el grupo que más se trabaja (los recortes del prototipo)
Rect figureCrop(Workout workout) => switch (HeroFigure.mainGroup(workout)) {
      'LEGS' => const Rect.fromLTWH(22, 196, 156, 156),
      'CHEST' => const Rect.fromLTWH(40, 58, 120, 120),
      'SHOULDERS' => const Rect.fromLTWH(40, 52, 120, 120),
      'BACK' => const Rect.fromLTWH(33, 58, 134, 134),
      'ARMS' => const Rect.fromLTWH(22, 72, 156, 156),
      'CORE' => const Rect.fromLTWH(45, 104, 110, 110),
      _ => const Rect.fromLTWH(-115, 0, 430, 430),
    };

// Un recorte de la figura con lo que trabaja la rutina, en un hueco hundido (listas y hojas)
class RoutineThumb extends StatelessWidget {
  final Workout workout;
  final double size;

  const RoutineThumb({super.key, required this.workout, this.size = 54});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: MetalSurface(
        metal: Metal.well,
        radius: 16,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: HeroFigure(workout: workout, tone: FigureTone.theme, crop: figureCrop(workout), cropSize: Size.square(size)),
        ),
      ),
    );
  }
}
