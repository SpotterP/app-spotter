import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'pressable.dart';

// Los materiales: liso (información), acero (lo que se toca), oro (lo que toca ahora),
// cromo (ya hecho, elegido o conseguido) y hueco hundido
enum Metal { plain, steel, gold, chrome, well }

// El cromo pulido: plata con tinta oscura sobre los temas oscuros y grafito con tinta clara sobre
// los claros, para que destaque igual en los dos
(List<Color>, Color) _chrome(AppPalette p) {
  if (p.brightness == Brightness.dark) {
    final s = p.oppositeBrightness;
    return ([s.surface, Color.lerp(s.border, s.borderStrong, 0.2)!, Color.lerp(s.surfaceRaised, s.border, 0.5)!], s.ink);
  }
  if (p.theme == VisualTheme.cromo) {
    return (const [Color(0xFF444952), Color(0xFF17191E), Color(0xFF2A2D34)], Colors.white);
  }
  final s = p.oppositeBrightness;
  return ([Color.lerp(s.surfaceRaised, s.borderStrong, 0.3)!, s.bg, s.surfaceRaised], s.ink);
}

// La placa grande de oro (las tarjetas); los botones de oro usan el degradado de botón
LinearGradient _plate(AppPalette p) => LinearGradient(
      // 168 grados del prototipo: casi vertical, sea cual sea el ancho de la pieza
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      transform: const GradientRotation(-12 * math.pi / 180),
      colors: p.theme == VisualTheme.cromo
          ? const [Color(0xFFFFE257), Color(0xFFFFD012), Color(0xFFF5C200), Color(0xFFFFD012)]
          : [Color.lerp(p.accent, p.buttonTop, 0.7)!, p.accent, Color.lerp(p.accent, p.buttonMid, 0.5)!, p.accent],
      stops: const [0, 0.34, 0.72, 1],
    );

LinearGradient _vertical(List<Color> colors, [List<double>? stops]) =>
    LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops);

// Color, degradado, borde y sombra de cada material. El brillo del canto lo pinta MetalBevel
BoxDecoration metalDecoration(BuildContext context, Metal metal, {BorderRadius? borderRadius, double radius = 24}) {
  final p = context.palette;
  final shape = borderRadius ?? BorderRadius.circular(radius);
  final edge = Border.all(color: p.cardEdge);

  switch (metal) {
    case Metal.plain:
      return BoxDecoration(borderRadius: shape, gradient: p.cardGradient, border: edge, boxShadow: p.cardShadows);
    case Metal.steel:
      return BoxDecoration(borderRadius: shape, gradient: _vertical([p.buttonAltTop, p.buttonAltBottom]), border: edge);
    case Metal.gold:
      final glow = p.accentGlow.isEmpty ? p.buttonBottom : p.accentGlow.first.color.withValues(alpha: 1);
      return BoxDecoration(
        borderRadius: shape,
        gradient: _plate(p),
        boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.55), blurRadius: 28, offset: const Offset(0, 14), spreadRadius: -14)],
      );
    case Metal.chrome:
      return BoxDecoration(
        borderRadius: shape,
        gradient: _vertical(_chrome(p).$1, const [0, 0.6, 1]),
        boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -10)],
      );
    case Metal.well:
      final base = p.brightness == Brightness.dark
          ? Color.lerp(p.surface, p.bg, 0.5)!
          : Color.lerp(p.surfaceRaised, p.border, 0.6)!;
      return BoxDecoration(
        borderRadius: shape,
        // Un poco más oscuro arriba, como una sombra por dentro
        gradient: _vertical([Color.alphaBlend(const Color(0x1A000000), base), base, base], const [0, 0.3, 1]),
        border: Border.all(color: p.border),
      );
  }
}

// La tinta que se lee encima de cada material
Color onMetal(BuildContext context, Metal metal) => switch (metal) {
      Metal.gold => context.palette.onButton,
      Metal.chrome => _chrome(context.palette).$2,
      _ => context.palette.ink,
    };

// El brillo de un píxel del canto (y la sombra de abajo en el oro), siguiendo la curva
class MetalBevel extends StatelessWidget {
  const MetalBevel({super.key, required this.metal, required this.borderRadius, required this.child});

  final Metal metal;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color top, Color? bottom) = switch (metal) {
      Metal.plain || Metal.steel => (p.bevelLight, null),
      Metal.gold => (const Color(0xBFFFFFFF), Color.lerp(p.buttonBottom, Colors.black, 0.5)!.withValues(alpha: 0.4)),
      Metal.chrome => (p.brightness == Brightness.dark ? const Color(0xCCFFFFFF) : const Color(0x66FFFFFF), null),
      Metal.well => (const Color(0x29000000), null),
    };
    return CustomPaint(foregroundPainter: _BevelPainter(borderRadius, top, bottom), child: child);
  }
}

class _BevelPainter extends CustomPainter {
  const _BevelPainter(this.radius, this.top, this.bottom);

  final BorderRadius radius;
  final Color top;
  final Color? bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = radius.toRRect(Offset.zero & size).scaleRadii().deflate(1);
    void line(Color color, double dy) {
      final path = Path.combine(
        PathOperation.difference,
        Path()..addRRect(inner),
        Path()..addRRect(inner.shift(Offset(0, dy))),
      );
      canvas.drawPath(path, Paint()..color = color);
    }

    line(top, 1);
    if (bottom != null) line(bottom!, -1);
  }

  @override
  bool shouldRepaint(_BevelPainter old) => old.radius != radius || old.top != top || old.bottom != bottom;
}

// Un trozo de metal con su contenido; con onTap se puede pulsar
class MetalSurface extends StatelessWidget {
  const MetalSurface({
    super.key,
    required this.metal,
    required this.child,
    this.radius = 24,
    this.borderRadius,
    this.padding,
    this.margin,
    this.onTap,
    this.semanticLabel,
  });

  final Metal metal;
  final Widget child;
  final double radius;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final shape = borderRadius ?? BorderRadius.circular(radius);
    final ink = onMetal(context, metal);
    Widget surface = DecoratedBox(
      decoration: metalDecoration(context, metal, borderRadius: shape),
      child: MetalBevel(
        metal: metal,
        borderRadius: shape,
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: IconTheme.merge(
            data: IconThemeData(color: ink),
            child: DefaultTextStyle.merge(style: TextStyle(color: ink), child: child),
          ),
        ),
      ),
    );

    if (onTap != null) {
      surface = Pressable(onTap: onTap, semanticLabel: semanticLabel, borderRadius: shape, child: surface);
    } else if (semanticLabel != null) {
      surface = Semantics(container: true, label: semanticLabel, child: surface);
    }
    return margin == null ? surface : Padding(padding: margin!, child: surface);
  }
}
