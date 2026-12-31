import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'body_figure.dart';
import 'chrome_card.dart';

// Músculos trabajados: selector Semana / Mes, la figura del cuerpo (frente y espalda, una al lado de la otra) coloreada según las series
// de cada grupo, la leyenda y, al tocar un músculo, el detalle de su grupo (GET /users/me/progress/muscles).
// Guarda lo ya cargado de cada periodo: si se cae la conexión, la figura sigue con los datos que había.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
// Con embedded, sale sin tarjeta ni título: la pone dentro otra tarjeta (la de Músculos del Progreso).
class PeriodMusclesCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se piden los músculos. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  // La fecha de hoy. Por defecto la del dispositivo; los tests ponen la suya
  final DateTime Function() now;
  // true: solo el contenido, sin la tarjeta ni el título
  final bool embedded;

  const PeriodMusclesCard({super.key, required this.refreshKey, this.loader, this.now = DateTime.now, this.embedded = false});

  @override
  State<PeriodMusclesCard> createState() => _PeriodMusclesCardState();
}

class _PeriodMusclesCardState extends State<PeriodMusclesCard> {
  MusclePeriod _period = MusclePeriod.week;
  // Lo último cargado de cada periodo
  final _cache = <MusclePeriod, PeriodMuscles>{};
  bool _loading = false;
  String? _error;
  String? _selectedId;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PeriodMusclesCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  // Lo cargado del periodo en curso, solo si es de este periodo: si la app lleva abierta desde la semana
  // pasada, lo guardado es de otra semana y no vale
  PeriodMuscles? get _data {
    final cached = _cache[_period];
    final range = periodRange(_period, widget.now());

    return cached != null && cached.from == range.from ? cached : null;
  }

  Future<void> _load() async {
    final request = ++_request;
    final period = _period;
    final range = periodRange(period, widget.now());

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final loader = widget.loader ?? (range) => ProgressService.muscles(context.read<AuthProvider>(), range);
      final muscles = await loader(range);
      if (!mounted) return;

      // Se guarda siempre, aunque ya se haya cambiado de periodo: así al volver está listo
      _cache[period] = muscles;
      if (request != _request) return;
      setState(() => _loading = false);
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  void _setPeriod(MusclePeriod period) {
    setState(() {
      _period = period;
      _selectedId = null;
    });
    _load();
  }

  static String _sets(int n) => n == 1 ? '1 serie' : '$n series';

  // El detalle de un grupo: series, volumen, última vez y ejercicios
  void _showDetail(String category, {String? muscleName}) {
    final group = _data?.group(category);
    final periodName = _period == MusclePeriod.week ? 'esta semana' : 'este mes';

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(categoryNames[category] ?? category, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              if (muscleName != null) Text(muscleName, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (group == null)
                Text('No has trabajado ${categoryNames[category]?.toLowerCase() ?? category} $periodName.')
              else ...[
                Row(
                  children: [
                    _stat(_sets(group.sets), 'series'),
                    _stat('${formatWeight(group.volume)} kg', 'volumen'),
                    _stat(group.lastDate == null ? '-' : formatDate(group.lastDate!), 'última vez'),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Ejercicios', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                for (final exercise in group.exercises)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(exercise.displayName())),
                        Text(_sets(exercise.sets)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  // La leyenda: qué color es cuántas series (según el periodo)
  Widget _scale(BodyFigureColors colors) {
    final steps = intensitySteps[_period]!;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget swatch(Color color, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontSize: 12, color: muted)),
          ],
        );

    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        swatch(colors.levelColor(0), '0'),
        for (var i = 0; i < steps.length; i++)
          swatch(colors.levelColor(i + 1), i < steps.length - 1 ? '${steps[i]}-${steps[i + 1] - 1}' : '${steps[i]}+'),
        Text(_period == MusclePeriod.week ? 'series en la semana' : 'series en el mes', style: TextStyle(fontSize: 12, color: muted)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final scheme = Theme.of(context).colorScheme;
    final colors = BodyFigureColors.of(context);
    final periodName = _period == MusclePeriod.week ? 'esta semana' : 'este mes';

    // El tono de cada grupo, y de ahí el de cada músculo. Sin datos, todo en gris
    final levelByCategory = {for (final g in data?.groups ?? <MuscleGroup>[]) g.category: intensityLevel(g.sets, _period)};
    final selectedCategory = bodyMuscles[_selectedId]?.category;

    // Los grupos entrenados, del que más series tiene al que menos. Cada grupo sale una sola vez
    final groups = [...?data?.groups]..sort((a, b) => b.sets.compareTo(a.sets));

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.embedded) ...[
          const Text('Músculos trabajados', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
        ],
        SegmentedButton<MusclePeriod>(
          segments: const [
            ButtonSegment(value: MusclePeriod.week, label: Text('Semana')),
            ButtonSegment(value: MusclePeriod.month, label: Text('Mes')),
          ],
          selected: {_period},
          showSelectedIcon: false,
          onSelectionChanged: (s) => _setPeriod(s.first),
        ),
        if (_loading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        const SizedBox(height: 16),
        Center(
          child: BodyFigure(
            levels: muscleLevels(levelByCategory),
            selectedId: _selectedId,
            onMuscleTap: (id) {
              setState(() => _selectedId = id);
              _showDetail(bodyMuscles[id]!.category, muscleName: bodyMuscles[id]!.name);
            },
          ),
        ),
        const SizedBox(height: 12),
        // Sin conexión y sin nada guardado de este periodo: se dice, con la opción de reintentar
        if (_error != null && data == null) ...[
          Text(_error!, style: TextStyle(color: scheme.error)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ] else if (_error != null)
          Text('Sin conexión: se ven los últimos datos cargados.', style: TextStyle(color: scheme.onSurfaceVariant)),
        if (data != null && data.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
            child: Text('No has entrenado $periodName.', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 12),
        _scale(colors),
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final group in groups)
            InkWell(
              onTap: () => _showDetail(group.category),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    // El cardio no tiene músculo en la figura: va con un icono en vez de un color
                    if (group.category == 'CARDIO')
                      const Icon(Icons.directions_run, size: 14)
                    else
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: colors.levelColor(levelByCategory[group.category] ?? 0),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: Text(
                        categoryNames[group.category] ?? group.category,
                        style: TextStyle(fontWeight: group.category == selectedCategory ? FontWeight.bold : FontWeight.normal),
                      ),
                    ),
                    // Para comparar entre músculos: la barra es proporcional al que más series lleva
                    Expanded(
                      flex: 3,
                      child: ExcludeSemantics(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: groups.first.sets == 0 ? 0 : group.sets / groups.first.sets,
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(color: colors.levelColor(levelByCategory[group.category] ?? 0), borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(_sets(group.sets)),
                  ],
                ),
              ),
            ),
        ],
      ],
    );

    if (widget.embedded) return content;
    return ChromeCard(child: Padding(padding: const EdgeInsets.all(16), child: content));
  }
}
