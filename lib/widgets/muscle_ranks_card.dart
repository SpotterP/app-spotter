import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_muscles.dart';
import '../models/muscle_rank.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../theme/app_palette.dart';
import '../utils/exercise_groups.dart';
import 'body_figure.dart';
import 'medal_badge.dart';
import 'progress/body_answer.dart';

// Cuerpo > Nivel: los rangos de fuerza de cada grupo muscular (GET /users/me/progress/muscle-ranks).
// Cada grupo enseña su rango con su color (y el nombre escrito) y cuánto le falta para el siguiente.
// Sin rango sale "Sin rango" con el motivo. Si falla la carga, dice el error y deja reintentar.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
class MuscleRanksCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se piden los rangos. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<MuscleRanks> Function()? loader;

  const MuscleRanksCard({super.key, required this.refreshKey, this.loader});

  @override
  State<MuscleRanksCard> createState() => _MuscleRanksCardState();
}

class _MuscleRanksCardState extends State<MuscleRanksCard> {
  MuscleRanks? _ranks;
  String? _error;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MuscleRanksCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    // Con un loader de prueba no hace falta sesion
    final loader = widget.loader ?? () => ProgressService.muscleRanks(context.read<AuthProvider>());

    try {
      final ranks = await loader();
      if (!mounted || request != _request) return;
      setState(() {
        _ranks = ranks;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      // Si ya había datos se dejan; el error solo sustituye a la tarjeta cuando no hay nada que enseñar
      setState(() => _error = e.message);
    }
  }

  static String _name(MuscleRank item) => groupNames[item.category] ?? item.categoryName;

  Widget _row(BuildContext context, MuscleRank item) {
    final color = item.isReady ? rankColors[item.rank] : null;
    final missing = item.missing;
    final next = item.nextRank;

    String? detail;
    if (item.isReady) {
      detail = next != null && missing != null ? 'Te falta ${formatWeight(missing)}× tu peso para ${next.name}' : 'Rango máximo';
    } else if (item.status == 'missing_valid_sets') {
      detail = 'Faltan series válidas (sin calentamiento y de 12 repeticiones o menos).';
    }

    return BodyRow(
      label: _name(item),
      fill: item.isReady ? item.progress : 0,
      color: color ?? context.palette.border,
      badge: MedalBadge(
        tier: MedalBadge.tierForRank(item.rank),
        shape: MedalBadge.shapeForTier(MedalBadge.tierForRank(item.rank)),
        locked: !item.isReady,
        size: 24,
        semanticLabel: item.isReady ? 'Rango ${item.rank}' : 'Sin rango',
      ),
      value: item.isReady ? item.rank! : 'Sin rango',
      detail: detail,
    );
  }

  // El grupo con el rango más alto y, a igualdad, el que más cerca está del siguiente
  static MuscleRank? _strongest(List<MuscleRank> muscles) {
    final ready = muscles.where((m) => m.isReady).toList()
      ..sort((a, b) {
        final byRank = rankMinimums[b.rank]!.compareTo(rankMinimums[a.rank]!);
        return byRank != 0 ? byRank : b.progress.compareTo(a.progress);
      });
    return ready.isEmpty ? null : ready.first;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ranks = _ranks;

    if (ranks == null) {
      if (_error == null) return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
      return Column(
        children: [
          Text(_error!, style: TextStyle(color: p.danger)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    }

    final best = _strongest(ranks.muscles);
    final tones = {
      for (final item in ranks.muscles)
        if (item.isReady && rankColors[item.rank] != null) item.category: rankColors[item.rank]!,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BodyHeadline(
          title: best == null ? 'Aún sin nivel' : 'Lo más fuerte, ${_name(best).toLowerCase()}',
          text: 'Compara lo que levantas con lo que pesas: tu 1RM estimado entre tu peso. Con la barra llena, subes de nivel.',
        ),
        // Sin peso corporal no se puede calcular ningún rango
        if (ranks.bodyWeightKg == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Apunta tu peso corporal para poder calcular tus rangos.', style: TextStyle(color: p.inkMuted)),
          ),
        BodyAnswerFigure(BodyFigure(
          levels: muscleLevels({for (final category in tones.keys) category: 1}),
          tones: {
            for (final muscle in bodyMuscles.values)
              if (tones[muscle.category] != null) muscle.id: tones[muscle.category]!,
          },
        )),
        BodyLegend([for (final rank in rankColors.entries) (rank.value, rank.key)]),
        const SizedBox(height: 12),
        for (final item in ranks.muscles) _row(context, item),
      ],
    );
  }
}
