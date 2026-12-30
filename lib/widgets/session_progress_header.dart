import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/app_colors.dart';
import 'odometer_text.dart';

// Cómo va el entrenamiento: "6 de 18 series" con su barra y, a la derecha, el ejercicio de ahora y los que quedan
class SessionProgressHeader extends StatelessWidget {
  final TrainingProgress progress;

  const SessionProgressHeader({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final current = progress.current;
    final planned = progress.plannedSets;
    final done = progress.doneSets;
    // Los que quedan después del que toca
    final left = progress.pending.length - 1;

    final String now;
    if (current == null) {
      now = '¡Todo hecho! Pulsa Finalizar para guardarlo.';
    } else if (left <= 0) {
      now = 'Ahora: ${current.exercise.displayName()} · es el último';
    } else {
      now = 'Ahora: ${current.exercise.displayName()} · ${left == 1 ? 'queda 1 ejercicio' : 'quedan $left ejercicios'}';
    }

    final fraction = planned == 0 ? 0.0 : (done / planned).clamp(0.0, 1.0).toDouble();
    final percent = (fraction * 100).round();
    final percentStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: scheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '$done', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: ' de '),
                TextSpan(text: '$planned', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: ' series'),
              ])),
              const SizedBox(width: 12),
              Expanded(child: Text(now, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis, style: muted)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _BandedProgressBar(value: fraction)),
              const SizedBox(width: 10),
              // El porcentaje rueda como un cuentakilómetros, con cifras de ancho fijo
              Semantics(
                label: '$percent% de las series hechas',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    OdometerText(key: const ValueKey('session_progress_percent'), value: '$percent', style: percentStyle),
                    Text('%', style: percentStyle),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Barra de progreso con textura (nfyesaf-texture-progress-animations + HealthBufferBar):
// pista en píldora, relleno que crece suave con bandas diagonales sutiles y una
// muesca vertical con halo justo en el borde del relleno.
// Honra `MediaQuery.disableAnimationsOf`: sin animaciones el relleno salta al valor.
class _BandedProgressBar extends StatelessWidget {
  final double value;

  const _BandedProgressBar({required this.value});

  static const double _barHeight = 10;
  // Lo que la muesca sobresale por arriba y por abajo de la pista
  static const double _overhang = 3;
  static const Duration _duration = Duration(milliseconds: 420);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final target = value.isNaN ? 0.0 : value.clamp(0.0, 1.0).toDouble();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final trackColor = (dark ? Colors.white : AppColors.lightInk).withValues(alpha: dark ? 0.10 : 0.08);
    // La muesca tiene que leerse tanto encima del relleno como de la pista: tinta
    // clara en oscuro y oscura en claro, con un halo del amarillo de Spotter.
    final markerColor = dark ? AppColors.darkInk : AppColors.lightInk;

    Widget bar(double fill) => SizedBox(
          key: const ValueKey('session_progress_bar'),
          height: _barHeight + _overhang * 2,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: _overhang,
                height: _barHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: trackColor, borderRadius: BorderRadius.circular(_barHeight / 2)),
                ),
              ),
              // El relleno es el mismo indicador de siempre (valor exacto), pero recortado a la
              // fracción animada: así la barra crece suave en vez de saltar de golpe.
              Positioned(
                left: 0,
                right: 0,
                top: _overhang,
                height: _barHeight,
                child: ExcludeSemantics(
                  child: ClipRect(
                    clipper: _FillClipper(fill),
                    child: LinearProgressIndicator(
                      value: target,
                      minHeight: _barHeight,
                      color: AppColors.spot,
                      backgroundColor: Colors.transparent,
                      borderRadius: BorderRadius.circular(_barHeight / 2),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _BandedFillPainter(
                      fraction: fill,
                      barHeight: _barHeight,
                      top: _overhang,
                      markerColor: markerColor,
                      glowColor: AppColors.spot,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    if (reduce) return bar(target);

    // begin sin poner: el primer fotograma ya sale en su valor y solo anima al cambiar
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: target),
      duration: _duration,
      curve: Curves.easeOutCubic,
      builder: (context, fill, _) => bar(fill),
    );
  }
}

// Recorta el relleno a la fracción animada, de forma que crece desde donde estaba
class _FillClipper extends CustomClipper<Rect> {
  final double fraction;

  const _FillClipper(this.fraction);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(_FillClipper oldClipper) => oldClipper.fraction != fraction;
}

// Bandas diagonales sutiles sobre el relleno y la muesca con halo en su borde
class _BandedFillPainter extends CustomPainter {
  final double fraction;
  final double barHeight;
  final double top;
  final Color markerColor;
  final Color glowColor;

  const _BandedFillPainter({
    required this.fraction,
    required this.barHeight,
    required this.top,
    required this.markerColor,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fillWidth = size.width * fraction.clamp(0.0, 1.0);
    final radius = barHeight / 2;

    if (fillWidth > 0) {
      // Redondo por detrás (el arranque de la píldora) y recto por delante, como en las barras de la referencia
      final fillPath = Path()
        ..addRRect(RRect.fromRectAndCorners(
          Rect.fromLTWH(0, top, fillWidth, barHeight),
          topLeft: Radius.circular(radius),
          bottomLeft: Radius.circular(radius),
        ));
      canvas.save();
      canvas.clipPath(fillPath);

      final slant = barHeight * 0.85;
      for (final band in const [(alpha: 0.10, width: 7.0), (alpha: 0.18, width: 3.0)]) {
        final paint = Paint()..color = Colors.white.withValues(alpha: band.alpha);
        for (double x = -slant; x < fillWidth + slant; x += 16) {
          final path = Path()
            ..moveTo(x, top + barHeight)
            ..lineTo(x + slant, top)
            ..lineTo(x + slant + band.width, top)
            ..lineTo(x + band.width, top + barHeight)
            ..close();
          canvas.drawPath(path, paint);
        }
      }
      canvas.restore();
    }

    // Muesca vertical con halo justo en el borde del relleno
    const markerWidth = 3.0;
    final markerHeight = barHeight + top * 2;
    final maxX = math.max(0.0, size.width - markerWidth);
    final x = (fillWidth - markerWidth / 2).clamp(0.0, maxX).toDouble();
    final marker = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, 0, markerWidth, markerHeight),
      const Radius.circular(markerWidth / 2),
    );
    canvas.drawRRect(
      marker.inflate(2.5),
      Paint()
        ..color = glowColor.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawRRect(marker, Paint()..color = markerColor);
  }

  @override
  bool shouldRepaint(_BandedFillPainter old) =>
      old.fraction != fraction ||
      old.barHeight != barHeight ||
      old.top != top ||
      old.markerColor != markerColor ||
      old.glowColor != glowColor;
}
