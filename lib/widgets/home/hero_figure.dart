import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../body_figure.dart';

// Sobre qué va la figura: el oro de "Hoy toca", una fila ya hecha (en plata) o el resto
enum FigureTone { theme, gold, silver }

// La figura de una rutina: una sola vista, con los músculos que se trabajan. Sobre el oro los colores
// salen de mezclar el acento con su tinta, así vale en los cuatro temas.
class HeroFigure extends StatelessWidget {
  final Workout workout;
  final double height;
  final FigureTone tone;

  // Recorte de la figura (en el lienzo de 200x430) que llena un hueco de cropSize; null la enseña entera
  final Rect? crop;
  final Size? cropSize;

  const HeroFigure({super.key, required this.workout, this.height = 254, this.tone = FigureTone.gold, this.crop, this.cropSize});

  // El grupo con más series
  static String mainGroup(Workout workout) {
    final sets = <String, int>{};
    for (final e in workout.exercises) {
      sets.update(e.exercise.category.toUpperCase(), (v) => v + e.sets, ifAbsent: () => e.sets);
    }
    if (sets.isEmpty) return '';
    return sets.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  // De espaldas si el grupo principal queda detrás (espalda o pierna)
  BodyView get view {
    final main = mainGroup(workout);
    return main == 'BACK' || main == 'LEGS' ? BodyView.back : BodyView.front;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final side = view;
    final levels = muscleLevels({for (final e in workout.exercises) e.exercise.category: 3});
    Color mix(double t) => Color.lerp(palette.accent, palette.onButton, t)!;
    final size = cropSize ?? Size(height * bodyViewBox.width / bodyViewBox.height, height);

    return Semantics(
      image: true,
      label: side == BodyView.front ? 'Músculos que trabajas, de frente' : 'Músculos que trabajas, de espaldas',
      child: SizedBox.fromSize(
        size: size,
        child: FutureBuilder<BodyShapes>(
          future: BodyAssets.load(side),
          initialData: BodyAssets.cached(side),
          builder: (context, snapshot) {
            final shapes = snapshot.data;
            if (shapes == null) return const SizedBox.shrink();
            return CustomPaint(
              painter: tone == FigureTone.gold
                  ? _HeroFigurePainter(shapes, levels, crop, mix(0.12), mix(0.23), mix(0.06), palette.onButton)
                  : _HeroFigurePainter(shapes, levels, crop, palette.figureSilhouette, palette.figureEdge, palette.figureBody,
                      tone == FigureTone.silver ? palette.inkMuted : palette.figureIntensity.last),
            );
          },
        ),
      ),
    );
  }
}

class _HeroFigurePainter extends CustomPainter {
  _HeroFigurePainter(this.shapes, this.levels, this.crop, this.body, this.edge, this.rest, this.worked);

  final BodyShapes shapes;
  final Map<String, int> levels;
  final Rect? crop;
  final Color body;
  final Color edge;
  final Color rest;
  final Color worked;

  @override
  void paint(Canvas canvas, Size size) {
    final area = crop ?? (Offset.zero & bodyViewBox);
    if (crop != null) canvas.clipRect(Offset.zero & size);
    // Llena el hueco y centra el recorte
    final scale = crop == null ? size.width / bodyViewBox.width : (size.width / area.width > size.height / area.height ? size.width / area.width : size.height / area.height);
    canvas.translate(size.width / 2 - area.center.dx * scale, size.height / 2 - area.center.dy * scale);
    canvas.scale(scale);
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
  bool shouldRepaint(_HeroFigurePainter old) => old.shapes != shapes || old.worked != worked || old.body != body || old.crop != crop;
}
