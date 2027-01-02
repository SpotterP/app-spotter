// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  // Simula la build web: el menú de compartir del sistema no está disponible y falla
  late bool sharerFails;
  late List<MethodCall> clipboard;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    opened = [];
    shareFails = null;
    sharedChanges = [];
    sharerFails = false;
    clipboard = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      clipboard.add(call);
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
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
            linkSharer: sharerFails
                ? (link) async => throw Exception('El menú de compartir no está disponible en este dispositivo')
                : (link) async => opened.add(link),
            onSharedChanged: sharedChanges.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Compartir vive en el menú «⋯» del detalle
  Future<void> openOptions(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Opciones del entreno'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String option) async {
    await openOptions(tester);
    await tester.tap(find.text(option));
  }

  // Abre el menú, mira qué ofrece y lo cierra
  Future<void> expectShared(WidgetTester tester, bool shared) async {
    await openOptions(tester);
    expect(find.text('Dejar de compartir'), shared ? findsOneWidget : findsNothing);
    expect(find.text('Compartir con un enlace'), shared ? findsNothing : findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  }

  testWidgets('comparto un entrenamiento: se abre el menú con el enlace', (tester) async {
    await open(tester);

    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(opened.single, endsWith('/shared/sessions/abc123'));
    await expectShared(tester, true);
  });

  testWidgets('dejo de compartir: confirmo, el enlace se quita y veo que ya no está compartido', (tester) async {
    await open(tester);
    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();

    await choose(tester, 'Dejar de compartir');
    await tester.pumpAndSettle();
    // Sin confirmar todavía no se ha quitado nada
    expect(calls, ['POST /users/me/sessions/s1/share']);

    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share', 'DELETE /users/me/sessions/s1/share']);
    await expectShared(tester, false);
    expect(find.text('Has dejado de compartir este entrenamiento'), findsOneWidget);
  });

  testWidgets('si cancelo la confirmación el enlace sigue funcionando', (tester) async {
    await open(tester);
    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();

    await choose(tester, 'Dejar de compartir');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /users/me/sessions/s1/share']);
    await expectShared(tester, true);
  });

  testWidgets('sin conexión veo un error y no se abre el menú', (tester) async {
    await open(tester);
    shareFails = ApiException('No se puede conectar con la API', 0);

    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();

    expect(find.textContaining('No se puede conectar'), findsOneWidget);
    expect(opened, isEmpty);
    await expectShared(tester, false);
  });

  testWidgets('avisa a quien abrió el detalle al compartir y al dejar de compartir, no si falla ni si cancelo',
      (tester) async {
    await open(tester);
    shareFails = ApiException('No se puede conectar con la API', 0);
    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();
    expect(sharedChanges, isEmpty);

    shareFails = null;
    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();
    expect(sharedChanges, [true]);

    await choose(tester, 'Dejar de compartir');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(sharedChanges, [true]);

    await choose(tester, 'Dejar de compartir');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();
    expect(sharedChanges, [true, false]);
  });

  testWidgets('si el menú del sistema no está disponible, el enlace se copia al portapapeles y se avisa', (tester) async {
    sharerFails = true;
    await open(tester);

    await choose(tester, 'Compartir con un enlace');
    await tester.pumpAndSettle();

    // El enlace se ha creado y copiado al portapapeles, y se le enseña y se le avisa
    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(clipboard.where((c) => c.method == 'Clipboard.setData'), hasLength(1));
    final copied = (clipboard.singleWhere((c) => c.method == 'Clipboard.setData').arguments as Map)['text'] as String;
    expect(copied, endsWith('/shared/sessions/abc123'));
    expect(find.textContaining('copiado al portapapeles'), findsOneWidget);
    expect(find.textContaining('/shared/sessions/abc123', skipOffstage: false), findsWidgets);

    // Tras compartir, la opción pasa a «Dejar de compartir»
    await expectShared(tester, true);
  });

  testWidgets('un entrenamiento que ya compartí se abre con Dejar de compartir', (tester) async {
    await open(tester, shared: true);

    await expectShared(tester, true);
  });

  testWidgets('dejo de compartir un entrenamiento que ya venía compartido y vuelve a Compartir', (tester) async {
    await open(tester, shared: true);

    await choose(tester, 'Dejar de compartir');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Dejar de compartir'));
    await tester.pumpAndSettle();

    expect(calls, ['DELETE /users/me/sessions/s1/share']);
    await expectShared(tester, false);
  });

  testWidgets('un entrenamiento sin el dato de compartido se abre con Compartir', (tester) async {
    await open(tester);

    await expectShared(tester, false);
  });

  testWidgets('el detalle sin sesión (pintado suelto) sigue funcionando y no enseña el botón', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SessionDetailScreen(
        session: TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: []),
        routineName: 'Pierna',
      ),
    ));

    expect(find.text('PIERNA'), findsOneWidget);
    expect(find.byTooltip('Opciones del entreno'), findsNothing);
  });
}
