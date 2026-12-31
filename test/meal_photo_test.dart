import 'dart:convert';

import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/models/meal_estimate_audio.dart';
import 'package:app_spotter/models/meal_estimate_photo.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/meal_photo_picker.dart';
import 'package:app_spotter/services/meal_service.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, para que la vista previa de la foto se pueda pintar
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// Estimar las calorías de una comida con una foto del plato (de la galería o de la cámara): el
// tipo de contenido según la extensión, el modelo de la respuesta y el servicio que sube la foto
// y guarda por comida.
// A las 17:30 no toca ninguna comida: salen las cuatro franjas sin la tarjeta dorada
DateTime quietHour() {
  final today = DateTime.now();
  return DateTime(today.year, today.month, today.day, 17, 30);
}

void main() {
  group('el tipo de la foto', () {
    test('jpg y jpeg son image/jpeg, con cualquier mayúscula', () {
      expect(mealPhotoContentType('foto.jpg'), 'image/jpeg');
      expect(mealPhotoContentType('foto.jpeg'), 'image/jpeg');
      expect(mealPhotoContentType('FOTO.JPG'), 'image/jpeg');
    });

    test('png y webp mantienen su tipo; el heic va como JPEG, que es lo único que acepta la API', () {
      expect(mealPhotoContentType('foto.png'), 'image/png');
      expect(mealPhotoContentType('foto.webp'), 'image/webp');
      expect(mealPhotoContentType('foto.heic'), 'image/jpeg');
    });

    test('una extensión desconocida o que no hay cuenta como JPEG', () {
      expect(mealPhotoContentType('foto'), 'image/jpeg');
      expect(mealPhotoContentType('foto.tiff'), 'image/jpeg');
      expect(mealPhotoContentType(''), 'image/jpeg');
    });
  });

  group('la respuesta de la API', () {
    test('se lee entera: descripción, alimentos con su franja y token, y totales', () {
      final estimate = MealEstimatePhoto.fromJson({
        'description': 'un plato de pollo con arroz',
        'items': [
          {
            'mealTime': 'comida',
            'food': {'_id': 'f1', 'name': 'Pollo', 'caloriesPer100g': 165},
            'grams': 200,
            'calories': 330,
            'estimateToken': 'tok1',
            'source': {'dataType': 'USDA'},
          },
        ],
        'byMeal': {'comida': {'calories': 330}},
        'totals': {'day': 330},
        'source': 'USDA FoodData Central',
        'attribution': 'Datos de USDA',
      });

      expect(estimate.description, 'un plato de pollo con arroz');
      expect(estimate.items.single.mealTime, 'comida');
      expect(estimate.items.single.estimateToken, 'tok1');
      expect(estimate.items.single.food.name, 'Pollo');
      expect(estimate.items.single.source?['dataType'], 'USDA');
      expect(estimate.totalDayCalories, 330);
      expect(estimate.byMeal, {'comida': {'calories': 330}});
      expect(estimate.source, 'USDA FoodData Central');
      expect(estimate.attribution, 'Datos de USDA');
    });

    test('una franja que no existe cuenta como snack y lo que falta vale 0', () {
      final estimate = MealEstimatePhoto.fromJson({
        'items': [
          {'mealTime': 'brunch', 'food': {'_id': 'f1'}, 'grams': 50, 'calories': 50, 'estimateToken': 't'},
        ],
      });

      expect(estimate.items.single.mealTime, 'snack');
      expect(estimate.description, '');
      expect(estimate.totalDayCalories, 0);
      expect(estimate.byMeal, isEmpty);
    });
  });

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
          return null;
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          uploadArgs = {'bytes': bytes, 'filename': filename, 'contentType': contentType, 'field': field, 'token': token};
          return {
            'description': 'un plato de pasta con tomate',
            'items': [
              {'mealTime': 'comida', 'food': {'_id': 'f1', 'name': 'Pasta', 'caloriesPer100g': 130}, 'grams': 250, 'calories': 325, 'estimateToken': 'tok'},
            ],
            'byMeal': {'comida': {'calories': 325}},
            'totals': {'day': 325},
          };
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
    });

    test('sube el archivo en multipart con el campo "photo" y la sesión', () async {
      final estimate = await MealService.estimateMealPhoto(auth, bytes: [1, 2, 3], filename: 'foto.jpg');

      expect(calls, ['POST /users/me/meals/estimate-photo']);
      expect(uploadArgs!['field'], 'photo');
      expect(uploadArgs!['bytes'], [1, 2, 3]);
      expect(uploadArgs!['filename'], 'foto.jpg');
      expect(uploadArgs!['contentType'], 'image/jpeg');
      expect(uploadArgs!['token'], 't');
      expect(estimate.description, 'un plato de pasta con tomate');
      expect(estimate.items.single.mealTime, 'comida');
      expect(estimate.totalDayCalories, 325);
    });

    test('el tipo de contenido sigue la extensión de la foto', () async {
      await MealService.estimateMealPhoto(auth, bytes: [4, 5, 6], filename: 'foto.png');

      expect(uploadArgs!['filename'], 'foto.png');
      expect(uploadArgs!['contentType'], 'image/png');
    });

    test('lo que sugiere la foto se guarda por comida y en tandas de 8', () async {
      final savedBodies = <Map<String, dynamic>>[];
      final guardando = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          savedBodies.add(body as Map<String, dynamic>);
          return null;
        },
      );
      guardando.token = 't';

      // 10 alimentos en la comida (dos tandas: 8 y 2) y 1 en el desayuno
      final items = [
        MealEstimateAudioItem(mealTime: 'desayuno', food: Food(id: 'f0', name: 'Café', caloriesPer100g: 2), grams: 100, calories: 2, estimateToken: 'tok0'),
        for (var i = 1; i <= 10; i++)
          MealEstimateAudioItem(mealTime: 'comida', food: Food(id: 'f$i', name: 'Alimento $i', caloriesPer100g: 100), grams: 100, calories: 100, estimateToken: 'tok$i'),
      ];

      await MealService.addEstimatedMeal(guardando, items: items, grams: List.filled(11, 120), date: '2026-12-11');

      // El desayuno sale primero (orden de franjas) y la comida se parte en dos tandas
      expect(savedBodies.length, 3);
      expect(savedBodies[0]['mealTime'], 'desayuno');
      expect(savedBodies[0]['items'].length, 1);
      expect(savedBodies[1]['mealTime'], 'comida');
      expect(savedBodies[1]['items'].length, 8);
      expect(savedBodies[2]['mealTime'], 'comida');
      expect(savedBodies[2]['items'].length, 2);
      expect(savedBodies[1]['items'][0], {'estimateToken': 'tok1', 'grams': 120});
      expect(savedBodies[2]['items'][1], {'estimateToken': 'tok10', 'grams': 120});
      expect(savedBodies[0]['date'], '2026-12-11');
    });

    test('si la foto no se entiende (422), el error sube tal cual', () async {
      final rejecting = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('No se ha podido entender la foto', 422);
        },
      );
      rejecting.token = 't';

      await expectLater(
        MealService.estimateMealPhoto(rejecting, bytes: [1, 2, 3], filename: 'foto.jpg'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });

    test('si el servicio de visión está caído (503), el error sube tal cual', () async {
      final caido = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('El servicio de estimación no está disponible ahora mismo', 503);
        },
      );
      caido.token = 't';

      await expectLater(
        MealService.estimateMealPhoto(caido, bytes: [1, 2, 3], filename: 'foto.jpg'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)),
      );
    });
  });

  // Lo mismo, pero desde la pantalla Comidas: elegir la foto de la galería o hacerla con la
  // cámara, ver la estimación, corregirla y guardarla (o descartarla). La API y el picker son
  // falsos, como en las pruebas del audio
  group('la estimación por foto en Comidas', () {
    late List<String> calls;
    late List<Map<String, dynamic>> savedBodies;
    late bool saved;
    late Object? uploadError;
    // Si cada vez que se pide una foto se ha abierto la cámara (o la galería)
    late List<bool> pickedCameras;

    // Lo que la API sugiere de un plato de pollo con arroz: dos alimentos para la comida
    Map<String, dynamic> photoEstimate() => {
          'description': 'un plato de pollo con arroz',
          'items': [
            {'mealTime': 'comida', 'food': {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 160}, 'grams': 200, 'calories': 320, 'estimateToken': 'tok1'},
            {'mealTime': 'comida', 'food': {'_id': 'f2', 'name': 'Arroz blanco', 'caloriesPer100g': 100}, 'grams': 150, 'calories': 150, 'estimateToken': 'tok2'},
          ],
          'byMeal': {'comida': {'calories': 470}},
          'totals': {'day': 470},
        };

    // Los alimentos que la API «guarda», por token de estimación
    const foodsByToken = {
      'tok1': {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 160},
      'tok2': {'_id': 'f2', 'name': 'Arroz blanco', 'caloriesPer100g': 100},
    };

    // El día después de guardar: la API devuelve lo guardado, con los gramos corregidos
    Map<String, dynamic> savedDay() {
      final body = savedBodies.single;
      final meals = <Map<String, dynamic>>[];
      var total = 0;
      for (final item in body['items'] as List) {
        final map = item as Map<String, dynamic>;
        final food = foodsByToken[map['estimateToken']]!;
        final grams = map['grams'] as int;
        final calories = mealCalories(food['caloriesPer100g'] as int, grams);
        meals.add({'_id': 'm${meals.length + 1}', 'food': food, 'grams': grams, 'date': 'hoy', 'calories': calories, 'mealTime': body['mealTime']});
        total += calories;
      }
      return {'date': 'hoy', 'meals': meals, 'totalCalories': total};
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      calls = [];
      savedBodies = [];
      saved = false;
      uploadError = null;
      pickedCameras = [];
    });

    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          if (method == 'POST' && path == '/users/me/meals/batch') {
            savedBodies.add(body as Map<String, dynamic>);
            saved = true;
            return null;
          }
          if (method == 'GET' && path.startsWith('/users/me/meals')) {
            return saved ? savedDay() : {'date': 'hoy', 'meals': [], 'totalCalories': 0};
          }
          return {'foods': []};
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          if (uploadError != null) throw uploadError!;
          return photoEstimate();
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester, {PlatformException? pickError}) async {
      // Pantalla alta: la tarjeta de revisión de la estimación es larga
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: session(),
          // El picker falso: devuelve la foto de siempre, con su nombre, y apunta si era la cámara
          child: MaterialApp(
            home: MealsScreen(now: quietHour, pick: ({required camera}) async {
              pickedCameras.add(camera);
              if (pickError != null) throw pickError;
              return PickedMealPhoto(bytes: _png, name: 'foto.png');
            }),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Abre Apuntar comida y elige de dónde sale la foto
    Future<void> takePhoto(WidgetTester tester, String source) async {
      if (find.byTooltip('Hacer una foto').evaluate().isEmpty) {
        await tester.tap(find.byTooltip('Apuntar en Comida'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Hacer una foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(source));
      await tester.pumpAndSettle();
    }

    // Marta elige la foto de la galería y pide la estimación
    Future<void> estimateFromPhoto(WidgetTester tester) async {
      await takePhoto(tester, 'Elegir foto');
      expect(find.text('Foto del plato'), findsWidgets);

      await tester.ensureVisible(find.text('Estimar con foto'));
      await tester.tap(find.text('Estimar con foto'));
      await tester.pumpAndSettle();
    }

    testWidgets('estimo con una foto: veo los alimentos, sus gramos y sus calorías', (tester) async {
      await open(tester);
      await estimateFromPhoto(tester);

      expect(find.text('Estimación por foto (aproximada)'), findsOneWidget);
      expect(find.text('En la foto veo: «un plato de pollo con arroz»'), findsOneWidget);
      expect(find.text('Pollo a la plancha'), findsOneWidget);
      expect(find.text('Arroz blanco'), findsOneWidget);
      expect(find.text('200 g, 320 kcal aprox.'), findsOneWidget);
      expect(find.text('150 g, 150 kcal aprox.'), findsOneWidget);
      expect(find.text('Comida, 470 kcal'), findsOneWidget);
      expect(find.text('Total aproximado del día: 470 kcal'), findsOneWidget);
      // Todavía no se ha guardado nada
      expect(savedBodies, isEmpty);
      expect(calls, contains('POST /users/me/meals/estimate-photo'));
    });

    testWidgets('cambio los gramos y confirmo: la comida queda en mi diario con los datos corregidos', (tester) async {
      await open(tester);
      await estimateFromPhoto(tester);

      // Marta corrige el pollo: de 200 g a 150 g
      await tester.enterText(find.widgetWithText(TextField, 'Gramos de Pollo a la plancha'), '150');
      await tester.pump();

      // Las calorías se actualizan al escribir
      expect(find.text('150 g, 240 kcal aprox.'), findsOneWidget);
      expect(find.text('Total aproximado del día: 390 kcal'), findsOneWidget);

      // La pantalla es una lista que se desplaza y el resumen de macros alarga el día:
      // hay que bajar hasta el botón antes de pulsarlo
      await tester.dragUntilVisible(find.text('Guardar estimación'), find.byType(ListView).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar estimación'));
      await tester.pumpAndSettle();

      // La API recibe los gramos corregidos, con su token y la franja de cada alimento
      expect(savedBodies.length, 1);
      expect(savedBodies.single['mealTime'], 'comida');
      expect(savedBodies.single['date'], dayKey(DateTime.now()));
      expect(savedBodies.single['items'], [
        {'estimateToken': 'tok1', 'grams': 150},
        {'estimateToken': 'tok2', 'grams': 150},
      ]);
      // La estimación se limpia y la comida aparece en el diario con los datos corregidos
      expect(find.text('Estimación por foto (aproximada)'), findsNothing);
      expect(find.text('Foto del plato'), findsNothing);
      expect(find.text('390'), findsOneWidget);
    });

    testWidgets('descarto la estimación: no se apunta nada', (tester) async {
      await open(tester);
      await estimateFromPhoto(tester);

      await tester.dragUntilVisible(find.text('Descartar'), find.byType(ListView).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();

      // Se va la estimación y la foto, y no se guarda nada
      expect(find.text('Estimación por foto (aproximada)'), findsNothing);
      expect(find.text('Foto del plato'), findsNothing);
      expect(savedBodies, isEmpty);
      // Se puede seguir apuntando a mano
      expect(find.widgetWithText(TextField, 'Qué has comido'), findsOneWidget);
    });

    testWidgets('hago la foto con la cámara: el picker se usa con la cámara y la estimación sale', (tester) async {
      await open(tester);

      await takePhoto(tester, 'Hacer foto');
      expect(pickedCameras, [true]);
      expect(find.text('Foto del plato'), findsOneWidget);

      await tester.ensureVisible(find.text('Estimar con foto'));
      await tester.tap(find.text('Estimar con foto'));
      await tester.pumpAndSettle();
      expect(find.text('Estimación por foto (aproximada)'), findsOneWidget);
      expect(calls, contains('POST /users/me/meals/estimate-photo'));
    });

    testWidgets('sin permiso de cámara explica cómo darlo', (tester) async {
      await open(tester, pickError: PlatformException(code: 'camera_access_denied'));

      await takePhoto(tester, 'Hacer foto');
      expect(find.textContaining('no tiene permiso para usar la cámara'), findsOneWidget);
    });

    testWidgets('elijo la foto de la galería: el picker se usa sin la cámara', (tester) async {
      await open(tester);

      await takePhoto(tester, 'Elegir foto');
      expect(pickedCameras, [false]);
      expect(find.text('Foto del plato'), findsOneWidget);
    });

    testWidgets('la foto no tiene comida (422): mensaje claro y puedo probar con otra foto o apuntarla a mano', (tester) async {
      uploadError = ApiException('No se ha podido entender la foto', 422);
      await open(tester);
      await estimateFromPhoto(tester);

      expect(find.text('No se reconoce ninguna comida en la foto. Prueba con otra foto o apunta la comida a mano.'), findsOneWidget);
      // Las dos opciones están: probar con otra foto y apuntar la comida a mano
      expect(find.byTooltip('Hacer una foto'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Qué has comido'), findsOneWidget);
      // La foto sigue elegida, así que se puede reintentar con la misma
      expect(find.text('Estimar con foto'), findsOneWidget);
      expect(savedBodies, isEmpty);
    });

    testWidgets('el servicio de estimación falla (503): mensaje y puedo apuntar la comida a mano', (tester) async {
      uploadError = ApiException('La estimación no está disponible ahora', 503);
      await open(tester);
      await estimateFromPhoto(tester);

      expect(find.text('El servicio de estimación no está disponible. Prueba con otra foto o apunta la comida a mano.'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Qué has comido'), findsOneWidget);
      expect(savedBodies, isEmpty);
    });
  });
}