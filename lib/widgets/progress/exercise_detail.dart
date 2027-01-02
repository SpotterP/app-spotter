import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/achievements.dart';
import '../../models/progress.dart';
import '../../providers/auth_provider.dart';
import '../../screens/session_detail_screen.dart';
import '../../services/http_client.dart';
import '../../services/progress_service.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../../utils/month_weeks.dart';
import '../chrome_scaffold.dart';
import '../exercise_stats_panel.dart';
import '../kit/kit.dart';
import 'value_line.dart';

// Los pesos que dan medalla (los mismos que el backend)
const _milestones = [25, 50, 75, 100, 125, 150, 200];

// Un ejercicio a fondo: su evolución, sus datos, sus medallas y las últimas veces
class ExerciseDetail extends StatefulWidget {
  final ProgressExercise exercise;
  final String? category;
  // Los entrenamientos ya cargados en Progreso
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;
  final DateTime Function() now;

  const ExerciseDetail({
    super.key,
    required this.exercise,
    required this.category,
    required this.sessions,
    required this.workoutNames,
    this.now = DateTime.now,
  });

  @override
  State<ExerciseDetail> createState() => _ExerciseDetailState();
}

class _ExerciseDetailState extends State<ExerciseDetail> {
  static const _preview = 3;

  late List<TrainingSession> _sessions = widget.sessions;
  ExerciseAchievements? _medals;
  bool _all = false;
  bool _loadingAll = false;
  String? _loadError;
  // Lo compartido o dejado de compartir desde aquí, por id de entrenamiento: así al volver a abrirlo sale bien
  final _shared = <String, bool>{};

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
    } catch (_) {}
  }

  // Para ver todas las veces hay que traer el historial entero, página a página
  Future<void> _showAll() async {
    setState(() {
      _all = true;
      _loadingAll = true;
      _loadError = null;
    });

    final pager = SessionsPager(context.read<AuthProvider>());
    try {
      while (pager.hasMore) {
        await pager.loadNext();
        if (!mounted) return;
      }
      setState(() {
        _sessions = pager.sessions;
        _loadingAll = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAll = false;
        _loadError = e.message;
      });
    }
  }

  void _open(TrainingSession session) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SessionDetailScreen(
        session: session.withShared(_shared[session.id] ?? session.shared),
        routineName: _routine(session),
        allSessions: _sessions,
        onSharedChanged: (shared) => _shared[session.id] = shared,
      ),
    ));
  }

  String _routine(TrainingSession session) {
    if (session.workoutId == null) return 'Entrenamiento libre';
    return widget.workoutNames[session.workoutId] ?? 'Rutina borrada';
  }

  // "40 kg × 10, 10, 10" si todas pesan igual; si no, cada una con su peso
  static String _resume(List<SessionSet> sets) {
    final weight = sets.first.weight;
    if (sets.every((s) => s.weight == weight)) {
      final reps = sets.map((s) => s.reps).join(', ');
      return weight > 0 ? '${formatWeight(weight)} kg × $reps' : '$reps reps';
    }
    return sets.map((s) => '${formatWeight(s.weight)} × ${s.reps}').join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final times = (exerciseHistory(_sessions)[widget.exercise.id] ?? const <ExerciseTime>[]).reversed.toList();

    return ChromeScaffold(
      appBar: AppBar(title: Text(widget.exercise.displayName())),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (groupNames[widget.category] != null) ...[
            Text(groupNames[widget.category]!, style: TextStyle(color: context.palette.inkMuted)),
            const SizedBox(height: 14),
          ],
          ExerciseStatsPanel(
            exerciseId: widget.exercise.id,
            name: widget.exercise.displayName(),
            refreshKey: widget.exercise,
            now: widget.now,
            reps: [
              for (final time in times.reversed)
                LinePoint(time.session.startedAt, time.sets.map((s) => s.reps).reduce((a, b) => a > b ? a : b).toDouble()),
            ],
            after: (stats) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [..._medalSection(context), ..._timesSection(context, times, stats?.sessions ?? times.length)],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _medalSection(BuildContext context) {
    final medals = _medals;
    if (medals == null || medals.bestWeight <= 0) return const [];

    // Cinco medallas alrededor de la siguiente que toca
    final next = medals.next;
    final index = next == null ? _milestones.length : _milestones.indexOf(next.toInt());
    final start = (index - 3).clamp(0, _milestones.length - 5);

    return [
      const SectionTitle('Medallas por peso'),
      Row(
        children: [
          for (final weight in _milestones.sublist(start, start + 5))
            Expanded(child: _Medal(weight: weight, won: medals.unlocked.any((u) => u.weight == weight) || medals.bestWeight >= weight)),
        ],
      ),
      if (next != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('Te faltan ${formatWeight(next - medals.bestWeight)} kg para la de ${formatWeight(next)}.',
              textAlign: TextAlign.center, style: TextStyle(color: context.palette.inkMuted)),
        ),
    ];
  }

  List<Widget> _timesSection(BuildContext context, List<ExerciseTime> times, int total) {
    if (total == 0 && times.isEmpty) return const [];
    final shown = _all ? times : times.take(_preview).toList();

    return [
      const SectionTitle('Las últimas veces'),
      for (final time in shown)
        KitRow(
          title: _resume(time.sets),
          subtitle: '${dayName(time.session.startedAt, widget.now())}, ${_routine(time.session)}',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _open(time.session),
          last: time == shown.last,
        ),
      if (_loadingAll) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
      if (_loadError != null) Text(_loadError!, style: TextStyle(color: context.palette.danger)),
      if (_loadError != null || (!_all && total > shown.length))
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: _showAll, child: Text(_loadError != null ? 'Reintentar' : 'Ver las $total veces')),
        ),
    ];
  }
}

// Una medalla: en cromo si ya es tuya y hundida si todavía no
class _Medal extends StatelessWidget {
  final int weight;
  final bool won;

  const _Medal({required this.weight, required this.won});

  @override
  Widget build(BuildContext context) {
    final metal = won ? Metal.chrome : Metal.well;
    return Semantics(
      label: 'Medalla de $weight kg, ${won ? 'conseguida' : 'pendiente'}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              decoration: metalDecoration(context, metal, radius: 26),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('$weight', style: displayStyle(context, size: 16, color: onMetal(context, metal)))),
            ),
          ),
          const SizedBox(height: 6),
          Text(won ? 'Tuya' : 'kg', style: TextStyle(fontSize: 13, color: context.palette.inkMuted)),
        ],
      ),
    );
  }
}
