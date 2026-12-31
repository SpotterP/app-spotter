import 'package:flutter/material.dart';

import 'app_colors.dart';

// Fondos de pantalla que saben pintar los temas:
// - vertical: degradado vertical (Cromo claro, como hasta ahora)
// - singleGlow: un resplandor radial arriba a la izquierda (Cromo oscuro, como hasta ahora)
// - dualGlow: dos resplandores radiales, arriba a la izquierda y abajo a la derecha (temas nuevos)
enum BackdropStyle { vertical, singleGlow, dualGlow }

// Los temas visuales que se pueden elegir en Perfil. Cromo es el aspecto actual y el de por defecto.
enum VisualTheme {
  cromo('Cromo', 'El aspecto actual: neutros fríos, chapa metálica y amarillo Spotter.'),
  neon('Neón', 'Base nocturna con cian eléctrico y magenta, con resplandores.'),
  pastel('Pastel', 'Rosa, lila y crema con contraste suave.'),
  oceano('Océano', 'Azul verdoso y teal, fresco de día y azul profundo de noche.');

  final String label;
  final String description;

  const VisualTheme(this.label, this.description);

  // La variante que representa al tema en su versión más característica (la del artboard)
  Brightness get signatureBrightness => switch (this) {
        VisualTheme.cromo || VisualTheme.neon => Brightness.dark,
        VisualTheme.pastel || VisualTheme.oceano => Brightness.light,
      };

  // La paleta del tema para una variante (clara u oscura)
  AppPalette palette(Brightness brightness) => AppPalette.ofTheme(this, brightness);

  // Los colores de muestra del selector: fondo, acento y texto de acento de su variante característica
  List<Color> get swatch {
    final p = palette(signatureBrightness);
    return [p.bg, p.accent, p.accentText];
  }
}

