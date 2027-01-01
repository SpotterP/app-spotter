import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/month_weeks.dart';
import '../kit/kit.dart';
import '../session_detail_stats.dart';

// Los kilos movidos en las últimas ocho semanas. Una sola escala, y el valor se lee al tocar la barra
class VolumeBars extends StatefulWidget {
  // De la más antigua a la más reciente; la última es la semana en curso
  final List<WeekVolume> weeks;

  const VolumeBars({super.key, required this.weeks});

  @override
  State<VolumeBars> createState() => _VolumeBarsState();
}

class _VolumeBarsState extends State<VolumeBars> {
  static const _height = 150.0;

  // La semana elegida (su lunes); null es la actual
  DateTime? _picked;

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks.length > 8 ? widget.weeks.sublist(widget.weeks.length - 8) : widget.weeks;
    if (weeks.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    final index = weeks.indexWhere((w) => w.weekStart == _picked);
    final selected = index < 0 ? weeks.length - 1 : index;
    final max = weeks.fold<num>(1, (m, w) => w.volume > m ? w.volume : m);
    final current = selected == weeks.length - 1;

    // Con menos de dos semanas con datos no hay escala que comparar: la barra única se pintaría
    // a tope, como un bloque de color lleno. Sale el aviso de «sin histórico» en su lugar (#361)
    final enoughHistory = weeks.where((w) => w.volume > 0).length >= 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(current ? 'Esta semana, hasta hoy' : weekRange(weeks[selected].weekStart), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            Text(formatThousands(weeks[selected].volume), style: displayStyle(context, size: 34)),
            Text(' kg', style: TextStyle(color: palette.inkMuted)),
          ],
        ),
        const SizedBox(height: 12),
        if (!enoughHistory)
          Text(
            'Con un solo entreno todavía no hay escala que comparar: en cuanto tengas dos semanas con datos, aquí verás los kilos de cada semana.',
            style: TextStyle(color: palette.inkMuted),
          )
        else ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < weeks.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  excludeSemantics: true,
                  label: '${i == weeks.length - 1 ? 'Esta semana' : weekRange(weeks[i].weekStart)}: ${formatThousands(weeks[i].volume)} kilos',
                  onTap: () => setState(() => _picked = weeks[i].weekStart),
                  child: GestureDetector(
                    key: Key('volume-bar-$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _picked = weeks[i].weekStart),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: _height,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                height: weeks[i].volume == 0 ? 3 : _height * weeks[i].volume / max,
                                decoration: BoxDecoration(
                                  color: i == selected ? palette.accent : palette.inkMuted.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              i == weeks.length - 1
                                  ? 'Esta'
                                  : '${weeks[i].weekStart.day}${i > 0 && weeks[i - 1].weekStart.month == weeks[i].weekStart.month ? '' : ' ${shortMonth(weeks[i].weekStart.month)}'}',
                              style: TextStyle(fontSize: 13, color: i == selected ? palette.ink : palette.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
      ],
    );
  }
}

// El titular de arriba: si mueves más o menos que antes, comparando la semana pasada con las cuatro anteriores
(String, String) volumeTrend(List<WeekVolume> weeks) {
  final n = weeks.length;
  final last = n > 1 ? weeks[n - 2].volume : 0;
  final before = n > 2 ? weeks.sublist(n > 6 ? n - 6 : 0, n - 2).where((w) => w.volume > 0).toList() : <WeekVolume>[];
  if (last == 0 || before.isEmpty) {
    return ('Vas empezando', 'Con un par de semanas más verás si vas a más.');
  }
  final average = before.fold<num>(0, (sum, w) => sum + w.volume) / before.length;
  final percent = ((last / average - 1) * 100).round();
  final title = percent > 3 ? 'Vas a más' : (percent < -3 ? 'Has aflojado un poco' : 'Te mantienes');
  final compared = percent.abs() > 3 ? 'un ${percent.abs()} % ${percent > 0 ? 'más' : 'menos'} que' : 'más o menos';
  return (title, 'La semana pasada moviste ${formatThousands(last)} kg, $compared la media de las anteriores.');
}
