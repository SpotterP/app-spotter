import 'dart:async';

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/bending_nav_indicator.dart';
import 'package:app_spotter/widgets/body_weight_card.dart';
import 'package:app_spotter/widgets/muscles_card.dart';
import 'package:app_spotter/widgets/progress_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart';

Widget _host(
  Widget child, {
  ThemeData? theme,
  bool disableAnimations = false,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.dark(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

// El painter vivo del indicador: permite ver dónde está la curva sin mirar píxeles. Se busca como
// descendiente del indicador porque la pantalla de Progreso tiene otros CustomPaint.
BendingNavPainter _painterOf(WidgetTester tester) => tester
        .widget<CustomPaint>(find.descendant(
          of: find.byType(BendingNavIndicator),
          matching: find.byType(CustomPaint),
        ))
        .painter as BendingNavPainter;

// Skeletonizer de skeletonizer 3.x es abstracta (el tipo real es privado), así que no vale
// find.byType: se busca por predicado.
final _skeletonizers = find.byWidgetPredicate((w) => w is Skeletonizer);

// La clave del AnimatedSwitcher del cuerpo de Progreso (los Odómetros de StreakPet también
// llevan AnimatedSwitchers, así que no vale find.byType a secas)
const _sectionSwitcherKey = ValueKey('progress-section-switcher');

void main() {
  group('BendingNavIndicator', () {
    testWidgets('dibuja la pista horizontal y la vertical sin excepción', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 5, selectedIndex: 1),
      )));
      await tester.pumpAndSettle();

      expect(find.byType(BendingNavIndicator), findsOneWidget);
      expect(
        find.descendant(of: find.byType(BendingNavIndicator), matching: find.byType(CustomPaint)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Versión vertical (misma mecánica sobre el eje y)
      await tester.pumpWidget(_host(const SizedBox(
        height: 400,
        width: 40,
        child: BendingNavIndicator(count: 4, selectedIndex: 2, axis: Axis.vertical),
      )));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(BendingNavIndicator), matching: find.byType(CustomPaint)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('con count 0 o índice fuera de rango no peta', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 0, selectedIndex: 0),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 3, selectedIndex: 9),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('al cambiar de índice la curva se desliza animada y termina estable', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 5, selectedIndex: 0, duration: Duration(milliseconds: 400)),
      )));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(_painterOf(tester).focus, closeTo(0.1, 0.001)); // (0 + 0.5) / 5

      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 5, selectedIndex: 3, duration: Duration(milliseconds: 400)),
      )));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.hasRunningAnimations, isTrue);
      // A mitad del camino, la curva va entre el índice viejo y el nuevo
      final mid = _painterOf(tester).focus;
      expect(mid, greaterThan(0.1));
      expect(mid, lessThan(0.7)); // (3 + 0.5) / 5

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(_painterOf(tester).focus, closeTo(0.7, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('honra anchors personalizados para alinearse con chips de distinto ancho', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 3, selectedIndex: 2, anchors: [0.1, 0.4, 0.9]),
      )));
      await tester.pumpAndSettle();
      expect(_painterOf(tester).focus, closeTo(0.9, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('con disableAnimations salta al índice sin animar', (tester) async {
      await tester.pumpWidget(_host(const SizedBox(
        width: 400,
        child: BendingNavIndicator(count: 5, selectedIndex: 0, duration: Duration(milliseconds: 400)),
      )));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(
        const SizedBox(
          width: 400,
          child: BendingNavIndicator(count: 5, selectedIndex: 2, duration: Duration(milliseconds: 400)),
        ),
        disableAnimations: true,
      ));
      // Un solo fotograma basta: con movimiento reducido la curva ya está en el índice nuevo,
      // sin viaje intermedio. (hasRunningAnimations no vale aquí: el host de prueba deja un
      // transitorio de dos fotogramas al reemplazar el árbol, sin relación con el indicador.)
      await tester.pump();
      expect(_painterOf(tester).focus, closeTo(0.5, 0.001));
      await tester.pumpAndSettle();
      expect(_painterOf(tester).focus, closeTo(0.5, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('funciona en tema claro y oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(
          const SizedBox(width: 400, child: BendingNavIndicator(count: 4, selectedIndex: 1)),
          theme: theme,
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('ProgressScreen con secciones animadas', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    });

    Future<void> open(WidgetTester tester, {bool disableAnimations = false}) async {
      tester.view.physicalSize = const Size(420, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        if (path == '/users/me/progress') {
          return {
            'progress': {'totalSessions': 2, 'trainedDays': [], 'exercises': []},
          };
        }
        if (path == '/users/me/progress/summary') {
          return {
            'summary': {'weeklyStreak': 3, 'weekSessions': 2, 'weeklyGoal': 4, 'records': [], 'weeks': []},
          };
        }
        if (path.startsWith('/users/me/sessions?')) {
          return {'sessions': [], 'pagination': {'hasNextPage': false}};
        }
        if (path == '/users/me/workouts') return {'workouts': []};
        throw ApiException('Sin datos', 500);
      });
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          builder: disableAnimations
              ? (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(disableAnimations: true),
                    child: child!,
                  )
              : null,
          home: const ProgressScreen(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('el cambio de sección anima con AnimatedSwitcher y el indicador se alinea con los chips', (tester) async {
      await open(tester);

      // El indicador vive debajo de los chips y sigue sus anchos reales
      expect(find.byType(BendingNavIndicator), findsOneWidget);
      expect(find.byKey(_sectionSwitcherKey), findsOneWidget);
      final indicator = tester.widget<BendingNavIndicator>(find.byType(BendingNavIndicator));
      expect(indicator.count, 5);
      expect(indicator.selectedIndex, ProgressSection.resumen.index);
      expect(indicator.anchors, hasLength(5));
      // Los anchors medidos no son equiespaciados: los chips miden distinto
      expect(indicator.anchors, isNot(contains(0.1)));

      // Al pulsar Cuerpo arranca la transición del cuerpo y el indicador se desliza
      await tester.ensureVisible(find.text('Cuerpo'));
      await tester.tap(find.text('Cuerpo'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      expect(find.byType(MusclesCard), findsOneWidget);

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(MusclesCard), findsOneWidget);
      expect(find.text('Últimos entrenos'), findsNothing);
      expect(_painterOf(tester).focus, closeTo(0.3, 0.06)); // centro del chip Cuerpo medido
      expect(tester.takeException(), isNull);
    });

    testWidgets('con disableAnimations el cuerpo salta de sección sin animar', (tester) async {
      await open(tester, disableAnimations: true);

      await tester.ensureVisible(find.text('Cuerpo'));
      await tester.tap(find.text('Cuerpo'));
      await tester.pump();
      // Un fotograma y el cuerpo ya es el de Cuerpo: sin fundido ni deslizamiento
      expect(find.byType(MusclesCard), findsOneWidget);
      expect(find.text('Últimos entrenos'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Skeletonizer en las tarjetas de Progreso', () {
    testWidgets('ProgressSummaryCard muestra esqueleto mientras carga, no un círculo', (tester) async {
      final gate = Completer<ProgressSummary>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ProgressSummaryCard(refreshKey: 'a', loader: () => gate.future)),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 50));

      expect(_skeletonizers, findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      gate.completeError(ApiException('No se pudo cargar', 500));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo cargar'), findsOneWidget);
    });

    testWidgets('BodyWeightCard muestra esqueleto mientras carga y luego la gráfica', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});

      final gate = Completer<Map<String, dynamic>>();
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) => gate.future);
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: BodyWeightCard()))),
      ));
      await tester.pump(const Duration(milliseconds: 50));

      expect(_skeletonizers, findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      gate.complete({'bodyWeights': []});
      await tester.pumpAndSettle();
      expect(_skeletonizers, findsNothing);
      expect(find.textContaining('Todavía no has apuntado tu peso'), findsOneWidget);
    });
  });
}