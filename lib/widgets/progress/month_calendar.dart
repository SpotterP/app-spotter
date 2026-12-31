import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/month_weeks.dart';
import '../../utils/session_stats.dart';
import '../session_detail_stats.dart';
import '../kit/kit.dart';

// El mes del historial: una fila por semana con sus días y, a la derecha, los kilos de la semana.
// Los días entrenados van en cromo y la semana elegida, sobre una píldora de acero
class MonthCalendar extends StatelessWidget {
  final DateTime month;
  final DateTime today;
  // Los entrenamientos de cada día, con la clave AAAA-MM-DD
  final Map<String, List<TrainingSession>> byDay;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  const MonthCalendar({super.key, required this.month, required this.today, required this.byDay, required this.selected, required this.onSelect});

  // El ancho de la columna de los kilos
  static const _kgWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final muted = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: palette.inkMuted);

    return Column(
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                for (final letter in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
                  Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(letter, style: muted)))),
                SizedBox(width: _kgWidth, child: Text('kg', textAlign: TextAlign.right, style: muted)),
              ],
            ),
          ),
        ),
        for (final monday in weeksOfMonth(month)) _week(context, monday),
      ],
    );
  }

  Widget _week(BuildContext context, DateTime monday) {
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    final sessions = [for (final day in days) ...?byDay[localDay(day)]];
    final kg = sessions.fold<num>(0, (sum, s) => sum + sessionVolume(s));
    final isSelected = sameDay(monday, selected);
    final count = sessions.length == 1 ? '1 entreno' : '${sessions.length} entrenos';

    return Semantics(
      key: Key('week-${localDay(monday)}'),
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '${weekRange(monday)}: ${sessions.isEmpty ? 'sin entrenos' : '$count, ${formatThousands(kg)} kilos'}',
      onTap: () => onSelect(monday),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(monday),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: isSelected ? metalDecoration(context, Metal.steel, radius: 99) : null,
          child: Row(
            children: [
              for (final day in days) Expanded(child: _day(context, day)),
              SizedBox(
                width: _kgWidth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(kg > 0 ? formatThousands(kg) : '', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date) {
    final palette = context.palette;
    final key = localDay(date);
    final trained = byDay.containsKey(key);
    final isToday = sameDay(date, today);
    final faded = date.month != month.month || date.isAfter(today);

    return Center(
      child: Opacity(
        opacity: faded ? 0.5 : 1,
        child: Container(
          key: Key('${trained ? 'trained' : 'day'}-$key'),
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(4),
          alignment: Alignment.center,
          decoration: trained ? metalDecoration(context, Metal.chrome, radius: 20) : null,
          foregroundDecoration: isToday ? BoxDecoration(shape: BoxShape.circle, border: Border.all(color: palette.accent, width: 2.5)) : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${date.day}',
              style: TextStyle(fontWeight: FontWeight.w700, color: trained ? onMetal(context, Metal.chrome) : (isToday ? palette.ink : palette.inkMuted)),
            ),
          ),
        ),
      ),
    );
  }
}
