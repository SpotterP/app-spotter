// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:ui' show Tristate;

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_palette.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/visual_theme_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Temas visuales (app-spotter#317, S1): paletas y ThemeData de cada tema en claro y oscuro, que
// elegir un tema repinte la app con su paleta, que la elección se guarde y recupere, y que Cromo
// siga siendo exactamente el aspecto de siempre.
void main() {
  group('paletas y ThemeData por tema', () {
    // Valores exactos del artboard design/spotter-temas-visuales/01-temas-visuales.html
    const expected = <VisualTheme, Map<Brightness, Map<String, Color>>>{
      VisualTheme.cromo: {
        Brightness.light: {
          'bg': Color(0xFFEFF1F4),
          'accent': Color(0xFFFFD012),
          'accentText': Color(0xFF725500),
          'cardTop': Color(0xFFFFFFFF),
          'cardEdge': Color(0xFFDDE3EA),
          'ink': Color(0xFF12151A),
        },
        Brightness.dark: {
          'bg': Color(0xFF0A0A0C),
          'accent': Color(0xFFFFD012),
          'accentText': Color(0xFFFFD012),
          'cardTop': Color(0xFF2B2E34),
          'cardEdge': Color(0xFF3C3F46),
          'ink': Color(0xFFF2F4F6),
        },
      },
      VisualTheme.neon: {
        Brightness.light: {
          'bg': Color(0xFFF4F5FF),
          'accent': Color(0xFF00CFE8),
          'accentText': Color(0xFF00758F),
          'cardTop': Color(0xFFFFFFFF),
          'cardEdge': Color(0xFFD4D8F5),
          'ink': Color(0xFF0D0F24),
        },
        Brightness.dark: {
          'bg': Color(0xFF07070F),
          'accent': Color(0xFF00E5FF),
          'accentText': Color(0xFF00E5FF),
          'cardTop': Color(0xFF1C1D36),
          'cardEdge': Color(0xFF3A3C6E),
          'ink': Color(0xFFF2F3FF),
        },
      },
      VisualTheme.pastel: {
        Brightness.light: {
          'bg': Color(0xFFFDF5F7),
          'accent': Color(0xFFF4A6C2),
          'accentText': Color(0xFFA8326A),
          'cardTop': Color(0xFFFFFFFF),
          'cardEdge': Color(0xFFF1D8E4),
          'ink': Color(0xFF3A2632),
        },
        Brightness.dark: {
          'bg': Color(0xFF1B1320),
          'accent': Color(0xFFF7A8C4),
          'accentText': Color(0xFFF9B6CE),
          'cardTop': Color(0xFF35263E),
          'cardEdge': Color(0xFF4E3A5C),
          'ink': Color(0xFFFBEEF5),
        },
      },
      VisualTheme.oceano: {
        Brightness.light: {
          'bg': Color(0xFFEEF7FB),
          'accent': Color(0xFF16A9C9),
          'accentText': Color(0xFF0A6E8A),
          'cardTop': Color(0xFFFFFFFF),
          'cardEdge': Color(0xFFCFE4F0),
          'ink': Color(0xFF0B2735),
        },
        Brightness.dark: {
          'bg': Color(0xFF06141C),
          'accent': Color(0xFF2DD4BF),
          'accentText': Color(0xFF4FE3D0),
          'cardTop': Color(0xFF16394F),
          'cardEdge': Color(0xFF2A5A72),
          'ink': Color(0xFFEAF6FB),
        },
      },
    };

    test('cada tema construye ThemeData en claro y oscuro con su paleta', () {
      for (final visual in VisualTheme.values) {
        for (final brightness in Brightness.values) {
          final data = AppTheme.theme(visual, brightness);
          final palette = data.extension<AppPalette>();
          final tokens = expected[visual]![brightness]!;

          expect(palette, isNotNull, reason: '$visual $brightness sin ThemeExtension');
          expect(palette!.theme, visual);
          expect(palette.brightness, brightness);
          expect(data.brightness, brightness);

          // Swatches exactos del artboard
          expect(palette.bg, tokens['bg']);
          expect(palette.accent, tokens['accent']);
          expect(palette.accentText, tokens['accentText']);
          expect(palette.cardTop, tokens['cardTop']);
          expect(palette.cardEdge, tokens['cardEdge']);
          expect(palette.ink, tokens['ink']);

          // Mapeo token -> ColorScheme del pie del artboard
          expect(data.scaffoldBackgroundColor, palette.bg);
          expect(data.colorScheme.surface, palette.bg);
          expect(data.colorScheme.onSurface, palette.ink);
          expect(data.colorScheme.onSurfaceVariant, palette.inkMuted);
          expect(data.colorScheme.surfaceContainerLow, palette.surface);
          expect(data.colorScheme.surfaceContainerHigh, palette.surfaceRaised);
          expect(data.colorScheme.outlineVariant, palette.border);
          expect(data.colorScheme.outline, palette.borderStrong);
          expect(data.colorScheme.primary, palette.accentText);
          expect(data.colorScheme.secondary, palette.accentText);
          expect(data.colorScheme.primaryContainer, palette.accent);
          expect(data.colorScheme.onPrimaryContainer, palette.onAccent);
          expect(data.colorScheme.secondaryContainer, palette.accentTint);
          expect(data.colorScheme.tertiary, palette.success);
          expect(data.colorScheme.error, palette.danger);
          expect(data.colorScheme.onError, palette.onDanger);

          // El botón principal usa el degradado y el texto del tema
          final buttonStyle = data.filledButtonTheme.style!;
          expect(buttonStyle.backgroundColor!.resolve({}), palette.accent);
          expect(buttonStyle.foregroundColor!.resolve({}), palette.onButton);
        }
      }
    });

    test('cromo conserva exactamente los colores de siempre', () {
      final light = AppPalette.cromoLight;
      expect(light.bg, AppColors.lightBg);
      expect(light.surface, AppColors.lightSurface);
      expect(light.surfaceRaised, AppColors.lightSurfaceRaised);
      expect(light.border, AppColors.lightBorder);
      expect(light.borderStrong, AppColors.lightBorderStrong);
      expect(light.ink, AppColors.lightInk);
      expect(light.inkMuted, AppColors.lightInkMuted);
      expect(light.accent, AppColors.spot);
      expect(light.accentPressed, AppColors.spotPressed);
      expect(light.onAccent, AppColors.onSpot);
      expect(light.accentText, AppColors.lightSpotText);
      expect(light.accentTint, AppColors.lightSpotTint);
      expect(light.success, AppColors.lightSuccess);
      expect(light.danger, AppColors.lightDanger);
      expect(light.onDanger, AppColors.lightOnDanger);
      expect(light.cardTop, AppColors.chromeLightTop);
      expect(light.cardMid, AppColors.chromeLightMid);
      expect(light.cardEnd, AppColors.chromeLightEnd);
      expect(light.cardEdge, AppColors.chromeLightEdge);
      expect(light.buttonTop, AppColors.spotMetalTop);
      expect(light.buttonMid, AppColors.spotMetalMid);
      expect(light.buttonBottom, AppColors.spotMetalBottom);
      expect(light.onButton, AppColors.onSpotMetal);

      final dark = AppPalette.cromoDark;
      expect(dark.bg, AppColors.darkBg);
      expect(dark.surface, AppColors.darkSurface);
      expect(dark.surfaceRaised, AppColors.darkSurfaceRaised);
      expect(dark.border, AppColors.darkBorder);
      expect(dark.borderStrong, AppColors.darkBorderStrong);
      expect(dark.ink, AppColors.darkInk);
      expect(dark.inkMuted, AppColors.darkInkMuted);
      expect(dark.accent, AppColors.spot);
      expect(dark.accentText, AppColors.darkSpotText);
      expect(dark.accentTint, AppColors.darkSpotTint);
      expect(dark.success, AppColors.darkSuccess);
      expect(dark.danger, AppColors.darkDanger);
      expect(dark.onDanger, AppColors.darkOnDanger);
      expect(dark.cardTop, AppColors.chromeTop);
      expect(dark.cardMid, AppColors.chromeMid);
      expect(dark.cardEnd, AppColors.chromeEnd);
      expect(dark.cardEdge, AppColors.chromeEdge);
      expect(dark.buttonAltTop, AppColors.chromeButtonTop);
      expect(dark.buttonAltBottom, AppColors.chromeButtonBottom);

      // AppTheme.light()/dark() siguen siendo Cromo con el mismo ColorScheme
      final lightTheme = AppTheme.light();
      expect(lightTheme.scaffoldBackgroundColor, AppColors.lightBg);
      expect(lightTheme.colorScheme.primaryContainer, AppColors.spot);
      expect(lightTheme.colorScheme.primary, AppColors.lightSpotText);
      expect(lightTheme.colorScheme.error, AppColors.lightDanger);
      expect(lightTheme.colorScheme.outline, AppColors.lightBorderStrong);

      final darkTheme = AppTheme.dark();
      expect(darkTheme.scaffoldBackgroundColor, AppColors.darkBg);
      expect(darkTheme.colorScheme.primaryContainer, AppColors.spot);
      expect(darkTheme.colorScheme.primary, AppColors.darkSpotText);
      expect(darkTheme.colorScheme.error, AppColors.darkDanger);
      expect(darkTheme.colorScheme.outline, AppColors.darkBorderStrong);
    });

    test('las muestras del selector usan la variante característica de cada tema', () {
      expect(VisualTheme.cromo.swatch, [AppColors.darkBg, AppColors.spot, AppColors.darkSpotText]);
      expect(VisualTheme.neon.swatch, const [Color(0xFF07070F), Color(0xFF00E5FF), Color(0xFF00E5FF)]);
      expect(VisualTheme.pastel.swatch, const [Color(0xFFFDF5F7), Color(0xFFF4A6C2), Color(0xFFA8326A)]);
      expect(VisualTheme.oceano.swatch, const [Color(0xFFEEF7FB), Color(0xFF16A9C9), Color(0xFF0A6E8A)]);
    });
  });

  group('ThemeProvider con tema visual', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('por defecto el tema visual es Cromo', () async {
      final provider = ThemeProvider();
      await provider.loadTheme();

      expect(provider.visualTheme, VisualTheme.cromo);
    });

    test('el tema visual se guarda en SharedPreferences y se recupera al reabrir', () async {
      final provider = ThemeProvider();
      await provider.setVisual(VisualTheme.oceano);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('visualTheme'), 'oceano');

      final reopened = ThemeProvider();
      await reopened.loadTheme();
      expect(reopened.visualTheme, VisualTheme.oceano);
    });

    test('loadTheme restaura el modo claro/oscuro y el tema visual guardados', () async {
      SharedPreferences.setMockInitialValues({'themeMode': 'dark', 'visualTheme': 'pastel'});
      final provider = ThemeProvider();

      await provider.loadTheme();

      expect(provider.mode, ThemeMode.dark);
      expect(provider.visualTheme, VisualTheme.pastel);
    });

    test('un tema visual guardado desconocido cae en Cromo sin romper el modo', () async {
      SharedPreferences.setMockInitialValues({'themeMode': 'light', 'visualTheme': 'inexistente'});
      final provider = ThemeProvider();

      await provider.loadTheme();

      expect(provider.mode, ThemeMode.light);
      expect(provider.visualTheme, VisualTheme.cromo);
    });
  });

  group('selector de tema visual', () {
    testWidgets('tiene los 4 temas con muestra, check, semántica y objetivos >= 48dp',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: VisualThemePicker(selected: VisualTheme.pastel, onChanged: (_) {}),
            ),
          ),
        ),
      );

      for (final visual in VisualTheme.values) {
        final label = find.text(visual.label);
        expect(label, findsOneWidget);
        final inkWell = find.ancestor(of: label, matching: find.byType(InkWell));
        expect(inkWell, findsOneWidget);
        final size = tester.getSize(inkWell);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));

        final node = tester.getSemantics(find.bySemanticsLabel(visual.label));
        expect(node.flagsCollection.isButton, isTrue);
        expect(
          node.flagsCollection.isSelected,
          visual == VisualTheme.pastel ? Tristate.isTrue : Tristate.isFalse,
        );
      }

      // Solo el elegido lleva la marca de check
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      handle.dispose();
    });

    testWidgets('al tocar un tema avisa con ese tema', (tester) async {
      final changes = <VisualTheme>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: VisualThemePicker(selected: VisualTheme.cromo, onChanged: changes.add)),
        ),
      );

      for (final visual in [VisualTheme.neon, VisualTheme.pastel, VisualTheme.oceano, VisualTheme.cromo]) {
        await tester.tap(find.text(visual.label));
        await tester.pumpAndSettle();
      }

      expect(changes, [VisualTheme.neon, VisualTheme.pastel, VisualTheme.oceano, VisualTheme.cromo]);
    });

    testWidgets('elegir un tema en el selector repinta la app con su paleta y lo guarda',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeProvider();
      await theme.setMode(ThemeMode.light);

      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>.value(
          value: theme,
          child: Consumer<ThemeProvider>(
            builder: (_, provider, __) => MaterialApp(
              theme: AppTheme.theme(provider.visualTheme, Brightness.light),
              darkTheme: AppTheme.theme(provider.visualTheme, Brightness.dark),
              themeMode: provider.mode,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      ColoredBox(
                        key: const ValueKey('probe'),
                        color: context.palette.accent,
                        child: const SizedBox(width: 40, height: 40),
                      ),
                      VisualThemePicker(
                        selected: provider.visualTheme,
                        onChanged: provider.setVisual,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color probeColor() =>
          tester.widget<ColoredBox>(find.byKey(const ValueKey('probe'))).color;

      // Al abrir con Cromo se pinta el amarillo de siempre
      expect(probeColor(), AppColors.spot);

      // Elegir Neón repinta con el cian vivo de Neón en claro
      await tester.tap(find.text('Neón'));
      await tester.pumpAndSettle();
      expect(theme.visualTheme, VisualTheme.neon);
      expect(probeColor(), const Color(0xFF00CFE8));

      // Elegir Pastel repinta con el rosa de Pastel en claro
      await tester.tap(find.text('Pastel'));
      await tester.pumpAndSettle();
      expect(probeColor(), const Color(0xFFF4A6C2));

      // La elección queda guardada para la próxima vez
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('visualTheme'), 'pastel');
    });

    testWidgets('el cambio de modo claro/oscuro sigue funcionando con cada tema visual',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = ThemeProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>.value(
          value: theme,
          child: Consumer<ThemeProvider>(
            builder: (_, provider, __) => MaterialApp(
              theme: AppTheme.theme(provider.visualTheme, Brightness.light),
              darkTheme: AppTheme.theme(provider.visualTheme, Brightness.dark),
              themeMode: provider.mode,
              home: Builder(
                builder: (context) => Scaffold(
                  body: ColoredBox(
                    key: const ValueKey('probe'),
                    color: context.palette.accent,
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Color probeColor() =>
          tester.widget<ColoredBox>(find.byKey(const ValueKey('probe'))).color;

      for (final visual in VisualTheme.values) {
        await theme.setMode(ThemeMode.light);
        await theme.setVisual(visual);
        await tester.pumpAndSettle();
        expect(probeColor(), visual.palette(Brightness.light).accent);

        await theme.setMode(ThemeMode.dark);
        await tester.pumpAndSettle();
        expect(probeColor(), visual.palette(Brightness.dark).accent);

        await theme.setMode(ThemeMode.system);
        await tester.pumpAndSettle();
        // En los tests el brillo del sistema es claro
        expect(probeColor(), visual.palette(Brightness.light).accent);
      }
    });

    testWidgets('en Perfil, elegir un tema visual actualiza el ThemeProvider', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
          httpRequest: (path, {method = 'GET', body, token}) async => {'user': <String, dynamic>{}});
      auth.user = User.fromJson({
        '_id': 'u1',
        'name': 'Marta Pérez',
        'email': 'marta@example.com',
        'role': 'USER'
      });
      final theme = ThemeProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<ThemeProvider>.value(value: theme),
            ChangeNotifierProvider(create: (_) => UsageProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tema visual'), findsOneWidget);
      await tester.tap(find.text('Océano'));
      await tester.pumpAndSettle();
      expect(theme.visualTheme, VisualTheme.oceano);

      // El selector de modo de al lado sigue funcionando igual
      await tester.tap(find.text('Claro'));
      await tester.pumpAndSettle();
      expect(theme.mode, ThemeMode.light);
    });
  });
}
