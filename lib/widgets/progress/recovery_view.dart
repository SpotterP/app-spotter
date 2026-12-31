import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/body_muscles.dart';
import '../../models/period_muscles.dart';
import '../../models/progress.dart';
import '../../models/recovery.dart';
import '../../providers/auth_provider.dart';
import '../../services/http_client.dart';
import '../../services/progress_service.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../body_figure.dart';
import '../kit/kit.dart';
import 'body_answer.dart';

// Cuerpo > Descanso: qué grupos siguen cargados según el tiempo desde que se entrenaron.
// Pide los músculos de los últimos 7 días y, si se cae la conexión, sigue con lo que había
class RecoveryView extends StatefulWidget {
  final Object refreshKey;
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  final DateTime Function() now;

  const RecoveryView({super.key, required this.refreshKey, this.loader, this.now = DateTime.now});

  @override
  State<RecoveryView> createState() => _RecoveryViewState();
}

class _RecoveryViewState extends State<RecoveryView> {
  PeriodMuscles? _data;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RecoveryView old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final range = recoveryRange(widget.now());

    try {
      final loader = widget.loader ?? (range) => ProgressService.muscles(context.read<AuthProvider>(), range);
      final muscles = await loader(range);
      if (!mounted || request != _request) return;
      setState(() {
        _data = muscles;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.message);
    }
  }

  static String _short(GroupRecovery g) {
    if (g.state == RecoveryState.noData) return 'Sin datos';
    if (g.state == RecoveryState.recovered) return 'Listo';
    final days = (g.hoursLeft / 24).ceil();
    return days <= 1 ? 'Falta 1 día' : 'Faltan $days días';
  }

  // "hace 10 h" o "hace 3 días"
  String _ago(DateTime date) {
    final hours = widget.now().difference(date).inHours;
    if (hours < 1) return 'hace menos de 1 h';
    return hours < 48 ? 'hace $hours h' : 'hace ${hours ~/ 24} días';
  }

  // El detalle de un grupo: su estado, cuándo se entrenó por última vez y cuándo estará recuperado
  void _showDetail(GroupRecovery g, {String? muscleName}) {
    final name = groupNames[g.category]!;

    showKitSheet<void>(
      context,
      title: name,
      builder: (context) {
        final muted = TextStyle(color: context.palette.inkMuted);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (muscleName != null) Text(muscleName, style: muted),
            const SizedBox(height: 8),
            Text(recoveryLabels[g.state]!, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (g.lastDate == null)
              Text('No has entrenado ${name.toLowerCase()} en los últimos 7 días.')
            else ...[
              Text('Último entrenamiento: ${formatDate(g.lastDate!)} (${_ago(g.lastDate!)})'),
              Text(g.hoursLeft == 0 ? 'Ya está recuperado.' : 'Estará recuperado en ${g.hoursLeft} h.'),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final p = context.palette;
    if (data == null) {
      if (_error == null) return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
      return Column(
        children: [
          Text(_error!, style: TextStyle(color: p.danger)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    }

    final colors = BodyFigureColors.of(context);
    final found = {for (final g in groupsRecovery(data, widget.now())) g.category: g};
    final groups = [for (final category in bodyGroups) found[category]!];
    final tired = [for (final g in groups) if (g.state == RecoveryState.loaded || g.state == RecoveryState.almost) g.category];
    final trained = groups.where((g) => g.state != RecoveryState.noData).length;
    final ready = groups.where((g) => g.state == RecoveryState.recovered).length;
    Color tone(RecoveryState state) => colors.levelColor(recoveryLevel(state), BodyFigureMode.recovery);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BodyHeadline(
          title: tired.isEmpty ? 'Puedes con todo' : '${capitalize(joinGroups([for (final c in tired) groupNames[c]!]))}, mejor otro día',
          text: trained == 0
              ? 'No has entrenado en los últimos 7 días.'
              : tired.isEmpty
                  ? 'Todo lo que has entrenado esta semana ya ha descansado.'
                  : 'Lo demás ya ha descansado.',
        ),
        if (_error != null) Text('Sin conexión: se ven los últimos datos cargados.', style: TextStyle(color: p.inkMuted)),
        BodyAnswerFigure(BodyFigure(
          levels: muscleLevels({for (final g in groups) g.category: recoveryLevel(g.state)}),
          mode: BodyFigureMode.recovery,
          onMuscleTap: (id) => _showDetail(found[bodyMuscles[id]!.category]!, muscleName: bodyMuscles[id]!.name),
        )),
        BodyLegend([
          (tone(RecoveryState.loaded), 'Cargado'),
          (tone(RecoveryState.almost), 'Casi'),
          (tone(RecoveryState.recovered), 'Listo'),
          (tone(RecoveryState.noData), 'Sin datos'),
        ]),
        const SizedBox(height: 12),
        for (final g in groups)
          BodyRow(
            label: groupNames[g.category]!,
            fill: switch (g.state) {
              RecoveryState.noData => 0,
              RecoveryState.recovered => 1,
              _ => (1 - g.hoursLeft / recoveryHours[g.category]!).clamp(0.08, 1),
            },
            color: tone(g.state),
            value: _short(g),
            onTap: () => _showDetail(g),
          ),
        const SizedBox(height: 12),
        if (trained > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Grupos recuperados: ${(ready / trained * 100).round()} % de los que has entrenado.',
              style: TextStyle(fontSize: 14, color: p.inkMuted),
            ),
          ),
        Text(
          'Pecho, espalda y piernas tardan unas 72 horas. Hombros, brazos y core, unas 48.',
          style: TextStyle(fontSize: 14, color: p.inkMuted),
        ),
      ],
    );
  }
}
