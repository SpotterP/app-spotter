import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/muscle_rank.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'medal_badge.dart';

import 'chrome_card.dart';

// Los rangos de fuerza de cada grupo muscular, en Progreso (GET /users/me/progress/muscle-ranks).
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

  Widget _row(MuscleRank item, ColorScheme scheme) {
    final color = item.isReady ? rankColors[item.rank] : null;
    final missing = item.missing;
    final next = item.nextRank;

    String? detail;
    if (item.isReady) {
      detail = next != null && missing != null ? 'Te falta ${formatWeight(missing)}× tu peso para ${next.name}' : 'Rango máximo';
    } else if (item.status == 'missing_valid_sets') {
      detail = 'Faltan series válidas (sin calentamiento y de 12 repeticiones o menos).';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(item.categoryName, style: const TextStyle(fontWeight: FontWeight.bold))),
              MedalBadge(
                tier: MedalBadge.tierForRank(item.rank),
                shape: MedalBadge.shapeForTier(MedalBadge.tierForRank(item.rank)),
                locked: !item.isReady,
                size: 28,
                semanticLabel: item.isReady ? 'Rango ${item.rank}' : 'Sin rango',
              ),
              const SizedBox(width: 8),
              Text(item.isReady ? item.rank! : 'Sin rango'),
            ],
          ),
          if (item.isReady) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(value: item.progress, color: color, backgroundColor: scheme.surfaceContainerHighest),
          ],
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(detail, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ranks = _ranks;

    Widget content;
    if (ranks == null && _error != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    } else if (ranks == null) {
      content = const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sin peso corporal no se puede calcular ningún rango
          if (ranks.bodyWeightKg == null)
            Text('Apunta tu peso corporal para poder calcular tus rangos.', style: TextStyle(color: scheme.onSurfaceVariant)),
          for (final item in ranks.muscles) _row(item, scheme),
        ],
      );
    }

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rangos de fuerza', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Tu fuerza en cada grupo comparada con tu peso corporal: el 1RM estimado de tus ejercicios entre tu peso.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              content,
            ],
          ),
        ),
      ),
    );
  }
}
