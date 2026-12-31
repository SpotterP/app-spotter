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
  const TrainingBar({super.key});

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
        if (draft == null || draft.userId != userId) return const SizedBox.shrink();

        final progress = TrainingProgress(draft.exercises);
        // El ejercicio que toca o, si ya están todos hechos, el último
        final exercise = progress.current ?? (draft.exercises.isEmpty ? null : draft.exercises.last);

        final name = exercise?.exercise.displayName() ?? 'Sin ejercicios todavía';
        final doneSets = progress.doneSets;
        final plannedSets = progress.plannedSets;
        final ratio = plannedSets > 0 ? (doneSets / plannedSets).clamp(0.0, 1.0) : 0.0;
        final progressText = plannedSets > 0 ? '$doneSets/$plannedSets series' : '${draft.exercises.length} ej.';

        // La píldora va siempre oscura: se usa la variante oscura de la paleta del tema activo
        final palette = context.palette;
        final darkPalette = palette.brightness == Brightness.dark ? palette : palette.oppositeBrightness;

        // Píldora oscura flotante estilo Live Activity, separada de las pestañas
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Material(
            color: darkPalette.surface,
            elevation: 6,
            shadowColor: Colors.black.withValues(alpha: 0.45),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: darkPalette.border),
            ),
            child: InkWell(
              onTap: () => _open(draft),
              excludeFromSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 4, 6),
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
                                  _LiveEqualizer(animate: !disableAnimations),
                                  const SizedBox(width: 12),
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
                                              Text(
                                                'Entrenamiento ',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: darkPalette.ink,
                                                ),
                                              ),
                                              ElapsedTime(
                                                since: draft.startedAt,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: darkPalette.accent,
                                                  fontFeatures: const [FontFeature.tabularFigures()],
                                                ),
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
                                              Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: darkPalette.inkMuted,
                                                ),
                                              ),
                                              Text(
                                                ' · ',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: darkPalette.inkMuted,
                                                ),
                                              ),
                                              Text(
                                                progressText,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: darkPalette.inkMuted,
                                                  fontFeatures: const [FontFeature.tabularFigures()],
                                                ),
                                              ),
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
                                backgroundColor: darkPalette.accent,
                                foregroundColor: darkPalette.onAccent,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                minimumSize: const Size(0, 36),
                                shape: const StadiumBorder(),
                              ),
                              onPressed: () => _open(draft),
                              child: const Text('Volver'),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: darkPalette.danger),
                          tooltip: 'Descartar entrenamiento',
                          onPressed: _discard,
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    key: const ValueKey('training_bar_progress'),
                    value: ratio,
                    minHeight: 2.5,
                    backgroundColor: darkPalette.border,
                    color: darkPalette.accent,
                  ),
                ],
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

  const _LiveEqualizer({required this.animate});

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
                color: context.palette.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
