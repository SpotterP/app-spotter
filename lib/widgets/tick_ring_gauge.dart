import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// Limita el progreso al rango 0..1 y trata NaN o infinitos de forma segura.
double clampRingValue(double value) {
  if (value.isNaN) return 0.0;
  return value.clamp(0.0, 1.0);
}

// Indicador circular con escala graduada de ticks, arco de progreso suave con degradado,
// punto luminoso en el extremo y KPI centrado en Spotter Display tabular.
class TickRingGauge extends StatelessWidget {
  final double value;
  final String valueText;
  final String? subtitle;
  final double size;
  final double strokeWidth;
  final int tickCount;
  final double tickLength;
  final Color? progressColor;
  final Color? trackColor;
  final TextStyle? valueStyle;
  final TextStyle? subtitleStyle;
  final String? semanticsLabel;
  final Duration duration;

  const TickRingGauge({
    super.key,
    required this.value,
    required this.valueText,
    this.subtitle,
    this.size = 180,
    this.strokeWidth = 10,
    this.tickCount = 48,
    this.tickLength = 6,
    this.progressColor,
    this.trackColor,
    this.valueStyle,
    this.subtitleStyle,
    this.semanticsLabel,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final clamped = clampRingValue(value);
    final activeColor = progressColor ?? AppColors.spot;
    final baseTrackColor = trackColor ?? (dark ? AppColors.darkBorder : AppColors.lightBorder);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final defaultValueSize = (size * 0.19).clamp(11.0, 34.0);
    final resolvedValueStyle = (valueStyle ??
            theme.textTheme.headlineMedium ??
            const TextStyle())
        .copyWith(
      fontFamily: 'Spotter Display',
      fontWeight: FontWeight.w700,
      fontSize: valueStyle?.fontSize ?? defaultValueSize,
      height: 1.05,
      color: valueStyle?.color ?? theme.colorScheme.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final resolvedSubtitleStyle = (subtitleStyle ?? theme.textTheme.bodySmall)?.copyWith(
      color: subtitleStyle?.color ?? theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final innerPadding = tickLength + strokeWidth + 8;

    Widget buildGauge(double progress) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _TickRingPainter(
              progress: progress,
              strokeWidth: strokeWidth,
              tickCount: tickCount,
              tickLength: tickLength,
              progressColor: activeColor,
              trackColor: baseTrackColor,
            ),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(innerPadding.clamp(6.0, size * 0.28)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(valueText, style: resolvedValueStyle, maxLines: 1),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(subtitle!, style: resolvedSubtitleStyle, maxLines: 1),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );

    final gauge = disableAnimations
        ? buildGauge(clamped)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) => buildGauge(animatedValue),
          );

    if (semanticsLabel != null) {
      return Semantics(
        label: semanticsLabel,
        excludeSemantics: true,
        child: gauge,
      );
    }
    return gauge;
  }
}

class _TickRingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final int tickCount;
  final double tickLength;
  final Color progressColor;
  final Color trackColor;

  _TickRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.tickCount,
    required this.tickLength,
    required this.progressColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    const startAngle = -math.pi / 2;
    final clamped = clampRingValue(progress);

    // 1. Escala radial graduada de ticks alrededor del perímetro
    if (tickCount > 0 && tickLength > 0) {
      final tickPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      final majorStep = math.max(1, tickCount ~/ 12);
      for (var i = 0; i < tickCount; i++) {
        final fraction = i / tickCount;
        final angle = startAngle + (2 * math.pi * fraction);
        final isMajor = i % majorStep == 0;
        final isActive = clamped > 0 && fraction <= clamped;
        final len = isMajor ? tickLength : tickLength * 0.6;
        final outerPoint = Offset(
          center.dx + outerRadius * math.cos(angle),
          center.dy + outerRadius * math.sin(angle),
        );
        final innerPoint = Offset(
          center.dx + (outerRadius - len) * math.cos(angle),
          center.dy + (outerRadius - len) * math.sin(angle),
        );

        tickPaint.strokeWidth = isMajor ? 1.8 : 1.2;
        if (isActive) {
          tickPaint.color = progressColor.withValues(alpha: isMajor ? 0.92 : 0.62);
        } else {
          tickPaint.color = trackColor.withValues(alpha: isMajor ? 0.85 : 0.5);
        }
        canvas.drawLine(innerPoint, outerPoint, tickPaint);
      }
    }

    // 2. Pista circular interior
    final gap = tickLength > 0 ? 4.0 : 0.0;
    final arcRadius = math.max(1.0, outerRadius - tickLength - gap - strokeWidth / 2);
    final rect = Rect.fromCircle(center: center, radius: arcRadius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor.withValues(alpha: 0.55);

    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    if (clamped <= 0) return;

    // 3. Arco de progreso con degradado sutil
    final sweepAngle = 2 * math.pi * clamped;
    final startColor = Color.lerp(progressColor, trackColor, 0.22) ?? progressColor;
    final gradientEndStop = clamped.clamp(0.02, 1.0);

    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [startColor, progressColor, progressColor],
        stops: [0.0, gradientEndStop, 1.0],
        transform: const GradientRotation(startAngle),
      ).createShader(rect);

    canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);

    // 4. Punto luminoso en el extremo del arco
    final endAngle = startAngle + sweepAngle;
    final dotCenter = Offset(
      center.dx + arcRadius * math.cos(endAngle),
      center.dy + arcRadius * math.sin(endAngle),
    );
    final haloRadius = strokeWidth * 0.72;
    final coreRadius = strokeWidth * 0.34;

    canvas.drawCircle(
      dotCenter,
      haloRadius,
      Paint()..color = progressColor.withValues(alpha: 0.30),
    );
    canvas.drawCircle(
      dotCenter,
      coreRadius,
      Paint()..color = Color.lerp(progressColor, Colors.white, 0.28) ?? progressColor,
    );
    canvas.drawCircle(
      dotCenter,
      coreRadius * 0.45,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_TickRingPainter old) =>
      old.progress != progress ||
      old.strokeWidth != strokeWidth ||
      old.tickCount != tickCount ||
      old.tickLength != tickLength ||
      old.progressColor != progressColor ||
      old.trackColor != trackColor;
}