// La paleta de un tema visual: los tokens semánticos del artboard design/spotter-temas-visuales
// (colores, chapa de las tarjetas, botón, bisel, sombras y resplandores) para un tema y brillo.
// Se registra como ThemeExtension en ThemeData, así cualquier widget la lee con `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final VisualTheme theme;
  final Brightness brightness;

  // Neutros y superficies
  final Color bg;
  final Color surface;
  final Color surfaceRaised;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color inkMuted;

  // Acento (el "spot" de cada tema) y sus derivados
  final Color accent;
  final Color accentPressed;
  final Color onAccent;
  final Color accentText;
  final Color accentTint;
  final Color accent2;

  // Semánticos
  final Color success;
  final Color danger;
  final Color onDanger;

  // La chapa de las tarjetas: degradado en diagonal y borde
  final Color cardTop;
  final Color cardMid;
  final Color cardEnd;
  final Color cardEdge;

  // El botón principal: degradado vertical y color de su texto
  final Color buttonTop;
  final Color buttonMid;
  final Color buttonBottom;
  final Color onButton;

  // El botón secundario: degradado de la chapa
  final Color buttonAltTop;
  final Color buttonAltBottom;

  // El bisel de 1px de la chapa: claro arriba, oscuro abajo
  final Color bevelLight;
  final Color bevelDark;

  // Sombras y resplandores
  final List<BoxShadow> cardShadows;
  final List<BoxShadow> accentGlow;
  final List<Shadow> numberGlow;

  // El fondo de pantalla
  final BackdropStyle backdrop;
  final Color? backdropTop;
  final Color? backdropBottom;
  final Color glow1;
  final Color glow2;

  // La figura del cuerpo (mapa muscular) y la figura de recuperación
  final Color figureBody;
  final Color figureSkin;
  final Color figureSilhouette;
  final Color figureEdge;
  final List<Color> figureIntensity;
  final List<Color> figureRecovery;

  const AppPalette({
    required this.theme,
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceRaised,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentPressed,
    required this.onAccent,
    required this.accentText,
    required this.accentTint,
    required this.accent2,
    required this.success,
    required this.danger,
    required this.onDanger,
    required this.cardTop,
    required this.cardMid,
    required this.cardEnd,
    required this.cardEdge,
    required this.buttonTop,
    required this.buttonMid,
    required this.buttonBottom,
    required this.onButton,
    required this.buttonAltTop,
    required this.buttonAltBottom,
    required this.bevelLight,
    required this.bevelDark,
    required this.cardShadows,
    required this.accentGlow,
    required this.numberGlow,
    required this.backdrop,
    required this.backdropTop,
    required this.backdropBottom,
    required this.glow1,
    required this.glow2,
    required this.figureBody,
    required this.figureSkin,
    required this.figureSilhouette,
    required this.figureEdge,
    required this.figureIntensity,
    required this.figureRecovery,
  });

  static AppPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ?? ofTheme(VisualTheme.cromo, theme.brightness);
  }

  static AppPalette ofTheme(VisualTheme theme, Brightness brightness) {
    return switch ((theme, brightness)) {
      (VisualTheme.cromo, Brightness.light) => cromoLight,
      (VisualTheme.cromo, Brightness.dark) => cromoDark,
      (VisualTheme.neon, Brightness.light) => neonLight,
      (VisualTheme.neon, Brightness.dark) => neonDark,
      (VisualTheme.pastel, Brightness.light) => pastelLight,
      (VisualTheme.pastel, Brightness.dark) => pastelDark,
      (VisualTheme.oceano, Brightness.light) => oceanoLight,
      (VisualTheme.oceano, Brightness.dark) => oceanoDark,
    };
  }

  // La paleta de la misma variante en el brillo contrario (para las miniaturas del selector de modo)
  AppPalette get oppositeBrightness =>
      ofTheme(theme, brightness == Brightness.dark ? Brightness.light : Brightness.dark);

  // El degradado de las tarjetas, de arriba a la izquierda a abajo a la derecha
  LinearGradient get cardGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [cardTop, cardMid, cardEnd],
        stops: const [0, 0.58, 1],
      );

  // El degradado vertical del botón principal
  LinearGradient get buttonGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [buttonTop, buttonMid, buttonBottom],
        stops: const [0, 0.55, 1],
      );

  // La paleta de Cromo en claro: los mismos valores que tenía la app antes de los temas visuales
  static final AppPalette cromoLight = _make(
    theme: VisualTheme.cromo,
    brightness: Brightness.light,
    bg: AppColors.lightBg,
    surface: AppColors.lightSurface,
    surfaceRaised: AppColors.lightSurfaceRaised,
    border: AppColors.lightBorder,
    borderStrong: AppColors.lightBorderStrong,
    ink: AppColors.lightInk,
    inkMuted: AppColors.lightInkMuted,
    accent: AppColors.spot,
    accentPressed: AppColors.spotPressed,
    onAccent: AppColors.onSpot,
    accentText: AppColors.lightSpotText,
    accentTint: AppColors.lightSpotTint,
    accent2: AppColors.lightSpotText,
    success: AppColors.lightSuccess,
    danger: AppColors.lightDanger,
    onDanger: AppColors.lightOnDanger,
    cardTop: AppColors.chromeLightTop,
    cardMid: AppColors.chromeLightMid,
    cardEnd: AppColors.chromeLightEnd,
    cardEdge: AppColors.chromeLightEdge,
    buttonTop: AppColors.spotMetalTop,
    buttonMid: AppColors.spotMetalMid,
    buttonBottom: AppColors.spotMetalBottom,
    onButton: AppColors.onSpotMetal,
    buttonAltTop: AppColors.chromeLightTop,
    buttonAltBottom: AppColors.chromeLightEnd,
    bevelLight: Colors.white,
    bevelDark: AppColors.chromeBevelDark,
    cardShadows: const [BoxShadow(color: AppColors.chromeLightShadow, blurRadius: 14, offset: Offset(0, 6))],
    accentGlow: const [],
    numberGlow: const [],
    backdrop: BackdropStyle.vertical,
    backdropTop: AppColors.screenLightTop,
    backdropBottom: AppColors.screenLightBottom,
    glow1: AppColors.screenGlow,
    glow2: AppColors.screenGlow,
    figureBody: AppColors.lightFigureBody,
    figureSkin: AppColors.lightFigureSkin,
    figureSilhouette: AppColors.lightFigureSilhouette,
    figureEdge: AppColors.lightFigureEdge,
    figureIntensity: AppColors.lightFigureIntensity,
    figureRecovery: AppColors.lightFigureRecovery,
  );

  // La paleta de Cromo en oscuro (el aspecto actual de la app)
  static final AppPalette cromoDark = _make(
    theme: VisualTheme.cromo,
    brightness: Brightness.dark,
    bg: AppColors.darkBg,
    surface: AppColors.darkSurface,
    surfaceRaised: AppColors.darkSurfaceRaised,
    border: AppColors.darkBorder,
    borderStrong: AppColors.darkBorderStrong,
    ink: AppColors.darkInk,
    inkMuted: AppColors.darkInkMuted,
    accent: AppColors.spot,
    accentPressed: AppColors.spotPressed,
    onAccent: AppColors.onSpot,
    accentText: AppColors.darkSpotText,
    accentTint: AppColors.darkSpotTint,
    accent2: AppColors.darkSpotText,
    success: AppColors.darkSuccess,
    danger: AppColors.darkDanger,
    onDanger: AppColors.darkOnDanger,
    cardTop: AppColors.chromeTop,
    cardMid: AppColors.chromeMid,
    cardEnd: AppColors.chromeEnd,
    cardEdge: AppColors.chromeEdge,
    buttonTop: AppColors.spotMetalTop,
    buttonMid: AppColors.spotMetalMid,
    buttonBottom: AppColors.spotMetalBottom,
    onButton: AppColors.onSpotMetal,
    buttonAltTop: AppColors.chromeButtonTop,
    buttonAltBottom: AppColors.chromeButtonBottom,
    bevelLight: AppColors.chromeBevelLight,
    bevelDark: AppColors.chromeBevelDark,
    cardShadows: const [BoxShadow(color: AppColors.chromeShadow, blurRadius: 18, offset: Offset(0, 6))],
    accentGlow: const [],
    numberGlow: const [],
    backdrop: BackdropStyle.singleGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: AppColors.screenGlow,
    glow2: AppColors.screenGlow,
    figureBody: AppColors.darkFigureBody,
    figureSkin: AppColors.darkFigureSkin,
    figureSilhouette: AppColors.darkFigureSilhouette,
    figureEdge: AppColors.darkFigureEdge,
    figureIntensity: AppColors.darkFigureIntensity,
    figureRecovery: AppColors.darkFigureRecovery,
  );

  // Neón claro: cian vivo sobre blanco con tinta oscura y magenta como acento
  static final AppPalette neonLight = _make(
    theme: VisualTheme.neon,
    brightness: Brightness.light,
    bg: const Color(0xFFF4F5FF),
    surface: const Color(0xFFFFFFFF),
    surfaceRaised: const Color(0xFFECEEFF),
    border: const Color(0xFFD4D8F5),
    borderStrong: const Color(0xFF5F6499),
    ink: const Color(0xFF0D0F24),
    inkMuted: const Color(0xFF4F5480),
    accent: const Color(0xFF00CFE8),
    accentPressed: const Color(0xFF00B0C6),
    onAccent: const Color(0xFF04171D),
    accentText: const Color(0xFF00758F),
    accentTint: const Color(0xFFE0F9FF),
    accent2: const Color(0xFFB8008F),
    success: const Color(0xFF007A63),
    danger: const Color(0xFFC4004B),
    onDanger: const Color(0xFFFFFFFF),
    cardTop: const Color(0xFFFFFFFF),
    cardMid: const Color(0xFFF7F8FF),
    cardEnd: const Color(0xFFEFF1FF),
    cardEdge: const Color(0xFFD4D8F5),
    buttonTop: const Color(0xFF5CE1F2),
    buttonMid: const Color(0xFF00CFE8),
    buttonBottom: const Color(0xFF00B8D4),
    onButton: const Color(0xFF04171D),
    bevelLight: const Color.fromRGBO(255, 255, 255, 0.95),
    bevelDark: const Color.fromRGBO(0, 0, 0, 0.05),
    cardShadows: const [BoxShadow(color: Color.fromRGBO(107, 112, 168, 0.16), blurRadius: 22, offset: Offset(0, 8))],
    accentGlow: const [BoxShadow(color: Color.fromRGBO(0, 176, 198, 0.30), blurRadius: 18, offset: Offset(0, 6))],
    numberGlow: const [Shadow(color: Color.fromRGBO(0, 207, 232, 0.35), blurRadius: 14)],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(0, 207, 232, 0.18),
    glow2: const Color.fromRGBO(184, 0, 143, 0.10),
  );

  // Neón oscuro: base nocturna violeta con cian eléctrico y magenta, bordes y cifras con halo
  static final AppPalette neonDark = _make(
    theme: VisualTheme.neon,
    brightness: Brightness.dark,
    bg: const Color(0xFF07070F),
    surface: const Color(0xFF10101E),
    surfaceRaised: const Color(0xFF191A2E),
    border: const Color(0xFF2A2B4A),
    borderStrong: const Color(0xFF7E82BC),
    ink: const Color(0xFFF2F3FF),
    inkMuted: const Color(0xFFA7ABCE),
    accent: const Color(0xFF00E5FF),
    accentPressed: const Color(0xFF00B8D4),
    onAccent: const Color(0xFF06131A),
    accentText: const Color(0xFF00E5FF),
    accentTint: const Color(0xFF0E2A3A),
    accent2: const Color(0xFFFF2BD6),
    success: const Color(0xFF3DFFB0),
    danger: const Color(0xFFFF5C7A),
    onDanger: const Color(0xFF24060E),
    cardTop: const Color(0xFF1C1D36),
    cardMid: const Color(0xFF10101E),
    cardEnd: const Color(0xFF161728),
    cardEdge: const Color(0xFF3A3C6E),
    buttonTop: const Color(0xFF66F0FF),
    buttonMid: const Color(0xFF00E5FF),
    buttonBottom: const Color(0xFF00C4E0),
    onButton: const Color(0xFF06131A),
    bevelLight: const Color.fromRGBO(0, 229, 255, 0.40),
    bevelDark: const Color.fromRGBO(0, 0, 0, 0.55),
    cardShadows: const [
      BoxShadow(color: Color.fromRGBO(0, 229, 255, 0.14), blurRadius: 0, spreadRadius: 1),
      BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.55), blurRadius: 30, offset: Offset(0, 12)),
    ],
    accentGlow: const [
      BoxShadow(color: Color.fromRGBO(0, 229, 255, 0.45), blurRadius: 20),
      BoxShadow(color: Color.fromRGBO(255, 43, 214, 0.18), blurRadius: 42),
    ],
    numberGlow: const [Shadow(color: Color.fromRGBO(0, 229, 255, 0.50), blurRadius: 18)],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(0, 229, 255, 0.24),
    glow2: const Color.fromRGBO(255, 43, 214, 0.18),
  );

  // Pastel claro: rosa, lila y crema, con rosa profundo para el texto de acento
  static final AppPalette pastelLight = _make(
    theme: VisualTheme.pastel,
    brightness: Brightness.light,
    bg: const Color(0xFFFDF5F7),
    surface: const Color(0xFFFFFFFF),
    surfaceRaised: const Color(0xFFFBEFF4),
    border: const Color(0xFFF0DCE6),
    borderStrong: const Color(0xFF8A5B73),
    ink: const Color(0xFF3A2632),
    inkMuted: const Color(0xFF7A5A6C),
    accent: const Color(0xFFF4A6C2),
    accentPressed: const Color(0xFFE98FB2),
    onAccent: const Color(0xFF4A1630),
    accentText: const Color(0xFFA8326A),
    accentTint: const Color(0xFFFCE4EE),
    accent2: const Color(0xFF9B7BE8),
    success: const Color(0xFF2F7A5E),
    danger: const Color(0xFFB4304F),
    onDanger: const Color(0xFFFFFFFF),
    cardTop: const Color(0xFFFFFFFF),
    cardMid: const Color(0xFFFFF8FB),
    cardEnd: const Color(0xFFFBEFF5),
    cardEdge: const Color(0xFFF1D8E4),
    buttonTop: const Color(0xFFFBC4D8),
    buttonMid: const Color(0xFFF4A6C2),
    buttonBottom: const Color(0xFFEC93B5),
    onButton: const Color(0xFF4A1630),
    bevelLight: const Color.fromRGBO(255, 255, 255, 0.95),
    bevelDark: const Color.fromRGBO(58, 38, 50, 0.06),
    cardShadows: const [BoxShadow(color: Color.fromRGBO(168, 50, 106, 0.12), blurRadius: 28, offset: Offset(0, 12))],
    accentGlow: const [BoxShadow(color: Color.fromRGBO(168, 50, 106, 0.18), blurRadius: 18, offset: Offset(0, 8))],
    numberGlow: const [],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(244, 166, 194, 0.32),
    glow2: const Color.fromRGBO(155, 123, 232, 0.18),
  );

  // Pastel oscuro: un ciruelo cálido, no negro, con rosa y lila suaves
  static final AppPalette pastelDark = _make(
    theme: VisualTheme.pastel,
    brightness: Brightness.dark,
    bg: const Color(0xFF1B1320),
    surface: const Color(0xFF251B2C),
    surfaceRaised: const Color(0xFF312338),
    border: const Color(0xFF453350),
    borderStrong: const Color(0xFFA88BBC),
    ink: const Color(0xFFFBEEF5),
    inkMuted: const Color(0xFFC5AECB),
    accent: const Color(0xFFF7A8C4),
    accentPressed: const Color(0xFFEF92B3),
    onAccent: const Color(0xFF3A1027),
    accentText: const Color(0xFFF9B6CE),
    accentTint: const Color(0xFF3B2436),
    accent2: const Color(0xFFC9A7F5),
    success: const Color(0xFF6FE0B0),
    danger: const Color(0xFFFF7A9C),
    onDanger: const Color(0xFF2A0713),
    cardTop: const Color(0xFF35263E),
    cardMid: const Color(0xFF251B2C),
    cardEnd: const Color(0xFF2B2033),
    cardEdge: const Color(0xFF4E3A5C),
    buttonTop: const Color(0xFFFBC0D5),
    buttonMid: const Color(0xFFF7A8C4),
    buttonBottom: const Color(0xFFEF92B3),
    onButton: const Color(0xFF3A1027),
    bevelLight: const Color.fromRGBO(251, 238, 245, 0.16),
    bevelDark: const Color.fromRGBO(0, 0, 0, 0.35),
    cardShadows: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.38), blurRadius: 26, offset: Offset(0, 10))],
    accentGlow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.35), blurRadius: 20, offset: Offset(0, 8))],
    numberGlow: const [Shadow(color: Color.fromRGBO(247, 168, 196, 0.28), blurRadius: 14)],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(247, 168, 196, 0.20),
    glow2: const Color.fromRGBO(201, 167, 245, 0.14),
  );

  // Océano claro: aguas tranquilas, azul verdoso y teal con cielo de acento
  static final AppPalette oceanoLight = _make(
    theme: VisualTheme.oceano,
    brightness: Brightness.light,
    bg: const Color(0xFFEEF7FB),
    surface: const Color(0xFFFFFFFF),
    surfaceRaised: const Color(0xFFE4F1F8),
    border: const Color(0xFFCDE3EF),
    borderStrong: const Color(0xFF3F6E86),
    ink: const Color(0xFF0B2735),
    inkMuted: const Color(0xFF3F6478),
    accent: const Color(0xFF16A9C9),
    accentPressed: const Color(0xFF0F9BB8),
    onAccent: const Color(0xFF03222B),
    accentText: const Color(0xFF0A6E8A),
    accentTint: const Color(0xFFD6EEF7),
    accent2: const Color(0xFF1B6FBF),
    success: const Color(0xFF167A5C),
    danger: const Color(0xFFC0362C),
    onDanger: const Color(0xFFFFFFFF),
    cardTop: const Color(0xFFFFFFFF),
    cardMid: const Color(0xFFF5FBFE),
    cardEnd: const Color(0xFFE7F3FA),
    cardEdge: const Color(0xFFCFE4F0),
    buttonTop: const Color(0xFF4FC4DD),
    buttonMid: const Color(0xFF16A9C9),
    buttonBottom: const Color(0xFF1096B3),
    onButton: const Color(0xFF03222B),
    bevelLight: const Color.fromRGBO(255, 255, 255, 0.95),
    bevelDark: const Color.fromRGBO(11, 39, 53, 0.06),
    cardShadows: const [BoxShadow(color: Color.fromRGBO(63, 110, 134, 0.16), blurRadius: 24, offset: Offset(0, 10))],
    accentGlow: const [BoxShadow(color: Color.fromRGBO(10, 110, 138, 0.22), blurRadius: 18, offset: Offset(0, 8))],
    numberGlow: const [],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(22, 169, 201, 0.18),
    glow2: const Color.fromRGBO(47, 143, 224, 0.12),
  );

  // Océano oscuro: azul profundo de noche, sin glow, solo sombras suaves y bordes de agua
  static final AppPalette oceanoDark = _make(
    theme: VisualTheme.oceano,
    brightness: Brightness.dark,
    bg: const Color(0xFF06141C),
    surface: const Color(0xFF0C2130),
    surfaceRaised: const Color(0xFF123043),
    border: const Color(0xFF1D4358),
    borderStrong: const Color(0xFF5D8FA8),
    ink: const Color(0xFFEAF6FB),
    inkMuted: const Color(0xFF9DBCD0),
    accent: const Color(0xFF2DD4BF),
    accentPressed: const Color(0xFF22B8A6),
    onAccent: const Color(0xFF04201C),
    accentText: const Color(0xFF4FE3D0),
    accentTint: const Color(0xFF0E2E3A),
    accent2: const Color(0xFF38BDF8),
    success: const Color(0xFF5EE6A8),
    danger: const Color(0xFFFF7A70),
    onDanger: const Color(0xFF2A0A08),
    cardTop: const Color(0xFF16394F),
    cardMid: const Color(0xFF0C2130),
    cardEnd: const Color(0xFF102B3D),
    cardEdge: const Color(0xFF2A5A72),
    buttonTop: const Color(0xFF6FE6D3),
    buttonMid: const Color(0xFF2DD4BF),
    buttonBottom: const Color(0xFF22B8A6),
    onButton: const Color(0xFF04201C),
    bevelLight: const Color.fromRGBO(234, 246, 251, 0.14),
    bevelDark: const Color.fromRGBO(0, 0, 0, 0.40),
    cardShadows: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.42), blurRadius: 28, offset: Offset(0, 12))],
    accentGlow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.40), blurRadius: 18, offset: Offset(0, 8))],
    numberGlow: const [Shadow(color: Color.fromRGBO(45, 212, 191, 0.30), blurRadius: 14)],
    backdrop: BackdropStyle.dualGlow,
    backdropTop: null,
    backdropBottom: null,
    glow1: const Color.fromRGBO(45, 212, 191, 0.20),
    glow2: const Color.fromRGBO(56, 189, 248, 0.16),
  );

  // Completa los tokens derivados (botón secundario y figura del cuerpo) si no se pasan a mano
  static AppPalette _make({
    required VisualTheme theme,
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color surfaceRaised,
    required Color border,
    required Color borderStrong,
    required Color ink,
    required Color inkMuted,
    required Color accent,
    required Color accentPressed,
    required Color onAccent,
    required Color accentText,
    required Color accentTint,
    required Color accent2,
    required Color success,
    required Color danger,
    required Color onDanger,
    required Color cardTop,
    required Color cardMid,
    required Color cardEnd,
    required Color cardEdge,
    required Color buttonTop,
    required Color buttonMid,
    required Color buttonBottom,
    required Color onButton,
    Color? buttonAltTop,
    Color? buttonAltBottom,
    required Color bevelLight,
    required Color bevelDark,
    required List<BoxShadow> cardShadows,
    required List<BoxShadow> accentGlow,
    required List<Shadow> numberGlow,
    required BackdropStyle backdrop,
    required Color? backdropTop,
    required Color? backdropBottom,
    required Color glow1,
    required Color glow2,
    Color? figureBody,
    Color? figureSkin,
    Color? figureSilhouette,
    Color? figureEdge,
    List<Color>? figureIntensity,
    List<Color>? figureRecovery,
  }) {
    final dark = brightness == Brightness.dark;
    return AppPalette(
      theme: theme,
      brightness: brightness,
      bg: bg,
      surface: surface,
      surfaceRaised: surfaceRaised,
      border: border,
      borderStrong: borderStrong,
      ink: ink,
      inkMuted: inkMuted,
      accent: accent,
      accentPressed: accentPressed,
      onAccent: onAccent,
      accentText: accentText,
      accentTint: accentTint,
      accent2: accent2,
      success: success,
      danger: danger,
      onDanger: onDanger,
      cardTop: cardTop,
      cardMid: cardMid,
      cardEnd: cardEnd,
      cardEdge: cardEdge,
      buttonTop: buttonTop,
      buttonMid: buttonMid,
      buttonBottom: buttonBottom,
      onButton: onButton,
      buttonAltTop: buttonAltTop ?? cardTop,
      buttonAltBottom: buttonAltBottom ?? cardEnd,
      bevelLight: bevelLight,
      bevelDark: bevelDark,
      cardShadows: cardShadows,
      accentGlow: accentGlow,
      numberGlow: numberGlow,
      backdrop: backdrop,
      backdropTop: backdropTop,
      backdropBottom: backdropBottom,
      glow1: glow1,
      glow2: glow2,
      figureBody: figureBody ?? Color.lerp(surfaceRaised, borderStrong, dark ? 0.35 : 0.30)!,
      figureSkin: figureSkin ?? surfaceRaised,
      figureSilhouette: figureSilhouette ?? Color.lerp(bg, borderStrong, 0.25)!,
      figureEdge: figureEdge ?? borderStrong,
      figureIntensity: figureIntensity ??
          [
            Color.lerp(accent, bg, 0.50)!,
            Color.lerp(accent, bg, 0.25)!,
            accent,
            accentPressed,
          ],
      figureRecovery: figureRecovery ?? [danger, const Color(0xFFF08A1C), success],
    );
  }

  @override
  AppPalette copyWith({
    VisualTheme? theme,
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? surfaceRaised,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkMuted,
    Color? accent,
    Color? accentPressed,
    Color? onAccent,
    Color? accentText,
    Color? accentTint,
    Color? accent2,
    Color? success,
    Color? danger,
    Color? onDanger,
    Color? cardTop,
    Color? cardMid,
    Color? cardEnd,
    Color? cardEdge,
    Color? buttonTop,
    Color? buttonMid,
    Color? buttonBottom,
    Color? onButton,
    Color? buttonAltTop,
    Color? buttonAltBottom,
    Color? bevelLight,
    Color? bevelDark,
    List<BoxShadow>? cardShadows,
    List<BoxShadow>? accentGlow,
    List<Shadow>? numberGlow,
    BackdropStyle? backdrop,
    Color? backdropTop,
    Color? backdropBottom,
    Color? glow1,
    Color? glow2,
    Color? figureBody,
    Color? figureSkin,
    Color? figureSilhouette,
    Color? figureEdge,
    List<Color>? figureIntensity,
    List<Color>? figureRecovery,
  }) {
    return AppPalette(
      theme: theme ?? this.theme,
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentPressed: accentPressed ?? this.accentPressed,
      onAccent: onAccent ?? this.onAccent,
      accentText: accentText ?? this.accentText,
      accentTint: accentTint ?? this.accentTint,
      accent2: accent2 ?? this.accent2,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      cardTop: cardTop ?? this.cardTop,
      cardMid: cardMid ?? this.cardMid,
      cardEnd: cardEnd ?? this.cardEnd,
      cardEdge: cardEdge ?? this.cardEdge,
      buttonTop: buttonTop ?? this.buttonTop,
      buttonMid: buttonMid ?? this.buttonMid,
      buttonBottom: buttonBottom ?? this.buttonBottom,
      onButton: onButton ?? this.onButton,
      buttonAltTop: buttonAltTop ?? this.buttonAltTop,
      buttonAltBottom: buttonAltBottom ?? this.buttonAltBottom,
      bevelLight: bevelLight ?? this.bevelLight,
      bevelDark: bevelDark ?? this.bevelDark,
      cardShadows: cardShadows ?? this.cardShadows,
      accentGlow: accentGlow ?? this.accentGlow,
      numberGlow: numberGlow ?? this.numberGlow,
      backdrop: backdrop ?? this.backdrop,
      backdropTop: backdropTop ?? this.backdropTop,
      backdropBottom: backdropBottom ?? this.backdropBottom,
      glow1: glow1 ?? this.glow1,
      glow2: glow2 ?? this.glow2,
      figureBody: figureBody ?? this.figureBody,
      figureSkin: figureSkin ?? this.figureSkin,
      figureSilhouette: figureSilhouette ?? this.figureSilhouette,
      figureEdge: figureEdge ?? this.figureEdge,
      figureIntensity: figureIntensity ?? this.figureIntensity,
      figureRecovery: figureRecovery ?? this.figureRecovery,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    Color? cn(Color? a, Color? b) => Color.lerp(a, b, t);
    final first = t < 0.5;
    return AppPalette(
      theme: first ? theme : other.theme,
      brightness: first ? brightness : other.brightness,
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      accent: c(accent, other.accent),
      accentPressed: c(accentPressed, other.accentPressed),
      onAccent: c(onAccent, other.onAccent),
      accentText: c(accentText, other.accentText),
      accentTint: c(accentTint, other.accentTint),
      accent2: c(accent2, other.accent2),
      success: c(success, other.success),
      danger: c(danger, other.danger),
      onDanger: c(onDanger, other.onDanger),
      cardTop: c(cardTop, other.cardTop),
      cardMid: c(cardMid, other.cardMid),
      cardEnd: c(cardEnd, other.cardEnd),
      cardEdge: c(cardEdge, other.cardEdge),
      buttonTop: c(buttonTop, other.buttonTop),
      buttonMid: c(buttonMid, other.buttonMid),
      buttonBottom: c(buttonBottom, other.buttonBottom),
      onButton: c(onButton, other.onButton),
      buttonAltTop: c(buttonAltTop, other.buttonAltTop),
      buttonAltBottom: c(buttonAltBottom, other.buttonAltBottom),
      bevelLight: c(bevelLight, other.bevelLight),
      bevelDark: c(bevelDark, other.bevelDark),
      cardShadows: first ? cardShadows : other.cardShadows,
      accentGlow: first ? accentGlow : other.accentGlow,
      numberGlow: first ? numberGlow : other.numberGlow,
      backdrop: first ? backdrop : other.backdrop,
      backdropTop: cn(backdropTop, other.backdropTop),
      backdropBottom: cn(backdropBottom, other.backdropBottom),
      glow1: c(glow1, other.glow1),
      glow2: c(glow2, other.glow2),
      figureBody: c(figureBody, other.figureBody),
      figureSkin: c(figureSkin, other.figureSkin),
      figureSilhouette: c(figureSilhouette, other.figureSilhouette),
      figureEdge: c(figureEdge, other.figureEdge),
      figureIntensity: first ? figureIntensity : other.figureIntensity,
      figureRecovery: first ? figureRecovery : other.figureRecovery,
    );
  }
}

// Atajo para leer la paleta del tema actual desde cualquier widget
extension AppPaletteContext on BuildContext {
  AppPalette get palette => AppPalette.of(this);
}
