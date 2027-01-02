import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../home/hero_figure.dart';
import '../kit/kit.dart';
import 'routine_info.dart';
import 'routine_thumb.dart';

// Las rutinas en dos columnas (una si la letra es muy grande) y al final la casilla de "Nueva rutina"
class RoutineGrid extends StatelessWidget {
  final List<Workout> workouts;
  final ValueChanged<Workout> onOpen;
  // null mientras se está creando una
  final VoidCallback? onNew;

  const RoutineGrid({super.key, required this.workouts, required this.onOpen, required this.onNew});

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1 : 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final workout in workouts) SizedBox(width: width, child: _Tile(workout: workout, width: width, onTap: () => onOpen(workout))),
            SizedBox(width: width, child: _NewTile(onTap: onNew)),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final Workout workout;
  final double width;
  final VoidCallback onTap;

  const _Tile({required this.workout, required this.width, required this.onTap});

  // En la casilla la figura va 8 px más abajo, para que se vean los hombros
  Rect _tileCrop(double width) {
    final crop = figureCrop(workout);
    return crop.translate(0, -8 * crop.width / width);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = countLabel(workout.exercises.length, 'ejercicio', 'ejercicios');
    return MetalSurface(
      key: Key('routine-${workout.name}'),
      metal: Metal.steel,
      radius: 28,
      onTap: onTap,
      semanticLabel: '${workout.name}, $count, ${routineDays(workout)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: workout.exercises.isEmpty
                  ? const SizedBox(height: 112, child: Icon(Icons.fitness_center, size: 36))
                  : HeroFigure(workout: workout, tone: FigureTone.theme, crop: _tileCrop(width), cropSize: Size(width, 112)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(workout.name.toUpperCase(), style: displayStyle(context, size: workout.name.length > 9 ? 17 : 22, height: 1.1)),
                  const SizedBox(height: 6),
                  Text(count, style: TextStyle(fontSize: 14, color: p.inkMuted)),
                  Text(routineDays(workout), style: TextStyle(fontSize: 14, color: p.inkMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewTile extends StatelessWidget {
  final VoidCallback? onTap;

  const _NewTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      key: const Key('new-routine'),
      container: true,
      button: true,
      enabled: onTap != null,
      label: 'Nueva rutina',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: CustomPaint(
          painter: _DashedBorder(p.borderStrong),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 160),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 34, color: p.ink),
                  const SizedBox(height: 10),
                  Text(onTap == null ? 'Creando…' : 'Nueva rutina', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.inkMuted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(28)).deflate(1));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 12) {
        canvas.drawPath(metric.extractPath(at, at + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
