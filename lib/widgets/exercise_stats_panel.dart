import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../theme/app_palette.dart';
import '../utils/month_weeks.dart';
import 'kit/kit.dart';
import 'progress/value_line.dart';

// Qué enseña la gráfica. Son escalas distintas (kg y kg de volumen), así que se ve una a la vez, nunca las dos en un eje
enum StatsMetric { weight, volume, oneRepMax }

// Cómo ha ido un ejercicio entrenamiento a entrenamiento (GET /users/me/progress/exercises/:id):
// la línea de peso, volumen o máximo estimado, sus datos y la misma información en una tabla.
// Se vuelve a pedir sola cuando cambia refreshKey, dejando mientras tanto lo que había un poco apagado.
class ExerciseStatsPanel extends StatefulWidget {
  final String exerciseId;
  final String name;
  final Object refreshKey;
  // Cómo se piden las estadísticas. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ExerciseStats> Function(String exerciseId)? loader;
  // Las repeticiones de cada vez, para los ejercicios que van sin peso (la API solo cuenta kilos)
  final List<LinePoint> reps;
  // Lo que va entre los datos y la tabla
  final Widget Function(ExerciseStats? stats)? after;
  // La hora de ahora; los tests ponen la suya
  final DateTime Function() now;

  const ExerciseStatsPanel({
    super.key,
    required this.exerciseId,
    required this.name,
    required this.refreshKey,
    this.loader,
    this.reps = const [],
    this.after,
    this.now = DateTime.now,
  });

  @override
  State<ExerciseStatsPanel> createState() => _ExerciseStatsPanelState();
}

