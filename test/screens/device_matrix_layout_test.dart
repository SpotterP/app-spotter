import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/chrome_scaffold.dart';
import 'package:app_spotter/widgets/home/mood_card.dart';
import 'package:app_spotter/widgets/training_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nav_bar_helpers.dart';

// Matriz de dispositivos (app-spotter#264 / S4): el ajuste de medidas que se hizo
// sobre el iPhone 14 Pro (barra de abajo compacta, sin SafeArea exterior en
// Entrenar y Plan, botones de ánimo a ancho completo) no debe romperse en ningún
// otro dispositivo. Cada perfil se prueba con texto a 1.0x y a 1.3x en tema
// oscuro y exige:
//
// 1. Sin desbordes ni excepciones de layout al abrir la app y al recorrer las
//    cinco pestañas.
// 2. La barra de abajo sigue siendo compacta: del borde superior de la píldora al
//    borde inferior de la pantalla hay como mucho 56 + 24 pt (56 de píldora más
//    el hueco para el indicador de inicio, recortado a 24 máximo).
// 3. La píldora flota: deja debajo el hueco del SafeArea y el fondo de la pantalla
//    llega hasta el borde inferior, sin ninguna franja vacía (ni negra ni de otro
//    color).
// 4. En Entrenar, el encabezado y la primera tarjeta no quedan tapados por la
//    barra de estado: su borde superior está por debajo del inset superior.
// 5. Los cinco botones de ánimo de ReadinessCard reparten el ancho de la tarjeta
//    en una sola fila, sin hueco muerto a la derecha.

// (etiqueta, ancho, alto, inset superior, inset inferior en padding, viewPadding
// inferior). El perfil de Android con botones de 3 tiene viewPadding inferior de
// 48 que NO llega al padding (padding inferior 0), como en el móvil real.
const _profiles = <(String, double, double, double, double, double)>[
  ('iPhone SE', 375, 667, 20, 0, 0),
  ('iPhone 14 Pro', 393, 852, 59, 34, 34),
  ('iPhone Pro Max', 430, 932, 59, 34, 34),
  ('Android pequeño', 360, 640, 24, 0, 0),
  ('Android con gestos', 412, 915, 32, 24, 24),
  ('Android con 3 botones', 412, 915, 32, 0, 48),
  ('Tableta', 820, 1180, 24, 20, 20),
];

// API falsa mínima: respuestas válidas y vacías para todo lo que piden las
// pestañas, más una readiness completa para que ReadinessCard se pinte entero
Future<Map<String, dynamic>> _fakeApi(String method, String path) async {
  final base = path.split('?').first;
  return switch (base) {
    '/users/me/workouts' => {
        'workouts': [
          {'_id': 'w1', 'name': 'Pierna', 'days': <String>[], 'exercises': <dynamic>[]},
        ]
      },
    '/users/me/sessions/days' => {'days': <String>[]},
    '/users/me/progress/summary' => {'summary': <String, dynamic>{}},
    '/users/me/progress' => {'progress': <String, dynamic>{}},
    '/users/me/progress/muscles' => {'muscles': <String, dynamic>{}},
    '/users/me/meals' => {'meals': <dynamic>[]},
    '/users/me/sessions' => {'sessions': <dynamic>[], 'pagination': <String, dynamic>{}},
    '/users/me' => {'user': <String, dynamic>{}, 'profile': <String, dynamic>{}},
    '/users/me/friends' => {'friends': <dynamic>[], 'requests': <dynamic>[]},
    '/users/me/readiness/today' => {
        'readiness': {
          'date': '2026-12-29',
          'level': 'YELLOW',
          'enoughData': true,
          'recommendation': 'MAINTAIN',
          'summary': 'Día normal.',
          'signals': [
            {'key': 'mood', 'value': 4, 'unit': '/5', 'effect': 'FAVOR', 'reason': 'Te sientes bien'},
          ],
          'missing': <String>[],
          'note': '',
        },
      },
    _ => <String, dynamic>{},
  };
}

