import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

// Indicador de navegación inspirado en recent.design (u8fpnli-bending-nav-indicator): una pista
// hairline nítida con una curva Bézier que se flexiona hacia fuera alrededor del elemento activo
// (con un halo suave en AppColors.spot) y una onda sutil que se propaga por la pista. Al cambiar
// la selección, la curva se desliza hasta el nuevo elemento con easeOutCubic en [duration].
// Con `MediaQuery.disableAnimationsOf` la curva salta sin animar.
class BendingNavIndicator extends StatefulWidget {
  /// Cuántos elementos (chips, pestañas…) marca la pista.
  final int count;

  /// Índice del elemento activo; la curva se flexiona alrededor de su centro.
  final int selectedIndex;

  /// Horizontal (la pista va a lo ancho, bajo los chips) o vertical (a lo alto, junto a la lista).
  final Axis axis;

  /// Color de la curva activa y de su halo. Por defecto el acento de la paleta.
  final Color? activeColor;

  /// Color del hairline de fondo. Por defecto el borde suave del tema.
  final Color? trackColor;

  /// Cuánto tarda la curva en deslizarse a un nuevo índice.
  final Duration duration;

  /// Opcional: centro de cada elemento como fracción de la pista, en [0, 1]. Sin él los elementos
  /// se reparten a partes iguales; con él la curva se alinea con chips de anchos distintos.
  final List<double>? anchors;

  const BendingNavIndicator({
    super.key,
    required this.count,
    required this.selectedIndex,
    this.axis = Axis.horizontal,
    this.activeColor,
    this.trackColor,
    this.duration = const Duration(milliseconds: 260),
    this.anchors,
  });

  @override
  State<BendingNavIndicator> createState() => _BendingNavIndicatorState();
}

