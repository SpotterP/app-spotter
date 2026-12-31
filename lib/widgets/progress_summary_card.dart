import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'chrome_card.dart';
import 'line_chart.dart';
import 'streak_pet.dart';

// Arriba del Progreso: la mascota que crece con la racha semanal, el récord de cada ejercicio y una gráfica con lo
// que se ha levantado cada semana (GET /users/me/progress/summary).
// Sin entrenamientos anima a hacer el primero. Si falla la carga, dice el error y deja reintentar.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
class ProgressSummaryCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se pide el resumen. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ProgressSummary> Function()? loader;

  // Id del usuario, para guardar la etapa de su mascota que ya ha visto
  final String? userId;

  const ProgressSummaryCard({super.key, required this.refreshKey, this.loader, this.userId});

  @override
  State<ProgressSummaryCard> createState() => _ProgressSummaryCardState();
}

class _ProgressSummaryCardState extends State<ProgressSummaryCard> {
  ProgressSummary? _summary;
  String? _error;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProgressSummaryCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    // Con un loader de prueba no hace falta sesion
    final loader = widget.loader ?? () => ProgressService.summary(context.read<AuthProvider>());

    try {
      final summary = await loader();
      if (!mounted || request != _request) return;
      setState(() {
        _summary = summary;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      // Si ya había datos se dejan; el error solo sustituye a la tarjeta cuando no hay nada que enseñar
      setState(() => _error = e.message);
    }
  }

  String _kg(num value) => '${formatWeight(value)} kg';


  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = _summary;

    Widget content;
    if (summary == null && _error != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    } else if (summary == null) {
      // Mientras carga se pintan récords de mentira y Skeletonizer los deja como esqueleto,
      // igual que hace el resto de la app con sus cargas
      content = const Skeletonizer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Récords', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Nombre del ejercicio'),
            SizedBox(height: 8),
            Text('Nombre del ejercicio'),
          ],
        ),
      );
    } else if (summary.isEmpty) {
      // Sin racha se ve el huevo, y debajo el mensaje de ánimo
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreakPet(summary: summary, userId: widget.userId),
          const SizedBox(height: 16),
          Text('Todavía no has entrenado. Haz tu primer entreno y aquí verás tu racha y tus récords.', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreakPet(summary: summary, userId: widget.userId),
          const SizedBox(height: 16),
          _RecordsSection(summary: summary),
          const SizedBox(height: 16),
          const Text('Volumen por semana', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          LineChart(
            points: [for (final week in summary.weeks) ChartPoint(date: week.weekStart, value: week.volume.toDouble())],
            formatValue: _kg,
            formatDate: formatDate,
            semanticsLabel: 'Lo que has levantado cada semana (repeticiones × peso)',
          ),
        ],
      );
    }

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: double.infinity, child: content),
      ),
    );
  }
}

// Cómo se ordenan los récords en la sección
enum _SortMode { weight, recent, alpha }

// Desde cuándo se ven los récords
enum _Period { all, month, quarter, year }

const _sortLabels = {_SortMode.weight: 'Mayor peso', _SortMode.recent: 'Más recientes', _SortMode.alpha: 'A-Z'};
const _periodLabels = {_Period.all: 'Todo', _Period.month: 'Último mes', _Period.quarter: 'Últimos 3 meses', _Period.year: 'Este año'};

// Quantas días cubre cada periodo, contando hacia atrás desde hoy
const _periodDays = {_Period.month: 30, _Period.quarter: 91};

// Tildes y eñes a su letra sin marca, para que buscar "bulgara" encuentre "búlgara"
const _accents = {
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
  'à': 'a', 'è': 'e', 'ì': 'i', 'ò': 'o', 'ù': 'u', 'ç': 'c',
};

// Minúsculas y sin acentos: así la búsqueda ignora mayúsculas y tildes
String _fold(String text) => text
    .toLowerCase()
    .trim()
    .split('')
    .map((c) => _accents[c] ?? c)
    .join();

// La sección Récords: cabecera con recuento, búsqueda, chips de orden y periodo, y las tarjetas
// de cada récord. Se plegada a las 5 entradas salvo que se pida ver todas o se esté filtrando.
class _RecordsSection extends StatefulWidget {
  final ProgressSummary summary;

