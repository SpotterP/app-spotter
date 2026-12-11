import 'dart:io';

import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/models/meal_estimate_audio.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/meal_service.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Estimar las calorías de una comida con un audio: las cuentas puras (agrupar por comida y
// trocear en tandas de 8), el modelo de la respuesta y el servicio que sube el archivo.
void main() {
  group('las tandas de guardado', () {
    test('chunksOf trocea en tandas de como máximo 8, en orden', () {
      expect(chunksOf([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 8), [
        [1, 2, 3, 4, 5, 6, 7, 8],
        [9, 10],
      ]);
      expect(chunksOf([1, 2, 3], 8), [
        [1, 2, 3],
      ]);
      expect(chunksOf([], 8), isEmpty);
    });

    test('una comida de exactamente 8 alimentos se guarda en una sola tanda', () {
      expect(chunksOf(List.generate(8, (i) => i), maxBatchItems).length, 1);
      expect(chunksOf(List.generate(16, (i) => i), maxBatchItems).length, 2);
    });

    test('un tamaño que no vale no trocea (ni entra en bucle)', () {
      expect(chunksOf([1, 2], 0), isEmpty);
      expect(chunksOf([1, 2], -3), isEmpty);
    });
  });

  group('agrupar por comida', () {
    MealEstimateAudioItem item(String time, {String token = 't'}) {
      return MealEstimateAudioItem(
        mealTime: time,
        food: Food(id: 'f1', name: 'Pollo', caloriesPer100g: 100),
        grams: 100,
        calories: 100,
        estimateToken: token,
      );
    }

    test('salen en el orden desayuno, comida, cena y snack, con los índices de cada uno', () {
      final items = [
        item('comida', token: 'a'),
        item('desayuno', token: 'b'),
        item('snack', token: 'c'),
        item('comida', token: 'd'),
        item('cena', token: 'e'),
      ];

      final groups = groupEstimateByMealTime(items);

      expect(groups.map((g) => g.time), ['desayuno', 'comida', 'cena', 'snack']);
      expect(groups[0].indexes, [1]);
      expect(groups[1].indexes, [0, 3]);
      expect(groups[2].indexes, [4]);
      expect(groups[3].indexes, [2]);
    });

    test('las franjas sin alimentos no salen', () {
      expect(groupEstimateByMealTime([]), isEmpty);
      expect(groupEstimateByMealTime([item('cena')]).map((g) => g.time), ['cena']);
    });
  });

  group('la respuesta de la API', () {
    test('se lee entero: transcripción, alimentos con su franja y token, y totales', () {
      final estimate = MealEstimateAudio.fromJson({
        'transcription': 'me comí dos huevos con pan',
        'items': [
          {
            'mealTime': 'desayuno',
            'food': {'_id': 'f1', 'name': 'Huevo', 'caloriesPer100g': 155},
            'grams': 100,
            'calories': 155,
            'estimateToken': 'tok1',
            'source': {'dataType': 'USDA'},
          },
        ],
        'byMeal': {'desayuno': {'calories': 155}},
        'totals': {'day': 155},
        'source': 'USDA FoodData Central',
        'attribution': 'Datos de USDA',
      });

      expect(estimate.transcription, 'me comí dos huevos con pan');
      expect(estimate.items.single.mealTime, 'desayuno');
      expect(estimate.items.single.estimateToken, 'tok1');
      expect(estimate.items.single.food.name, 'Huevo');
      expect(estimate.items.single.source?['dataType'], 'USDA');
      expect(estimate.totalDayCalories, 155);
      expect(estimate.source, 'USDA FoodData Central');
      expect(estimate.attribution, 'Datos de USDA');
    });

    test('una franja que no existe cuenta como snack y lo que falta vale 0', () {
      final estimate = MealEstimateAudio.fromJson({
        'items': [
          {'mealTime': 'brunch', 'food': {'_id': 'f1'}, 'grams': 50, 'calories': 50, 'estimateToken': 't'},
        ],
      });

      expect(estimate.items.single.mealTime, 'snack');
      expect(estimate.transcription, '');
      expect(estimate.totalDayCalories, 0);
      expect(estimate.byMeal, isEmpty);
    });

    test('copyWith cambia la comida sin tocar lo demás', () {
      final item = MealEstimateAudioItem.fromJson({
        'mealTime': 'desayuno',
        'food': {'_id': 'f1', 'name': 'Pan', 'caloriesPer100g': 250},
        'grams': 80,
        'calories': 200,
        'estimateToken': 'tok',
      });

      final moved = item.copyWith(mealTime: 'comida');

      expect(moved.mealTime, 'comida');
      expect(moved.estimateToken, 'tok');
      expect(moved.grams, 80);
      expect(moved.food.name, 'Pan');
      // El original no se toca
      expect(item.mealTime, 'desayuno');
    });
  });

  group('el servicio que sube el audio', () {
    late List<String> calls;
    late Map<String, dynamic>? uploadArgs;
    late AuthProvider auth;
    late File audio;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      calls = [];
      uploadArgs = null;

      // Un archivo de audio de verdad, en la carpeta temporal
      final dir = await Directory.systemTemp.createTemp('spotter-audio-test');
      audio = File('${dir.path}/audio.m4a');
      await audio.writeAsBytes([1, 2, 3]);

      auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          return null;
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          calls.add('$method $path');
          uploadArgs = {'bytes': bytes, 'filename': filename, 'contentType': contentType, 'field': field, 'token': token};
          return {
            'transcription': 'los lunes como ensalada',
            'items': [
              {'mealTime': 'comida', 'food': {'_id': 'f1', 'name': 'Ensalada', 'caloriesPer100g': 20}, 'grams': 200, 'calories': 40, 'estimateToken': 'tok'},
            ],
            'byMeal': {'comida': {'calories': 40}},
            'totals': {'day': 40},
          };
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
    });

    tearDown(() async {
      try {
        await audio.parent.delete(recursive: true);
      } catch (_) {
        // si ya no está, no pasa nada
      }
    });

    test('sube el archivo en multipart con el campo "audio" y la sesión', () async {
      final estimate = await MealService.estimateMealAudio(auth, audio);

      expect(calls, ['POST /users/me/meals/estimate-audio']);
      expect(uploadArgs!['field'], 'audio');
      expect(uploadArgs!['bytes'], [1, 2, 3]);
      expect(uploadArgs!['contentType'], 'audio/m4a');
      expect(uploadArgs!['token'], 't');
      expect(estimate.transcription, 'los lunes como ensalada');
      expect(estimate.items.single.mealTime, 'comida');
      expect(estimate.totalDayCalories, 40);
    });

    test('lo que sugiere el audio se guarda con el mismo addBatch de la estimación por texto', () async {
      late Map<String, dynamic>? savedBody;
      final guardando = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          savedBody = body;
          return null;
        },
      );
      guardando.token = 't';

      final estimate = await MealService.estimateMealAudio(auth, audio);
      await MealService.addBatch(guardando, items: estimate.items, grams: [300], date: '2026-12-11', mealTime: 'comida');

      expect(savedBody!['items'], [
        {'estimateToken': 'tok', 'grams': 300},
      ]);
      expect(savedBody!['mealTime'], 'comida');
    });

    test('si el servicio de transcripción está caído (503), el error sube tal cual', () async {
      final caido = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('El servicio de estimación no está disponible ahora mismo', 503);
        },
      );
      caido.token = 't';

      await expectLater(
        MealService.estimateMealAudio(caido, audio),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)),
      );
    });

    test('si el audio no se entiende (422), el error sube tal cual', () async {
      final rejecting = AuthProvider(
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          throw ApiException('No se ha podido entender el audio', 422);
        },
      );
      rejecting.token = 't';

      await expectLater(
        MealService.estimateMealAudio(rejecting, audio),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });
  });
}