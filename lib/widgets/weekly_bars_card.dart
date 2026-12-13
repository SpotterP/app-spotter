import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../theme/app_colors.dart';
import '../utils/weekly_bars.dart';

// En el Perfil: las horas de esta semana y una gráfica de barras con una barra por semana, como la de Hevy.
// Se cambia entre duración, volumen y repeticiones, y entre los últimos 3 meses, el último año o todo.
// Al tocar una barra se ve la fecha de esa semana y su valor exacto (GET /users/me/progress/summary).
// Se vuelve a pedir sola cuando cambia reload (el Perfil lo cambia al volver a él).
class WeeklyBarsCard extends StatefulWidget {
  final int reload;
  // Cómo se pide el resumen. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ProgressSummary> Function()? loader;

  const WeeklyBarsCard({super.key, this.reload = 0, this.loader});

  @override
  State<WeeklyBarsCard> createState() => _WeeklyBarsCardState();
}

class _WeeklyBarsCardState extends State<WeeklyBarsCard> {
  List<WeekVolume>? _weeks;
  String? _error;
  WeekMetric _metric = WeekMetric.duration;
  WeekPeriod _period = WeekPeriod.threeMonths;
  // La barra tocada; sin tocar ninguna se enseña la de esta semana
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WeeklyBarsCard old) {
    super.didUpdateWidget(old);
    if (old.reload != widget.reload) _load();
  }

  Future<void> _load() async {
    // Con un loader de prueba no hace falta sesion
    final loader = widget.loader ?? () => ProgressService.summary(context.read<AuthProvider>());

    try {
      final summary = await loader();
      if (!mounted) return;
      setState(() {
        _weeks = summary.weeks;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      // Si ya había datos se dejan; el error solo sustituye a la tarjeta cuando no hay nada que enseñar
      setState(() => _error = e.message);
    }
  }

  String _format(double value) => switch (_metric) {
        WeekMetric.duration => formatMinutes(value),
        WeekMetric.volume => '${formatWeight(value)} kg',
        WeekMetric.repetitions => value.round().toString(),
      };

  String _thisWeekLabel() => _metric == WeekMetric.repetitions ? 'repeticiones esta semana' : 'esta semana';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weeks = _weeks;

    Widget content;
    if (weeks == null && _error != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    } else if (weeks == null) {
      content = const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    } else if (weeks.isEmpty) {
      content = Text('Todavía no has entrenado. Haz tu primer entreno y aquí verás tus semanas.', style: TextStyle(color: scheme.onSurfaceVariant));
    } else {
      content = _chart(weeks);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tus semanas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              content,
            ],
          ),
        ),
      ),
    );
  }

  Widget _chart(List<WeekVolume> allWeeks) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final barColor = dark ? AppColors.spot : AppColors.lightSpotText;

    final shown = weeksOf(allWeeks, _period);
    final values = [for (final week in shown) weekValue(week, _metric)];
    final current = (_selected != null && _selected! < shown.length) ? _selected! : shown.length - 1;
    final max = values.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: _format(values.last), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          TextSpan(text: ' ${_thisWeekLabel()}', style: TextStyle(color: scheme.onSurfaceVariant)),
        ])),
        const SizedBox(height: 12),
        SegmentedButton<WeekMetric>(
          segments: const [
            ButtonSegment(value: WeekMetric.duration, label: Text('Duración')),
            ButtonSegment(value: WeekMetric.volume, label: Text('Volumen')),
            ButtonSegment(value: WeekMetric.repetitions, label: Text('Reps')),
          ],
          selected: {_metric},
          onSelectionChanged: (selection) => setState(() {
            _metric = selection.first;
            _selected = null;
          }),
        ),
        const SizedBox(height: 12),
        Text.rich(TextSpan(children: [
          TextSpan(text: 'Semana del ${formatDate(shown[current].weekStart)}: '),
          TextSpan(text: _format(values[current]), style: const TextStyle(fontWeight: FontWeight.bold)),
        ])),
        const SizedBox(height: 8),
        SizedBox(
          height: 180,
          child: Semantics(
            label: 'Una barra por cada semana',
            child: BarChart(
              BarChartData(
                maxY: max == 0 ? 1 : max * 1.1,
                // Una semana sin entrenar tiene su hueco, pero sin barra (toY 0)
                barGroups: [
                  for (var i = 0; i < shown.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: values[i],
                          color: i == current ? barColor : barColor.withValues(alpha: 0.55),
                          width: shown.length > 30 ? 3 : 8,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                        ),
                      ],
                    ),
                ],
                alignment: BarChartAlignment.spaceAround,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: true, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
                titlesData: const FlTitlesData(show: false),
                barTouchData: BarTouchData(
                  // Sin burbuja: la fecha y el valor se escriben encima de la gráfica
                  touchTooltipData: BarTouchTooltipData(getTooltipItem: (group, groupIndex, rod, rodIndex) => null),
                  touchCallback: (event, response) {
                    final index = response?.spot?.touchedBarGroupIndex;
                    if (event is FlTapUpEvent && index != null) setState(() => _selected = index);
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<WeekPeriod>(
          segments: const [
            ButtonSegment(value: WeekPeriod.threeMonths, label: Text('3 meses')),
            ButtonSegment(value: WeekPeriod.year, label: Text('Año')),
            ButtonSegment(value: WeekPeriod.all, label: Text('Todo')),
          ],
          selected: {_period},
          onSelectionChanged: (selection) => setState(() {
            _period = selection.first;
            _selected = null;
          }),
        ),
      ],
    );
  }
}