  const _RecordsSection({required this.summary});

  @override
  State<_RecordsSection> createState() => _RecordsSectionState();
}

class _RecordsSectionState extends State<_RecordsSection> {
  static const _previewCount = 5;

  final _controller = TextEditingController();
  String _query = '';
  _SortMode _sort = _SortMode.weight;
  _Period _period = _Period.all;
  bool _expanded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Hay filtro puesto cuando se ha escrito algo o se ha elegido un periodo que no sea "Todo"
  bool get _filtering => _query.trim().isNotEmpty || _period != _Period.all;

  // Los récords que pasan la búsqueda y el periodo, ya ordenados
  List<ProgressRecord> get _visible {
    final now = DateTime.now();
    var records = widget.summary.records.where((r) {
      switch (_period) {
        case _Period.all:
          return true;
        case _Period.year:
          return r.date.year == now.year;
        default:
          return r.date.isAfter(now.subtract(Duration(days: _periodDays[_period]!)));
      }
    }).toList();

    final q = _fold(_query);
    if (q.isNotEmpty) {
      records = records.where((r) => _fold(r.displayName()).contains(q)).toList();
    }

    switch (_sort) {
      case _SortMode.weight:
        records.sort((a, b) {
          final byWeight = b.weight.compareTo(a.weight);
          return byWeight != 0 ? byWeight : b.date.compareTo(a.date);
        });
      case _SortMode.recent:
        records.sort((a, b) => b.date.compareTo(a.date));
      case _SortMode.alpha:
        records.sort((a, b) => _fold(a.displayName()).compareTo(_fold(b.displayName())));
    }
    return records;
  }

  void _clearFilters() {
    _controller.clear();
    setState(() {
      _query = '';
      _period = _Period.all;
      _expanded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = _visible;
    final total = widget.summary.records.length;
    // Con la búsqueda o un periodo puesto se ven todas las coincidencias sin desplegar
    final showAll = _expanded || _filtering;
    final shown = showAll ? filtered : filtered.take(_previewCount).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Récords',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${filtered.length}/$total',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          onChanged: (value) => setState(() => _query = value),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Buscar ejercicio',
            prefixIcon: Icon(Icons.search, size: 20, color: scheme.onSurfaceVariant),
            prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close, size: 18, color: scheme.onSurfaceVariant),
                    tooltip: 'Borrar búsqueda',
                    onPressed: () {
                      _controller.clear();
                      setState(() => _query = '');
                    },
                  ),
            suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            filled: true,
            fillColor: scheme.surfaceContainerHigh,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outlineVariant)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outlineVariant)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.primary)),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final mode in _SortMode.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(_sortLabels[mode]!),
                    selected: _sort == mode,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => setState(() => _sort = mode),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: VerticalDivider(width: 16, color: scheme.outlineVariant),
              ),
              for (final period in _Period.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(_periodLabels[period]!),
                    selected: _period == period,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => setState(() => _period = period),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Text(
                  total == 0 ? 'Todavía no hay récords.' : 'No hay récords con este filtro',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                if (total > 0 && _filtering) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _clearFilters, child: const Text('Limpiar filtros')),
                ],
              ],
            ),
          )
        else ...[
          for (final (index, record) in shown.indexed)
            _RecordTile(
              record: record,
              rank: index + 1,
              // Los tres primeros solo se destacan cuando se ordenan por peso
              highlighted: _sort == _SortMode.weight && index < 3,
            ),
          if (filtered.length > _previewCount && !_filtering)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Mostrar menos' : 'Ver todos (${filtered.length})'),
            ),
        ],
      ],
    );
  }
}

// Una tarjeta de récord: rango a la izquierda, nombre y fecha en el centro y el peso a la derecha
// en una píldora, para que los pesos queden alineados aunque el nombre sea largo
class _RecordTile extends StatelessWidget {
  final ProgressRecord record;
  final int rank;
  final bool highlighted;

  const _RecordTile({required this.record, required this.rank, required this.highlighted});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted ? scheme.primaryContainer : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '$rank',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: highlighted ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  record.displayName(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 13, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        formatDate(record.date),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: highlighted ? scheme.primaryContainer : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${formatWeight(record.weight)} kg',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: highlighted ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
