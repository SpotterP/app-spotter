import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/achievements.dart';
import '../../models/progress.dart';
import '../../providers/auth_provider.dart';
import '../../services/http_client.dart';
import '../../services/progress_service.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../../utils/month_weeks.dart';
import '../chrome_scaffold.dart';
import '../exercise_stats_panel.dart';
import '../kit/kit.dart';
import '../session_tile.dart';

// Un ejercicio a fondo: su evolución, su mejor marca, sus medallas y las últimas veces
class ExerciseDetail extends StatefulWidget {
  final ProgressExercise exercise;
  final String? category;
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;

  const ExerciseDetail({super.key, required this.exercise, required this.category, required this.sessions, required this.workoutNames});

  @override
  State<ExerciseDetail> createState() => _ExerciseDetailState();
}

class _ExerciseDetailState extends State<ExerciseDetail> {
  static const _preview = 3;

  ExerciseAchievements? _medals;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    _loadMedals();
  }

  // Sin conexión o sin logros de este ejercicio, el apartado no sale
  Future<void> _loadMedals() async {
    try {
      final all = await ProgressService.achievements(context.read<AuthProvider>());
      final mine = all.where((a) => a.name == widget.exercise.name);
      if (mounted && mine.isNotEmpty) setState(() => _medals = mine.first);
    } on ApiException catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.inkMuted;
    final times = (exerciseHistory(widget.sessions)[widget.exercise.id] ?? const <ExerciseTime>[]).reversed.toList();
    final medals = _medals;
    final next = medals?.next;

    return ChromeScaffold(
      appBar: AppBar(title: Text(widget.exercise.displayName())),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.category != null) ...[
            Text(groupNames[widget.category] ?? '', style: TextStyle(color: muted)),
            const SizedBox(height: 12),
          ],
          ExerciseStatsPanel(exercises: [widget.exercise], refreshKey: widget.exercise, single: true),
          if (medals != null) ...[
            const SizedBox(height: 16),
            const SectionTitle('Medallas por peso'),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final unlocked in medals.unlocked) _medal(context, unlocked.weight, won: true),
                if (next != null) _medal(context, next, won: false),
              ],
            ),
            if (next != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Te faltan ${formatWeight(next - medals.bestWeight)} kg para la de ${formatWeight(next)}.',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
              ),
          ],
          if (times.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SectionTitle('Las últimas veces'),
            for (final time in _all ? times : times.take(_preview))
              _TimeRow(time: time, sessions: widget.sessions, workoutNames: widget.workoutNames),
            if (!_all && times.length > _preview)
              TextButton(onPressed: () => setState(() => _all = true), child: Text('Ver las ${times.length} veces')),
          ],
        ],
      ),
    );
  }

  Widget _medal(BuildContext context, num weight, {required bool won}) {
    final metal = won ? Metal.chrome : Metal.well;
    return Semantics(
      label: 'Medalla de ${formatWeight(weight)} kg, ${won ? 'conseguida' : 'pendiente'}',
      excludeSemantics: true,
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        decoration: metalDecoration(context, metal, radius: 28),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(formatWeight(weight), style: displayStyle(context, size: 18, color: onMetal(context, metal)))),
      ),
    );
  }
}

// Una vez que se hizo: sus series y el día. Al tocarla se abre el entrenamiento
class _TimeRow extends StatelessWidget {
  final ExerciseTime time;
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;

  const _TimeRow({required this.time, required this.sessions, required this.workoutNames});

  @override
  Widget build(BuildContext context) {
    final date = time.session.startedAt;
    final sets = time.sets.map((s) => s.weight > 0 ? '${formatWeight(s.weight)} × ${s.reps}' : '${s.reps} reps').join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('$sets  (${date.day} de ${monthNames[date.month - 1]})', style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        SessionTile(session: time.session, workoutNames: workoutNames, allSessions: sessions, history: true, showMonth: true),
      ],
    );
  }
}
