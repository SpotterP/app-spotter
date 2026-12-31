import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import 'chrome_card.dart';
import 'chrome_scaffold.dart';
import 'tactile_press.dart';

// La tarjeta "Hoy toca" de Entrenar: la rutina asignada a hoy con sus tres primeros ejercicios y un único botón
// amarillo para empezarla. Sin rutina hoy lo dice y el botón empieza un entrenamiento vacío.
// Lleva el trato luminoso de Spotter (borde y halo en #FFD012) y una entrada suave de
// fundido + subida; con `MediaQuery.disableAnimationsOf` la entrada se salta.
class TodayCard extends StatelessWidget {
  // La rutina de hoy, o null si hoy no toca ninguna
  final Workout? workout;
  // Se llama con la rutina de hoy, o con null para un entrenamiento vacío
  final ValueChanged<Workout?> onStart;

  const TodayCard({super.key, required this.workout, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final w = workout;
    final accent = context.palette.accent;

    return _Entrance(
      child: Container(
        // Halo suave del amarillo Spotter alrededor de la tarjeta: en oscuro se lee como
        // brillo y en claro como un halo cálido sutil
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: 0.16), blurRadius: 20, spreadRadius: -4),
          ],
        ),
        // La chapa Cromo, con el borde amarillo: es la tarjeta de hoy
        child: ChromeCard(
          borderColor: accent.withValues(alpha: 0.55),
          borderWidth: 1.2,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: w == null ? _rest(context) : _routine(context, w),
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.today, size: 13, color: scheme.primary),
          const SizedBox(width: 6),
          // El aviso de hoy, con el peso y el aire del diseño
          Text('Hoy toca', style: AppTheme.section(context, size: 11, color: scheme.primary)),
        ],
      ),
    );
  }

  Widget _routine(BuildContext context, Workout w) {
    final scheme = Theme.of(context).colorScheme;
    final series = w.exercises.fold<int>(0, (sum, e) => sum + e.sets);
    final more = w.exercises.length - 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _chip(context),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${w.exercises.length} ${w.exercises.length == 1 ? 'ejercicio' : 'ejercicios'} · $series series',
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // El nombre de la rutina como cifra: Spotter Display, grande y apretada
        Text(w.name.toUpperCase(), style: AppTheme.figure(context, size: 30)),
        const SizedBox(height: 10),
        const ChromeHairline(),
        for (final e in w.exercises.take(3))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(e.exercise.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text('${e.sets} × ${e.reps}', style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                const ChromeHairline(),
              ],
            ),
          ),
        if (more > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('y $more ${more == 1 ? 'ejercicio' : 'ejercicios'} más', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          // El feedback táctil va dentro del botón: TactilePress sin callbacks no le roba el tap
          child: TactilePress(
            child: FilledButton.icon(onPressed: () => onStart(w), icon: const Icon(Icons.play_arrow_outlined), label: Text('Empezar ${w.name}')),
          ),
        ),
        // El entrenamiento vacío sigue a mano, pero sin competir con el botón amarillo
        Center(child: TextButton(onPressed: () => onStart(null), child: const Text('Empezar entrenamiento vacío'))),
      ],
    );
  }

  Widget _rest(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chip(context),
        const SizedBox(height: 14),
        Text('Hoy no toca ninguna rutina', style: AppTheme.figure(context, size: 24)),
        const SizedBox(height: 6),
        Text('Descansa, o apunta un entrenamiento libre.', style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: TactilePress(
            child: FilledButton.icon(onPressed: () => onStart(null), icon: const Icon(Icons.add), label: const Text('Empezar entrenamiento vacío')),
          ),
        ),
      ],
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
      // Sin animaciones: la tarjeta se muestra directa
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