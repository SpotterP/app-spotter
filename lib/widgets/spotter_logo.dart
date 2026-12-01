import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// El logo de Spotter (el mismo SVG que la web). Tiene dos versiones: letras oscuras para el tema
// claro y letras claras para el oscuro. Se elige sola según el tema que se esté usando.
class SpotterLogo extends StatelessWidget {
  final double height;

  const SpotterLogo({super.key, this.height = 40});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SvgPicture.asset(
      dark ? 'assets/logos/spotter-logo-oscuro.svg' : 'assets/logos/spotter-logo-claro.svg',
      height: height,
      semanticsLabel: 'Spotter',
    );
  }
}
