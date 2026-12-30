import 'package:app_spotter/main.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// app-spotter#264 / S4: la app se adapta a cada pantalla sin recortes ni desbordes.
//
// Cubre: (1) el clamp global de la escala de texto en lib/main.dart (TextScaler que
// entra a 1.6x sale como mucho a 1.25x, y uno de 0.5x no baja de 0.85x); (2) el
// constrainedBox de ancho para pantallas anchas (tabletas / landscape web) que deja
// los móviles <= 640px a ancho completo; y (3) HomeScreen + las cinco pestañas
// dibujadas sin excepciones de layout (RenderFlex desbordado) en móvil estrecho
// (320x640), móvil normal (360x640), iPhone estándar (390x844), iPhone grande
// (430x932) y landscape (844x390), con texto del sistema a 1.0x y a 1.4x. Además
// verifica que la barra de abajo respeta el SafeArea inferior (indicador de inicio)
// y que el TrainingBar no la pisa.

// Viewports que se prueban: (ancho, alto, etiqueta)
const _viewports = <(int, int, String)>[
  (320, 640, 'móvil estrecho'),
  (360, 640, 'móvil estrecho 360'),
  (390, 844, 'iPhone estándar'),
  (430, 932, 'iPhone grande'),
  (844, 390, 'landscape'),
];

// API falsa mínima: respuestas válidas y vacías para todo lo que piden las pestañas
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

void _setUpMocks() {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  TrainingDraftStore.current.value = null;
}

// Un entreno a medias, para que el TrainingBar de abajo ocupe sitio
TrainingDraft _draft() {
  final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
  exercise.sets.addAll([ActiveSet(reps: 10, weight: 60), ActiveSet(reps: 10, weight: 60)]);
  return TrainingDraft(
    userId: 'u1',
    workoutId: 'w1',
    workoutName: 'Pierna',
    startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
    exercises: [exercise],
  );
}

// El scale efectivo (para un fontSize de 100) en el contexto de un finder
double _effectiveScale(WidgetTester tester, Finder target) {
  final element = tester.element(target);
  return MediaQuery.textScalerOf(element).scale(100);
}

