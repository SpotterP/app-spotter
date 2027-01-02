import 'package:flutter/material.dart';

import '../models/workout.dart';
import 'kit/kit.dart';

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// La fecha larga en español: "Jueves, 10 de diciembre". Sin intl para no depender de inicializar el idioma
String longDate(DateTime d) => '${weekDays[d.weekday - 1].$2}, ${d.day} de ${_months[d.month - 1]}';

// La cabecera de Entrenar: la fecha y "HOLA, MARTA" debajo
class TrainingHeader extends StatelessWidget {
  final String name;
  final DateTime today;

  const TrainingHeader({super.key, required this.name, required this.today});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstName = name.trim().split(RegExp(r'\s+')).first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(longDate(today), style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Semantics(header: true, child: Text('HOLA, ${firstName.toUpperCase()}', maxLines: 1, style: displayStyle(context))),
        ),
      ],
    );
  }
}
