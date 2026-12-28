// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/models/exercise_suggestion.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/exercise_photo_sheet.dart';
import 'package:app_spotter/services/exercise_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/meal_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, como la foto de siempre en los tests
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// Crear ejercicios propios a partir de una foto (app-spotter#185): el servicio que sube la foto al
// endpoint de propuestas y guarda la propuesta elegida, y la hoja del selector de ejercicios que
// enseña las propuestas, las deja confirmar o cancelar, y dice qué pasa cuando la foto no se
// reconoce o la API falla. La API y el picker de foto son falsos, como en las pruebas de la comida.
void main() {
  // La propuesta de siempre que devuelve la API falsa
  Map<String, dynamic> suggestionJson({String difference = 'Agarre ancho'}) => {
        'name': 'Jalón al pecho',
        'nameEn': 'Lat pulldown',
        'category': 'BACK',
        'muscle': 'dorsal ancho',
        'equipment': 'polea alta',
        'instructions': ['Agarra la barra ancha', 'Tira hacia el pecho'],
        if (difference.isNotEmpty) 'difference': difference,
      };

  group('el servicio que sube la foto', () {
    late List<String> calls;
    late Map<String, dynamic>? uploadArgs;
    late AuthProvider auth;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      calls = [];
      uploadArgs = null;

      auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          return {'exercise': {'_id': 'x1', 'name': body?['name'] ?? '', 'category': body?['category'] ?? ''}};
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          uploadArgs = {'bytes': bytes, 'filename': filename, 'contentType': contentType, 'field': field, 'token': token};
          return {
            'suggestions': [suggestionJson()],
          };
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
    });

    test('sube el archivo en multipart con el campo "photo" y la sesión', () async {
      final suggestions = await ExerciseService.suggestExercisesFromPhoto(auth, bytes: [1, 2, 3], filename: 'foto.jpg');

      expect(calls, ['POST /users/me/exercises/suggest-photo']);
      expect(uploadArgs!['field'], 'photo');
      expect(uploadArgs!['bytes'], [1, 2, 3]);
      expect(uploadArgs!['filename'], 'foto.jpg');
      expect(uploadArgs!['contentType'], 'image/jpeg');
      expect(uploadArgs!['token'], 't');
      expect(suggestions.single.name, 'Jalón al pecho');
      expect(suggestions.single.category, 'BACK');
    });

    test('el tipo de contenido sigue la extensión de la foto', () async {
      await ExerciseService.suggestExercisesFromPhoto(auth, bytes: [4], filename: 'foto.png');
      expect(uploadArgs!['contentType'], 'image/png');

      await ExerciseService.suggestExercisesFromPhoto(auth, bytes: [5], filename: 'foto');
      expect(uploadArgs!['contentType'], 'image/jpeg');
    });

    test('guarda la propuesta elegida como ejercicio propio y devuelve el ejercicio creado', () async {
      final suggestion = ExerciseSuggestion.fromJson(suggestionJson());

      final exercise = await ExerciseService.createMyExercise(
        auth,
        name: suggestion.name,
        nameEn: suggestion.nameEn,
        category: suggestion.category,
        muscle: suggestion.muscle,
        equipment: suggestion.equipment,
        instructions: suggestion.instructions,
      );

      expect(calls, ['POST /users/me/exercises']);
      expect(exercise.id, 'x1');
      expect(exercise.name, 'Jalón al pecho');
    });

    test('si la foto no se reconoce (422), el error sube tal cual', () async {
      final rejecting = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('No se ha reconocido ningún ejercicio en la foto: no se ve ninguna máquina', 422);
        },
      );
      rejecting.token = 't';

      await expectLater(
        ExerciseService.suggestExercisesFromPhoto(rejecting, bytes: [1], filename: 'foto.jpg'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });

    test('si el servicio de propuestas está caído (503), el error sube tal cual', () async {
      final caido = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('El servicio no está disponible ahora mismo', 503);
        },
      );
      caido.token = 't';

      await expectLater(
        ExerciseService.suggestExercisesFromPhoto(caido, bytes: [1], filename: 'foto.jpg'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)),
      );
    });
  });

  // Todo el flujo desde la hoja: hacer o elegir la foto, ver las propuestas, confirmar, cancelar,
  // foto no reconocida y error de servicio con reintento
  group('la hoja de ejercicio por foto', () {
    late List<String> calls;
    late Object? uploadError;
    // Qué devuelve el picker: null = se cancela sin elegir
    late List<bool> pickedCameras;

    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          return {'exercise': {'_id': 'x1', 'name': body?['name'] ?? '', 'category': body?['category'] ?? ''}};
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          if (uploadError != null) throw uploadError!;
          return {
            'suggestions': [suggestionJson()],
          };
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<Exercise?> openSheet(WidgetTester tester, {ExercisePhotoPicker? pick}) async {
      Exercise? saved;
      // El provider vive fuera del MaterialApp para que la hoja lo vea igual que la pantalla
      final auth = session();
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async => saved = await showExerciseFromPhoto(context, pick: pick ?? pickExercisePhoto),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      // La hoja abre pidiendo la foto: se elige la de siempre para poder ver las propuestas
      await tester.tap(find.text('Hacer una foto'));
      await tester.pumpAndSettle();
      return saved;
    }

    // La foto de siempre que devuelve el picker falso: se apunta si era la cámara
    Future<PickedMealPhoto?> fakePick({required bool camera}) async {
      pickedCameras.add(camera);
      return PickedMealPhoto(bytes: _png, name: 'foto.jpg');
    }

    setUp(() {
      calls = [];
      uploadError = null;
      pickedCameras = [];
    });

    testWidgets('dbg2: la hoja por pasos', (tester) async {
      Exercise? seen;
      final auth = session();
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => seen = await showExerciseFromPhoto(context, pick: fakePick),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer una foto'));
      await tester.pumpAndSettle();
      debugPrint('SHEETDBG TEST2 jalón=${find.text('Jalón al pecho').evaluate().length} calls=$calls');
      await tester.tap(find.text('Guardar y añadir'));
      await tester.pumpAndSettle();
      debugPrint('SHEETDBG TEST2 seen=$seen calls=$calls');
      expect(seen?.name, 'Jalón al pecho');
    });

    testWidgets('dbg: el resultado de la hoja llega', (tester) async {
      Exercise? seen;
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: session(),
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => seen = await showExerciseFromPhoto(context, pick: fakePick),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer una foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar y añadir'));
      await tester.pumpAndSettle();
      debugPrint('SHEETDBG TEST seen=$seen');
      expect(seen?.name, 'Jalón al pecho');
    });

    testWidgets('con una propuesta clara la confirma, se guarda y se añade a la rutina', (tester) async {
      // La hoja abre pidiendo la foto; se elige la de siempre y se ven las propuestas antes de guardar
      Exercise? saved;
      final auth = session();
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async => saved = await showExerciseFromPhoto(context, pick: fakePick),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer una foto'));
      await tester.pumpAndSettle();

      expect(find.text('Jalón al pecho'), findsOneWidget);
      expect(find.textContaining('Espalda'), findsOneWidget);
      expect(find.textContaining('dorsal ancho'), findsOneWidget);
      expect(find.textContaining('polea alta'), findsOneWidget);
      expect(find.textContaining('Agarra la barra ancha'), findsOneWidget);

      // La foto solo se ha subido para analizarla: todavía no se ha guardado ningún ejercicio
      expect(calls, ['POST /users/me/exercises/suggest-photo']);

      await tester.tap(find.text('Guardar y añadir'));
      await tester.pumpAndSettle();

      expect(calls, ['POST /users/me/exercises/suggest-photo', 'POST /users/me/exercises']);
      expect(saved?.name, 'Jalón al pecho');
      expect(find.textContaining('Guardar y añadir'), findsNothing);
    });

    testWidgets('con varias opciones enseña sus diferencias y guarda solo la elegida', (tester) async {
      // Pantalla alta para que quepan las dos opciones y los botones
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Exercise? saved;
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          return {'exercise': {'_id': 'x1', 'name': body?['name'] ?? '', 'category': body?['category'] ?? ''}};
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          return {
            'suggestions': [
              suggestionJson(difference: 'Agarre ancho y torso inclinado'),
              suggestionJson(difference: 'Agarre cerrado y torso vertical'),
            ],
          };
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async => saved = await showExerciseFromPhoto(context, pick: fakePick),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer una foto'));
      await tester.pumpAndSettle();
      expect(find.text('Jalón al pecho'), findsWidgets);
      expect(find.text('Agarre ancho y torso inclinado'), findsOneWidget);
      expect(find.text('Agarre cerrado y torso vertical'), findsOneWidget);

      // Se elige la segunda opción y se guarda
      await tester.tap(find.text('Elegir esta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar y añadir'));
      await tester.pumpAndSettle();

      // Solo se ha guardado una vez: la elegida
      expect(calls.where((c) => c == 'POST /users/me/exercises').length, 1);
      expect(saved?.name, 'Jalón al pecho');
      expect(find.textContaining('Guardar y añadir'), findsNothing);
    });
    testWidgets('si la foto no se reconoce lo dice y deja volver al catálogo sin crear nada', (tester) async {
      uploadError = ApiException('No se ha reconocido ningún ejercicio en la foto: no se ve ninguna máquina', 422);

      final saved = await openSheet(tester, pick: fakePick);

      expect(find.textContaining('No se ha reconocido ningún ejercicio'), findsOneWidget);
      expect(find.text('Probar con otra foto'), findsOneWidget);
      expect(find.text('Volver al catálogo'), findsOneWidget);

      // Vuelve al catálogo sin crear ningún ejercicio
      await tester.tap(find.text('Volver al catálogo'));
      await tester.pumpAndSettle();

      expect(saved, isNull);
      expect(calls, ['POST /users/me/exercises/suggest-photo']);
    });

    testWidgets('si la foto no se reconoce se puede reintentar con la misma foto', (tester) async {
      uploadError = ApiException('No se ha reconocido ningún ejercicio en la foto', 422);

      await openSheet(tester, pick: fakePick);
      expect(find.textContaining('No se ha reconocido ningún ejercicio'), findsOneWidget);

      // Con la API ya buena, el reintento con la foto seguida saca las propuestas
      uploadError = null;
      await tester.tap(find.text('Probar con otra foto'));
      await tester.pumpAndSettle();

      expect(find.text('Jalón al pecho'), findsOneWidget);

      // Y se puede guardar sin volver a elegir foto
      await tester.tap(find.text('Guardar y añadir'));
      await tester.pumpAndSettle();
      expect(calls.where((c) => c == 'POST /users/me/exercises').length, 1);
    });

    testWidgets('si la API falla enseña el error con un botón de reintentar', (tester) async {
      uploadError = ApiException('No se puede conectar con la API', 0);

      final saved = await openSheet(tester, pick: fakePick);

      expect(find.textContaining('No se puede conectar con la API'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(saved, isNull);

      // Al reintentar con la API ya buena, salen las propuestas
      uploadError = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Jalón al pecho'), findsOneWidget);
    });

    testWidgets('cancelar antes de guardar no crea ningún ejercicio', (tester) async {
      final saved = await openSheet(tester, pick: fakePick);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(saved, isNull);
      // Solo se subió la foto para analizarla: no se ha guardado nada
      expect(calls, ['POST /users/me/exercises/suggest-photo']);
    });

    testWidgets('cerrar sin elegir foto tampoco crea nada', (tester) async {
      final saved = await openSheet(tester, pick: ({required camera}) async => null);

      expect(saved, isNull);
      expect(calls, isEmpty);
    });

    testWidgets('pide la foto a la cámara o a la galería según lo que se pulse', (tester) async {
      // Se abre la hoja sin elegir foto todavía, para ver qué opciones ofrece
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: session(),
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showExerciseFromPhoto(context, pick: fakePick),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      // Se ofrecen los dos caminos: la cámara y la galería
      expect(find.text('Hacer una foto'), findsOneWidget);
      expect(find.text('Elegir de la galería'), findsOneWidget);

      // Al pulsar la galería se pide la foto y se analizan las propuestas
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();
      expect(pickedCameras, [false]);
      expect(find.text('Jalón al pecho'), findsOneWidget);

      // Con las propuestas en pantalla se puede volver al catálogo sin crear nada
      await tester.tap(find.text('Buscar en el catálogo'));
      await tester.pumpAndSettle();
      expect(find.text('Jalón al pecho'), findsNothing);
    });
  });

  group('el modelo de la propuesta', () {
    test('se lee entero: nombre, músculo, material, instrucciones y diferencia', () {
      final suggestion = ExerciseSuggestion.fromJson(suggestionJson());

      expect(suggestion.name, 'Jalón al pecho');
      expect(suggestion.nameEn, 'Lat pulldown');
      expect(suggestion.category, 'BACK');
      expect(suggestion.muscle, 'dorsal ancho');
      expect(suggestion.equipment, 'polea alta');
      expect(suggestion.instructions, ['Agarra la barra ancha', 'Tira hacia el pecho']);
      expect(suggestion.difference, 'Agarre ancho');
    });

    test('los campos opcionales que no llegan quedan vacíos', () {
      final suggestion = ExerciseSuggestion.fromJson({
        'name': 'Press de banca',
        'category': 'CHEST',
      });

      expect(suggestion.nameEn, isNull);
      expect(suggestion.muscle, isNull);
      expect(suggestion.equipment, isNull);
      expect(suggestion.instructions, isEmpty);
      expect(suggestion.difference, isNull);
    });
  });
}