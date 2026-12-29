import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievements.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('Logros')),
      body: _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: TextStyle(color: scheme.error)),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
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
                      padding: const EdgeInsets.all(16),
                      children: [for (final item in achievements) _buildExercise(item, scheme)],
                    ),
    );
  }

  // Un ejercicio: sus medallas conseguidas y cuánto falta para el siguiente hito
  Widget _buildExercise(ExerciseAchievements item, ColorScheme scheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('Mejor peso: ${formatWeight(item.bestWeight)} kg', style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            if (item.unlocked.isEmpty)
              Text('Todavía sin medallas', style: TextStyle(color: scheme.onSurfaceVariant))
            else
              for (final milestone in item.unlocked)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      MedalBadge(
                        tier: MedalBadge.tierForWeight(milestone.weight),
                        shape: MedalBadge.shapeForTier(MedalBadge.tierForWeight(milestone.weight)),
                        size: 32,
                        semanticLabel: 'Medalla desbloqueada de ${formatWeight(milestone.weight)} kg',
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${formatWeight(milestone.weight)} kg')),
                      Text(formatDate(milestone.date), style: TextStyle(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            if (item.next == null)
              const Text('Los tienes todos', style: TextStyle(fontWeight: FontWeight.w600))
            else
              Row(
                children: [
                  MedalBadge(
                    tier: MedalBadge.tierForWeight(item.next!),
                    shape: MedalBadge.shapeForTier(MedalBadge.tierForWeight(item.next!)),
                    locked: true,
                    size: 24,
                    semanticLabel: 'Medalla bloqueada de ${formatWeight(item.next!)} kg',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Siguiente: ${formatWeight(item.next!)} kg',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
