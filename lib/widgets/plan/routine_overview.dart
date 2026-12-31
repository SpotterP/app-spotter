import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../body_figure.dart';
import '../kit/kit.dart';
import '../today_card.dart';
import 'routine_info.dart';

// Arriba de la rutina: las dos figuras con las series, los minutos y los músculos
class RoutineSummary extends StatelessWidget {
  final Workout workout;

  const RoutineSummary({super.key, required this.workout});

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 14, color: context.palette.inkMuted);
    final levels = muscleLevels({for (final e in workout.exercises) e.exercise.category.toUpperCase(): 3});
    final muscles = routineMuscles(workout);

    final figures = SizedBox(width: 160, child: BodyFigure(levels: levels, maxWidth: 76, showLabels: false));
    final figuresText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(countLabel(routineSets(workout), 'serie', 'series'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(workout.exercises.isEmpty ? 'Sin ejercicios' : 'Unos ${estimatedMinutes(workout)} min', style: muted),
        const SizedBox(height: 10),
        Text(workout.exercises.isEmpty ? 'Añade el primero' : musclePhrase(muscles), style: muted),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Con poco sitio o la letra muy grande, el texto va debajo
        if (constraints.maxWidth < 300 || MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Center(child: figures), const SizedBox(height: 12), figuresText]);
        }
        return Row(children: [figures, const SizedBox(width: 16), Expanded(child: figuresText)]);
      },
    );
  }
}

// "¿Qué días la haces?": los siete días de la semana, cada uno se pone o se quita al tocarlo
class RoutineDaysPicker extends StatelessWidget {
  final List<String> days;
  final ValueChanged<String> onToggle;

  const RoutineDaysPicker({super.key, required this.days, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('¿Qué días la haces?'),
        Row(
          children: [
            for (var i = 0; i < 7; i++) Expanded(child: _day(context, i, DateTime(monday.year, monday.month, monday.day + i).day)),
          ],
        ),
      ],
    );
  }

  Widget _day(BuildContext context, int i, int number) {
    final (key, name) = weekDays[i];
    final on = days.contains(key);
    final p = context.palette;
    final dark = p.brightness == Brightness.dark;
    final base = dark ? Colors.white : p.ink;

    return Semantics(
      key: Key('day-$key'),
      container: true,
      button: true,
      selected: on,
      label: '$name $number',
      onTap: () => onToggle(key),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => onToggle(key),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Text('LMXJVSD'[i], textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.inkMuted)),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  // La misma marca que la opción elegida de PillSelector
                  decoration: on
                      ? BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [base.withValues(alpha: dark ? 0.22 : 0.16), base.withValues(alpha: 0.08)]),
                          border: Border.all(color: base.withValues(alpha: dark ? 0.18 : 0.16)),
                        )
                      : null,
                  child: Text('$number', textScaler: TextScaler.noScaling, style: TextStyle(fontWeight: FontWeight.w700, color: on ? p.ink : p.inkMuted)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
