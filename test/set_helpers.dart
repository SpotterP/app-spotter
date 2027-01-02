// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/rest_alert.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Ayudas para manejar la pantalla del entreno en los tests

// El plugin de notificaciones no está registrado en los tests: si se llamara al plugin real
// saldría un LateInitializationError en el log. Esto simula un aviso disponible para que
// los tests se concentren en lo que prueban. Se llama al empezar el main() de cada test
void useAvailableRestAlert() {
  setUp(() => RestAlert.availabilityOverride = () async => true);
  tearDown(() => RestAlert.availabilityOverride = null);
}

// Abre el entreno con estos ejercicios, como al continuar un borrador. Con last, el primero
// tiene esas series como las de la última vez
Future<void> openSession(WidgetTester tester, List<ActiveExercise> exercises, {List<SessionSet>? last, Size size = const Size(400, 900), User? user}) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = AuthProvider(
    httpRequest: (path, {method = 'GET', body, token}) async => {
      'sessions': [
        if (last != null)
          {
            '_id': 's1',
            'workout': 'w1',
            'startedAt': '2026-11-20T18:00:00.000Z',
            'exercises': [
              {
                'exercise': {'_id': exercises.first.exercise.id, 'name': exercises.first.exercise.name},
                'sets': [for (final set in last) {'reps': set.reps, 'weight': set.weight}],
              },
            ],
          },
      ],
    },
  );
  auth.token = 'token';
  auth.refreshToken = 'refresh';
  // Con usuario, lo apuntado se guarda en el móvil como borrador (sin usuario no hay a nombre de quién)
  auth.user = user;

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: TrainingSessionScreen(
          draft: TrainingDraft(userId: 'u1', workoutId: last == null ? null : 'w1', workoutName: 'Pierna', startedAt: DateTime.now(), exercises: exercises),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// Desplaza hasta lo que se busca y lo toca
Future<void> tapShown(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

// Las casillas de la serie que toca. Durante el descanso hay que abrirlas desde lo que viene después
Future<void> showFigures(WidgetTester tester) async {
  if (find.byKey(const ValueKey('reps')).evaluate().isNotEmpty) return;
  await tapShown(tester, find.byIcon(Icons.edit_outlined));
}

// Marca la primera serie sin hacer (escribiendo antes el peso). Si no queda ninguna, añade una fila
Future<void> tickSet(WidgetTester tester, {String? weight}) async {
  if (find.byTooltip('Serie hecha').evaluate().isEmpty) await tapShown(tester, find.text('Añadir serie'));
  if (weight != null) {
    await showFigures(tester);
    await tester.enterText(find.byKey(const ValueKey('kg')), weight);
    await tester.pump();
  }
  await tapShown(tester, find.byTooltip('Serie hecha').first);
}

// Lo que enseña cada fila de la lista, como "60x10" (con – si falta el dato)
List<String> tableRows(WidgetTester tester) => [
      for (final element in find.byKey(const ValueKey('set-row')).evaluate())
        (element.widget as Text).data!.replaceAll(' kg × ', 'x'),
    ];

// Lo escrito en una casilla del panel ('kg' o 'reps')
String fieldText(WidgetTester tester, String column) => tester.widget<TextField>(find.byKey(ValueKey(column))).controller!.text;

// Una tecla del teclado propio
Finder key(String label) => find.descendant(of: find.byType(NumericKeypad), matching: find.text(label));

// Un texto de la hoja abierta
Finder inSheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

// Abre la hoja de una serie desde su fila
Future<void> openSetSheet(WidgetTester tester, int row) => tapShown(tester, find.byTooltip('Opciones de la serie').at(row));

// Elige una opción en la hoja de una serie (un tipo o "Borrar esta serie") y la cierra
Future<void> chooseInSetMenu(WidgetTester tester, int row, String option) async {
  await openSetSheet(tester, row);
  await tapShown(tester, inSheet(option));
  if (find.byType(BottomSheet).evaluate().isNotEmpty) await tapShown(tester, inSheet('Listo'));
}

// Cambia de ejercicio desde la lista de todos
Future<void> showExercise(WidgetTester tester, String name) async {
  await tapShown(tester, find.byTooltip('Todos los ejercicios'));
  await tapShown(tester, inSheet(name));
}

// Pulsa «Acabar» y, si quedan series sin hacer, confirma
Future<void> finishSession(WidgetTester tester) async {
  await tester.tap(find.text('Acabar'));
  await tester.pumpAndSettle();
  if (find.text('Sí, acabar').evaluate().isNotEmpty) await tapShown(tester, find.text('Sí, acabar'));
  // Al acabar sale primero el final con la mancuerna; el resumen llega al pulsar el botón
  await tester.pumpAndSettle();
  if (find.text('Ver el resumen').evaluate().isNotEmpty) {
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
  }
}

// El ejercicio que se está viendo, tal como sale en grande
String viewedExercise(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('exercise-title'))).data!;

// Quita un ejercicio desde sus opciones
Future<void> removeExercise(WidgetTester tester, String name) async {
  await showExercise(tester, name);
  await tapShown(tester, find.byTooltip('Opciones del ejercicio'));
  await tapShown(tester, inSheet('Quitar de este entreno'));
}

// Descarta el entreno desde «Acabar», confirmando
Future<void> discardSession(WidgetTester tester) async {
  await tapShown(tester, find.text('Acabar'));
  await tapShown(tester, inSheet('Descartar el entreno'));
  await tester.tap(find.text('Descartar'));
  await tester.pumpAndSettle();
}
