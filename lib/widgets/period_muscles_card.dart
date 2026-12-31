import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../theme/app_palette.dart';
import '../utils/exercise_groups.dart';
import '../utils/month_weeks.dart';
import 'body_figure.dart';
import 'kit/kit.dart';
import 'progress/body_answer.dart';

// Cuerpo > Trabajado: qué falta por trabajar esta semana (o este mes), la figura del cuerpo coloreada según las
// series de cada grupo, la leyenda y, al tocar un músculo o un grupo, su detalle (GET /users/me/progress/muscles).
// Guarda lo ya cargado de cada periodo: si se cae la conexión, sigue con los datos que había.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
class PeriodMusclesCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se piden los músculos. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  // La fecha de hoy. Por defecto la del dispositivo; los tests ponen la suya
  final DateTime Function() now;
  // La rutina que toca hoy y aún no se ha hecho; null si no hay
  final Workout? today;

  const PeriodMusclesCard({super.key, required this.refreshKey, this.loader, this.now = DateTime.now, this.today});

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

  static String _name(String category) => groupNames[category] ?? categoryNames[category] ?? category;

  // El detalle de un grupo: series, volumen, última vez y ejercicios
  void _showDetail(String category, {String? muscleName}) {
    final group = _data?.group(category);
    final periodName = _period == MusclePeriod.week ? 'esta semana' : 'este mes';

    showKitSheet<void>(
      context,
      title: _name(category),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (muscleName != null) Text(muscleName, style: TextStyle(color: context.palette.inkMuted)),
          const SizedBox(height: 12),
          if (group == null)
            Text('No has trabajado ${_name(category).toLowerCase()} $periodName.')
          else ...[
            Row(
              children: [
                _stat(context, _sets(group.sets), 'series'),
                _stat(context, '${formatWeight(group.volume)} kg', 'volumen'),
                _stat(context, group.lastDate == null ? '-' : formatDate(group.lastDate!), 'última vez'),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Ejercicios', style: TextStyle(fontWeight: FontWeight.w700)),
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
    );
  }

  Widget _stat(BuildContext context, String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text(label, style: TextStyle(fontSize: 13, color: context.palette.inkMuted)),
        ],
      ),
    );
  }

  // "Faltan piernas y core", "Todo trabajado" o "Nada todavía"
  static String _headline(List<String> missing) {
    if (missing.isEmpty) return 'Todo trabajado';
    if (missing.length == bodyGroups.length) return 'Nada todavía';
    final plural = missing.length > 1 || _name(missing.first).endsWith('s');
    return 'Falta${plural ? 'n' : ''} ${joinGroups(missing.map(_name))}';
  }

  // " La de hoy, Pierna, trabaja piernas.": solo si la de hoy cubre algo de lo que falta
  String _todayCovers(List<String> missing) {
    final routine = widget.today;
    if (routine == null || _period != MusclePeriod.week) return '';
    final covered = [for (final c in missing) if (routine.exercises.any((e) => e.exercise.category == c)) c];
    return covered.isEmpty ? '' : ' La de hoy, ${routine.name}, trabaja ${joinGroups(covered.map(_name))}.';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final p = context.palette;
    final colors = BodyFigureColors.of(context);
    final week = _period == MusclePeriod.week;
    final month = monthNames[widget.now().month - 1];

    // El tono de cada grupo, y de ahí el de cada músculo. Sin datos, todo en gris
    final levelByCategory = {for (final g in data?.groups ?? <MuscleGroup>[]) g.category: intensityLevel(g.sets, _period)};
    final selectedCategory = bodyMuscles[_selectedId]?.category;
    // Los seis grupos y, si se ha hecho, el cardio (que no tiene músculo en la figura)
    final categories = [...bodyGroups, if (data?.group('CARDIO') != null) 'CARDIO'];
    final most = [for (final c in categories) data?.setsOf(c) ?? 0].reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data != null)
          BodyHeadline(
            title: _headline([for (final c in bodyGroups) if (data.setsOf(c) == 0) c]),
            text: data.isEmpty
                ? 'No has entrenado ${week ? 'esta semana' : 'este mes'}.'
                : 'En lo que llevas de ${week ? 'semana' : month}.'
                    '${_todayCovers([for (final c in bodyGroups) if (data.setsOf(c) == 0) c])}',
          ),
        if (_loading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        BodyAnswerFigure(BodyFigure(
          levels: muscleLevels(levelByCategory),
          selectedId: _selectedId,
          onMuscleTap: (id) {
            setState(() => _selectedId = id);
            _showDetail(bodyMuscles[id]!.category, muscleName: bodyMuscles[id]!.name);
          },
        )),
        // Sin conexión y sin nada guardado de este periodo: se dice, con la opción de reintentar
        if (_error != null && data == null) ...[
          Text(_error!, style: TextStyle(color: p.danger)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ] else if (_error != null)
          Text('Sin conexión: se ven los últimos datos cargados.', style: TextStyle(color: p.inkMuted)),
        BodyLegend([
          (colors.levelColor(0), 'Nada'),
          (colors.levelColor(1), 'Poco'),
          (colors.levelColor(2), ''),
          (colors.levelColor(3), ''),
          (colors.levelColor(4), 'Mucho'),
        ]),
        const SizedBox(height: 12),
        if (data != null && !data.isEmpty)
          for (final category in categories)
            BodyRow(
              label: _name(category),
              fill: most == 0 ? 0 : data.setsOf(category) / most,
              color: colors.levelColor(category == 'CARDIO' || category == selectedCategory ? 4 : 3),
              value: data.setsOf(category) == 0 ? 'Nada' : _sets(data.setsOf(category)),
              onTap: () => _showDetail(category),
            ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _setPeriod(week ? MusclePeriod.month : MusclePeriod.week),
            child: Text(week ? 'Ver todo $month' : 'Ver solo esta semana'),
          ),
        ),
      ],
    );
  }
}
