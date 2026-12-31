import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../home/hero_figure.dart';
import '../kit/kit.dart';
import '../today_card.dart';
import '../plan_week_strip.dart';
import 'routine_info.dart';
import 'routine_thumb.dart';

// Lo que hay en un día de la semana de Plan
class PlanDay {
  final DateTime date;
  final String key;
  final String name;
  // Las rutinas que tiene puestas (se repiten cada semana)
  final List<Workout> planned;
  final bool done;
  // El entreno que se hizo ese día, si se sabe
  final TrainingSession? session;
  final bool today;
  final bool past;

  const PlanDay({
    required this.date,
    required this.key,
    required this.name,
    required this.planned,
    required this.done,
    required this.session,
    required this.today,
    required this.past,
  });

  int? get minutes {
    final end = session?.finishedAt;
    return end?.difference(session!.startedAt).inMinutes;
  }
}

List<PlanDay> planWeek({
  required DateTime monday,
  required DateTime today,
  required List<Workout> workouts,
  required Set<String> trained,
  required List<TrainingSession> sessions,
}) {
  final now = DateTime(today.year, today.month, today.day);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final date = DateTime(monday.year, monday.month, monday.day + i);
        final (key, name) = weekDays[i];
        final done = trained.contains(dayKey(date));
        final ofDay = sessions.where((s) => localDay(s.startedAt.toLocal()) == dayKey(date));
        return PlanDay(
          date: date,
          key: key,
          name: name,
          planned: [for (final w in workouts) if (w.days.contains(key)) w],
          done: done,
          session: done && ofDay.isNotEmpty ? ofDay.first : null,
          today: date == now,
          past: date.isBefore(now),
        );
      }(),
  ];
}

// La rutina que se enseña en un día: la que se hizo, si está hecho, o la puesta
Workout? shownWorkout(PlanDay day, List<Workout> workouts) {
  final id = day.session?.workoutId;
  for (final w in workouts) {
    if (id != null && w.id == id) return w;
  }
  return day.planned.isEmpty ? null : day.planned.first;
}

String planDayTitle(PlanDay day, List<Workout> workouts) {
  final shown = shownWorkout(day, workouts);
  if (day.session != null && day.session!.workoutId == null) return 'Entreno libre';
  if (shown == null) return day.done ? 'Entreno' : '';
  final extra = day.done ? 0 : day.planned.length - 1;
  return extra > 0 ? '${shown.name} +$extra' : shown.name;
}

String _detail(PlanDay day, Workout? shown) {
  if (day.done) return day.minutes == null ? 'Hecho' : 'Hecho en ${day.minutes} min';
  if (day.today) return 'Toca hoy';
  if (day.past) return 'No lo hiciste';
  if (shown == null || shown.exercises.isEmpty) return 'Sin ejercicios todavía';
  return '${countLabel(shown.exercises.length, 'ejercicio', 'ejercicios')}, ${estimatedMinutes(shown)} min';
}

// Las siete filas de la semana. Los días con rutina son píldoras de acero (la de hoy sin hacer, de oro)
// y los de descanso filas lisas con un +
class PlanWeekList extends StatelessWidget {
  final List<PlanDay> days;
  final List<Workout> workouts;
  final ValueChanged<PlanDay> onTap;

  const PlanWeekList({super.key, required this.days, required this.workouts, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final day in days) Padding(padding: const EdgeInsets.only(bottom: 8), child: _row(context, day))],
    );
  }

  Widget _row(BuildContext context, PlanDay day) {
    final p = context.palette;
    final title = planDayTitle(day, workouts);
    final busy = title.isNotEmpty;
    final shown = shownWorkout(day, workouts);
    final detail = _detail(day, shown);
    final metal = !busy ? null : (day.today && !day.done ? Metal.gold : Metal.steel);
    final ink = metal == null ? p.ink : onMetal(context, metal);
    final muted = metal == Metal.gold ? ink : p.inkMuted;
    final wide = MediaQuery.sizeOf(context).width >= 340 && MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    final label = '${day.name} ${day.date.day}${day.today ? ', hoy' : ''}, ${busy ? '$title, $detail' : 'descanso'}';

    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: busy ? 78 : 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('LMXJVSD'[day.date.weekday - 1], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
                  Text('${day.date.day}', style: TextStyle(fontSize: 14, color: muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: busy
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title.toUpperCase(), style: displayStyle(context, size: title.length > 12 ? 18 : 24, color: ink, height: 1.1)),
                        const SizedBox(height: 4),
                        Text(detail, style: TextStyle(fontSize: 14, color: muted)),
                      ],
                    )
                  : Text(day.today ? 'Hoy descansas' : 'Descanso', style: TextStyle(fontSize: 15, fontWeight: day.today ? FontWeight.w700 : FontWeight.w400, color: day.today ? p.ink : p.inkMuted)),
            ),
            if (wide && shown != null && shown.exercises.isNotEmpty) ...[
              const SizedBox(width: 8),
              ClipRect(
                child: HeroFigure(
                  workout: shown,
                  tone: metal == Metal.gold ? FigureTone.gold : (day.done ? FigureTone.silver : FigureTone.theme),
                  crop: figureCrop(shown),
                  cropSize: const Size(64, 70),
                ),
              ),
            ],
            const SizedBox(width: 10),
            SizedBox(
              width: 30,
              height: 30,
              child: day.done
                  ? MetalSurface(metal: Metal.chrome, radius: 15, child: Icon(Icons.check_rounded, size: 18, color: onMetal(context, Metal.chrome)))
                  : Icon(busy ? Icons.chevron_right : Icons.add, color: muted),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      key: Key('day-${day.key}'),
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: () => onTap(day),
      child: metal == null
          ? InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: () => onTap(day),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: DecoratedBox(
                  decoration: day.today
                      ? BoxDecoration(borderRadius: BorderRadius.circular(28), border: Border.all(color: p.accent, width: 2))
                      : const BoxDecoration(),
                  child: content,
                ),
              ),
            )
          : GestureDetector(
              onTap: () => onTap(day),
              child: MetalSurface(metal: metal, radius: 28, child: content),
            ),
    );
  }
}
