import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/period_muscles.dart';
import '../../models/progress.dart';
import '../../providers/auth_provider.dart';
import '../../screens/achievements_screen.dart';
import '../../services/progress_service.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../chrome_scaffold.dart';
import '../kit/kit.dart';
import '../progress_summary_card.dart';
import '../state_view.dart';
import '../weekly_bars_card.dart';
import 'exercise_detail.dart';
import 'exercise_list.dart';
import 'volume_bars.dart';

// Progreso > Fuerza: ¿muevo más que antes? El volumen por semana y "Tus ejercicios" por músculo
class StrengthTab extends StatefulWidget {
  final Progress progress;
  final ProgressSummary? summary;
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;
  // Cambia en cada recarga de la pantalla
  final int reload;
  final VoidCallback onStart;

  const StrengthTab({
    super.key,
    required this.progress,
    required this.summary,
    required this.sessions,
    required this.workoutNames,
    required this.reload,
    required this.onStart,
  });

  @override
  State<StrengthTab> createState() => _StrengthTabState();
}

class _StrengthTabState extends State<StrengthTab> {
  // Grupo muscular de cada ejercicio, por id. null mientras se pide
  Map<String, String>? _categories;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void didUpdateWidget(StrengthTab old) {
    super.didUpdateWidget(old);
    if (old.reload != widget.reload) _loadCategories();
  }

  // El resumen no dice el músculo de cada ejercicio: sale de los músculos trabajados desde siempre.
  // Si falla, los ejercicios van todos en "Otros"
  Future<void> _loadCategories() async {
    final auth = context.read<AuthProvider>();
    final now = DateTime.now();
    var categories = <String, String>{};
    try {
      final muscles = await ProgressService.muscles(auth, PeriodRange(DateTime(2000), DateTime(now.year, now.month, now.day + 1)));
      categories = {for (final group in muscles.groups) for (final exercise in group.exercises) exercise.id: group.category};
    } catch (_) {}
    if (mounted) setState(() => _categories = categories);
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    if (progress.totalSessions == 0 && widget.sessions.isEmpty && progress.exercises.isEmpty) {
      return StateView.empty(
        icon: Icons.fitness_center_rounded,
        title: 'Todavía no has entrenado',
        message: 'Con tu primer entreno empieza la cuenta: los kilos de cada semana y cómo suben tus pesos.',
        actionLabel: 'Empezar entreno',
        onAction: widget.onStart,
      );
    }

    final weeks = widget.summary?.weeks ?? const <WeekVolume>[];
    final (title, text) = volumeTrend(weeks);
    final categories = _categories;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (weeks.isNotEmpty) ...[
          Semantics(header: true, child: Text(title, style: displayStyle(context, size: 28))),
          const SizedBox(height: 6),
          Text(text, style: TextStyle(color: context.palette.inkMuted)),
          const SizedBox(height: 18),
          VolumeBars(weeks: weeks),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showKitSheet<void>(context, builder: (_) => WeeklyBarsCard(reload: widget.reload)),
            child: const Text('Ver horas, repeticiones y más semanas'),
          ),
        ),
        if (categories == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: StateView.loading())
        else
          ExerciseList(
            exercises: progress.exercises,
            categories: categories,
            history: exerciseHistory(widget.sessions),
            records: {for (final r in widget.summary?.records ?? const <ProgressRecord>[]) r.exerciseId: r.weight},
            onOpen: (exercise) => _open(ExerciseDetail(
              exercise: exercise,
              category: categories[exercise.id],
              sessions: widget.sessions,
              workoutNames: widget.workoutNames,
            )),
          ),
        const SizedBox(height: 16),
        KitRow(
          title: 'Récords y mascota',
          subtitle: 'Búscalos y ordénalos por peso o fecha',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _open(_Records(refreshKey: progress)),
        ),
        KitRow(
          title: 'Logros',
          subtitle: 'Tus medallas por peso en cada ejercicio',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _open(const AchievementsScreen()),
          last: true,
        ),
      ],
    );
  }
}

// Los récords con su buscador y la mascota de la racha, en pantalla aparte
class _Records extends StatelessWidget {
  final Object refreshKey;

  const _Records({required this.refreshKey});

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user;
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Tus récords')),
      body: ListView(padding: const EdgeInsets.all(16), children: [ProgressSummaryCard(refreshKey: refreshKey, userId: user?.id)]),
    );
  }
}
