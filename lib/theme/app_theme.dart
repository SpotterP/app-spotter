import 'package:flutter/material.dart';

import 'app_colors.dart';

// Tema de la app con la identidad de Spotter, el mismo para claro y oscuro: solo cambian los colores.
// Las pantallas no ponen colores a mano: cogen los del tema (Theme.of(context).colorScheme), así
// cambian solas al pasar de claro a oscuro.
class AppTheme {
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
    const display = TextStyle(fontFamily: 'Spotter Display', fontWeight: FontWeight.w700);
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
      // La barra de arriba, del color del fondo y con el título en Spotter Display
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: display.copyWith(fontSize: 20, color: scheme.onSurface),
      ),
      // Los botones principales, amarillos con el texto oscuro y redondos, como en la web
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.spot,
          foregroundColor: AppColors.onSpot,
          textStyle: const TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w700),
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          shape: const StadiumBorder(),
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
          borderRadius: BorderRadius.circular(14),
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
