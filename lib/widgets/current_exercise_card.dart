import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/app_palette.dart';
import 'kit/kit.dart';
import 'kit/pressable.dart';
import 'session/mini_figure.dart';

// El ejercicio que se está haciendo: su figura (al tocarla se ve cómo se hace), el nombre, lo que
// trabaja o con quién va seguido, y las opciones
class CurrentExerciseCard extends StatelessWidget {
  const CurrentExerciseCard({
    super.key,
    required this.exercise,
    required this.partners,
    required this.onMedia,
    required this.onOptions,
  });

  final ActiveExercise exercise;
  // Los otros ejercicios de su superserie
  final List<ActiveExercise> partners;
  final VoidCallback onMedia;
  final VoidCallback onOptions;

  // Con poco sitio o la letra grande, el título se achica lo justo para no partir ninguna palabra
  TextStyle _titleStyle(BuildContext context, String name, double width) {
    final style = displayStyle(context, size: name.length > 16 ? 21 : 26, height: 1.05);
    var widest = 0.0;
    for (final word in name.toUpperCase().split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest <= width ? style : style.copyWith(fontSize: style.fontSize! * (width - 1) / widest);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = exercise.exercise.displayName();
    final detail = partners.isEmpty
        ? musclesOf(exercise.exercise)
        : 'Seguido de ${partners.map((e) => e.exercise.displayName()).join(' y ')}, sin descansar';

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 10, 10),
      child: Row(
        children: [
          Pressable(
            onTap: onMedia,
            semanticLabel: 'Ver cómo se hace $name',
            borderRadius: BorderRadius.circular(22),
            child: MetalSurface(
              metal: Metal.plain,
              radius: 22,
              child: SizedBox.square(
                dimension: 74,
                child: Stack(
                  children: [
                    MiniFigure(exercise: exercise.exercise),
                    const Positioned(
                      right: 5,
                      bottom: 5,
                      child: MetalSurface(
                        metal: Metal.chrome,
                        radius: 99,
                        child: SizedBox.square(dimension: 24, child: Icon(Icons.play_arrow_rounded, size: 18)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: LayoutBuilder(
                    builder: (context, box) => Text(
                      name.toUpperCase(),
                      key: const ValueKey('exercise-title'),
                      semanticsLabel: name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _titleStyle(context, name, box.maxWidth),
                    ),
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(detail, style: TextStyle(color: p.inkMuted, height: 1.3)),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: onOptions,
            tooltip: 'Opciones del ejercicio',
            icon: Icon(Icons.more_horiz, color: p.ink),
          ),
        ],
      ),
    );
  }
}
