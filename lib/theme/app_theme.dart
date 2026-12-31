import 'package:flutter/material.dart';

import 'app_palette.dart';

// Tema de la app con la identidad de Spotter. Cada tema visual (Cromo, Neón, Pastel y Océano) trae
// su paleta para claro y para oscuro (lib/theme/app_palette.dart); aquí se monta el ThemeData de
// cada combinación con el mapeo token -> ColorScheme del artboard de diseño.
// Las pantallas no ponen colores a mano: cogen los del tema (o la paleta con `context.palette`),
// así cambian solas al pasar de claro a oscuro o al elegir otro tema visual.
//
// Aquí viven también los tres textos que se repiten en toda la app y que, puestos igual en cada
// pantalla, son los que le dan el aire del diseño: las cifras (figure), las etiquetas (label) y los
// títulos pequeños (section).
class AppTheme {
  // El degradado del botón principal de Cromo, de claro arriba a intenso abajo: el que lo hace
  // parecer metal pulido en vez de un plano. Se conserva por compatibilidad; el tema usa la paleta
  static const spotMetal = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFE96B), Color(0xFFF3C400), Color(0xFFFFD012)],
    stops: [0, 0.55, 1],
  );

  // Las cifras: Spotter Display con el tracking apretado (0.03em negativo por punto de tamaño).
  // Es lo que hace que un número grande pese como en el diseño en vez de quedar abierto.
  // Si el tema tiene halo para las cifras (Neón, Pastel y Océano en oscuro), se lo pone aquí.
  static TextStyle figure(BuildContext context, {double size = 30, FontWeight weight = FontWeight.w700, Color? color}) {
    final palette = context.palette;
    return TextStyle(
      fontFamily: 'Spotter Display',
      fontSize: size,
      fontWeight: weight,
      letterSpacing: -size * 0.03,
      height: 1.05,
      color: color ?? Theme.of(context).colorScheme.onSurface,
      shadows: palette.numberGlow.isEmpty ? null : palette.numberGlow,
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

  // El ThemeData de un tema visual para un brillo (claro u oscuro)
  static ThemeData theme(VisualTheme visualTheme, Brightness brightness) =>
      _build(visualTheme.palette(brightness));

  // Cromo en claro y oscuro, el aspecto de siempre, para lo que no elige tema
  static ThemeData light() => theme(VisualTheme.cromo, Brightness.light);

  static ThemeData dark() => theme(VisualTheme.cromo, Brightness.dark);

  static ThemeData _build(AppPalette palette) {
    final dark = palette.brightness == Brightness.dark;

    // Mapeo token -> ColorScheme del pie del artboard design/spotter-temas-visuales
    final scheme = ColorScheme(
      brightness: palette.brightness,
      // primary y secondary son el color del texto y las líneas destacadas (enlaces, la gráfica)
      primary: palette.accentText,
      onPrimary: dark ? palette.onAccent : palette.bg,
      // primaryContainer es el relleno del acento (botones principales, el avatar)
      primaryContainer: palette.accent,
      onPrimaryContainer: palette.onAccent,
      secondary: palette.accentText,
      onSecondary: dark ? palette.onAccent : palette.bg,
      // El fondo suave de lo que está elegido (un chip, el tema en Perfil)
      secondaryContainer: palette.accentTint,
      onSecondaryContainer: palette.ink,
      tertiary: palette.success,
      onTertiary: dark ? palette.onAccent : palette.bg,
      error: palette.danger,
      onError: palette.onDanger,
      surface: palette.bg,
      onSurface: palette.ink,
      onSurfaceVariant: palette.inkMuted,
      surfaceContainerLowest: palette.bg,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.surfaceRaised,
      surfaceContainerHighest: palette.surfaceRaised,
      outline: palette.borderStrong,
      outlineVariant: palette.border,
      inverseSurface: palette.ink,
      onInverseSurface: palette.bg,
      inversePrimary: dark ? palette.oppositeBrightness.accentText : palette.accent,
    );

    // Hanken Grotesk para el texto y Spotter Display para los títulos, como en la web
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Hanken Grotesk');
    // Los títulos van en Spotter Display y con el tracking apretado: así las cifras y los nombres
    // grandes pesan como en el diseño, en vez de quedar abiertos
    const display = TextStyle(fontFamily: 'Spotter Display', fontWeight: FontWeight.w700, letterSpacing: -0.4);
    // La web no separa las letras; Material sí, y con Hanken Grotesk el texto queda demasiado abierto
    // (en Perfil, "Sistema" ya no cabía en su botón). Se deja sin separación, como en la web
    const text = TextStyle(letterSpacing: 0);
    // La letra de los botones, la misma que en las piezas de lib/widgets/kit
    const button = TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: 0);
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: color, width: width));
    // En claro el borde de los campos va más marcado: vacíos casi no se veían
    final fieldEdge = dark ? palette.border : Color.lerp(palette.border, palette.borderStrong, 0.45)!;
    final t = base.textTheme;

    return base.copyWith(
      scaffoldBackgroundColor: palette.bg,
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
        // El título va pegado a la flecha de volver; las pantallas sin flecha ponen su propio margen
        titleSpacing: 0,
        titleTextStyle: display.copyWith(fontSize: 24, color: scheme.onSurface),
      ),
      // La flecha de volver es un ángulo, igual en todos los móviles
      actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (_) => const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
      // Donde se escribe: un hueco hundido en la chapa, con el borde de acento al entrar en él
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? Color.lerp(palette.surface, palette.bg, 0.5) : Color.lerp(palette.surfaceRaised, palette.border, 0.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: palette.inkMuted),
        border: field(fieldEdge),
        enabledBorder: field(fieldEdge),
        disabledBorder: field(palette.border),
        focusedBorder: field(palette.accentText, 2),
        errorBorder: field(palette.danger),
        focusedErrorBorder: field(palette.danger, 2),
      ),
      // Los botones principales: una píldora con el degradado vertical del tema
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onButton,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          elevation: palette.accentGlow.isEmpty ? 0 : 3,
          shadowColor: palette.accentGlow.isEmpty ? null : palette.accentGlow.first.color,
          textStyle: button,
          shape: const StadiumBorder(),
        ).copyWith(
          // backgroundBuilder pinta el fondo del botón; el hijo que recibe es el resto del botón (el
          // texto y su relleno), así que hay que devolverlo dentro o el botón se queda vacío.
          // FilledButton no recorta su fondo, por eso la píldora va también en el degradado
          backgroundBuilder: (context, states, child) => DecoratedBox(
            decoration: ShapeDecoration(shape: const StadiumBorder(), gradient: palette.buttonGradient),
            child: child,
          ),
        ),
      ),
      // El secundario: la chapa del tema, con su degradado y el borde fino, con la misma forma y letra
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          side: BorderSide(color: palette.cardEdge),
          textStyle: button,
          shape: const StadiumBorder(),
        ).copyWith(
          backgroundBuilder: (context, states, child) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [palette.buttonAltTop, palette.buttonAltBottom],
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
        textStyle: TextStyle(fontFamily: 'Hanken Grotesk', fontWeight: FontWeight.w600, fontSize: 16, color: scheme.onSurface),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: BorderSide(color: scheme.outlineVariant)),
        titleTextStyle: display.copyWith(fontSize: 22, color: scheme.onSurface),
      ),
      // Las fichas (las secciones de Progreso, los filtros): la chapa del tema, y la elegida con la
      // superficie más alta. El acento no se usa aquí
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.surfaceContainerHighest,
        secondarySelectedColor: scheme.surfaceContainerHighest,
        disabledColor: scheme.surfaceContainerLow,
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600, fontSize: 14),
        secondaryLabelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700, fontSize: 14),
        side: BorderSide(color: scheme.outlineVariant),
        shape: const StadiumBorder(),
      ),
      // Los selectores de dos o tres opciones (Semana/Mes, las secciones de Progreso): el elegido se
      // marca con la superficie más alta del tema, no con el acento, que se guarda para la acción principal
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: scheme.surfaceContainerLow,
          foregroundColor: scheme.onSurfaceVariant,
          selectedBackgroundColor: scheme.surfaceContainerHighest,
          selectedForegroundColor: scheme.onSurface,
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: button.copyWith(fontSize: 15),
        ),
      ),
      // Los avisos que salen abajo: una píldora flotante, como la de lib/widgets/kit/notice.dart
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentTextStyle: button.copyWith(fontSize: 15, color: palette.bg),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
      ),
      // La pestaña elegida abajo se marca con el acento del tema
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: palette.accent,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: states.contains(WidgetState.selected) ? palette.onAccent : scheme.onSurfaceVariant),
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      // El interruptor: encendido con el acento del tema y, apagado, una bola de cromo en un hueco
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? palette.accent : palette.bg),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? Colors.transparent : palette.borderStrong),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onAccent;
          if (states.contains(WidgetState.disabled) || palette.brightness == Brightness.light) return palette.inkMuted;
          return const Color(0xFFDDE1E7);
        }),
        // Con un icono, aunque no se vea, la bola mide lo mismo encendida que apagada
        thumbIcon: const WidgetStatePropertyAll(Icon(Icons.circle, color: Colors.transparent)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    ).copyWith(extensions: [palette]);
  }
}
