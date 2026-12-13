// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/session_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Compartir o dejar de compartir desde el detalle, volver atrás y reabrirlo desde la lista:
// el detalle se abre con el estado que se dejó, sin recargar la lista
void main() {
  late List<String> calls;
  late ApiException? shareFails;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    shareFails = null;
  });

  Future<void> openList(WidgetTester tester, {bool shared = false}) async {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (!path.endsWith('/share')) return {'session': <String, dynamic>{}};
        calls.add('$method $path');
        if (shareFails != null) throw shareFails!;
        if (method == 'DELETE') return null;
        return {'token': 'abc123', 'url': '/shared/sessions/abc123'};
      },
    );
    final session =
        TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: [], shared: shared);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Scaffold(
            body: SessionTile(
              session: session,
              workoutNames: const {},
              allSessions: [session],
              linkSharer: (link) async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester tester) async {
    await tester.tap(find.text('Entrenamiento libre'));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets('comparto, vuelvo atrás y al reabrirlo sigue compartido', (tester) async {
    await openList(tester);
    await openDetail(tester);

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    await goBack(tester);
    await openDetail(tester);

    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(find.byTooltip('Dejar de compartir'), findsOneWidget);
    expect(find.byTooltip('Compartir'), findsNothing);
  });

  testWidgets('dejo de compartir, vuelvo atrás y al reabrirlo ya no está compartido', (tester) async {
    await openList(tester, shared: true);
    await openDetail(tester);

    await tester.tap(find.byTooltip('Dejar de compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();
    await goBack(tester);
    await openDetail(tester);

    expect(calls, ['DELETE /users/me/sessions/s1/share']);
    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.byTooltip('Dejar de compartir'), findsNothing);
  });

  testWidgets('si compartir falla, al reabrirlo sigue sin compartir', (tester) async {
    await openList(tester);
    shareFails = ApiException('No se puede conectar con la API', 0);
    await openDetail(tester);

    await tester.tap(find.byTooltip('Compartir'));
    await tester.pumpAndSettle();
    await goBack(tester);
    await openDetail(tester);

    expect(find.byTooltip('Compartir'), findsOneWidget);
    expect(find.byTooltip('Dejar de compartir'), findsNothing);
  });
}