AuthProvider _loggedUser() {
  final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => _fakeApi(method, path));
  auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
  auth.token = 't';
  auth.refreshToken = 'r';
  return auth;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });
  tearDown(() {
    TrainingDraftStore.current.value = null;
  });

  for (final (label, width, height, top, bottom, viewBottom) in _profiles) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('matriz $label (${width}x$height, insets $top/$bottom) con texto a ${scale}x', (tester) async {
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        addTearDown(tester.view.reset);
        tester.view.physicalSize = Size(width, height);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
        tester.view.viewPadding = FakeViewPadding(top: top, bottom: viewBottom);
        tester.platformDispatcher.textScaleFactorTestValue = scale;

        final auth = _loggedUser();
        addTearDown(auth.dispose);
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: auth,
            child: MultiProvider(
              providers: [
                ChangeNotifierProvider(create: (_) => ThemeProvider()),
                ChangeNotifierProvider(create: (_) => UsageProvider()),
              ],
              // Tema oscuro a propósito: la matriz cubre el tema que usa el móvil
              // por defecto, no solo el claro de los tests anteriores
              child: MaterialApp(theme: AppTheme.dark(), home: const HomeScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'desborde al abrir $label con texto a ${scale}x');

        // (2) Barra de abajo compacta: 66 pt de chapa (píldora flotante), y flota dejando
        // debajo el hueco del indicador de inicio (34 en los iPhone, 12 de mínimo)
        final navRect = navPillRect(tester);
        expect(navRect.height, 66, reason: 'la barra de abajo no es compacta en $label');
        expect(navRect.bottom, moreOrLessEquals(height - (bottom < 12 ? 12 : bottom)), reason: 'la píldora no respeta el hueco inferior en $label');

        // (3) Detrás de la píldora el fondo de la pantalla llega al borde inferior: sin franja
        expect(tester.getRect(find.byType(ChromeGlow).first).bottom, moreOrLessEquals(height), reason: 'el fondo de la pantalla no llega al borde inferior en $label');

        // (4) En Entrenar, el encabezado y la primera tarjeta no quedan bajo la barra
        // de estado: su borde superior respeta el inset superior del dispositivo
        expect(tester.getRect(find.byType(TrainingHeader)).top, greaterThanOrEqualTo(top), reason: 'el encabezado de Entrenar queda bajo la barra de estado en $label');
        final firstCard = find.descendant(of: find.byType(TrainingScreen), matching: find.byType(MetalSurface)).first;
        expect(tester.getRect(firstCard).top, greaterThanOrEqualTo(top), reason: 'la primera tarjeta de Entrenar queda bajo la barra de estado en $label');

        // (5) Los cinco botones de ánimo reparten el ancho de la tarjeta. La
        // tarjeta está profunda en la lista de Entrenar: se baja hasta ella
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('mood-5')),
          300,
          scrollable: find.descendant(of: find.byType(TrainingScreen), matching: find.byType(Scrollable)).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'desborde al llegar a la readiness en $label');

        final moodRects = [
          for (var mood = 1; mood <= 5; mood++) tester.getRect(find.byKey(ValueKey<String>('mood-$mood'))),
        ];
        final cardRect = tester.getRect(find.descendant(of: find.byType(MoodCard), matching: find.byType(MetalSurface)));

        // Una sola fila, misma altura en los cinco (>= 48 dp de objetivo de toque)
        for (final r in moodRects) {
          expect(r.top, moreOrLessEquals(moodRects.first.top, epsilon: 0.5), reason: 'los botones de ánimo no están en una fila en $label');
          expect(r.height, greaterThanOrEqualTo(48), reason: 'botón de ánimo demasiado pequeño en $label');
          expect(r.width, moreOrLessEquals(moodRects.first.width, epsilon: 0.5), reason: 'los botones de ánimo no reparten el ancho en $label');
        }
        // Del borde interno izquierdo al derecho de la tarjeta: sin hueco muerto
        expect(moodRects.first.left, moreOrLessEquals(cardRect.left + 6, epsilon: 1.5), reason: 'el primer botón de ánimo no pegue al borde de la tarjeta en $label');
        expect(moodRects.last.right, moreOrLessEquals(cardRect.right - 6, epsilon: 1.5), reason: 'queda hueco muerto a la derecha de los botones de ánimo en $label');

        // (1) Las otras cuatro pestañas también se dibujan sin desbordes
        for (final icon in [
          Icons.calendar_month_outlined, // Plan
          Icons.bar_chart_outlined, // Progreso
          Icons.restaurant_outlined, // Comidas
          Icons.person_outline, // Perfil
          Icons.fitness_center_outlined, // Entrenar
        ]) {
          await tester.tap(find.byKey(navSlotKey(navTabIds[icon]!)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'desborde al cambiar de pestaña en $label con texto a ${scale}x');
        }
      });
    }
  }
}