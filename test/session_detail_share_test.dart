// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Compartir un entrenamiento desde su detalle: compartir, dejar de compartir y fallar sin conexión (issue #144)
void main() {
  late List<String> calls;
  late List<String> opened;
  late ApiException? shareFails;
  late List<bool> sharedChanges;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    opened = [];
    shareFails = null;
    sharedChanges = [];
  });

  Future<void> open(WidgetTester tester, {bool shared = false}) async {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (!path.endsWith('/share')) return {'session': <String, dynamic>{}};
        calls.add('$method $path');
        if (shareFails != null) throw shareFails!;
        if (method == 'DELETE') return null;
        return {'token': 'abc123', 'url': '/shared/sessions/abc123'};
      },
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: SessionDetailScreen(
            session: TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: [], shared: shared),
            routineName: 'Pierna',
            linkSharer: (link) async => opened.add(link),
            onSharedChanged: sharedChanges.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('comparto un entrenamiento: se abre el menú con el enlace', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(opened.single, endsWith('/shared/sessions/abc123'));
    expect(find.byTooltip('Dejar de compartir'), findsOneWidget);
    expect(find.byTooltip('Compartir'), findsNothing);
  });

  testWidgets('dejo de compartir: confirmo, el enlace se quita y veo que ya no está compartido', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    // Sin confirmar todavía no se ha quitado nada
    expect(calls, ['POST /users/me/sessions/s1/share']);

    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share', 'DELETE /users/me/sessions/s1/share']);
    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.byTooltip('Dejar de compartir'), findsNothing);
    expect(find.text('Has dejado de compartir este entrenamiento'), findsOneWidget);
  });

  testWidgets('si cancelo la confirmación el enlace sigue funcionando', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(find.byTooltip('Dejar de compartir'), findsOneWidget);
  });

  testWidgets('sin conexión veo un error y no se abre el menú', (tester) async {
    await open(tester);
    shareFails = ApiException('No se puede conectar con la API', 0);

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No se puede conectar'), findsOneWidget);
    expect(opened, isEmpty);
    expect(find.byTooltip('Compartir'), findsOneWidget);
  });

  testWidgets('avisa a quien abrió el detalle al compartir y al dejar de compartir, no si falla ni si cancelo',
      (tester) async {
    await open(tester);
    shareFails = ApiException('No se puede conectar con la API', 0);
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    expect(sharedChanges, isEmpty);

    shareFails = null;
    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    expect(sharedChanges, [true]);

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(sharedChanges, [true]);

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();
    expect(sharedChanges, [true, false]);
  });

  testWidgets('un entrenamiento que ya compartí se abre con Dejar de compartir', (tester) async {
    await open(tester, shared: true);

    expect(find.byTooltip('Dejar de compartir'), findsOneWidget);
    expect(find.byTooltip('Compartir'), findsNothing);
  });

  testWidgets('dejo de compartir un entrenamiento que ya venía compartido y vuelve a Compartir', (tester) async {
    await open(tester, shared: true);

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();

    expect(calls, ['DELETE /users/me/sessions/s1/share']);
    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.byTooltip('Dejar de compartir'), findsNothing);
  });

  testWidgets('un entrenamiento sin el dato de compartido se abre con Compartir', (tester) async {
    await open(tester);

    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.byTooltip('Dejar de compartir'), findsNothing);
  });

  testWidgets('el detalle sin sesión (pintado suelto) sigue funcionando y no enseña el botón', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SessionDetailScreen(
        session: TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: []),
        routineName: 'Pierna',
      ),
    ));

    expect(find.text('Pierna'), findsOneWidget);
    expect(find.byTooltip('Compartir'), findsNothing);
  });
}
