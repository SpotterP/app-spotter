// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/supplement.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/supplements_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/supplement_reminder_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _FakeSupplementReminders implements SupplementReminderNotifier {
  final List<List<Supplement>> synced = [];
  bool allow = true;

  @override
  Future<bool> sync(List<Supplement> supplements) async {
    synced.add(List<Supplement>.from(supplements));
    return allow;
  }
}

// Tests de la tarjeta #332: apuntar suplementos con dosis, nota y hora de recordatorio,
// editarlos, borrarlos y programar sus avisos diarios locales.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('parseReminderTime valida el formato HH:MM y nextDailyOccurrence elige hoy o mañana', () {
    expect(parseReminderTime('08:30'), (hour: 8, minute: 30));
    expect(parseReminderTime('00:00'), (hour: 0, minute: 0));
    expect(parseReminderTime('23:59'), (hour: 23, minute: 59));
    expect(parseReminderTime('7:30'), isNull);
    expect(parseReminderTime('25:00'), isNull);
    expect(parseReminderTime('08:60'), isNull);

    tz_data.initializeTimeZones();
    final loc = tz.UTC;
    final morning = tz.TZDateTime(loc, 2026, 12, 31, 8, 0);
    // 08:30 todavía no ha pasado hoy
    expect(nextDailyOccurrence(morning, 8, 30), tz.TZDateTime(loc, 2026, 12, 31, 8, 30));
    // 07:00 ya pasó hoy -> mañana
    expect(nextDailyOccurrence(morning, 7, 0), tz.TZDateTime(loc, 2027, 1, 1, 7, 0));
  });

  testWidgets('flujo completo: estado vacío, validación, añadir, editar y borrar suplemento con recordatorio', (tester) async {
    final store = <Map<String, dynamic>>[];
    var nextId = 1;
    final reminders = _FakeSupplementReminders();

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/supplements' && method == 'GET') {
        return {'supplements': List<Map<String, dynamic>>.from(store)};
      }
      if (path == '/users/me/supplements' && method == 'POST') {
        final item = {'_id': 'sup-${nextId++}', ...Map<String, dynamic>.from(body as Map)};
        store.add(item);
        return {'supplement': item};
      }
      if (path.startsWith('/users/me/supplements/') && method == 'PUT') {
        final id = path.split('/').last;
        final idx = store.indexWhere((s) => s['_id'] == id);
        store[idx] = {'_id': id, ...Map<String, dynamic>.from(body as Map)};
        return {'supplement': store[idx]};
      }
      if (path.startsWith('/users/me/supplements/') && method == 'DELETE') {
        final id = path.split('/').last;
        store.removeWhere((s) => s['_id'] == id);
        return null;
      }
      return {};
    });
    auth.token = 't';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: SupplementsScreen(reminders: reminders)),
      ),
    );
    await tester.pumpAndSettle();

    // Estado vacío
    expect(find.text('Aún no tienes suplementos'), findsOneWidget);
    expect(find.text('Añadir suplemento'), findsOneWidget);

    // Intento guardar sin nombre -> error en formulario, no envía nada
    await tester.tap(find.text('Añadir suplemento'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pump();
    expect(find.text('Escribe el nombre del suplemento'), findsOneWidget);
    expect(store, isEmpty);

    // Hora inválida -> error en campo hora
    await tester.enterText(find.byKey(const ValueKey('supplement-name-input')), 'Creatina');
    await tester.enterText(find.byKey(const ValueKey('supplement-time-input')), '25:00');
    await tester.ensureVisible(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pump();
    expect(find.text('Usa formato HH:MM (ej. 08:30)'), findsOneWidget);
    expect(store, isEmpty);

    // Alta válida con dosis, hora y nota
    await tester.enterText(find.byKey(const ValueKey('supplement-dose-input')), '5 g');
    await tester.enterText(find.byKey(const ValueKey('supplement-time-input')), '08:30');
    await tester.enterText(find.byKey(const ValueKey('supplement-notes-input')), 'En ayunas');
    await tester.ensureVisible(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Creatina'), findsOneWidget);
    // Dosis y hora juntas, y la nota debajo
    expect(find.text('5 g, a las 8:30\nEn ayunas'), findsOneWidget);
    expect(reminders.synced.last.length, 1);
    expect(reminders.synced.last.first.reminderTime, '08:30');

    // Editar suplemento (cambiar dosis y hora)
    await tester.tap(find.byKey(const ValueKey('edit-supplement-sup-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('supplement-dose-input')), '3 g');
    await tester.enterText(find.byKey(const ValueKey('supplement-time-input')), '09:00');
    await tester.ensureVisible(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('supplement-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('3 g, a las 9:00\nEn ayunas'), findsOneWidget);
    expect(reminders.synced.last.first.reminderTime, '09:00');

    // Borrar desde la hoja, sin gesto: se borra al momento y se puede deshacer
    await tester.pump(const Duration(seconds: 3)); // se va el aviso de "actualizado"
    await tester.tap(find.byKey(const ValueKey('edit-supplement-sup-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Borrar suplemento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar suplemento'));
    await tester.pumpAndSettle();
    expect(find.text('Deshacer'), findsOneWidget);

    expect(find.text('Aún no tienes suplementos'), findsOneWidget);
    expect(reminders.synced.last, isEmpty);
    expect(tester.takeException(), isNull);
  });

  // Una lista ya con la creatina; apunta cada llamada y puede fallar al borrar
  Future<(List<String>, List<Map<String, dynamic>>, _FakeSupplementReminders)> openWithOne(WidgetTester tester,
      {bool failDelete = false}) async {
    final calls = <String>[];
    final store = <Map<String, dynamic>>[
      {'_id': 'sup-1', 'name': 'Creatina', 'dose': '5 g', 'reminderTime': '09:00', 'notes': 'Con el desayuno'},
    ];
    final reminders = _FakeSupplementReminders();
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      calls.add('$method $path');
      if (method == 'GET') return {'supplements': List<Map<String, dynamic>>.from(store)};
      if (method == 'DELETE') {
        if (failDelete) throw ApiException('No se ha podido borrar', 500);
        store.removeWhere((s) => path.endsWith('/${s['_id']}'));
        return null;
      }
      final item = {'_id': 'sup-2', ...Map<String, dynamic>.from(body as Map)};
      store.add(item);
      return {'supplement': item};
    });
    auth.token = 't';
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupplementsScreen(reminders: reminders))),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return (calls, store, reminders);
  }

  Future<void> swipeAway(WidgetTester tester) async {
    await tester.drag(find.byKey(const ValueKey('delete-supplement-sup-1')), const Offset(-600, 0));
    await tester.pumpAndSettle();
  }

  testWidgets('deslizar borra en la API y "Deshacer" lo vuelve a crear igual y reprograma el aviso', (tester) async {
    final (calls, store, reminders) = await openWithOne(tester);

    await swipeAway(tester);
    expect(calls, contains('DELETE /users/me/supplements/sup-1'));
    expect(find.text('Creatina'), findsNothing);
    expect(reminders.synced.last, isEmpty);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();

    expect(calls, contains('POST /users/me/supplements'));
    expect(store.single, {'_id': 'sup-2', 'name': 'Creatina', 'dose': '5 g', 'reminderTime': '09:00', 'notes': 'Con el desayuno'});
    expect(find.byKey(const ValueKey('edit-supplement-sup-2')), findsOneWidget);
    expect(reminders.synced.last.single.reminderTime, '09:00');
  });

  testWidgets('"Deshacer" funciona aunque ya se haya salido de la pantalla', (tester) async {
    final (_, store, reminders) = await openWithOne(tester);

    await swipeAway(tester);
    Navigator.of(tester.element(find.byType(SupplementsScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();

    expect(store.single['name'], 'Creatina');
    expect(reminders.synced.last.single.name, 'Creatina');
    expect(tester.takeException(), isNull);
  });

  testWidgets('la una va en singular: "a la 1:30"', (tester) async {
    final (_, store, _) = await openWithOne(tester);
    store.single['reminderTime'] = '01:30';
    await tester.fling(find.text('Creatina'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('5 g, a la 1:30\nCon el desayuno'), findsOneWidget);
  });

  testWidgets('si borrar falla, vuelve a la lista y se dice el motivo', (tester) async {
    final (calls, _, _) = await openWithOne(tester, failDelete: true);

    await swipeAway(tester);

    expect(find.text('Creatina'), findsOneWidget);
    expect(find.text('No se ha podido borrar'), findsOneWidget);
    expect(calls, isNot(contains('POST /users/me/supplements')));
  });

  testWidgets('a 320 px con letra al 130 % la lista y la hoja no se salen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await openWithOne(tester);
    await tester.tap(find.byKey(const ValueKey('edit-supplement-sup-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Borrar suplemento'));

    expect(tester.takeException(), isNull);
  });
}
