import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// El fondo de pantalla de Spotter: en oscuro, un resplandor radial blanco muy suave arriba a la
// izquierda sobre el negro; en claro, un degradado vertical de blanco azulado a gris.
class ChromeGlow extends StatelessWidget {
  const ChromeGlow({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (!dark) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.screenLightTop, AppColors.screenLightBottom],
          ),
        ),
        child: SizedBox.expand(),
      );
    }

    // El resplandor cae fuera de la esquina para que solo se vea el borde del halo
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.9, -1.05),
          radius: 1.15,
          colors: [AppColors.screenGlow, AppColors.screenGlow.withValues(alpha: 0)],
          stops: const [0, 1],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

// Un Scaffold con el fondo de Spotter detrás del contenido. Se usa en todas las pantallas en vez de
// Scaffold: el resto (la barra de arriba, los botones flotantes, la barra de abajo) es igual.
class ChromeScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool? resizeToAvoidBottomInset;
  final Widget? drawer;
  final bool extendBody;

  const ChromeScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.resizeToAvoidBottomInset,
    this.drawer,
    this.extendBody = false,
  });

  @override
  Widget build(BuildContext context) {
    // El resplandor va detrás del Scaffold entero (barra de arriba incluida) y no se come los toques.
    // Por eso el Scaffold va sin fondo y la barra de arriba es transparente: así el degradado es uno
    // solo, sin el corte que se veía entre la barra y el contenido
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        const IgnorePointer(child: ChromeGlow()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          drawer: drawer,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          floatingActionButton: floatingActionButton,
          bottomNavigationBar: bottomNavigationBar,
          extendBody: extendBody,
          body: body,
        ),
      ],
    );
  }
}

// La línea fina que separa las filas dentro de una tarjeta (hairline del diseño)
class ChromeHairline extends StatelessWidget {
  final double indent;
  final double endIndent;

  const ChromeHairline({super.key, this.indent = 0, this.endIndent = 0});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 1,
      margin: EdgeInsets.only(left: indent, right: endIndent),
      color: dark ? AppColors.hairlineDark : AppColors.hairlineLight,
    );
  }
}