class _ExerciseStatsPanelState extends State<ExerciseStatsPanel> {
  StatsMetric _metric = StatsMetric.weight;
  ExerciseStats? _stats;
  // Con qué refreshKey se pidieron las estadísticas que se están enseñando
  Object? _fetchedFor;
  String? _error;
  bool _table = false;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ExerciseStatsPanel old) {
    super.didUpdateWidget(old);
    if (old.exerciseId != widget.exerciseId || !identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final key = widget.refreshKey;

    try {
      final loader = widget.loader ?? (id) => ProgressService.exerciseStats(context.read<AuthProvider>(), id);
      final stats = await loader(widget.exerciseId);
      if (!mounted || request != _request) return;

      setState(() {
        _stats = stats;
        _fetchedFor = key;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
    }
  }

  static String _kg(num value) => '${formatWeight(value)} kg';

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final p = context.palette;
    // Se está volviendo a pedir si lo que se enseña no es del ejercicio pedido o de la última versión
    final stale = stats != null && _error == null && (stats.id != widget.exerciseId || !identical(_fetchedFor, widget.refreshKey));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          Text(_error!, style: TextStyle(color: p.danger)),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _load, child: const Text('Reintentar'))),
        ],
        if (_error == null && stats == null) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
        if (stats != null)
          Opacity(
            opacity: stale ? 0.6 : 1,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _figures(context, stats)),
          ),
        if (widget.after != null) widget.after!(stats),
        if (stats != null && stats.points.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _table = !_table),
              child: Text(_table ? 'Ocultar la tabla' : 'Ver como tabla'),
            ),
          ),
          if (_table) _buildTable(context, stats),
        ],
      ],
    );
  }

  List<Widget> _figures(BuildContext context, ExerciseStats stats) {
    final muted = TextStyle(color: context.palette.inkMuted);
    if (stats.sessions == 0) return [Text('Todavía no has hecho este ejercicio.', style: muted)];

    final weighted = stats.maxWeight > 0;
    final best = stats.bestSet;

    return [
      if (weighted) ...[
        PillSelector<StatsMetric>(
          options: const [
            PillOption(StatsMetric.weight, 'Peso'),
            PillOption(StatsMetric.volume, 'Volumen'),
            PillOption(StatsMetric.oneRepMax, 'Máximo'),
          ],
          value: _metric,
          onChanged: (metric) => setState(() => _metric = metric),
          semanticLabel: 'Qué dato quieres ver',
        ),
        const SizedBox(height: 20),
      ],
      ..._chart(context, stats, weighted),
      const SizedBox(height: 14),
      if (weighted && best != null) _DataRow('Tu mejor serie', '${_kg(best.weight)} × ${best.reps}'),
      if (weighted && best != null && best.weight != stats.maxWeight) _DataRow('Lo más que has levantado', _kg(stats.maxWeight)),
      if (stats.estimatedOneRepMax > 0) _DataRow('Máximo estimado', _kg(stats.estimatedOneRepMax)),
      _DataRow('Lo has hecho', stats.sessions == 1 ? '1 vez' : '${stats.sessions} veces'),
    ];
  }

  List<Widget> _chart(BuildContext context, ExerciseStats stats, bool weighted) {
    final muted = TextStyle(fontSize: 14, color: context.palette.inkMuted);
    final points = !weighted
        ? widget.reps
        : [
            for (final point in stats.points)
              // Los días sin máximo estimado no se dibujan: un 0 parecería una bajada
              if (_metric != StatsMetric.oneRepMax || point.estimatedOneRepMax > 0)
                LinePoint(
                  point.date,
                  switch (_metric) {
                    StatsMetric.weight => point.maxWeight,
                    StatsMetric.volume => point.volume,
                    StatsMetric.oneRepMax => point.estimatedOneRepMax,
                  }.toDouble(),
                ),
          ];
    final unit = weighted ? 'kg' : 'reps';
    // Las repeticiones salen del historial cargado: si falta parte, el primer punto no es la primera vez
    final partial = !weighted && points.length < stats.sessions;
    final what = !weighted
        ? 'Repeticiones'
        : switch (_metric) {
            StatsMetric.weight => 'Peso máximo',
            StatsMetric.volume => 'Volumen (repeticiones × peso)',
            StatsMetric.oneRepMax => '1RM estimado',
          };

    return [
      if (points.isNotEmpty)
        ValueLine(
          points: points,
          unit: unit,
          title: (point) => dayName(point.date, widget.now()),
          detail: (all, i) {
            final first = partial ? dayName(all.first.date, widget.now()).toLowerCase() : 'la primera vez';
            if (i == 0) return partial ? 'La más antigua que se ve' : 'La primera vez';
            final diff = all[i].value - all.first.value;
            if (diff == 0) return 'Igual que $first';
            return '${formatWeight(diff.abs())} $unit ${diff > 0 ? 'más' : 'menos'} que $first';
          },
          semanticsLabel: '$what de ${widget.name} en cada entrenamiento',
        ),
      if (weighted && _metric == StatsMetric.oneRepMax)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            points.isEmpty
                ? 'Para estimar tu 1RM hace falta alguna serie de 12 repeticiones o menos.'
                : 'El máximo es lo que podrías levantar una sola vez, calculado con tus series de 12 repeticiones o menos.',
            style: muted,
          ),
        ),
      if (weighted && _metric == StatsMetric.volume)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('El volumen suma todos los kilos que moviste ese día con este ejercicio. En total llevas ${_kg(stats.totalVolume)}.', style: muted),
        ),
    ];
  }

  // La misma información en una tabla: no depende de ver ni tocar la gráfica
  Widget _buildTable(BuildContext context, ExerciseStats stats) {
    final muted = context.palette.inkMuted;
    Widget cell(String text, {bool header = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Text(text, style: header ? TextStyle(fontWeight: FontWeight.w700, color: muted) : null),
        );

    return Table(
      columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(1.2), 2: FlexColumnWidth(1.2), 3: FlexColumnWidth(0.8), 4: FlexColumnWidth(1.1)},
      children: [
        TableRow(children: [for (final header in ['Fecha', 'Peso máx.', 'Volumen', 'Series', '1RM']) cell(header, header: true)]),
        for (final point in stats.points)
          TableRow(
            children: [
              cell(formatDate(point.date)),
              cell(_kg(point.maxWeight)),
              cell(_kg(point.volume)),
              cell('${point.sets}'),
              cell(point.estimatedOneRepMax > 0 ? _kg(point.estimatedOneRepMax) : '—'),
            ],
          ),
      ],
    );
  }
}

// Una fila de dato: el nombre apagado a la izquierda y la cifra a la derecha
class _DataRow extends StatelessWidget {
  final String label;
  final String value;

  const _DataRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
          child: Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(color: p.inkMuted))),
              const SizedBox(width: 12),
              Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
            ],
          ),
        ),
      ),
    );
  }
}
