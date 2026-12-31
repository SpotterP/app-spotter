import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../body_figure.dart';
import '../kit/kit.dart';

// La zona de la figura que se enseña de cada grupo, en las coordenadas del dibujo
const _crops = {
  'CHEST': Rect.fromLTWH(40, 58, 120, 120),
  'SHOULDERS': Rect.fromLTWH(40, 52, 120, 120),
  'BACK': Rect.fromLTWH(40, 58, 134, 134),
  'ARMS': Rect.fromLTWH(22, 72, 156, 156),
  'CORE': Rect.fromLTWH(45, 104, 110, 110),
  'LEGS': Rect.fromLTWH(22, 196, 156, 156),
};

// El gemelo queda por debajo del recorte de la pierna
const _calfCrop = Rect.fromLTWH(40, 280, 120, 120);

// Los músculos que solo se ven (o se ven mejor) por la espalda
const _backMuscles = {'TRAPS', 'UPPER_BACK', 'LATS', 'LOWER_BACK', 'REAR_DELTS', 'TRICEPS', 'GLUTES', 'HAMSTRINGS', 'CALVES', 'SOLEUS'};

const thumbSize = 50.0;

// Miniatura del músculo que trabaja un ejercicio: un recorte de la figura con ese músculo
// (o todo su grupo, si no se sabe cuál) en amarillo. Si no hay nada que dibujar enseña [fallback]
class MuscleThumb extends StatelessWidget {
  final String? category;
  final String? muscle;
  final Widget fallback;

  const MuscleThumb({super.key, required this.category, required this.muscle, required this.fallback});

  @override
  Widget build(BuildContext context) {
    final exact = figureMuscles(muscle);
    final group = exact.isEmpty ? category?.toUpperCase() : bodyMuscles[exact.first]!.category;
    var crop = _crops[group];
    if (crop == null) return fallback;

    if (exact.contains('CALVES')) crop = _calfCrop;
    final levels = exact.isEmpty ? muscleLevels({group!: 4}) : {for (final id in exact) id: 4};
    final back = exact.isEmpty ? group == 'BACK' : exact.every(_backMuscles.contains);
    final view = back ? BodyView.back : BodyView.front;
    final colors = BodyFigureColors.of(context);

    return ExcludeSemantics(
      child: MetalSurface(
        metal: Metal.plain,
        radius: 12,
        child: SizedBox.square(
          dimension: thumbSize,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FutureBuilder<BodyShapes>(
              future: BodyAssets.load(view),
              initialData: BodyAssets.cached(view),
              builder: (context, snapshot) {
                final shapes = snapshot.data;
                if (shapes == null) return const SizedBox.shrink();
                return CustomPaint(painter: _ThumbPainter(shapes: shapes, levels: levels, crop: crop!, colors: colors));
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  final BodyShapes shapes;
  final Map<String, int> levels;
  final Rect crop;
  final BodyFigureColors colors;

  _ThumbPainter({required this.shapes, required this.levels, required this.crop, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / crop.width);
    canvas.translate(-crop.left, -crop.top);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    canvas.drawPath(shapes.silhouette, Paint()..color = colors.silhouette);
    canvas.drawPath(shapes.silhouetteEdge, stroke(colors.edge, 1.3));
    for (final entry in shapes.muscles.entries) {
      canvas.drawPath(entry.value, Paint()..color = colors.levelColor(levels[entry.key] ?? 0));
    }
    canvas.drawPath(shapes.detail, stroke(colors.edge, 0.8));
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.shapes != shapes || old.crop != crop || old.levels.keys.join() != levels.keys.join() || old.colors.body != colors.body;
}