void main() {
  setUp(_setUpMocks);
  tearDown(() {
    TrainingDraftStore.current.value = null;
  });

  group('clamp global de la escala de texto (main.dart)', () {
    testWidgets('MyApp limita la escala del sistema a 1.25 aunque el móvil pida 1.6', (tester) async {
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;

      final auth = _loggedUser();
      // MyApp lleva su propio MultiProvider: no se envuelve fuera ni se disposal a mano
      // (mismo patrón que test/app_flow_test.dart)
      await tester.pumpWidget(MyApp(auth: auth));
      await tester.pumpAndSettle();

      // La barra de abajo existe: hay sesión y estamos dentro
      expect(find.byType(NavigationBar), findsOneWidget);
      // Un TextScaler.linear(1.6) entrante se recorta a lo sumo 1.25 en toda la app
      expect(_effectiveScale(tester, find.byType(NavigationBar)), lessThanOrEqualTo(125));
    });

    testWidgets('SpotterResponsiveLayout recorta la escala por arriba y por abajo', (tester) async {
      Future<double> effectiveScale(double incoming) async {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(incoming)),
              child: SpotterResponsiveLayout(
                child: Builder(
                  builder: (context) => Text('hola', textDirection: TextDirection.ltr),
                ),
              ),
            ),
          ),
        ));
        await tester.pump();
        return _effectiveScale(tester, find.text('hola'));
      }

      expect(await effectiveScale(1.6), 125); // 1.6 entrante -> mucho a 1.25
      expect(await effectiveScale(0.5), 85); // 0.5 entrante -> no baja de 0.85
      expect(await effectiveScale(1.0), 100); // la escala normal pasa tal cual
      expect(await effectiveScale(1.2), 120); // dentro del rango, sin tocar
    });
  });

  group('pantallas anchas (> 640px) con ancho contenido', () {
    testWidgets('el contenido se limita a 640px y queda centrado; en móvil va a ancho completo', (tester) async {
      addTearDown(tester.view.reset);

      Future<Rect> contentBox(double screenWidth) async {
        tester.view.physicalSize = Size(screenWidth, 800);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: SpotterResponsiveLayout(
            child: Container(key: const Key('contenido'), color: const Color(0xFF00FF00)),
          ),
        ));
        await tester.pump();
        return tester.getRect(find.byKey(const Key('contenido')));
      }

      // Tableta / landscape web: el contenido se limita a 640px y queda centrado
      final tablet = await contentBox(1024);
      expect(tablet.width, 640);
      expect(tablet.left, moreOrLessEquals((1024 - 640) / 2));
      expect((await contentBox(641)).width, 640);

      // Móviles: ancho completo, sin recortes
      expect((await contentBox(390)).width, 390);
      expect((await contentBox(640)).width, 640);
    });
  });

  group('HomeScreen y las cinco pestañas en todos los viewports', () {
    for (final (width, height, label) in _viewports) {
      for (final scale in [1.0, 1.4]) {
        testWidgets('sin desbordes de layout en $label (${width}x$height) con texto a ${scale}x', (tester) async {
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          addTearDown(tester.view.reset);
          tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;

          final auth = _loggedUser();
          addTearDown(auth.dispose);
          await tester.pumpWidget(
            ChangeNotifierProvider<AuthProvider>.value(
              value: auth,
              child: ChangeNotifierProvider<ThemeProvider>(
                create: (_) => ThemeProvider(),
                child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'desborde al abrir $label');

          // Recorre las cinco pestañas: cada cuerpo debe dibujarse sin desbordes
          for (final icon in [
            Icons.calendar_month_outlined, // Plan
            Icons.bar_chart_outlined, // Progreso
            Icons.restaurant_outlined, // Comidas
            Icons.person_outline, // Perfil
            Icons.fitness_center_outlined, // Entrenar
          ]) {
            await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon)));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'desborde al cambiar de pestaña en $label');
          }
        });
      }
    }
  });

  group('SafeArea inferior y TrainingBar', () {
    testWidgets('la barra de abajo respeta el indicador de inicio (viewPadding inferior de 34px)', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);

      final auth = _loggedUser();
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: ChangeNotifierProvider<ThemeProvider>(
            create: (_) => ThemeProvider(),
            child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // La barra llega hasta el borde inferior de la pantalla y su alto incluye el
      // SafeArea inferior: el contenido (iconos y etiquetas) queda por encima del indicador
      final navRect = tester.getRect(find.byType(NavigationBar));
      expect(navRect.bottom, moreOrLessEquals(844));
      expect(navRect.height, greaterThanOrEqualTo(80 + 34 - 0.001));
    });

    testWidgets('el TrainingBar no se solapa con el indicador de inicio ni desborda en landscape', (tester) async {
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(top: 0, bottom: 20);
      tester.view.padding = const FakeViewPadding(top: 0, bottom: 20);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;

      final auth = _loggedUser();
      addTearDown(auth.dispose);
      TrainingDraftStore.current.value = _draft();

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: ChangeNotifierProvider<ThemeProvider>(
            create: (_) => ThemeProvider(),
            child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // La barra del entreno está visible y justo encima de la barra de navegación
      expect(find.byType(TrainingBar), findsOneWidget);
      final barRect = tester.getRect(find.byType(TrainingBar));
      final navRect = tester.getRect(find.byType(NavigationBar));
      expect(barRect.bottom, lessThanOrEqualTo(navRect.top + 0.001));
      // Y la barra de navegación sigue respetando su SafeArea inferior
      expect(tester.getRect(find.byType(NavigationBar)).bottom, moreOrLessEquals(390));
    });
  });
}