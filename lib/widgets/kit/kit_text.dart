import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

// La letra de los títulos y las cifras (Spotter Display) con el tracking apretado.
// Sin color propio usa la tinta del tema y, en los temas que lo tienen, el halo de las cifras
TextStyle displayStyle(BuildContext context,
    {double size = 31, Color? color, double height = 1, FontWeight weight = FontWeight.w700}) {
  final palette = context.palette;
  return TextStyle(
    fontFamily: 'Spotter Display',
    fontSize: size,
    fontWeight: weight,
    letterSpacing: -size * 0.02,
    height: height,
    color: color ?? palette.ink,
    shadows: color != null || palette.numberGlow.isEmpty ? null : palette.numberGlow,
  );
}

// Si el usuario ha pedido reducir el movimiento, nada se mueve solo
bool reducedMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