class _BendingNavIndicatorState extends State<BendingNavIndicator> with SingleTickerProviderStateMixin {
  // El controlador anima el viaje de la curva del índice anterior al nuevo: su valor 0..1 se
  // aplica a la curva easeOutCubic del painter. En reposo vale 1.0 (curva ya asentada).
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration)..value = 1.0;
  int _fromIndex;
  int _toIndex;

  _BendingNavIndicatorState()
      : _fromIndex = -1,
        _toIndex = -1;

  @override
  void initState() {
    super.initState();
    _fromIndex = _clamp(widget.selectedIndex);
    _toIndex = _fromIndex;
  }

  @override
  void didUpdateWidget(BendingNavIndicator old) {
    super.didUpdateWidget(old);
    final next = _clamp(widget.selectedIndex);
    if (next == _toIndex) return;

    if (widget.duration == Duration.zero || MediaQuery.disableAnimationsOf(context)) {
      // Sin animaciones: la curva salta directamente al nuevo elemento
      _fromIndex = next;
      _toIndex = next;
      _controller.stop();
      _controller.value = 1.0;
      return;
    }

    // La curva viaja desde donde está ahora (aunque hubiera quedado a mitad de un viaje)
    _fromIndex = _toIndex;
    _toIndex = next;
    _controller.duration = widget.duration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _clamp(int index) => widget.count <= 0 ? 0 : index.clamp(0, widget.count - 1);

  @override
  Widget build(BuildContext context) {
    if (widget.count <= 0) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = widget.axis == Axis.horizontal;
          final fallback = horizontal ? constraints.maxWidth : constraints.maxHeight;
          final track = (fallback.isFinite && fallback > 0) ? fallback : 300.0;
          final size = horizontal
              ? Size(track, BendingNavPainter.extent)
              : Size(BendingNavPainter.extent, track);
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              size: size,
              painter: BendingNavPainter(
                count: widget.count,
                fromIndex: _fromIndex,
                toIndex: _toIndex,
                t: Curves.easeOutCubic.transform(_controller.value),
                axis: widget.axis,
                activeColor: widget.activeColor ?? context.palette.accent,
                trackColor: widget.trackColor ?? scheme.outlineVariant,
                anchors: widget.anchors,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Pinta la pista y la curva que se flexiona. Es pública para que los tests puedan leer
/// [focus] (dónde está la curva como fracción de la pista) sin mirar píxeles.
class BendingNavPainter extends CustomPainter {
  /// Grosor reservado a la pista: hairline + hueco para la flexión y el halo.
  static const extent = 18.0;

  /// Cuánto se flexiona la curva hacia fuera (px).
  static const _amplitude = 9.0;

  final int count;
  final int fromIndex;
  final int toIndex;

  /// Progreso del viaje animado 0..1 (ya con la curva easeOutCubic aplicada).
  final double t;
  final Axis axis;
  final Color activeColor;
  final Color trackColor;
  final List<double>? anchors;

  BendingNavPainter({
    required this.count,
    required this.fromIndex,
    required this.toIndex,
    required this.t,
    required this.axis,
    required this.activeColor,
    required this.trackColor,
    this.anchors,
  });

  /// Centro del elemento [index] como fracción de la pista.
  double positionOf(int index) {
    final i = index.clamp(0, count - 1);
    if (anchors != null && anchors!.length == count) return anchors![i].clamp(0.0, 1.0);
    return (i + 0.5) / count;
  }

  /// Dónde está ahora la curva (fracción de la pista).
  double get focus => positionOf(fromIndex) + (positionOf(toIndex) - positionOf(fromIndex)) * t;

  /// Desplazamiento lateral de la pista en la posición [p] (fracción), en píxeles y hacia fuera.
  /// Un lóbulo principal hacia fuera en el centro activo y una onda pequeña al revés un par de
  /// elementos más adelante, como en la referencia recent.design.
  double _offsetAt(double p) {
    final d = (p - focus) * count; // distancia al activo, en anchos de elemento
    final main = math.exp(-(d * d) / (2 * 0.7 * 0.7));
    final d2 = d - 2.5; // la onda sutil viaja en el sentido del índice creciente
    final ripple = -0.25 * math.exp(-(d2 * d2) / (2 * 0.85 * 0.85));
    return _amplitude * (main + ripple);
  }

  Path _buildPath(double from, double to, double length, double baseline, double outward) {
    final path = Path();
    final samples = ((to - from) * length / 2).ceil().clamp(2, 240);
    for (var i = 0; i <= samples; i++) {
      final p = from + (to - from) * (i / samples);
      final along = p * length;
      final lateral = baseline + outward * _offsetAt(p);
      if (axis == Axis.horizontal) {
        if (i == 0) {
          path.moveTo(along, lateral);
        } else {
          path.lineTo(along, lateral);
        }
      } else {
        if (i == 0) {
          path.moveTo(lateral, along);
        } else {
          path.lineTo(lateral, along);
        }
      }
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final horizontal = axis == Axis.horizontal;
    final length = horizontal ? size.width : size.height;
    // La línea base pegada al contenido (arriba si horizontal, a la derecha si vertical) y la
    // flexión crece hacia fuera: abajo en horizontal, a la izquierda en vertical.
    final baseline = horizontal ? 4.0 : extent - 4.0;
    final outward = horizontal ? 1.0 : -1.0;

    // Pista hairline completa, ya con la onda sutil
    final track = _buildPath(0.0, 1.0, length, baseline, outward);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = trackColor;
    canvas.drawPath(track, trackPaint);

    // Trozo activo en color de marca, con halo difuso detrás
    final half = 1.3 / count;
    final from = (focus - half).clamp(0.0, 1.0);
    final to = (focus + half).clamp(0.0, 1.0);
    final active = _buildPath(from, to, length, baseline, outward);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = activeColor.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(active, glowPaint);

    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = activeColor;
    canvas.drawPath(active, activePaint);
  }

  @override
  bool shouldRepaint(BendingNavPainter old) =>
      old.count != count ||
      old.fromIndex != fromIndex ||
      old.toIndex != toIndex ||
      old.t != t ||
      old.axis != axis ||
      old.activeColor != activeColor ||
      old.trackColor != trackColor ||
      !identical(old.anchors, anchors);
}