import 'package:flutter/material.dart';

import '../services/rest_timer.dart';
import '../theme/app_colors.dart';

// Los ajustes del descanso, arriba del entrenamiento: si está activado y cuánto dura en general.
class RestTimerSettings extends StatelessWidget {
  final RestTimer timer;

  const RestTimerSettings({super.key, required this.timer});

  // Pide un tiempo propio en minutos y segundos
  Future<void> _askCustomTime(BuildContext context) async {
    final chosen = await showDialog<Duration>(context: context, builder: (_) => const _CustomTimeDialog());

    if (chosen != null) timer.select(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) {
        final isCustom = !RestTimer.quickTimes.contains(timer.selected);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Temporizador de descanso', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(timer.autoStart ? 'Arranca al apuntar una serie y avisa al acabar' : 'Desactivado'),
                  value: timer.autoStart,
                  onChanged: timer.setAutoStart,
                ),
                if (timer.autoStart)
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final time in RestTimer.quickTimes)
                        ChoiceChip(label: Text(formatRest(time)), selected: timer.selected == time, onSelected: (_) => timer.select(time)),
                      ChoiceChip(
                        label: Text(isCustom ? formatRest(timer.selected) : 'Otro'),
                        selected: isCustom,
                        onSelected: (_) => _askCustomTime(context),
                      ),
                      TextButton.icon(onPressed: timer.start, icon: const Icon(Icons.timer_outlined), label: const Text('Empezar')),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// La cuenta atrás, fija en la parte de abajo del entrenamiento para tenerla a la vista.
// Solo se ve con un descanso en marcha, en pausa o recién terminado.
class RestTimerPanel extends StatelessWidget {
  final RestTimer timer;

  const RestTimerPanel({super.key, required this.timer});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => timer.state == RestTimerState.idle
          ? const SizedBox.shrink()
          : Card(
              elevation: dark ? 0 : 2,
              color: scheme.surfaceContainer,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: timer.state == RestTimerState.finished ? _finished(context) : _counting(context),
              ),
            ),
    );
  }

  // En marcha o en pausa: escala de ticks graduada, cuenta atrás tabular y controles circulares
  Widget _counting(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paused = timer.state == RestTimerState.paused;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final totalMs = timer.duration.inMilliseconds;
    final progress = totalMs > 0 ? (timer.remaining.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
    final statusText = paused ? 'En pausa' : 'Descansando';
    final formatted = formatRest(timer.remaining);
    final secondaryStyle = TextButton.styleFrom(
      backgroundColor: scheme.surfaceContainerHighest,
      foregroundColor: scheme.onSurface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      minimumSize: const Size(0, 40),
      shape: const StadiumBorder(),
    );
    final adjustStyle = OutlinedButton.styleFrom(
      shape: const CircleBorder(),
      minimumSize: const Size(56, 56),
      padding: EdgeInsets.zero,
      side: BorderSide(color: scheme.outline),
      foregroundColor: scheme.onSurface,
      textStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          excludeSemantics: true,
          label: statusText,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 8,
                color: paused ? scheme.onSurfaceVariant : AppColors.spot,
              ),
              const SizedBox(width: 6),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _RestTickBar(
          progress: progress,
          paused: paused,
          disableAnimations: disableAnimations,
        ),
        const SizedBox(height: 10),
        // Con los botones circulares de los lados se alarga o se acorta el descanso en marcha
        // En un móvil estrecho los botones bajan de línea en vez de salirse
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            OutlinedButton(
              style: adjustStyle,
              onPressed: () => timer.adjust(-RestTimer.step),
              child: const Text('-15 s'),
            ),
            Semantics(
              container: true,
              excludeSemantics: true,
              label: formatted,
              child: Text(
                formatted,
                style: TextStyle(
                  fontFamily: 'Spotter Display',
                  fontSize: 48,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            OutlinedButton(
              style: adjustStyle,
              onPressed: () => timer.adjust(RestTimer.step),
              child: const Text('+15 s'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              style: secondaryStyle,
              onPressed: paused ? timer.resume : timer.pause,
              icon: Icon(paused ? Icons.play_arrow : Icons.pause, size: 18),
              label: Text(paused ? 'Seguir' : 'Pausa'),
            ),
            TextButton.icon(
              style: secondaryStyle,
              onPressed: timer.reset,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Reiniciar'),
            ),
            TextButton.icon(
              style: secondaryStyle.copyWith(
                foregroundColor: WidgetStatePropertyAll(scheme.error),
              ),
              onPressed: timer.cancel,
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Cancelar'),
            ),
          ],
        ),
        // Si el aviso del descanso no puede sonar, se dice aquí mismo: un SnackBar quedaría tapado por el teclado
        if (timer.alertUnavailable) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.notifications_off_outlined, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'El aviso del descanso no puede sonar: pon otra alarma si la necesitas',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // Se ha acabado el tiempo
  Widget _finished(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: AppColors.spot,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 18, color: AppColors.onSpot),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                '¡Descanso terminado!',
                style: TextStyle(
                  fontFamily: 'Spotter Display',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.spot,
                foregroundColor: AppColors.onSpot,
              ),
              onPressed: timer.reset,
              child: Text('Otra vez ${formatRest(timer.duration)}'),
            ),
            TextButton(onPressed: timer.cancel, child: const Text('Cerrar')),
          ],
        ),
      ],
    );
  }
}

