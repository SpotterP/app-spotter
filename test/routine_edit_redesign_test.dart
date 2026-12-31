import 'dart:async';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// La rutina: resumen, días, ejercicios (hoja, deslizar, arrastrar), guardar, borrar y empezar
void main() {
  Map<String, dynamic>? saved;
  late List<String> called;
  late bool failing;
  Completer<void>? held;

  Future<void> open(WidgetTester tester, List<String> names, {Size size = const Size(600, 3000), double scale = 1}) async {
    saved = null;
    called = [];
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      if (method == 'PUT') {
        if (failing) throw ApiException('No se ha podido guardar', 500);
        saved = body;
        await held?.future;
      }
      return {
        'workout': {
          '_id': 'w1',
          'name': 'Pierna',
          'days': ['MONDAY'],
          'exercises': [
            for (var i = 0; i < names.length; i++) {'exercise': {'_id': 'e$i', 'name': names[i], 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
          ],
        },
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(theme: AppTheme.dark(), home: const RoutineEditScreen(workoutId: 'w1'))));
    await tester.pumpAndSettle();
  }

  setUp(() {
    failing = false;
    held = null;
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) => tap(tester, find.text('Guardar cambios'));

  // Cierra la hoja de un ejercicio
  Future<void> done(WidgetTester tester) => tap(tester, find.text('Listo'));

  Iterable<Object?> exercises() => (saved!['exercises'] as List).map((e) => e['exercise']);

  // Deja pasar el aviso de abajo
  Future<void> passNotice(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  testWidgets('enseña las dos figuras con las series, los minutos, los músculos, los días y los ejercicios', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    expect(find.byType(BodyFigure), findsWidgets);
    expect(find.text('8 series'), findsOneWidget);
    expect(find.text('Unos 25 min'), findsOneWidget);
    expect(find.text('¿Qué días la haces?'), findsOneWidget);
    expect(find.text('4 × 10'), findsNWidgets(2));
    // Sin cambios, el botón de oro es para empezar
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar un ejercicio abre su hoja y las series y repeticiones se guardan', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    await tap(tester, find.text('Sentadilla'));
    await tap(tester, find.byTooltip('Una serie más'));
    await tap(tester, find.byTooltip('Una repetición menos'));
    expect(find.text('5 SERIES'), findsOneWidget);
    await done(tester);

    expect(find.text('5 × 9'), findsOneWidget);
    await save(tester);
    expect((saved!['exercises'] as List).first['sets'], 5);
    expect((saved!['exercises'] as List).first['reps'], 9);
    expect(find.text('Rutina guardada'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);
    await passNotice(tester);
  });

  testWidgets('subir y bajar desde la hoja cambia el orden', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa', 'Curl femoral']);

    await tap(tester, find.text('Sentadilla'));
    await tap(tester, find.text('Bajar'));
    await tap(tester, find.text('Bajar'));
    await done(tester);
    await save(tester);

    expect(exercises(), ['e1', 'e2', 'e0']);
    await passNotice(tester);
  });

  testWidgets('manteniendo pulsado se arrastra y se guarda así', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa', 'Curl femoral']);

    final gesture = await tester.startGesture(tester.getCenter(find.text('Sentadilla')));
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 300));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    await save(tester);
    expect(exercises(), ['e1', 'e2', 'e0']);
    await passNotice(tester);
  });

  testWidgets('las superseries se unen desde la hoja, sin pasar de 4', (tester) async {
    await open(tester, ['Uno', 'Dos', 'Tres', 'Cuatro', 'Cinco']);

    for (final name in ['Uno', 'Dos', 'Tres']) {
      await tap(tester, find.text(name));
      await tap(tester, find.textContaining('Superserie con'));
      await done(tester);
    }
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('superset-e$i')), findsOneWidget);
    }
    // El cuarto ya no puede unirse con el quinto
    await tap(tester, find.text('Cuatro'));
    expect(find.textContaining('Superserie con'), findsNothing);
    await done(tester);

    await save(tester);
    expect((saved!['exercises'] as List).map((e) => e['supersetGroup']), [1, 1, 1, 1, null]);
    await passNotice(tester);
  });

  testWidgets('deslizar quita el ejercicio y Deshacer lo devuelve a su sitio', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    await tester.timedDrag(find.text('Sentadilla'), const Offset(-500, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Sentadilla'), findsNothing);
    expect(find.text('Sentadilla, quitado'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Sentadilla')).dy, lessThan(tester.getTopLeft(find.text('Prensa')).dy));
    // Ha quedado como estaba, así que no hay nada que guardar
    expect(find.text('Guardar cambios'), findsNothing);
    await passNotice(tester);
  });

  testWidgets('quitar desde la hoja también se puede y se guarda', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    await tap(tester, find.text('Sentadilla'));
    await tap(tester, find.text('Quitar de la rutina'));
    await save(tester);

    expect(exercises(), ['e1']);
    await passNotice(tester);
  });

  testWidgets('los días se guardan al tocarlos, con el nombre guardado', (tester) async {
    await open(tester, ['Sentadilla']);
    await tester.enterText(find.byType(TextFormField), 'Otro nombre');
    await tester.pumpAndSettle();

    await tap(tester, find.byKey(const Key('day-FRIDAY')));

    expect(saved!['days'], ['MONDAY', 'FRIDAY']);
    // Cambiar un día no manda ejercicios, así que no los pisa
    expect(saved!.containsKey('exercises'), isFalse);
    expect(saved!['name'], isNot('Otro nombre'));
    expect(find.text('Guardar cambios'), findsOneWidget);
  });

  testWidgets('el día se marca en el acto, sin esperar a que responda el PUT', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, ['Sentadilla']);
    held = Completer<void>();

    await tap(tester, find.byKey(const Key('day-FRIDAY')));
    expect(tester.getSemantics(find.byKey(const Key('day-FRIDAY'))), isSemantics(isSelected: true));

    held!.complete();
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('si falla un día se ve el error y vuelve como estaba', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, ['Sentadilla']);
    failing = true;

    await tap(tester, find.byKey(const Key('day-FRIDAY')));

    expect(find.text('No se ha podido guardar'), findsOneWidget);
    expect(tester.getSemantics(find.byKey(const Key('day-FRIDAY'))), isNot(isSemantics(isSelected: true)));
    semantics.dispose();
  });

  testWidgets('sin nombre no se guarda y se dice qué falta', (tester) async {
    await open(tester, ['Sentadilla']);
    await tester.enterText(find.byType(TextFormField), '');
    await tester.pumpAndSettle();

    await save(tester);

    expect(find.text('Escribe el nombre de la rutina'), findsOneWidget);
    expect(saved, isNull);
  });

  testWidgets('borrar la rutina pide confirmación y la borra', (tester) async {
    await open(tester, ['Sentadilla']);

    await tap(tester, find.byTooltip('Borrar la rutina'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Borrar'));

    expect(called, contains('DELETE /users/me/workouts/w1'));
  });

  testWidgets('a 320 px y letra al 150 % nada se sale, tampoco en la hoja', (tester) async {
    await open(tester, ['Sentadilla búlgara con mancuernas', 'Prensa'], size: const Size(320, 2400), scale: 1.5);
    expect(tester.takeException(), isNull);

    await tap(tester, find.text('Sentadilla búlgara con mancuernas'));
    expect(tester.takeException(), isNull);
  });
}
