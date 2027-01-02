// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/session_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Un PNG de 1x1 píxel, para que la imagen se pueda pintar
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// La foto del entreno al terminar: se añade en la pantalla del entreno guardado, sin buscarlo en el
// historial (issue #376)
void main() {
  useAvailableRestAlert();

  late List<String> calls;
  late List<Map<String, dynamic>> stored;
  // Sin conexión al subir la foto
  late bool offline;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    calls = [];
    stored = [];
    offline = false;
  });

  AuthProvider auth({String? savedSessionId = 's1'}) => AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          if (path == '/users/me/sessions' && method == 'POST') {
            return {
              'session': {
                if (savedSessionId != null) '_id': savedSessionId,
                'exercises': <dynamic>[],
              },
            };
          }
          // Lo de "la última vez" de la rutina: aquí no hay historial
          if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
          return {
            'session': {'photos': [for (final photo in stored) {...photo}]},
          };
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          if (offline) throw ApiException('No hay conexión con el servidor', 0);
          calls.add('$method $path $contentType');
          stored.add({'_id': 'p1', 'visibility': 'ONLY_ME'});
          return {
            'photo': {'_id': 'p1', 'visibility': 'ONLY_ME'},
          };
        },
        httpDownload: (path, {token}) async => _png,
      );

  Future<void> openSaved(WidgetTester tester, AuthProvider provider) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    provider.token = 't';
    provider.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: provider,
      child: MaterialApp(
        home: SessionSavedScreen(
          sessionId: 's1',
          pick: ({required camera}) async => PickedPhoto(bytes: _png, name: 'gimnasio.jpg'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> addPhoto(WidgetTester tester) async {
    await tester.tap(find.text('Añadir foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
  }

  testWidgets('al terminar, el entreno guardado ofrece añadirle una foto', (tester) async {
    await openSaved(tester, auth());

    expect(find.text('Entreno guardado'), findsOneWidget);
    expect(find.text('Añadir foto'), findsOneWidget);
  });

  testWidgets('la foto se sube al entreno y se queda en él', (tester) async {
    await openSaved(tester, auth());
    await addPhoto(tester);

    expect(calls, contains('POST /users/me/sessions/s1/photos image/jpeg'));
    expect(find.bySemanticsLabel('Foto del entrenamiento'), findsOneWidget);
    expect(stored.single['_id'], 'p1');
  });

  testWidgets('si falla la subida, se avisa y se puede volver a intentar', (tester) async {
    offline = true;
    await openSaved(tester, auth());
    await addPhoto(tester);

    expect(find.text('No hay conexión con el servidor'), findsOneWidget);
    expect(find.bySemanticsLabel('Foto del entrenamiento'), findsNothing);

    // Con la red de vuelta, el mismo botón la sube
    offline = false;
    await addPhoto(tester);

    expect(find.text('No hay conexión con el servidor'), findsNothing);
    expect(find.bySemanticsLabel('Foto del entrenamiento'), findsOneWidget);
  });

  testWidgets('al guardar el entreno se abre con su foto, no antes', (tester) async {
    final provider = auth();
    provider.token = 't';
    provider.refreshToken = 'r';
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final workout = Workout(
      id: 'w1',
      name: 'Pierna',
      days: [],
      exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
    );

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: provider,
      child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
    ));
    await tester.pumpAndSettle();

    await tickSet(tester, weight: '60');
    await finishSession(tester);
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();
    // Al venir de una rutina se pregunta qué hacer con ella: aquí se mantiene
    await tester.tap(find.text('Mantener la rutina original'));
    await tester.pumpAndSettle();

    // El entreno ya está guardado y se le puede poner la foto
    expect(find.text('Añadir foto'), findsOneWidget);
    expect(calls, contains('POST /users/me/sessions'));
  });
}
