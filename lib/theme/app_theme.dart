import 'package:flutter/material.dart';

import 'app_colors.dart';

// Tema de la app con la identidad de Spotter, el mismo para claro y oscuro: solo cambian los colores.
// Las pantallas no ponen colores a mano: cogen los del tema (Theme.of(context).colorScheme), así
// cambian solas al pasar de claro a oscuro.
//
// Aquí viven también los dos textos que se repiten en toda la app y que, puestos igual en cada pantalla,
// son los que le dan el aire del diseño: las cifras (figure) y las etiquetas (label).
class AppTheme {
  // El amarillo del botón principal, de claro arriba a intenso abajo: el degradado que lo hace parecer
  // metal pulido en vez de un plano
  static const spotMetal = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.spotMetalTop, AppColors.spotMetalMid, AppColors.spotMetalBottom],
    stops: [0, 0.55, 1],
  );

  // Las cifras: Spotter Display con el tracking apretado (0.03em negativo por punto de tamaño).
  // Es lo que hace que un número grande pese como en el diseño en vez de quedar abierto
  static TextStyle figure(BuildContext context, {double size = 30, FontWeight weight = FontWeight.w700, Color? color}) {
    return TextStyle(
      fontFamily: 'Spotter Display',
      fontSize: size,
      fontWeight: weight,
      letterSpacing: -size * 0.03,
      height: 1.05,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
  }

  // Las etiquetas de encima de las cifras: en MAYÚSCULAS, peso 800, 0.18em de aire entre letras y el
  // gris del tema, que es el que no compite con las cifras
  static TextStyle label(BuildContext context, {double size = 10.5, Color? color}) {
    return TextStyle(
      fontFamily: 'Hanken Grotesk',
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: size * 0.18,
      height: 1.2,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  // Los títulos pequeños que van en minúsculas (los que ya existían): mismo peso y color que label,
  // pero sin el aire de las mayúsculas, que con minúsculas separa demasiado
  static TextStyle section(BuildContext context, {double size = 12, Color? color}) {
    return TextStyle(
      fontFamily: 'Hanken Grotesk',
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.4,
      height: 1.2,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  static ThemeData light() => _build(
        const ColorScheme(
          brightness: Brightness.light,
          // primary es el color del texto y las líneas destacadas (enlaces, la gráfica). En claro es
          // el dorado oscuro, porque el amarillo no se lee sobre blanco
          primary: AppColors.lightSpotText,
          onPrimary: AppColors.lightBg,
          // primaryContainer es el relleno amarillo (botones principales, el avatar)
          primaryContainer: AppColors.spot,
          onPrimaryContainer: AppColors.onSpot,
          secondary: AppColors.lightSpotText,
          onSecondary: AppColors.lightBg,
          // El fondo suave de lo que está elegido (un chip, el tema en Perfil)
          secondaryContainer: AppColors.lightSpotTint,
          onSecondaryContainer: AppColors.lightInk,
          tertiary: AppColors.lightSuccess,
          onTertiary: AppColors.lightBg,
          error: AppColors.lightDanger,
          onError: AppColors.lightOnDanger,
          surface: AppColors.lightBg,
          onSurface: AppColors.lightInk,
          onSurfaceVariant: AppColors.lightInkMuted,
          surfaceContainerLowest: AppColors.lightBg,
          surfaceContainerLow: AppColors.lightSurface,
          surfaceContainer: AppColors.lightSurface,
          surfaceContainerHigh: AppColors.lightSurfaceRaised,
          surfaceContainerHighest: AppColors.lightSurfaceRaised,
          outline: AppColors.lightBorderStrong,
          outlineVariant: AppColors.lightBorder,
          inverseSurface: AppColors.lightInk,
          onInverseSurface: AppColors.lightBg,
          inversePrimary: AppColors.spot,
        ),
      );

  static ThemeData dark() => _build(
        const ColorScheme(
          brightness: Brightness.dark,
          // En oscuro el amarillo sí se lee, así que el texto destacado también es amarillo
          primary: AppColors.darkSpotText,
          onPrimary: AppColors.onSpot,
          primaryContainer: AppColors.spot,
          onPrimaryContainer: AppColors.onSpot,
          secondary: AppColors.darkSpotText,
          onSecondary: AppColors.onSpot,
          secondaryContainer: AppColors.darkSpotTint,
          onSecondaryContainer: AppColors.darkInk,
          tertiary: AppColors.darkSuccess,
          onTertiary: AppColors.onSpot,
          error: AppColors.darkDanger,
          onError: AppColors.darkOnDanger,
          surface: AppColors.darkBg,
          onSurface: AppColors.darkInk,
          onSurfaceVariant: AppColors.darkInkMuted,
          surfaceContainerLowest: AppColors.darkBg,
          surfaceContainerLow: AppColors.darkSurface,
          surfaceContainer: AppColors.darkSurface,
          surfaceContainerHigh: AppColors.darkSurfaceRaised,
          surfaceContainerHighest: AppColors.darkSurfaceRaised,
          outline: AppColors.darkBorderStrong,
          outlineVariant: AppColors.darkBorder,
          inverseSurface: AppColors.darkInk,
          onInverseSurface: AppColors.darkBg,
          inversePrimary: AppColors.lightSpotText,
        ),
      );

  static ThemeData _build(ColorScheme scheme) {
    // Hanken Grotesk para el texto y Spotter Display para los títulos, como en la web
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Hanken Grotesk');
    // Los títulos van en Spotter Display y con el tracking apretado: así las cifras y los nombres
    // grandes pesan como en el diseño, en vez de quedar abiertos
    const display = TextStyle(fontFamily: 'Spotter Display', fontWeight: FontWeight.w700, letterSpacing: -0.4);
    // La web no separa las letras; Material sí, y con Hanken Grotesk el texto queda demasiado abierto
    // (en Perfil, "Sistema" ya no cabía en su botón). Se deja sin separación, como en la web
    const text = TextStyle(letterSpacing: 0);
    final t = base.textTheme;

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: t.copyWith(
        displayLarge: t.displayLarge?.merge(display),
        displayMedium: t.displayMedium?.merge(display),
        displaySmall: t.displaySmall?.merge(display),
        headlineLarge: t.headlineLarge?.merge(display),
        headlineMedium: t.headlineMedium?.merge(display),
        headlineSmall: t.headlineSmall?.merge(display),
        titleLarge: t.titleLarge?.merge(display),
        titleMedium: t.titleMedium?.merge(text),
        titleSmall: t.titleSmall?.merge(text),
        bodyLarge: t.bodyLarge?.merge(text),
        bodyMedium: t.bodyMedium?.merge(text),
        bodySmall: t.bodySmall?.merge(text),
        labelLarge: t.labelLarge?.merge(text),
        labelMedium: t.labelMedium?.merge(text),
        labelSmall: t.labelSmall?.merge(text),
      ),
      // La barra de arriba, sin fondo propio (el fondo lo pone ChromeScaffold con su resplandor, y
      // así no se ve el corte entre la barra y el contenido) y con el título en Spotter Display
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: display.copyWith(fontSize: 20, color: scheme.onSurface),
      ),
      // Los botones principales: el degradado del amarillo (backgroundBuilder lo pinta encima del
      // amarillo del Material, que sigue siendo AppColors.spot), texto oscuro, radio 18 y las letras
      // pesadas con aire
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.spot,
          foregroundColor: AppColors.onSpotMetal,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ).copyWith(
          // backgroundBuilder pinta el fondo del botón; el hijo que recibe es el resto del botón (el
          // texto y su relleno), así que hay que devolverlo dentro o el botón se queda vacío. El
          // Material recorta el degradado con el radio de la forma
          backgroundBuilder: (context, states, child) => DecoratedBox(
            decoration: const BoxDecoration(gradient: spotMetal),
            child: child,
          ),
        ),
      ),
      // El secundario: la chapa del tema, con su degradado y el borde fino, mismo radio y peso de letra
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          side: BorderSide(color: scheme.brightness == Brightness.dark ? AppColors.chromeEdge : AppColors.chromeLightEdge),
          textStyle: const TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w800, fontSize: 12.5, letterSpacing: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ).copyWith(
          backgroundBuilder: (context, states, child) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: scheme.brightness == Brightness.dark
                    ? const [AppColors.chromeButtonTop, AppColors.chromeButtonBottom]
                    : const [AppColors.chromeLightTop, AppColors.chromeLightEnd],
              ),
            ),
            child: child,
          ),
        ),
      ),
      // Los menús que salen de un botón (el de cada rutina) y los diálogos: la misma chapa, con el
      // radio y el borde de las tarjetas, para que no desentonen
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: scheme.outlineVariant)),
        textStyle: TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
        titleTextStyle: display.copyWith(fontSize: 19, color: scheme.onSurface),
      ),
      // Las fichas (las secciones de Progreso, los filtros): la chapa del tema, y la elegida con la
      // superficie más alta. El amarillo no se usa aquí
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.surfaceContainerHighest,
        secondarySelectedColor: scheme.surfaceContainerHighest,
        disabledColor: scheme.surfaceContainerLow,
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600, fontSize: 12),
        secondaryLabelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w800, fontSize: 12),
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      // Los selectores de dos o tres opciones (Semana/Mes, las secciones de Progreso): el elegido se
      // marca con la superficie más alta del tema, no con amarillo, que se guarda para la acción principal
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: scheme.surfaceContainerLow,
          foregroundColor: scheme.onSurfaceVariant,
          selectedBackgroundColor: scheme.surfaceContainerHighest,
          selectedForegroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.spot,
        foregroundColor: AppColors.onSpot,
      ),
      // La pestaña elegida abajo se marca en amarillo
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: AppColors.spot,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: states.contains(WidgetState.selected) ? AppColors.onSpot : scheme.onSurfaceVariant),
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      // El interruptor encendido en amarillo
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? AppColors.spot : null),
        thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? AppColors.onSpot : null),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }
}
