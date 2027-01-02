import 'package:flutter/material.dart';

import '../models/workout.dart';
import 'home/hero_figure.dart';
import 'kit/kit.dart';

// Minutos aproximados de una rutina: unos 3 por serie, redondeado a 5
int estimatedMinutes(Workout w) {
  final sets = w.exercises.fold<int>(0, (sum, e) => sum + e.sets);
  return (sets * 3 / 5).round() * 5;
}

// El bloque de Entrenar con lo que toca hoy: la única pieza de oro de la pantalla.
// Sin rutina hoy es una tarjeta tranquila de descanso.
class TodayCard extends StatelessWidget {
  // La rutina de hoy, o null si hoy no toca ninguna
  final Workout? workout;
  // Se llama con la rutina de hoy, o con null para un entrenamiento vacío
  final ValueChanged<Workout?> onStart;
  // Lo siguiente que toca, para el día de descanso
  final String? nextText;
  // "Entrenar igualmente" en el día de descanso; sin él se empieza un entreno vacío
  final VoidCallback? onTrainAnyway;
  // "Añadir ejercicios" cuando la rutina de hoy está vacía
  final VoidCallback? onAddExercises;
  // La mascota que duerme en el día de descanso
  final Widget? mascot;

  const TodayCard({
    super.key,
    required this.workout,
    required this.onStart,
    this.nextText,
    this.onTrainAnyway,
    this.onAddExercises,
    this.mascot,
  });

  @override
  Widget build(BuildContext context) {
    final w = workout;
    return _Entrance(child: w == null ? _rest(context) : _routine(context, w));
  }

  Widget _routine(BuildContext context, Workout w) {
    final ink = onMetal(context, Metal.gold);
    final text = Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink);
    final sets = w.exercises.fold<int>(0, (sum, e) => sum + e.sets);
    final more = w.exercises.length - 6;
    // La figura sale si cabe al lado de la lista sin estrecharla
    final wide = MediaQuery.sizeOf(context).width >= 360 && MediaQuery.textScalerOf(context).scale(10) <= 11.5;

    return MetalSurface(
      metal: Metal.gold,
      radius: 32,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // La figura va impresa en el oro, por debajo del texto
          if (wide && w.exercises.isNotEmpty) Positioned(right: -8, top: -6, child: HeroFigure(workout: w)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 236 : double.infinity),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hoy toca', style: text?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(w.name.toUpperCase(), maxLines: 1, style: displayStyle(context, size: 46, color: ink)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      w.exercises.isEmpty
                          ? 'Aún no tiene ejercicios.'
                          : '$sets ${sets == 1 ? 'serie' : 'series'}, unos ${estimatedMinutes(w)} min',
                      style: text,
                    ),
                    if (w.exercises.isNotEmpty) const SizedBox(height: 14),
                    for (final e in w.exercises.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 52),
                              child: Text('${e.sets} × ${e.reps}', style: displayStyle(context, size: 15, color: ink)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(e.exercise.displayName(), maxLines: 2, overflow: TextOverflow.ellipsis, style: text)),
                          ],
                        ),
                      ),
                    if (more > 0)
                      Text('y $more ${more == 1 ? 'ejercicio' : 'ejercicios'} más', style: text),
                  ],
                ),
              ),
          const SizedBox(height: 18),
          if (w.exercises.isEmpty)
            MetalButton(label: 'Añadir ejercicios', icon: Icons.add, kind: MetalButtonKind.dark, onPressed: onAddExercises)
          else
            MetalButton(label: 'Empezar', icon: Icons.play_arrow_rounded, kind: MetalButtonKind.dark, height: 62, onPressed: () => onStart(w)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rest(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    return MetalSurface(
      metal: Metal.plain,
      radius: 32,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hoy no hay rutina', style: muted),
                    const SizedBox(height: 8),
                    Semantics(header: true, child: Text('HOY DESCANSAS', style: displayStyle(context, size: 30))),
                    if (nextText != null) ...[const SizedBox(height: 8), Text(nextText!)],
                  ],
                ),
              ),
              if (mascot != null) ...[const SizedBox(width: 8), mascot!],
            ],
          ),
          const SizedBox(height: 16),
          MetalButton(label: 'Entrenar igualmente', onPressed: onTrainAnyway ?? () => onStart(null)),
        ],
      ),
    );
  }
}

// Entrada de la tarjeta: fundido y subida suave (260 ms, easeOutCubic). Con las animaciones
// reducidas se muestra directa, sin animación.
class _Entrance extends StatefulWidget {
  final Widget child;

  const _Entrance({required this.child});

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final CurvedAnimation _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      key: const Key('today-card-entrance'),
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
