import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../body_figure.dart';

// Un trozo de la figura con los músculos de un grupo encendidos, para reconocerlo de un vistazo
class GroupThumb extends StatelessWidget {
  final String category;

  const GroupThumb({super.key, required this.category});

  // Qué trozo del dibujo (200 x 430) enseña cada grupo, y de qué lado
  static const _crops = {
    'LEGS': (BodyView.front, Rect.fromLTWH(30, 190, 140, 200)),
    'BACK': (BodyView.back, Rect.fromLTWH(45, 65, 110, 130)),
    'CHEST': (BodyView.front, Rect.fromLTWH(50, 60, 100, 100)),
    'SHOULDERS': (BodyView.front, Rect.fromLTWH(35, 50, 130, 110)),
    'ARMS': (BodyView.front, Rect.fromLTWH(20, 70, 160, 140)),
    'CORE': (BodyView.front, Rect.fromLTWH(55, 100, 90, 110)),
  };

  @override
  Widget build(BuildContext context) {
    final crop = _crops[category];
    final colors = BodyFigureColors.of(context);

    return ExcludeSemantics(
      child: Container(
        width: 46,
        height: 46,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: colors.silhouette, borderRadius: BorderRadius.circular(14)),
        // Cardio y "Otros" no tienen músculo en la figura: van con un icono
        child: crop == null
            ? Icon(category == 'CARDIO' ? Icons.directions_run_rounded : Icons.fitness_center_rounded)
            : FutureBuilder<BodyShapes>(
                future: BodyAssets.load(crop.$1),
                initialData: BodyAssets.cached(crop.$1),
                builder: (context, snapshot) => snapshot.data == null
                    ? const SizedBox.shrink()
                    : CustomPaint(painter: _ThumbPainter(snapshot.data!, category, crop.$2, colors)),
              ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  final BodyShapes shapes;
  final String category;
  final Rect crop;
  final BodyFigureColors colors;

  _ThumbPainter(this.shapes, this.category, this.crop, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / crop.longestSide;
    canvas.translate((size.width - crop.width * scale) / 2, (size.height - crop.height * scale) / 2);
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);

    canvas.drawPath(shapes.skin, Paint()..color = colors.skin);
    for (final entry in shapes.muscles.entries) {
      final on = bodyMuscles[entry.key]?.category == category;
      canvas.drawPath(entry.value, Paint()..color = on ? colors.levelColor(4) : colors.body);
    }
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.shapes != shapes || old.category != category || old.colors.body != colors.body;
}
