import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/training.dart';
import '../models/training_draft.dart';
import '../providers/auth_provider.dart';
import '../screens/training_session_screen.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import 'elapsed_time.dart';

// La barra del entrenamiento minimizado (o que quedó a medias): cuánto lleva y el ejercicio que toca.
// Al pulsarla se vuelve al entreno; la papelera lo descarta. Sin entreno a medias no ocupa nada.
class TrainingBar extends StatefulWidget {
  // En Entrenar ya está el bloque "Seguir": la píldora no se pinta, pero sigue cargando el entreno
  final bool hidden;

  const TrainingBar({super.key, this.hidden = false});

  @override
  State<TrainingBar> createState() => _TrainingBarState();
}

class _TrainingBarState extends State<TrainingBar> {
  @override
  void initState() {
    super.initState();
    // Si la app se cerró a medias, el entreno está guardado en el móvil
    final userId = context.read<AuthProvider>().user?.id;
    if (userId != null) TrainingDraftStore.load(userId);
  }

  void _open(TrainingDraft draft) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
  }

  // Pide confirmación y, si acepta, borra el entreno
  Future<void> _discard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Descartar entrenamiento'),
        content: const Text('Se perderá lo que habías apuntado. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Volver')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Descartar')),
        ],
      ),
    );

    if (confirmed == true) {
      UsageTracker.instance.workoutDiscarded();
      await TrainingDraftStore.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().user?.id;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return ValueListenableBuilder<TrainingDraft?>(
      valueListenable: TrainingDraftStore.current,
      builder: (context, draft, _) {
        if (widget.hidden || draft == null || draft.userId != userId) return const SizedBox.shrink();

        final progress = TrainingProgress(draft.exercises);
        // El ejercicio que toca o, si ya están todos hechos, el último
        final exercise = progress.current ?? (draft.exercises.isEmpty ? null : draft.exercises.last);

        final name = exercise?.exercise.displayName() ?? 'Sin ejercicios todavía';
        final doneSets = progress.doneSets;
        final plannedSets = progress.plannedSets;
        final ratio = plannedSets > 0 ? (doneSets / plannedSets).clamp(0.0, 1.0) : 0.0;
        final progressText = plannedSets > 0 ? '$doneSets/$plannedSets series' : '${draft.exercises.length} ej.';

        final palette = context.palette;
        // La píldora es de oro: lo que toca ahora. La tinta es la del botón principal
        final ink = palette.onButton;
        final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: ink);
        final strong = Theme.of(context).textTheme.bodyMedium?.copyWith(color: ink, fontWeight: FontWeight.w700);

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [palette.buttonTop, palette.buttonMid, palette.buttonBottom],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: palette.accentGlow,
            ),
            child: Material(
              type: MaterialType.transparency,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(28),
              child: InkWell(
                onTap: () => _open(draft),
                excludeFromSemantics: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 4, 6, 2),
                      child: Row(
                        children: [
                          Expanded(
                            // Sin el tiempo en la etiqueta: al ser una región en vivo se leería cada segundo
                            child: Semantics(
                              container: true,
                              button: true,
                              liveRegion: true,
                              excludeSemantics: true,
                              label: 'Entrenamiento en curso. $name. Volver al entrenamiento',
                              onTap: () => _open(draft),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 48),
                                child: Row(
                                  children: [
                                    _LiveEqualizer(animate: !disableAnimations, color: ink),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // En un móvil estrecho o con la letra grande, se encoge en vez de salirse
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Text('Entrenamiento ', style: strong),
                                                ElapsedTime(
                                                  since: draft.startedAt,
                                                  style: strong?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]) ?? TextStyle(color: ink),
                                                ),
                                              ],
                                            ),
                                          ),
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                                                Text(', $progressText', style: small?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Para el lector de pantalla ya está el botón de la izquierda
                          ExcludeSemantics(
                            child: Tooltip(
                              message: 'Abrir entrenamiento',
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: ink,
                                  foregroundColor: palette.buttonMid,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  minimumSize: const Size(0, 36),
                                  shape: const StadiumBorder(),
                                ).copyWith(
                                  // El backgroundBuilder del tema pinta siempre el degradado del botón
                                  // principal y pisaría este color: aquí se pinta el fondo propio, para
                                  // que el texto contraste con él en los cuatro temas (#349)
                                  backgroundBuilder: (context, states, child) => DecoratedBox(
                                    decoration: ShapeDecoration(shape: const StadiumBorder(), color: ink),
                                    child: child,
                                  ),
                                ),
                                onPressed: () => _open(draft),
                                child: const Text('Volver'),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline, color: ink),
                            tooltip: 'Descartar entrenamiento',
                            onPressed: _discard,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 5),
                      child: LinearProgressIndicator(
                        key: const ValueKey('training_bar_progress'),
                        value: ratio,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(2),
                        backgroundColor: ink.withValues(alpha: 0.18),
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Barras sutiles de actividad estilo Live Activity; estáticas cuando se desactivan las animaciones.
class _LiveEqualizer extends StatefulWidget {
  final bool animate;
  final Color color;

  const _LiveEqualizer({required this.animate, required this.color});

  @override
  State<_LiveEqualizer> createState() => _LiveEqualizerState();
}

class _LiveEqualizerState extends State<_LiveEqualizer> {
  static const List<List<double>> _frames = [
    [7, 15, 10],
    [13, 8, 16],
    [9, 14, 7],
    [15, 11, 13],
  ];

  Timer? _timer;
  int _phase = 0;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _LiveEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (widget.animate) {
      _timer = Timer.periodic(const Duration(milliseconds: 700), (_) {
        if (!mounted) return;
        setState(() => _phase = (_phase + 1) % _frames.length);
      });
    } else {
      _phase = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final heights = _frames[_phase];
    final duration = widget.animate ? const Duration(milliseconds: 350) : Duration.zero;

    return SizedBox(
      key: const ValueKey('training_bar_equalizer'),
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (var i = 0; i < heights.length; i++) ...[
            if (i > 0) const SizedBox(width: 2.5),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeInOut,
              width: 3,
              height: heights[i],
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
