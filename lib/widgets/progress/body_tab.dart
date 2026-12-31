import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/period_muscles.dart';
import '../../models/progress.dart';
import '../../models/workout.dart';
import '../../providers/auth_provider.dart';
import '../../services/workout_service.dart';
import '../../theme/app_palette.dart';
import '../../utils/month_weeks.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';
import '../muscle_ranks_card.dart';
import '../period_muscles_card.dart';
import 'recovery_view.dart';
import 'soreness_view.dart';

enum _BodyView { worked, rest, level, soreness }

const _viewNames = {
  _BodyView.worked: 'Trabajado',
  _BodyView.rest: 'Descanso',
  _BodyView.level: 'Nivel',
  _BodyView.soreness: 'Molestias',
};

// Progreso > Cuerpo: qué se ha trabajado, qué está cansado, el nivel de fuerza y las molestias
class BodyTab extends StatefulWidget {
  final Object refreshKey;
  final List<TrainingSession> sessions;
  // Cómo se piden los músculos y qué hora es; los tests ponen lo suyo
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  final DateTime Function() now;
  // Cómo se piden las rutinas, para saber cuál toca hoy
  final Future<List<Workout>> Function()? workouts;

  const BodyTab({super.key, required this.refreshKey, required this.sessions, this.loader, this.now = DateTime.now, this.workouts});

  @override
  State<BodyTab> createState() => _BodyTabState();
}

// AutomaticKeepAliveClientMixin: la lista del Progreso no la quita al bajar mucho, así no se pierde lo elegido
class _BodyTabState extends State<BodyTab> with AutomaticKeepAliveClientMixin {
  _BodyView _view = _BodyView.worked;

  @override
  bool get wantKeepAlive => true;

  List<Workout> _workouts = const [];

  @override
  void initState() {
    super.initState();
    _loadWorkouts();
  }

  @override
  void didUpdateWidget(BodyTab old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _loadWorkouts();
  }

  // Si falla, simplemente no se dice nada de la de hoy
  Future<void> _loadWorkouts() async {
    try {
      final loader = widget.workouts ?? () => WorkoutService.myWorkouts(context.read<AuthProvider>());
      final workouts = await loader();
      if (mounted) setState(() => _workouts = workouts);
    } catch (_) {}
  }

  // La rutina que toca hoy, si todavía no se ha entrenado hoy
  Workout? get _today {
    final now = widget.now();
    if (widget.sessions.any((s) => sameDay(s.startedAt, now))) return null;
    final day = weekDays[now.weekday - 1].$1;
    return _workouts.where((w) => w.days.contains(day)).firstOrNull;
  }

  // Sigue montada al cambiar de vista, para no volver a pedir nada ni perder lo elegido
  Widget _keep(_BodyView view, Widget child) => Visibility(visible: _view == view, maintainState: true, child: child);

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Qué quieres ver del cuerpo',
          child: Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [for (final view in _BodyView.values) _chip(view)],
          ),
        ),
        const SizedBox(height: 20),
        _keep(_BodyView.worked, PeriodMusclesCard(refreshKey: widget.refreshKey, loader: widget.loader, now: widget.now, today: _today)),
        _keep(_BodyView.rest, RecoveryView(refreshKey: widget.refreshKey, loader: widget.loader, now: widget.now)),
        if (_view == _BodyView.level) MuscleRanksCard(refreshKey: widget.refreshKey),
        if (_view == _BodyView.soreness) SorenessView(sessions: widget.sessions, now: widget.now),
      ],
    );
  }

  // La elegida en cromo y las demás solo con el borde
  Widget _chip(_BodyView view) {
    final p = context.palette;
    final selected = view == _view;
    final shape = BorderRadius.circular(99);

    return Pressable(
      selected: selected,
      borderRadius: shape,
      onTap: () => setState(() => _view = view),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: selected
            ? metalDecoration(context, Metal.chrome, borderRadius: shape)
            : BoxDecoration(borderRadius: shape, border: Border.all(color: p.borderStrong)),
        child: Text(
          _viewNames[view]!,
          style: TextStyle(fontWeight: FontWeight.w700, color: selected ? onMetal(context, Metal.chrome) : p.ink),
        ),
      ),
    );
  }
}
