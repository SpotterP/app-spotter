import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';

const _weekdays = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// "Hoy, 31 de diciembre", "Ayer, 30 de diciembre" o "Martes, 29 de diciembre"
String mealDayLabel(DateTime day, DateTime today) {
  final key = dayKey(day);
  final String name;
  if (key == dayKey(today)) {
    name = 'Hoy';
  } else if (key == dayKey(DateTime(today.year, today.month, today.day - 1))) {
    name = 'Ayer';
  } else {
    name = _weekdays[day.weekday - 1];
  }
  return '$name, ${day.day} de ${_months[day.month - 1]}';
}

// La cabecera de Comidas: el día que se ve, el título y las flechas para cambiar de día
class MealsHeader extends StatelessWidget {
  final String dayLabel;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const MealsHeader({super.key, required this.dayLabel, required this.onPrevious, required this.onNext});

  @override
  Widget build(BuildContext context) {
    const target = BoxConstraints(minWidth: 48, minHeight: 48);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(dayLabel, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: context.palette.inkMuted)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Semantics(header: true, child: Text('COMIDAS', semanticsLabel: 'Comidas', style: displayStyle(context))),
              ),
            ],
          ),
        ),
        IconButton(constraints: target, onPressed: onPrevious, icon: const Icon(Icons.chevron_left), tooltip: 'Día anterior'),
        IconButton(constraints: target, onPressed: onNext, icon: const Icon(Icons.chevron_right), tooltip: 'Día siguiente'),
      ],
    );
  }
}
