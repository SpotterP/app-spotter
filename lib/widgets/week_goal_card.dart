import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../theme/app_palette.dart';
import '../utils/meal_math.dart';
import '../utils/streak_pet.dart';
import 'kit/kit.dart';
import 'mascot_art.dart';

// "Tu semana": cuántos entrenos van del objetivo, los siete días y la mascota con lo que falta.
// Tocar la cuenta o la mascota abre dónde se cambia el objetivo.
class WeekGoalCard extends StatefulWidget {
  final int done;
  final int goal;
  final VoidCallback onChange;
  // Abre la pantalla de la mascota; null mientras no haya llegado el resumen
  final VoidCallback? onOpenPet;
  // Semanas de racha, para la mascota y la frase de debajo (0 = sin racha)
  final int weeklyStreak;
  // Sin especie se usa la guardada del usuario (el de userId o el de la sesión), y si no hay, Osi
  final PetSpecies? species;
  final String? userId;
  // El lunes de la semana que se enseña; sin él no se pintan los días
  final DateTime? monday;
  // Días entrenados (AAAA-MM-DD) y días de la semana con rutina (1 = lunes)
  final Set<String> trained;
  final Set<int> planned;

  const WeekGoalCard({
    super.key,
    required this.done,
    required this.goal,
    required this.onChange,
    this.onOpenPet,
    this.weeklyStreak = 0,
    this.species,
    this.userId,
    this.monday,
    this.trained = const {},
    this.planned = const {},
  });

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

  Widget _day(BuildContext context, DateTime monday, int i) {
    final date = DateTime(monday.year, monday.month, monday.day + i);
    final now = DateTime.now();
    final today = date == DateTime(now.year, now.month, now.day);
    final done = widget.trained.contains(dayKey(date));
    final planned = widget.planned.contains(i + 1);
    final scheme = Theme.of(context).colorScheme;

    return Expanded(
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: '${weekDays[i].$2} ${date.day}${today ? ', hoy' : ''}, ${done ? 'entrenado' : planned ? 'con rutina' : 'sin rutina'}',
        child: Column(
          children: [
            Text('LMXJVSD'[i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: today ? scheme.onSurface : scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: done
                    ? metalDecoration(context, Metal.chrome, radius: 20)
                    : BoxDecoration(
                        shape: BoxShape.circle,
                        border: today
                            ? Border.all(color: context.palette.accent, width: 2)
                            : planned
                                ? Border.all(color: context.palette.borderStrong, width: 2)
                                : null,
                      ),
                child: done
                    ? Icon(Icons.check_rounded, size: 20, color: onMetal(context, Metal.chrome))
                    : Text(
                        '${date.day}',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontWeight: FontWeight.w700, color: today || planned ? scheme.onSurface : scheme.onSurfaceVariant),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stage = petStage(widget.weeklyStreak);
    final species = widget.species ?? _saved;
    final left = widget.goal - widget.done;
    final monday = widget.monday;

    final title = left <= 0 ? 'Objetivo cumplido' : 'Te ${left == 1 ? 'falta 1 entreno' : 'faltan $left entrenos'}';
    final detail = widget.weeklyStreak == 0
        ? 'Cumple tu objetivo esta semana para que nazca tu mascota'
        : 'Racha de ${widget.weeklyStreak} ${widget.weeklyStreak == 1 ? 'semana' : 'semanas'} con ${petSpeciesNames[species]}, ${petNames[stage]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        // El título y la cuenta; la cuenta encoge si no cabe
        Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: const Text('Tu semana', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onChange,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: context.palette.accentText),
                  child: Text('${widget.done} de ${widget.goal} entrenos', textAlign: TextAlign.end),
                ),
              ),
            ),
          ],
        ),
        if (monday != null) ...[
            const SizedBox(height: 4),
          Row(children: [for (var i = 0; i < 7; i++) _day(context, monday, i)]),
          const SizedBox(height: 14),
        ],
        Semantics(
          button: true,
          hint: 'Ver tu mascota',
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onOpenPet,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  MascotIllustration(species: species, stage: stage, size: 72, animate: false),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(detail, style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  if (widget.onOpenPet != null) Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
