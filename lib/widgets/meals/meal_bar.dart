import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Barra lisa de Comidas: un hueco hundido con relleno cromado.
class MealBar extends StatelessWidget {
  final double value;
  final double height;
  final String semanticsLabel;

  const MealBar({super.key, required this.value, required this.semanticsLabel, this.height = 14});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    final share = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);

    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        height: height,
        foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: context.palette.border)),
        decoration: metalDecoration(context, Metal.well, borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: AnimatedFractionallySizedBox(
          duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          widthFactor: share,
          heightFactor: 1,
          child: DecoratedBox(
            // En claro el relleno es oscuro: la plata no se distinguiría del hueco
            decoration: context.palette.brightness == Brightness.dark
                ? metalDecoration(context, Metal.chrome, borderRadius: radius)
                : BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [context.palette.ink.withValues(alpha: 0.72), context.palette.ink],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
