import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/period_muscles.dart';
import '../../models/workout.dart';
import '../body_figure.dart';

// El recorte del dibujo de la figura que enseña cada grupo (en sus coordenadas)
const _crops = {
  'LEGS': Rect.fromLTWH(22, 196, 156, 156),
  'CHEST': Rect.fromLTWH(40, 58, 120, 120),
  'SHOULDERS': Rect.fromLTWH(40, 52, 120, 120),
  'BACK': Rect.fromLTWH(40, 58, 134, 134),
  'ARMS': Rect.fromLTWH(22, 72, 156, 156),
  'CORE': Rect.fromLTWH(45, 104, 110, 110),
};

const _backMuscles = {'GLUTES', 'HAMSTRINGS', 'TRICEPS', 'REAR_DELTS'};

// Lo que trabaja un ejercicio, para leerlo: su músculo si viene o, si no, su grupo
String musclesOf(Exercise exercise) =>
    bodyMuscles[exercise.muscle]?.name ?? categoryNames[exercise.category.toUpperCase()] ?? '';

// La figura pequeña de un ejercicio: el trozo del cuerpo que trabaja, con sus músculos en amarillo
class MiniFigure extends StatelessWidget {
  const MiniFigure({super.key, required this.exercise, this.size = 74});

  final Exercise exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final category = exercise.category.toUpperCase();
    final muscle = exercise.muscle;
    final back = category == 'BACK' || _backMuscles.contains(muscle);
    final view = back ? BodyView.back : BodyView.front;
    // Con el músculo concreto, ese va fuerte y el resto de su grupo suave
    final levels = {
      for (final m in bodyMuscles.values)
        if (m.category == category) m.id: muscle == null || !bodyMuscles.containsKey(muscle) || m.id == muscle ? 4 : 2,
    };

    // La figura se recorta con las esquinas de su baldosa
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: SizedBox.square(
        dimension: size,
        child: ExcludeSemantics(
          child: FutureBuilder<BodyShapes>(
            future: BodyAssets.load(view),
            initialData: BodyAssets.cached(view),
            builder: (context, snapshot) => snapshot.data == null
                ? const SizedBox.shrink()
                : CustomPaint(
                    painter: _MiniPainter(snapshot.data!, levels, _crops[category] ?? (Offset.zero & bodyViewBox), BodyFigureColors.of(context)),
                  ),
          ),
        ),
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  const _MiniPainter(this.shapes, this.levels, this.crop, this.colors);

  final BodyShapes shapes;
  final Map<String, int> levels;
  final Rect crop;
  final BodyFigureColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / crop.longestSide;
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - crop.width * scale) / 2, (size.height - crop.height * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);

    canvas.drawPath(shapes.silhouette, Paint()..color = colors.silhouette);
    canvas.drawPath(shapes.skin, Paint()..color = colors.skin);
    for (final entry in shapes.muscles.entries) {
      canvas.drawPath(entry.value, Paint()..color = colors.levelColor(levels[entry.key] ?? 0));
    }
  }

  @override
  bool shouldRepaint(_MiniPainter old) => old.shapes != shapes || old.crop != crop || old.levels.toString() != levels.toString() || old.colors.body != colors.body;
}
