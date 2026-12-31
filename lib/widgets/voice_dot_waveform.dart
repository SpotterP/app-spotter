import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Symmetric dot-matrix audio waveform visualizer rendered with [CustomPainter].
///
/// Pulses smoothly while [active] is true and animations are enabled.
/// Renders a calm static pattern when [active] is false or when
/// [MediaQuery.disableAnimationsOf] is true.
class VoiceDotWaveform extends StatefulWidget {
  final bool active;
  final int columns;
  final int maxRows;
  final double width;
  final double height;
  final Color? color;
  final Color? inactiveColor;
  final String? semanticsLabel;

  const VoiceDotWaveform({
    super.key,
    this.active = true,
    this.columns = 9,
    this.maxRows = 5,
    this.width = 56,
    this.height = 24,
    this.color,
    this.inactiveColor,
    this.semanticsLabel,
  })  : assert(columns > 0),
        assert(maxRows > 0);

  @override
  State<VoiceDotWaveform> createState() => _VoiceDotWaveformState();
}

class _VoiceDotWaveformState extends State<VoiceDotWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool _disableAnimations = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(VoiceDotWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.active && !_disableAnimations) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.color ?? Theme.of(context).colorScheme.primary;
    final mutedColor =
        widget.inactiveColor ?? activeColor.withValues(alpha: 0.2);

    final painter = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          size: Size(widget.width, widget.height),
          painter: VoiceDotWaveformPainter(
            phase: _controller.value,
            active: widget.active,
            columns: widget.columns,
            maxRows: widget.maxRows,
            color: activeColor,
            inactiveColor: mutedColor,
          ),
        );
      },
    );

    final sized = SizedBox(
      width: widget.width,
      height: widget.height,
      child: painter,
    );

    if (widget.semanticsLabel != null) {
      return Semantics(
        label: widget.semanticsLabel,
        image: true,
        child: ExcludeSemantics(child: sized),
      );
    }
    return ExcludeSemantics(child: sized);
  }
}

/// Painter for [VoiceDotWaveform].
class VoiceDotWaveformPainter extends CustomPainter {
  final double phase;
  final bool active;
  final int columns;
  final int maxRows;
  final Color color;
  final Color inactiveColor;

  const VoiceDotWaveformPainter({
    required this.phase,
    required this.active,
    required this.columns,
    required this.maxRows,
    required this.color,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final colStep = columns == 1 ? 0.0 : size.width / (columns + 0.6);
    final rowStep = maxRows == 1 ? 0.0 : size.height / (maxRows + 0.4);
    final radius = math.max(
      1.1,
      math.min(
        colStep == 0 ? size.width * 0.25 : colStep * 0.27,
        rowStep == 0 ? size.height * 0.25 : rowStep * 0.27,
      ),
    );

    final totalW = (columns - 1) * colStep;
    final totalH = (maxRows - 1) * rowStep;
    final startX = (size.width - totalW) / 2;
    final startY = (size.height - totalH) / 2;
    final midCol = (columns - 1) / 2;
    final midRow = (maxRows - 1) / 2;

    final activePaint = Paint()..style = PaintingStyle.fill;
    final inactivePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = inactiveColor;

    for (var col = 0; col < columns; col++) {
      final normDist = midCol == 0 ? 0.0 : (col - midCol).abs() / midCol;
      // Bell-curve envelope: tallest in the center, symmetric toward the edges.
      final envelope = 1.0 - (normDist * normDist * 0.62);

      final wave = active
          ? 0.55 + 0.45 * math.sin((phase * 2 * math.pi) - (normDist * 2.2))
          : 0.45;
      final level = (envelope * wave).clamp(0.18, 1.0);
      final litHalfRows = (level * midRow).round();

      final cx = startX + col * colStep;
      for (var row = 0; row < maxRows; row++) {
        final cy = startY + row * rowStep;
        final rowDist = (row - midRow).abs();
        final isLit = rowDist <= litHalfRows + 0.01;
        if (isLit) {
          final alpha = (0.72 + (1.0 - normDist) * 0.28).clamp(0.0, 1.0);
          activePaint.color = active
              ? color.withValues(alpha: alpha)
              : color.withValues(alpha: alpha * 0.55);
          canvas.drawCircle(Offset(cx, cy), radius, activePaint);
        } else {
          canvas.drawCircle(Offset(cx, cy), radius, inactivePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(VoiceDotWaveformPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.active != active ||
        oldDelegate.columns != columns ||
        oldDelegate.maxRows != maxRows ||
        oldDelegate.color != color ||
        oldDelegate.inactiveColor != inactiveColor;
  }
}
