import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/progress.dart';
import '../utils/streak_pet.dart';

// La mascota de Marta: crece con las semanas seguidas cumpliendo su objetivo (weeklyStreak del resumen).
// La última etapa que vio se guarda en el móvil, una por usuario, para avisar una sola vez cuando crece.
class StreakPet extends StatefulWidget {
  final ProgressSummary summary;
  // Con el id se guarda la etapa vista. Sin él (o en los tests) solo se enseña la mascota
  final String? userId;

  const StreakPet({super.key, required this.summary, this.userId});

  @override
  State<StreakPet> createState() => _StreakPetState();
}

class _StreakPetState extends State<StreakPet> {
  // Última etapa que vio el usuario antes de abrir la pantalla
  PetStage? _seen;

  String get _key => 'petStage.${widget.userId}';

  @override
  void initState() {
    super.initState();
    _loadSeen();
  }

  @override
  void didUpdateWidget(StreakPet old) {
    super.didUpdateWidget(old);
    final before = petStage(old.summary.weeklyStreak);
    final now = petStage(widget.summary.weeklyStreak);
    // Si la etapa cambia con la pantalla abierta (por ejemplo al guardar un entreno), la de antes pasa a ser la vista
    if (before != now) {
      setState(() => _seen = before);
      _saveStage();
    }
  }

  Future<void> _loadSeen() async {
    if (widget.userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (!mounted) return;
    setState(() => _seen = PetStage.values.where((s) => s.name == text).firstOrNull);
    _saveStage();
  }

  Future<void> _saveStage() async {
    if (widget.userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, petStage(widget.summary.weeklyStreak).name);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = widget.summary;
    final stage = petStage(summary.weeklyStreak);
    final weeks = summary.weeklyStreak;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(petIcons[stage]!, style: const TextStyle(fontSize: 56)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(petNames[stage]!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  Text(
                    weeks == 0
                        ? '0 semanas de racha. Cumple tu objetivo esta semana para que nazca tu mascota'
                        : weeks == 1
                            ? 'Llevas 1 semana de racha'
                            : 'Llevas $weeks semanas de racha',
                  ),
                  Text(
                    'Esta semana: ${summary.weekSessions} de ${summary.weeklyGoal} entrenos',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (petGrew(_seen, stage)) ...[
          const SizedBox(height: 8),
          Text(
            '¡Tu mascota ha crecido! Ahora es ${petNames[stage]!.toLowerCase()}',
            style: TextStyle(color: scheme.primary, fontWeight: FontWeight.bold),
          ),
        ],
      ],
    );
  }
}
