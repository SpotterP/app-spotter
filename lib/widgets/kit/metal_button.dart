import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'metal_surface.dart';
import 'pressable.dart';

// dark es el botón oscuro con letra de acento, para ir sobre oro
enum MetalButtonKind { steel, gold, dark, text, danger }

// El fondo y la tinta de cada tipo de botón
(BoxDecoration?, Color, Metal?) _look(BuildContext context, MetalButtonKind kind, BorderRadius shape) {
  final p = context.palette;
  switch (kind) {
    case MetalButtonKind.steel:
      return (metalDecoration(context, Metal.steel, borderRadius: shape), onMetal(context, Metal.steel), Metal.steel);
    case MetalButtonKind.gold:
      final decoration = metalDecoration(context, Metal.gold, borderRadius: shape).copyWith(gradient: p.buttonGradient);
      return (decoration, onMetal(context, Metal.gold), Metal.gold);
    case MetalButtonKind.dark:
      final night = p.brightness == Brightness.dark ? p : p.oppositeBrightness;
      final decoration = BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [night.buttonAltTop, night.bg],
        ),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 18, offset: Offset(0, 10), spreadRadius: -12)],
      );
      return (decoration, night.accent, Metal.plain);
    case MetalButtonKind.text:
      return (null, p.inkMuted, null);
    case MetalButtonKind.danger:
      return (null, p.danger, null);
  }
}

Widget _face(BoxDecoration? decoration, Metal? bevel, BorderRadius shape, Widget child) {
  if (decoration == null) return child;
  return DecoratedBox(
    decoration: decoration,
    child: MetalBevel(metal: bevel!, borderRadius: shape, child: child),
  );
}

Widget _spinner(Color color) =>
    SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: color));

class MetalButton extends StatelessWidget {
  const MetalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = MetalButtonKind.steel,
    this.icon,
    this.trailing,
    this.expand = true,
    this.height = 52,
    this.fontSize = 16,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final MetalButtonKind kind;
  final IconData? icon;
  final Widget? trailing;
  // Ocupa todo el ancho
  final bool expand;
  // Alto mínimo: crece si la letra es grande
  final double height;
  final double fontSize;
  // Muestra que está trabajando y no deja volver a pulsar
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(99);
    final (decoration, ink, bevel) = _look(context, kind, shape);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy) ...[_spinner(ink), const SizedBox(width: 9)]
        else if (icon != null) ...[Icon(icon, size: fontSize + 4, color: ink), const SizedBox(width: 9)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: fontSize, fontWeight: FontWeight.w700, color: ink, height: 1.2),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 9),
          IconTheme.merge(
            data: IconThemeData(color: ink),
            child: DefaultTextStyle.merge(style: TextStyle(color: ink, fontWeight: FontWeight.w700), child: trailing!),
          ),
        ],
      ],
    );

    return Opacity(
      opacity: onPressed == null && !busy ? 0.38 : 1,
      child: Pressable(
        onTap: busy ? null : onPressed,
        borderRadius: shape,
        child: _face(
          decoration,
          bevel,
          shape,
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: height, minWidth: expand ? double.infinity : 44),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6), child: content),
          ),
        ),
      ),
    );
  }
}

class RoundMetalButton extends StatelessWidget {
  const RoundMetalButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 54,
    this.iconSize,
    this.kind = MetalButtonKind.steel,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double? iconSize;
  final MetalButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(size);
    final (decoration, ink, bevel) = _look(context, kind, shape);
    // Aunque el círculo sea pequeño, la zona de toque es de 44 como poco
    final touch = size < 44 ? 44.0 : size;
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Opacity(
        opacity: onPressed == null ? 0.38 : 1,
        child: Pressable(
          onTap: onPressed,
          semanticLabel: tooltip,
          borderRadius: shape,
          child: SizedBox.square(
            dimension: touch,
            child: Center(
              child: _face(
                decoration,
                bevel,
                shape,
                SizedBox.square(dimension: size, child: Icon(icon, size: iconSize ?? size * 0.44, color: ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
