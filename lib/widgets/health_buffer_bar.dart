import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

// Limita el valor al rango 0..1 y trata NaN o infinitos de forma segura,
// igual que el resto de primitivas del diseño (ver clampRingValue).
double clampBufferValue(double value) {
  if (value.isNaN) return 0.0;
  return value.clamp(0.0, 1.0);
}

// Barra de "buffer" al estilo recent.design (l4fdlpj-position-health-screen):
// pista gruesa en píldora con tinte translúcido, relleno en degradado que crece
// suave y una muesca vertical que sobresale por encima y por debajo de la pista,
// justo en el borde del relleno, en un color de alto contraste con un halo sutil.
// Funciona igual en tema claro y oscuro y honra `MediaQuery.disableAnimationsOf`.
class HealthBufferBar extends StatelessWidget {
  final double value;
  final Color? fillColor;
  final Color? trackColor;
  final double height;
  final String? leftCaption;
  final String? rightCaption;
  final String? semanticsLabel;
  final Duration duration;

  const HealthBufferBar({
    super.key,
    required this.value,
    this.fillColor,
    this.trackColor,
    this.height = 14,
    this.leftCaption,
    this.rightCaption,
    this.semanticsLabel,
    this.duration = const Duration(milliseconds: 500),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final dark = theme.brightness == Brightness.dark;
    final clamped = clampBufferValue(value);
    final activeColor = fillColor ?? palette.accent;
    final baseTrackColor = trackColor ??
        (dark ? Colors.white : palette.ink).withValues(alpha: dark ? 0.10 : 0.08);
    // La muesca necesita alto contraste: el acento en oscuro, el texto de acento
    // en claro (el acento vivo no se leería sobre blanco).
    final markerColor = dark ? palette.accent : palette.accentText;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Widget buildBar(double progress) => SizedBox(
          height: height,
          child: CustomPaint(
            size: Size(double.infinity, height),
            painter: _BufferPainter(
              progress: progress,
              height: height,
              fillColor: activeColor,
              trackColor: baseTrackColor,
              markerColor: markerColor,
            ),
          ),
        );

    // Con "menos movimiento" el relleno salta directo al valor, sin animación.
    // En el resto el TweenAnimationBuilder anima desde el valor anterior.
    final bar = disableAnimations
        ? buildBar(clamped)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) => buildBar(animatedValue),
          );

    final content = (leftCaption == null && rightCaption == null)
        ? bar
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bar,
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (leftCaption != null)
                    Text(
                      leftCaption!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (rightCaption != null)
                    Text(
                      rightCaption!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ],
          );

    final percent = (clamped * 100).round();
    return Semantics(
      label: semanticsLabel ?? '$percent%',
      excludeSemantics: true,
      child: content,
    );
  }
}

class _BufferPainter extends CustomPainter {
  final double progress;
  final double height;
  final Color fillColor;
  final Color trackColor;
  final Color markerColor;

  _BufferPainter({
    required this.progress,
    required this.height,
    required this.fillColor,
    required this.trackColor,
    required this.markerColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final clamped = clampBufferValue(progress);
    final radius = height / 2;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, height),
      Radius.circular(radius),
    );

    // 1. Pista en píldora con tinte translúcido.
    canvas.drawRRect(trackRect, Paint()..color = trackColor);

    // 2. Relleno en degradado, con recorte a la píldora para que los bordes
    // queden redondos en los dos extremos.
    if (clamped > 0) {
      final fillWidth = size.width * clamped;
      canvas.save();
      canvas.clipRRect(trackRect);
      final fillRect = Rect.fromLTWH(0, 0, fillWidth, height);
      final startColor = Color.lerp(fillColor, fillColor.withValues(alpha: 0.72), 0.4) ?? fillColor;
      canvas.drawRect(
        fillRect,
        Paint()
          ..shader = LinearGradient(
            colors: [startColor, fillColor],
          ).createShader(fillRect),
      );
      canvas.restore();
    }

    // 3. Muesca vertical que sobresale (height + 6) justo en el borde del
    // relleno, con halo sutil detrás. Con progreso 0 queda al inicio y con 1 al
    // final, siempre dentro del ancho.
    const markerWidth = 3.0;
    final markerHeight = height + 6;
    final x = (size.width * clamped - markerWidth / 2).clamp(0.0, size.width - markerWidth);
    final markerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, (height - markerHeight) / 2, markerWidth, markerHeight),
      const Radius.circular(markerWidth / 2),
    );

    canvas.drawRRect(
      markerRect.inflate(2.5),
      Paint()
        ..color = markerColor.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawRRect(markerRect, Paint()..color = markerColor);
  }

  @override
  bool shouldRepaint(_BufferPainter old) =>
      old.progress != progress ||
      old.height != height ||
      old.fillColor != fillColor ||
      old.trackColor != trackColor ||
      old.markerColor != markerColor;
}