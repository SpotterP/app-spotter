import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/streak_pet.dart';
import '../mascot_art.dart';

import '../../models/training.dart';
import '../../models/training_draft.dart';
import '../../models/workout.dart';
import '../elapsed_time.dart';
import '../kit/kit.dart';
import '../today_card.dart';
import 'hero_figure.dart';

// El bloque de oro cuando hay un entreno a medias: cuánto lleva, qué toca y "Seguir"
class RunningCard extends StatelessWidget {
  final TrainingDraft draft;
  final VoidCallback onResume;

  const RunningCard({super.key, required this.draft, required this.onResume});

  @override
  Widget build(BuildContext context) {
    final ink = onMetal(context, Metal.gold);
    final text = Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink);
    final progress = TrainingProgress(draft.exercises);
    final current = progress.current;

    return MetalSurface(
      metal: Metal.gold,
      radius: 32,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Entreno en marcha', style: text?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text((draft.workoutName ?? 'Entreno libre').toUpperCase(), maxLines: 1, style: displayStyle(context, size: 46, color: ink)),
          ),
          const SizedBox(height: 8),
          Wrap(
            children: [
              ElapsedTime(since: draft.startedAt, style: (text ?? TextStyle(color: ink)).copyWith(fontWeight: FontWeight.w700)),
              Text(
                progress.plannedSets > 0 ? ', ${progress.doneSets} de ${progress.plannedSets} series' : ', ${progress.doneSets} series',
                style: text,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            current != null
                ? 'Ahora: ${current.exercise.displayName()}, serie ${current.sets.length + 1}'
                : draft.exercises.isEmpty
                    ? 'Aún no has añadido ejercicios.'
                    : 'Ya no te queda ninguna serie.',
            style: text,
          ),
          const SizedBox(height: 18),
          MetalButton(label: 'Seguir', icon: Icons.play_arrow_rounded, kind: MetalButtonKind.dark, height: 62, onPressed: onResume),
        ],
      ),
    );
  }
}

// Hoy ya se ha entrenado: nada de oro, solo lo que viene después
class DoneTodayCard extends StatelessWidget {
  final String nextText;

  const DoneTodayCard({super.key, required this.nextText});

  @override
  Widget build(BuildContext context) {
    return MetalSurface(
      metal: Metal.plain,
      radius: 32,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Hoy ya has entrenado', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Semantics(header: true, child: Text('BUEN TRABAJO', style: displayStyle(context, size: 30))),
          const SizedBox(height: 8),
          Text(nextText),
        ],
      ),
    );
  }
}

// Sin rutinas todavía: empezar por una hecha, crear la suya o entrenar sin rutina
class FirstRoutineCard extends StatelessWidget {
  final VoidCallback onTemplates;
  final VoidCallback onCreate;
  final VoidCallback onEmpty;

  const FirstRoutineCard({super.key, required this.onTemplates, required this.onCreate, required this.onEmpty});

  @override
  Widget build(BuildContext context) {
    final ink = onMetal(context, Metal.gold);
    final text = Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetalSurface(
          metal: Metal.gold,
          radius: 32,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Para empezar', style: text?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Semantics(header: true, child: Text('TU PRIMERA RUTINA', style: displayStyle(context, size: 32, color: ink))),
              const SizedBox(height: 8),
              Text('Elige una hecha y cámbiala a tu gusto, o monta la tuya desde cero.', style: text),
              const SizedBox(height: 18),
              MetalButton(label: 'Ver rutinas hechas', kind: MetalButtonKind.dark, onPressed: onTemplates),
            ],
          ),
        ),
        const SizedBox(height: 10),
        KitRow(leading: const Icon(Icons.add), title: 'Crear la mía', subtitle: 'Eliges los ejercicios uno a uno', trailing: const Icon(Icons.chevron_right), onTap: onCreate),
        KitRow(leading: const Icon(Icons.fitness_center), title: 'Entrenar sin rutina', subtitle: 'Vas añadiendo ejercicios sobre la marcha', trailing: const Icon(Icons.chevron_right), onTap: onEmpty, last: true),
      ],
    );
  }
}

// Un recorte de la figura con lo que trabaja la rutina
class _Thumb extends StatelessWidget {
  final Workout workout;

  const _Thumb({required this.workout});

  @override
  Widget build(BuildContext context) {
    final legs = workout.exercises.where((e) => e.exercise.category.toUpperCase() == 'LEGS').length > workout.exercises.length / 2;

    return MetalSurface(
      metal: Metal.well,
      radius: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox.square(
          dimension: 56,
          child: OverflowBox(
            maxHeight: 130,
            maxWidth: 70,
            alignment: Alignment(0, legs ? 0.35 : -0.6),
            child: HeroFigure(workout: workout, height: 130, onGold: false),
          ),
        ),
      ),
    );
  }
}

// Tu mascota durmiendo, para el día de descanso
class RestingPet extends StatefulWidget {
  final int weeklyStreak;

  const RestingPet({super.key, required this.weeklyStreak});

  @override
  State<RestingPet> createState() => _RestingPetState();
}

class _RestingPetState extends State<RestingPet> {
  PetSpecies _species = PetSpecies.osi;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    loadPetSpecies(userId).then((species) {
      if (mounted) setState(() => _species = species);
    });
  }

  @override
  Widget build(BuildContext context) => MascotIllustration(
        species: _species,
        stage: petStage(widget.weeklyStreak),
        mood: MascotMood.asleep,
        size: 112,
        animate: false,
        semanticLabel: '${petSpeciesNames[_species]} durmiendo',
      );
}

// Lo elegido en "Entrenar otra cosa": una rutina, las plantillas o un entreno vacío
class OtherChoice {
  final Workout? workout;
  final bool templates;

  const OtherChoice({this.workout, this.templates = false});
}

Future<OtherChoice?> askOtherWorkout(BuildContext context, List<Workout> workouts) {
  return showKitSheet<OtherChoice>(
    context,
    title: 'Entrenar otra cosa',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final w in workouts)
          KitRow(
            title: w.name,
            leading: w.exercises.isEmpty ? null : _Thumb(workout: w),
            subtitle: w.exercises.isEmpty
                ? 'Sin ejercicios todavía'
                : '${w.exercises.length} ${w.exercises.length == 1 ? 'ejercicio' : 'ejercicios'}, unos ${estimatedMinutes(w)} min',
            trailing: w.exercises.isEmpty ? null : const Icon(Icons.chevron_right),
            onTap: w.exercises.isEmpty ? null : () => Navigator.of(sheet).pop(OtherChoice(workout: w)),
          ),
        KitRow(leading: const Icon(Icons.list), title: 'Una rutina hecha', subtitle: 'Copia una plantilla', trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(sheet).pop(const OtherChoice(templates: true))),
        KitRow(leading: const Icon(Icons.add), title: 'Entreno vacío', subtitle: 'Añades los ejercicios sobre la marcha', trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(sheet).pop(const OtherChoice()), last: true),
      ],
    ),
  );
}
