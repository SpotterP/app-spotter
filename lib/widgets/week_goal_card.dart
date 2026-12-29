import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/streak_pet.dart';
import 'mascot_art.dart';
import 'tick_ring_gauge.dart';

// "Esta semana: 2 de 4": los entrenos de la semana frente al objetivo, con la mascota y la racha,
// una barra de segmentos (un trozo por entreno del objetivo, amarillo los hechos) y el enlace "Cambiar".
class WeekGoalCard extends StatefulWidget {
  final int done;
  final int goal;
  final VoidCallback onChange;
  // Semanas de racha, para la mascota y la frase de debajo (0 = sin racha)
  final int weeklyStreak;
  // Sin especie se usa la guardada del usuario (el de userId o el de la sesión), y si no hay, Osi
  final PetSpecies? species;
  final String? userId;

  const WeekGoalCard({super.key, required this.done, required this.goal, required this.onChange, this.weeklyStreak = 0, this.species, this.userId});

  @override
  State<WeekGoalCard> createState() => _WeekGoalCardState();
}

class _WeekGoalCardState extends State<WeekGoalCard> {
  PetSpecies _saved = PetSpecies.osi;

  @override
  void initState() {
    super.initState();
    _loadSpecies();
    petSpeciesRevision.addListener(_loadSpecies);
  }

  @override
  void didUpdateWidget(WeekGoalCard old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _loadSpecies();
  }

  @override
  void dispose() {
    petSpeciesRevision.removeListener(_loadSpecies);
    super.dispose();
  }

  Future<void> _loadSpecies() async {
    final userId = widget.userId ?? context.read<AuthProvider?>()?.user?.id;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _saved = species);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stage = petStage(widget.weeklyStreak);
    final species = widget.species ?? _saved;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MascotIllustration(species: species, stage: stage, size: 42, animate: false),
                const SizedBox(width: 12),
                Expanded(child: Text('Esta semana: ${widget.done} de ${widget.goal}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
                TextButton(
                  onPressed: widget.onChange,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cambiar', semanticsLabel: 'Cambiar objetivo semanal'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ExcludeSemantics(
                  child: TickRingGauge(
                    value: widget.goal > 0 ? widget.done / widget.goal : 0.0,
                    valueText: '${widget.done}/${widget.goal}',
                    size: 56,
                    strokeWidth: 5,
                    tickCount: 24,
                    tickLength: 3,
                    progressColor: scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Row(
                          children: [
                            for (var i = 0; i < widget.goal; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              Expanded(
                                child: Container(
                                  key: Key('goal-segment-$i'),
                                  height: 8,
                                  decoration: BoxDecoration(color: i < widget.done ? scheme.primary : scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(4)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.weeklyStreak == 0
                            ? 'Cumple tu objetivo esta semana para que nazca tu mascota'
                            : 'Racha de ${widget.weeklyStreak} ${widget.weeklyStreak == 1 ? 'semana' : 'semanas'} · tu mascota es una monada: ${petSpeciesNames[species]}, ${petNames[stage]}',
                        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                      ),
                    ],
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
