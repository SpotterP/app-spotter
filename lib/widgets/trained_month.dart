import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

const _monthNames = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

// El mes en formato de la API: AAAA-MM
String monthKey(DateTime month) => '${month.year}-${month.month.toString().padLeft(2, '0')}';

// Un mes del calendario con los días entrenados marcados. Los días vienen como AAAA-MM-DD.
// Si hay un error, se enseña el mensaje en vez de un calendario sin marcas.
class TrainedMonth extends StatelessWidget {
  final DateTime month;
  final Set<String> trainedDays;
  final String? error;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const TrainedMonth({
    super.key,
    required this.month,
    required this.trainedDays,
    required this.onPrevious,
    required this.onNext,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // La semana empieza en lunes: weekday va de 1 (lunes) a 7 (domingo)
    final blanks = DateTime(month.year, month.month, 1).weekday - 1;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(icon: const Icon(Icons.chevron_left), tooltip: 'Mes anterior', onPressed: onPrevious),
                Expanded(
                  child: Text(
                    '${_monthNames[month.month - 1]} ${month.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(icon: const Icon(Icons.chevron_right), tooltip: 'Mes siguiente', onPressed: onNext),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(error!, style: TextStyle(color: scheme.error)),
              )
            else ...[
              Row(
                children: [
                  for (final letter in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
                    Expanded(
                      child: Center(child: Text(letter, style: TextStyle(color: scheme.onSurfaceVariant))),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              // Los días en filas de siete, con huecos al principio para empezar en su día de la semana
              for (var start = 0; start < blanks + daysInMonth; start += 7)
                Row(
                  children: [
                    for (var cell = start; cell < start + 7; cell++) Expanded(child: _cell(context, cell - blanks + 1, daysInMonth)),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 36);

    final key = '${monthKey(month)}-${day.toString().padLeft(2, '0')}';
    final trained = trainedDays.contains(key);

    return Semantics(
      excludeSemantics: true,
      label: trained ? 'Día $day, entrenado' : 'Día $day',
      child: Container(
        height: 36,
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: trained ? const BoxDecoration(color: AppColors.spot, shape: BoxShape.circle) : null,
        child: Text('$day', style: TextStyle(color: trained ? Colors.black : null, fontWeight: trained ? FontWeight.bold : null)),
      ),
    );
  }
}
