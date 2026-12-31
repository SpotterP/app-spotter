import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/group.dart';
import '../../models/period_muscles.dart';
import '../../theme/app_palette.dart';
import '../access_field.dart';
import '../kit/kit.dart';
import '../state_view.dart';

// Apartado "Volumen": los kilos del grupo por músculo y por persona, en la semana o el mes
class GroupVolume extends StatelessWidget {
  const GroupVolume({
    super.key,
    required this.stats,
    required this.failed,
    required this.days,
    required this.error,
    required this.onDays,
    required this.onRefresh,
  });

  // null mientras carga
  final GroupStats? stats;
  final bool failed;
  final int days;
  final String? error;
  final ValueChanged<int> onDays;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = stats;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (error != null) ...[FormMessage(error!), const SizedBox(height: 12)],
          PillSelector<int>(
            semanticLabel: 'Periodo',
            options: const [PillOption(7, 'Semana'), PillOption(30, 'Mes')],
            value: days,
            onChanged: onDays,
          ),
          if (failed)
            Padding(padding: const EdgeInsets.only(top: 16), child: StateView.error(onRetry: onRefresh))
          else if (data == null)
            const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
          else if (data.muscles.every((m) => m.volume <= 0) && data.members.every((m) => m.volume <= 0))
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text('Todavía no hay volumen en este periodo', textAlign: TextAlign.center, style: TextStyle(color: p.inkMuted)),
            )
          else ...[
            const SectionTitle('Por músculo'),
            ..._bars(context, data.muscles, (label) => categoryNames[label] ?? label),
            const SectionTitle('Por persona'),
            ..._bars(context, data.members, (label) => label),
          ],
          const SizedBox(height: 16),
          Text('Volumen en kg (repeticiones × peso)', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: p.inkMuted)),
        ],
      ),
    );
  }

  // La barra más larga en oro y las demás en acero
  List<Widget> _bars(BuildContext context, List<GroupBar> items, String Function(String) name) {
    final top = items.fold<double>(0, (m, item) => math.max(m, item.volume));
    final first = items.indexWhere((item) => item.volume == top && top > 0);
    final kilos = NumberFormat.decimalPattern('es');

    return [
      for (var i = 0; i < items.length; i++)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: Text(name(items[i].label))),
                    const SizedBox(width: 12),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: kilos.format(items[i].volume.round()), style: displayStyle(context, size: 18)),
                      const TextSpan(text: ' kg'),
                    ])),
                  ],
                ),
                const SizedBox(height: 6),
                MetalSurface(
                  metal: Metal.well,
                  radius: 99,
                  child: SizedBox(
                    height: 14,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: top == 0 ? 0 : (items[i].volume / top).clamp(0.0, 1.0),
                      child: DecoratedBox(
                        key: ValueKey(i == first ? 'bar-top' : 'bar'),
                        // Sin el resplandor del oro, que debajo parece otra barra
                        decoration: metalDecoration(context, i == first ? Metal.gold : Metal.steel, radius: 99).copyWith(boxShadow: const []),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}
