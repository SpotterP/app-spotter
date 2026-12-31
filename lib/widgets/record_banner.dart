import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/training.dart';
import '../theme/app_palette.dart';

// El récord de este entrenamiento frente a la última vez: la serie de más peso (a igualdad, más repeticiones)
// que supera el mejor peso de la última vez del mismo ejercicio. Es un aviso al momento: el récord de verdad
// lo calcula el servidor al guardar. Sin historial de un ejercicio no se compara y el calentamiento no cuenta.
// Si hay varios ejercicios con récord, sale el último en orden. null si no hay ninguno.
NewRecord? sessionRecord(List<ActiveExercise> exercises, Map<String, List<SessionSet>> lastTime) {
  NewRecord? result;

  for (final e in exercises) {
    final last = lastTime[e.exercise.id];
    if (last == null || last.isEmpty) continue;

    final previousBest = last.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
    ActiveSet? best;
    for (final s in e.sets) {
      if (s.type == 'WARMUP' || s.weight <= previousBest) continue;
      if (best == null || s.weight > best.weight || (s.weight == best.weight && s.reps > best.reps)) best = s;
    }
    if (best != null) result = NewRecord(name: e.exercise.displayName(), reps: best.reps, weight: best.weight);
  }
  return result;
}

// El aviso "Nuevo récord · Sentadilla 80 kg × 8", con una cruz para quitarlo.
// Entra deslizando desde arriba con un rebote elástico y un barrido de brillo
// dorado que pasa una sola vez: cuando termina no queda nada en movimiento.
class RecordBanner extends StatefulWidget {
  final NewRecord record;
  final VoidCallback onClose;

  const RecordBanner({super.key, required this.record, required this.onClose});

  // El texto del aviso. También sirve para saber si es el mismo aviso que ya se cerró
  static String textFor(NewRecord record) => 'Nuevo récord · ${record.name} ${formatWeight(record.weight)} kg × ${record.reps}';

  @override
  State<RecordBanner> createState() => _RecordBannerState();
}

class _RecordBannerState extends State<RecordBanner> with SingleTickerProviderStateMixin {
  // Una sola pasada: la entrada dura 320 ms y después el brillo cruza el aviso
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1120),
  );
  late final Animation<double> _entrance = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.29, curve: Curves.easeOutBack),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.22, curve: Curves.easeOut),
  );
  late final Animation<double> _shimmer = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.16, 0.85, curve: Curves.easeInOut),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Con "menos movimiento" el aviso ya sale colocado y sin brillo
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = palette.brightness == Brightness.dark;
    final text = Theme.of(context).colorScheme.onSurface;

    return SlideTransition(
      // Cae desde arriba con un rebote corto. El recorrido es corto a propósito: el
      // aviso tiene que seguir siendo tocable mientras entra (el botón de cerrar
      // queda dentro de su caja y el primer toque no se pierde).
      position: Tween<Offset>(begin: const Offset(0, -0.16), end: Offset.zero).animate(_entrance),
      child: FadeTransition(
        opacity: _fade,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.only(left: 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: dark ? palette.accentTint : palette.accent.withValues(alpha: 0.18),
            border: Border.all(color: palette.accent.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: CustomPaint(
            foregroundPainter: _GoldShimmerPainter(progress: _shimmer, color: palette.accent),
            child: Row(
              children: [
                Icon(Icons.military_tech, color: palette.accent),
                const SizedBox(width: 10),
                Expanded(child: Text(RecordBanner.textFor(widget.record), style: TextStyle(fontWeight: FontWeight.w600, color: text))),
                IconButton(icon: const Icon(Icons.close, size: 20), tooltip: 'Cerrar aviso', onPressed: widget.onClose),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Barrido diagonal de brillo metálico sobre el aviso. Solo pinta mientras cruza:
// al acabar la animación no queda nada que pintar ni que refrescar.
class _GoldShimmerPainter extends CustomPainter {
  final Animation<double> progress;
  final Color color;

  // Se repinta con la animación, sin reconstruir widgets
  _GoldShimmerPainter({required this.progress, required this.color}) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;

    final bandWidth = size.height * 1.5;
    final slant = size.height * 0.9;
    // De fuera a fuera, para que la franja entre y salga del aviso
    final left = -bandWidth - slant + (size.width + bandWidth + slant * 2) * t;
    final band = Path()
      ..moveTo(left, size.height)
      ..lineTo(left + slant, 0)
      ..lineTo(left + slant + bandWidth, 0)
      ..lineTo(left + bandWidth, size.height)
      ..close();

    final rect = Rect.fromLTWH(left, 0, bandWidth + slant, size.height);
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0),
            color.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.75),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.42, 0.55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GoldShimmerPainter old) => old.progress != progress || old.color != color;
}
