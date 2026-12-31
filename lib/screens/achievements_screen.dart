import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievements.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/medal_badge.dart';

// Pantalla "Logros": por cada ejercicio que ha hecho, las medallas de peso conseguidas con su fecha
// y cuánto falta para la siguiente (GET /users/me/achievements)
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  List<ExerciseAchievements>? _achievements;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Logros');
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final achievements = await ProgressService.achievements(auth);
      if (!mounted) return;
      setState(() {
        _achievements = achievements;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final achievements = _achievements;
    final scheme = Theme.of(context).colorScheme;

    return ChromeScaffold(
      appBar: AppBar(title: Text('LOGROS', semanticsLabel: 'Logros', style: displayStyle(context, size: 24))),
      body: _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: TextStyle(color: scheme.error)),
                  const SizedBox(height: 12),
                  MetalButton(label: 'Reintentar', expand: false, height: 44, onPressed: _load),
                ],
              ),
            )
          : achievements == null
              ? const Center(child: CircularProgressIndicator())
              : achievements.isEmpty
                  // Sin entrenamientos, un mensaje que anima a entrenar en vez de una lista vacía
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Aún no tienes logros. Termina un entrenamiento y empieza a conseguir medallas por tus pesos.', textAlign: TextAlign.center),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(12, 10, 12, 24 + MediaQuery.paddingOf(context).bottom),
                      children: [for (final item in achievements) _buildExercise(context, item, scheme)],
                    ),
    );
  }

  // Un ejercicio en formato compacto: nombre y mejor peso en la cabecera, y medallas + siguiente objetivo en chips horizontales
  Widget _buildExercise(BuildContext context, ExerciseAchievements item, ColorScheme scheme) {
    final hasMedals = item.unlocked.isNotEmpty;

    // La medalla conseguida se marca con el borde amarillo de lo destacado; las demás, con el de la chapa
    return ChromeCard(
      radius: 12,
      margin: const EdgeInsets.only(bottom: 8),
      borderColor: hasMedals ? context.palette.accent.withValues(alpha: 0.45) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Mejor peso: ${formatWeight(item.bestWeight)} kg',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!hasMedals)
                  Text('Todavía sin medallas', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
                else
                  for (final milestone in item.unlocked)
                    // Lo conseguido va en cromo
                    MetalSurface(
                      metal: Metal.chrome,
                      radius: 10,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MedalBadge(
                            tier: MedalBadge.tierForWeight(milestone.weight),
                            shape: MedalBadge.shapeForTier(MedalBadge.tierForWeight(milestone.weight)),
                            size: 18,
                            semanticLabel: 'Medalla desbloqueada de ${formatWeight(milestone.weight)} kg',
                          ),
                          const SizedBox(width: 4),
                          Text('${formatWeight(milestone.weight)} kg',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: onMetal(context, Metal.chrome))),
                          const SizedBox(width: 4),
                          Text(formatDate(milestone.date), style: TextStyle(fontSize: 11, color: onMetal(context, Metal.chrome))),
                        ],
                      ),
                    ),
                if (item.next == null)
                  const Text('Los tienes todos', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MedalBadge(
                        tier: MedalBadge.tierForWeight(item.next!),
                        shape: MedalBadge.shapeForTier(MedalBadge.tierForWeight(item.next!)),
                        locked: true,
                        size: 18,
                        semanticLabel: 'Medalla bloqueada de ${formatWeight(item.next!)} kg',
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Siguiente: ${formatWeight(item.next!)} kg',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
