import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../body_figure.dart';

// La figura impresa en el oro de "Hoy toca": una sola vista, con los músculos que se trabajan
// en la tinta del oro. Los colores salen de mezclar el acento con esa tinta, así vale en los cuatro temas.
class HeroFigure extends StatelessWidget {
  final Workout workout;
  final double height;

  // Sobre el oro usa su tinta; fuera de él, los colores de figura del tema
  final bool onGold;

  const HeroFigure({super.key, required this.workout, this.height = 254, this.onGold = true});

  // De espaldas si el grupo con más series queda detrás (espalda o pierna)
  BodyView get view {
    final sets = <String, int>{};
    for (final e in workout.exercises) {
      sets.update(e.exercise.category.toUpperCase(), (v) => v + e.sets, ifAbsent: () => e.sets);
    }
    if (sets.isEmpty) return BodyView.front;
    final main = sets.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return main == 'BACK' || main == 'LEGS' ? BodyView.back : BodyView.front;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final side = view;
    final levels = muscleLevels({for (final e in workout.exercises) e.exercise.category: 3});
    Color mix(double t) => Color.lerp(palette.accent, palette.onButton, t)!;

    return Semantics(
      image: true,
      label: side == BodyView.front ? 'Músculos que trabajas, de frente' : 'Músculos que trabajas, de espaldas',
      child: SizedBox(
        height: height,
        width: height * bodyViewBox.width / bodyViewBox.height,
        child: FutureBuilder<BodyShapes>(
          future: BodyAssets.load(side),
          builder: (context, snapshot) {
            final shapes = snapshot.data;
            if (shapes == null) return const SizedBox.shrink();
            return CustomPaint(
              painter: onGold
                  ? _HeroFigurePainter(shapes, levels, mix(0.12), mix(0.23), mix(0.06), palette.onButton)
                  : _HeroFigurePainter(shapes, levels, palette.figureSilhouette, palette.figureEdge, palette.figureBody, palette.figureIntensity.last),
            );
          },
        ),
      ),
    );
  }
}

class _HeroFigurePainter extends CustomPainter {
  _HeroFigurePainter(this.shapes, this.levels, this.body, this.edge, this.rest, this.worked);

  final BodyShapes shapes;
  final Map<String, int> levels;
  final Color body;
  final Color edge;
  final Color rest;
  final Color worked;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / bodyViewBox.width);
    canvas.drawPath(shapes.silhouette, Paint()..color = body);
    canvas.drawPath(
      shapes.silhouetteEdge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = edge,
    );
    canvas.drawPath(shapes.skin, Paint()..color = rest);
    for (final entry in shapes.muscles.entries) {
      canvas.drawPath(entry.value, Paint()..color = (levels[entry.key] ?? 0) > 0 ? worked : rest);
    }
  }

  @override
  bool shouldRepaint(_HeroFigurePainter old) => old.shapes != shapes || old.worked != worked || old.body != body;
}
