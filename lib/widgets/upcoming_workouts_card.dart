import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../theme/app_theme.dart';
import 'chrome_card.dart';
import 'chrome_scaffold.dart';

const _shortDays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

// Un entreno próximo: el día y la rutina que toca
class UpcomingWorkout {
  final DateTime date;
  final Workout workout;

  UpcomingWorkout(this.date, this.workout);
}

// Los entrenos de los próximos días (sin contar hoy) según los días asignados a cada rutina, por orden de fecha
List<UpcomingWorkout> upcomingWorkouts(List<Workout> workouts, DateTime today, {int days = 7}) {
  final result = <UpcomingWorkout>[];

  for (var i = 1; i <= days; i++) {
    final date = DateTime(today.year, today.month, today.day + i);
    final key = weekDays[date.weekday - 1].$1;
    result.addAll([for (final w in workouts) if (w.days.contains(key)) UpcomingWorkout(date, w)]);
  }

  return result;
}

// "Próximos entrenos" con el enlace "Ver plan": una fila por día con la fecha corta, la rutina y su nº de ejercicios
class UpcomingWorkoutsCard extends StatelessWidget {
  final List<UpcomingWorkout> upcoming;
  final VoidCallback? onOpenPlan;

  const UpcomingWorkoutsCard({super.key, required this.upcoming, this.onOpenPlan});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Próximos entrenos', style: AppTheme.section(context, size: 11))),
                TextButton(onPressed: onOpenPlan, child: const Text('Ver plan')),
              ],
            ),
            if (upcoming.isEmpty)
              Text('Aún no tienes entrenos asignados. Asígnalos en Plan.', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final u in upcoming.take(4))
                Column(
                  children: [
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 62,
                          child: Text('${_shortDays[u.date.weekday - 1]} ${u.date.day}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700)),
                        ),
                        Expanded(child: Text(u.workout.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('${u.workout.exercises.length} ${u.workout.exercises.length == 1 ? 'ejercicio' : 'ejercicios'}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Cada día, separado del siguiente por la línea fina del diseño
                    const ChromeHairline(),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}
