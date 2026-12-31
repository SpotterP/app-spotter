import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'chrome_card.dart';
import 'line_chart.dart';

// Qué enseña la gráfica. Son escalas distintas (kg y kg de volumen), así que se ve una a la vez, nunca las dos en un eje
enum StatsMetric { weight, volume, oneRepMax }

// Estadísticas por ejercicio: se elige un ejercicio y se ven su récord, su mejor serie, su volumen y una gráfica de
// cómo ha ido evolucionando entrenamiento a entrenamiento (GET /users/me/progress/exercises/:id).
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia cada vez que recarga, por
// ejemplo al llegar un entrenamiento nuevo por Socket.IO), dejando mientras tanto lo que había un poco apagado.
class ExerciseStatsPanel extends StatefulWidget {
  // Los ejercicios que el usuario ha hecho (para elegir uno)
  final List<ProgressExercise> exercises;
  final Object refreshKey;
  // Cómo se piden las estadísticas. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ExerciseStats> Function(String exerciseId)? loader;

  // true en la pantalla de un solo ejercicio: sin título ni selector
  final bool single;

  const ExerciseStatsPanel({super.key, required this.exercises, required this.refreshKey, this.loader, this.single = false});

  @override
  State<ExerciseStatsPanel> createState() => _ExerciseStatsPanelState();
}

class _ExerciseStatsPanelState extends State<ExerciseStatsPanel> {
  late String _selectedId = widget.exercises.first.id;
  StatsMetric _metric = StatsMetric.weight;
  ExerciseStats? _stats;
  // Con qué refreshKey se pidieron las estadísticas que se están enseñando
  Object? _fetchedFor;
  String? _error;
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

    if (widget.exercises.isNotEmpty && !widget.exercises.any((e) => e.id == _selectedId)) {
      _selectedId = widget.exercises.first.id;
      _load();
    } else if (!identical(old.refreshKey, widget.refreshKey)) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    final key = widget.refreshKey;
    final id = _selectedId;

    try {
      final loader = widget.loader ?? (id) => ProgressService.exerciseStats(context.read<AuthProvider>(), id);
      final stats = await loader(id);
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

  void _select(String id) {
    setState(() => _selectedId = id);
    _load();
  }

  static String _kg(num value) => '${formatWeight(value)} kg';
  static String _sets(int n) => n == 1 ? '1 serie' : '$n series';

  // El valor de un día según lo que se haya elegido ver
  num _value(StatsPoint point) => switch (_metric) {
        StatsMetric.weight => point.maxWeight,
        StatsMetric.volume => point.volume,
        StatsMetric.oneRepMax => point.estimatedOneRepMax,
      };

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final scheme = Theme.of(context).colorScheme;
    // Se está volviendo a pedir si lo que se enseña no es del ejercicio elegido o de la última versión del progreso
    final loading = stats != null && _error == null && (stats.id != _selectedId || !identical(_fetchedFor, widget.refreshKey));
    final name = stats?.displayName() ?? widget.exercises.firstWhere((e) => e.id == _selectedId, orElse: () => widget.exercises.first).displayName();

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!widget.single) ...[
              const Text('Estadísticas por ejercicio', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              // Los filtros, encima de lo que filtran
              DropdownButtonFormField<String>(
                initialValue: _selectedId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ejercicio', border: OutlineInputBorder(), isDense: true),
                items: [
                  for (final exercise in widget.exercises)
                    DropdownMenuItem(value: exercise.id, child: Text(exercise.displayName(), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) {
                  if (id != null) _select(id);
                },
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<StatsMetric>(
              segments: const [
                ButtonSegment(value: StatsMetric.weight, label: Text('Peso máximo')),
                ButtonSegment(value: StatsMetric.volume, label: Text('Volumen')),
                ButtonSegment(value: StatsMetric.oneRepMax, label: Text('1RM')),
              ],
              selected: {_metric},
              onSelectionChanged: (selection) => setState(() => _metric = selection.first),
            ),
            const SizedBox(height: 16),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (_error == null && stats == null) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            if (stats != null)
              // Mientras se vuelve a pedir, se conserva lo que había, apagado
              Opacity(
                opacity: loading ? 0.6 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Figure(value: _kg(stats.maxWeight), label: 'Peso máximo'),
                        _Figure(
                          value: stats.bestSet == null ? '—' : '${stats.bestSet!.reps} × ${_kg(stats.bestSet!.weight)}',
                          label: 'Mejor serie',
                        ),
                        if (stats.estimatedOneRepMax > 0) _Figure(value: _kg(stats.estimatedOneRepMax), label: '1RM estimado'),
                        _Figure(value: _kg(stats.totalVolume), label: 'Volumen total'),
                        _Figure(value: '${stats.sessions}', label: 'Entrenamientos'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (stats.sessions == 0)
                      Text('Todavía no has hecho este ejercicio.', style: TextStyle(color: scheme.onSurfaceVariant))
                    else ...[
                      if (_metric == StatsMetric.oneRepMax && stats.estimatedOneRepMax == 0)
                        Text('Para estimar tu 1RM hace falta alguna serie de 12 repeticiones o menos.',
                            style: TextStyle(color: scheme.onSurfaceVariant))
                      else
                        LineChart(
                          points: [
                            for (final point in stats.points)
                              // Los días sin 1RM estimado no se dibujan: un 0 parecería una bajada
                              if (_metric != StatsMetric.oneRepMax || point.estimatedOneRepMax > 0)
                                ChartPoint(date: point.date, value: _value(point).toDouble(), detail: _sets(point.sets)),
                          ],
                          formatValue: _kg,
                          formatDate: formatDate,
                          semanticsLabel: switch (_metric) {
                            StatsMetric.weight => 'Peso máximo de $name en cada entrenamiento',
                            StatsMetric.volume => 'Volumen (repeticiones × peso) de $name en cada entrenamiento',
                            StatsMetric.oneRepMax => '1RM estimado de $name en cada entrenamiento',
                          },
                        ),
                      // La misma información en una tabla: no depende de ver ni tocar la gráfica
                      ExpansionTile(
                        title: const Text('Ver como tabla'),
                        tilePadding: EdgeInsets.zero,
                        children: [
                          Table(
                            columnWidths: const {0: FlexColumnWidth(1.4), 1: FlexColumnWidth(1.2), 2: FlexColumnWidth(1.2), 3: FlexColumnWidth(0.8), 4: FlexColumnWidth(1.1)},
                            children: [
                              TableRow(
                                children: [
                                  for (final header in ['Fecha', 'Peso máx.', 'Volumen', 'Series', '1RM'])
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Text(header, style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurfaceVariant)),
                                    ),
                                ],
                              ),
                              for (final point in stats.points)
                                TableRow(
                                  children: [
                                    for (final cell in [
                                      formatDate(point.date),
                                      _kg(point.maxWeight),
                                      _kg(point.volume),
                                      '${point.sets}',
                                      point.estimatedOneRepMax > 0 ? _kg(point.estimatedOneRepMax) : '—',
                                    ])
                                      Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(cell)),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Una cifra con su etiqueta, por ejemplo "77.5 kg · Peso máximo"
class _Figure extends StatelessWidget {
  final String value;
  final String label;

  const _Figure({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(8)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: scheme.primary)),
          Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
