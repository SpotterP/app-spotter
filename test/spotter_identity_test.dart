import 'package:app_spotter/main.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tests de la identidad de Spotter en la app: los colores, el logo y las letras de la web,
// en el tema claro y en el oscuro.

// Contraste entre dos colores, con la fórmula de las pautas de accesibilidad (WCAG).
// 4.5 es lo mínimo para que el texto normal se lea bien
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

// ¿Es un color azul o índigo, como los de antes? (tono entre 190° y 260° y con color, no gris)
bool isBlue(Color color) {
  final hsv = HSVColor.fromColor(color);
  return hsv.hue >= 190 && hsv.hue <= 260 && hsv.saturation > 0.25 && hsv.value > 0.2;
}

// Todos los colores del tema, para revisarlos de una vez
List<Color> schemeColors(ColorScheme s) => [
      s.primary, s.onPrimary, s.primaryContainer, s.onPrimaryContainer, s.secondary, s.onSecondary,
      s.secondaryContainer, s.onSecondaryContainer, s.tertiary, s.onTertiary, s.error, s.onError,
      s.surface, s.onSurface, s.onSurfaceVariant, s.surfaceContainerLowest, s.surfaceContainerLow,
      s.surfaceContainer, s.surfaceContainerHigh, s.surfaceContainerHighest, s.outline, s.outlineVariant,
      s.inverseSurface, s.onInverseSurface, s.inversePrimary, s.surfaceTint,
    ];

// Una pantalla de prueba con un botón principal y un texto, con el tema que se le pase
Widget screenWith(ThemeData theme) => MaterialApp(
      theme: theme,
      home: Scaffold(
        appBar: AppBar(title: const Text('Mis rutinas')),
        body: Column(children: [const Text('Pierna'), FilledButton(onPressed: () {}, child: const Text('Nueva rutina'))]),
      ),
    );

// El color de fondo con el que se pinta el botón principal
Color? buttonColor(WidgetTester tester) =>
    tester.widget<Material>(find.descendant(of: find.byType(FilledButton), matching: find.byType(Material))).color;

void main() {
  tearDown(Get.reset);

  testWidgets('tema claro: botones amarillos Spotter y texto negro cálido sobre fondo claro', (tester) async {
    await tester.pumpWidget(screenWith(AppTheme.light()));

    expect(buttonColor(tester), AppColors.spot);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor, AppColors.lightBg);
    expect(scaffold.backgroundColor, isNull, reason: 'el fondo sale del tema, no de la pantalla');
    expect(DefaultTextStyle.of(tester.element(find.text('Pierna'))).style.color, AppColors.lightInk);
  });

  testWidgets('tema oscuro: fondo negro cálido, botones amarillos y texto que se lee bien', (tester) async {
    await tester.pumpWidget(screenWith(AppTheme.dark()));

    expect(buttonColor(tester), AppColors.spot);
    expect(Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor, AppColors.darkBg);
    expect(DefaultTextStyle.of(tester.element(find.text('Pierna'))).style.color, AppColors.darkInk);
  });

  test('en los dos temas el texto tiene buen contraste con el fondo', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final s = theme.colorScheme;
      final name = s.brightness.name;
      expect(contrast(s.onSurface, s.surface), greaterThanOrEqualTo(4.5), reason: 'texto en $name');
      expect(contrast(s.onSurfaceVariant, s.surface), greaterThanOrEqualTo(4.5), reason: 'texto gris en $name');
      expect(contrast(s.primary, s.surface), greaterThanOrEqualTo(4.5), reason: 'texto destacado en $name');
      expect(contrast(s.error, s.surface), greaterThanOrEqualTo(4.5), reason: 'errores en $name');
      expect(contrast(s.onSurface, s.surfaceContainerLow), greaterThanOrEqualTo(4.5), reason: 'tarjetas en $name');
    }
    // El texto del botón amarillo
    expect(contrast(AppColors.onSpot, AppColors.spot), greaterThanOrEqualTo(4.5));
  });

  test('ningún color del tema es el azul o el índigo de antes', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (final color in schemeColors(theme.colorScheme)) {
        expect(isBlue(color), isFalse, reason: '$color en el tema ${theme.brightness.name}');
      }
    }
  });

  test('los títulos usan Spotter Display y el texto Hanken Grotesk, como en la web', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      expect(theme.textTheme.titleLarge?.fontFamily, 'Spotter Display');
      expect(theme.textTheme.headlineMedium?.fontFamily, 'Spotter Display');
      expect(theme.appBarTheme.titleTextStyle?.fontFamily, 'Spotter Display');
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Hanken Grotesk');
      expect(theme.textTheme.labelLarge?.fontFamily, 'Hanken Grotesk');
    }
  });

  group('login sin sesión', () {
    Future<void> pumpLogin(WidgetTester tester, ThemeData theme) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => null);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(theme: theme, home: const LoginScreen()),
        ),
      );
      // La entrada escalonada del login tarda unos 300ms; se asienta para que el logo
      // y sus semánticas estén en reposo antes de comprobarlos
      await tester.pumpAndSettle();
    }

    // El fichero SVG que pinta el logo
    String logoFile(WidgetTester tester) {
      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      return (svg.bytesLoader as SvgAssetLoader).assetName;
    }

    testWidgets('se ve el logo de Spotter, no solo el nombre en texto', (tester) async {
      await pumpLogin(tester, AppTheme.light());

      expect(find.bySemanticsLabel('Spotter'), findsOneWidget);
      expect(find.text('Spotter'), findsNothing, reason: 'el nombre ya no va como texto suelto');
      expect(find.byIcon(Icons.fitness_center), findsNothing, reason: 'ni el icono genérico de antes');
      // En claro, el logo con las letras oscuras
      expect(logoFile(tester), 'assets/logos/spotter-logo-claro.svg');
    });

    testWidgets('en tema oscuro el logo cambia a las letras claras', (tester) async {
      await pumpLogin(tester, AppTheme.dark());

      expect(logoFile(tester), 'assets/logos/spotter-logo-oscuro.svg');
    });
  });

  testWidgets('al cambiar entre Claro, Oscuro y Sistema toda la app cambia y sigue siendo Spotter', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    // El móvil está en oscuro, para ver que "Sistema" lo sigue
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(LoginScreen));
    final themeProvider = context.read<ThemeProvider>();

    Future<ThemeData> choose(ThemeMode mode) async {
      await themeProvider.setMode(mode);
      await tester.pumpAndSettle();
      return Theme.of(tester.element(find.byType(LoginScreen)));
    }

    final light = await choose(ThemeMode.light);
    expect(light.brightness, Brightness.light);
    expect(light.scaffoldBackgroundColor, AppColors.lightBg);
    expect(light.colorScheme.primaryContainer, AppColors.spot);

    final dark = await choose(ThemeMode.dark);
    expect(dark.brightness, Brightness.dark);
    expect(dark.scaffoldBackgroundColor, AppColors.darkBg);
    expect(dark.colorScheme.primaryContainer, AppColors.spot);

    final system = await choose(ThemeMode.system);
    expect(system.brightness, Brightness.dark, reason: 'el móvil está en oscuro');
    expect(system.colorScheme.primaryContainer, AppColors.spot);
  });
}
