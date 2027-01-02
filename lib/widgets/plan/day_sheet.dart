import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import 'routine_info.dart';
import 'routine_thumb.dart';
import 'week_list.dart';

// Lo que se ha elegido en la hoja de un día
enum DayActionKind { pick, rest, start, view, session, templates }

class DayAction {
  final DayActionKind kind;
  final Workout? workout;

  const DayAction(this.kind, [this.workout]);
}

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

String monthName(int month) => _months[month - 1];

// La hoja de un día: poner, cambiar o quitar la rutina y, si la tiene, empezarla o verla
// Con `scrollable: false` porque el cuerpo se reparte su sitio y desplaza solo la lista de rutinas:
// así las acciones del día no se quedan fuera de la pantalla cuando hay muchas rutinas (#352)
Future<DayAction?> showDaySheet(BuildContext context, {required PlanDay day, required List<Workout> workouts}) {
  return showKitSheet<DayAction>(
    context,
    title: '${day.name} ${day.date.day}',
    scrollable: false,
    builder: (sheet) => _DaySheet(day: day, workouts: workouts),
  );
}

class _DaySheet extends StatelessWidget {
  final PlanDay day;
  final List<Workout> workouts;

  const _DaySheet({required this.day, required this.workouts});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    void choose(DayActionKind kind, [Workout? workout]) => Navigator.of(context).pop(DayAction(kind, workout));
    final planned = day.planned;
    final many = planned.length > 1;

    if (workouts.isEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Para planear el día necesitas al menos una rutina.'),
          const SizedBox(height: 14),
          MetalButton(label: 'Ver rutinas hechas', kind: MetalButtonKind.gold, onPressed: () => choose(DayActionKind.templates)),
        ],
      );
    }

    final String intro;
    if (day.done) {
      final title = planDayTitle(day, workouts);
      intro = '$title, ${day.minutes == null ? 'hecho' : 'hecho en ${day.minutes} min'}. Puedes cambiar la rutina de este día:';
    } else if (many) {
      intro = 'Este día tiene ${planned.length} rutinas. Toca una para ponerla o quitarla.';
    } else {
      intro = planned.isEmpty ? 'Día de descanso. ¿Quieres poner una rutina?' : 'Toca ${planned.first.name}. Puedes cambiarla:';
    }

    // Las acciones de este día. Van al final, con su propio desplazamiento por si la pantalla es muy
    // pequeña: así se ven y se tocan siempre, por muchas rutinas que haya (#352)
    final acciones = <Widget>[
      const SizedBox(height: 12),
      for (var i = 0; i < planned.length; i++) ...[
        if (planned[i].exercises.isNotEmpty && !(day.done && day.today))
          MetalButton(
            label: many ? 'Empezar ${planned[i].name}' : 'Empezar',
            icon: Icons.play_arrow_rounded,
            kind: i == 0 ? MetalButtonKind.gold : MetalButtonKind.steel,
            onPressed: () => choose(DayActionKind.start, planned[i]),
          ),
        const SizedBox(height: 8),
        MetalButton(label: many ? 'Ver ${planned[i].name}' : 'Ver la rutina', onPressed: () => choose(DayActionKind.view, planned[i])),
      ],
      if (planned.isNotEmpty) ...[
        const SizedBox(height: 6),
        MetalButton(label: 'Dejarlo de descanso', kind: MetalButtonKind.text, onPressed: () => choose(DayActionKind.rest)),
      ],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(intro, style: TextStyle(color: p.inkMuted)),
        // Lo que se ha hecho y las rutinas que se pueden poner: si no caben, se desplazan aquí
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (day.session != null) ...[
                  const SizedBox(height: 10),
                  MetalButton(label: 'Ver el entreno', onPressed: () => choose(DayActionKind.session)),
                ],
                const SizedBox(height: 6),
                for (final workout in workouts)
                  Semantics(
                    selected: planned.any((w) => w.id == workout.id),
                    child: KitRow(
                      key: Key('pick-${workout.name}'),
                      leading: workout.exercises.isEmpty ? null : RoutineThumb(workout: workout),
                      title: workout.name,
                      subtitle: routineSummary(workout),
                      trailing: _Check(on: planned.any((w) => w.id == workout.id)),
                      onTap: () => choose(DayActionKind.pick, workout),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Flexible(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: acciones))),
      ],
    );
  }
}

// El círculo de elegido: de cromo con la marca, o vacío
class _Check extends StatelessWidget {
  final bool on;

  const _Check({required this.on});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 26,
      child: on
          ? MetalSurface(metal: Metal.chrome, radius: 13, child: Icon(Icons.check_rounded, size: 17, color: onMetal(context, Metal.chrome)))
          : DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: context.palette.borderStrong, width: 2))),
    );
  }
}