// Escala graduada vertical de ticks para visualizar la cuenta atrás con la paleta Spotter
class _RestTickBar extends StatelessWidget {
  final double progress;
  final bool paused;
  final bool disableAnimations;

  const _RestTickBar({
    required this.progress,
    required this.paused,
    required this.disableAnimations,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        height: 36,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.darkBorder),
        ),
        child: CustomPaint(
          key: const ValueKey('rest_timer_tick_bar'),
          painter: _RestTickPainter(
            progress: progress,
            paused: paused,
            showGlow: !disableAnimations && !paused,
          ),
        ),
      ),
    );
  }
}

class _RestTickPainter extends CustomPainter {
  static const int _tickCount = 30;
  final double progress;
  final bool paused;
  final bool showGlow;

  const _RestTickPainter({
    required this.progress,
    required this.paused,
    required this.showGlow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final activeCount = (progress * _tickCount).ceil().clamp(0, _tickCount);
    final step = size.width / (_tickCount - 1);
    final centerY = size.height / 2;
    final activeColor = paused ? AppColors.spot.withValues(alpha: 0.65) : AppColors.spot;
    final inactiveColor = AppColors.darkInkMuted.withValues(alpha: 0.28);

    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;

    for (var i = 0; i < _tickCount; i++) {
      final isMajor = i % 5 == 0;
      final isActive = i < activeCount;
      final isCurrent = activeCount > 0 && i == activeCount - 1;
      final tickHeight = isCurrent
          ? size.height
          : isMajor
              ? size.height * 0.85
              : size.height * 0.52;
      final x = i * step;
      final top = centerY - tickHeight / 2;
      final bottom = centerY + tickHeight / 2;

      if (isCurrent && showGlow) {
        final glowPaint = Paint()
          ..color = AppColors.spot.withValues(alpha: 0.35)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 7.0;
        canvas.drawLine(Offset(x, top), Offset(x, bottom), glowPaint);
      }

      paint
        ..color = isActive ? activeColor : inactiveColor
        ..strokeWidth = isCurrent ? 3.2 : (isMajor ? 2.8 : 2.2);
      canvas.drawLine(Offset(x, top), Offset(x, bottom), paint);
    }
  }

  @override
  bool shouldRepaint(_RestTickPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.paused != paused ||
      oldDelegate.showGlow != showGlow;
}

// Diálogo para escribir un tiempo propio. Tiene sus propios campos de texto, por eso es un StatefulWidget aparte
class _CustomTimeDialog extends StatefulWidget {
  const _CustomTimeDialog();

  @override
  State<_CustomTimeDialog> createState() => _CustomTimeDialogState();
}

class _CustomTimeDialogState extends State<_CustomTimeDialog> {
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  // Si un campo se deja vacío vale 0. Tiene que quedar más de 0 y como mucho 60 minutos
  void _accept() {
    final min = int.tryParse(_minutes.text.trim().isEmpty ? '0' : _minutes.text.trim());
    final sec = int.tryParse(_seconds.text.trim().isEmpty ? '0' : _seconds.text.trim());
    final time = (min == null || sec == null || min < 0 || sec < 0) ? null : Duration(minutes: min, seconds: sec);

    if (time == null || time <= Duration.zero || time > RestTimer.maxTime) {
      setState(() => _error = 'Escribe un tiempo entre 0:01 y 60:00');
      return;
    }
    Navigator.of(context).pop(time);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Otro tiempo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Minutos', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _seconds,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Segundos', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        TextButton(onPressed: _accept, child: const Text('Aceptar')),
      ],
    );
  }
}

// El botón "Descanso: 1:30" de cada ejercicio. Al pulsarlo se puede subir o bajar.
// Si el temporizador está desactivado no sale.
class RestButton extends StatelessWidget {
  final RestTimer timer;
  final String exerciseId;

  const RestButton({super.key, required this.timer, required this.exerciseId});

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: timer,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Descanso entre series'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.remove),
                      tooltip: 'Menos descanso',
                      onPressed: () => timer.adjustFor(exerciseId, -RestTimer.step),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(formatRest(timer.timeFor(exerciseId)), style: Theme.of(context).textTheme.headlineMedium),
                    ),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add),
                      tooltip: 'Más descanso',
                      onPressed: () => timer.adjustFor(exerciseId, RestTimer.step),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => Navigator.of(sheetContext).pop(), child: const Text('Hecho')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => !timer.autoStart
          ? const SizedBox.shrink()
          : OutlinedButton.icon(
              onPressed: () => _open(context),
              icon: const Icon(Icons.timer_outlined, size: 18),
              label: Text('Descanso: ${formatRest(timer.timeFor(exerciseId))}'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
    );
  }
}
