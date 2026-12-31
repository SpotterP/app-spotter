import 'package:app_spotter/models/muscle_rank.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/progress_service.dart';
import 'package:app_spotter/widgets/muscle_ranks_card.dart';
import 'package:app_spotter/widgets/progress/body_answer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Los rangos de fuerza por grupo muscular: lo que se lee de la API, lo que falta para subir y la tarjeta del Progreso.
// La API se sustituye por una función.
void main() {
  Map<String, dynamic> muscle(String category, String status, {String? rank, double? strength, Map<String, dynamic>? next}) => {
        'category': category,
        'status': status,
        'bodyWeightKg': 80,
        'relativeStrength': strength,
        'rank': rank,
        'nextRank': next,
        'exercises': [],
      };

  final json = {
    'bodyWeightKg': 80,
    'muscles': [
      muscle('CARDIO', 'missing_valid_sets'),
      muscle('LEGS', 'ready', rank: 'Bronce', strength: 0.5, next: {'name': 'Plata', 'minimum': 0.75}),
      muscle('CHEST', 'ready', rank: 'Oro', strength: 1.25, next: {'name': 'Platino', 'minimum': 1.5}),
      muscle('SHOULDERS', 'missing_valid_sets'),
      muscle('BACK', 'ready', rank: 'Diamante', strength: 2.4),
    ],
  };

  test('lee los rangos, quita el cardio y ordena como la figura', () {
    final ranks = MuscleRanks.fromJson(json);

    expect(ranks.muscles.map((m) => m.category), ['CHEST', 'BACK', 'LEGS', 'SHOULDERS']);
    expect(ranks.muscles.first.rank, 'Oro');
  });

  test('cuánto falta para el siguiente rango y cuánto se llena la barra', () {
    final chest = MuscleRanks.fromJson(json).muscles.first;

    expect(chest.missing, 0.25);
    expect(chest.progress, 0.5);
  });

  test('rango máximo: no falta nada y la barra va llena', () {
    final back = MuscleRanks.fromJson(json).muscles[1];

    expect(back.missing, isNull);
    expect(back.progress, 1);
  });

  test('sin rango: no hay cuenta que hacer', () {
    final shoulders = MuscleRanks.fromJson(json).muscles.last;

    expect(shoulders.isReady, isFalse);
    expect(shoulders.missing, isNull);
    expect(shoulders.progress, 0);
  });

  test('el servicio pide /users/me/progress/muscle-ranks', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 'token-ana', 'refreshToken': 'refresh-ana'});
    final called = <String>[];
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add(path);
      return {'ranks': json};
    });
    auth.token = 'token-ana';
    auth.refreshToken = 'refresh-ana';

    final ranks = await ProgressService.muscleRanks(auth);

    expect(called, ['/users/me/progress/muscle-ranks']);
    expect(ranks.muscles.length, 4);
  });

  Future<void> pump(WidgetTester tester, Future<MuscleRanks> Function() loader) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: MuscleRanksCard(refreshKey: 'a', loader: loader))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('veo el rango de cada grupo y lo que me falta para subir', (tester) async {
    await pump(tester, () async => MuscleRanks.fromJson(json));

    expect(find.textContaining('Lo más fuerte, '), findsOneWidget);
    Finder inRows(String text) => find.descendant(of: find.byType(BodyRow), matching: find.text(text));
    expect(inRows('Pecho'), findsOneWidget);
    expect(inRows('Oro'), findsOneWidget);
    expect(find.text('Te falta 0.25× tu peso para Platino'), findsOneWidget);
    expect(inRows('Diamante'), findsOneWidget);
    // La leyenda nombra los seis rangos
    expect(find.text('Platino'), findsOneWidget);
    expect(find.text('Rango máximo'), findsOneWidget);
    expect(find.text('Cardio'), findsNothing);
  });

  testWidgets('un grupo sin series válidas sale como Sin rango con su motivo', (tester) async {
    await pump(tester, () async => MuscleRanks.fromJson(json));

    expect(find.text('Sin rango'), findsOneWidget);
    expect(find.textContaining('Faltan series válidas'), findsOneWidget);
  });

  testWidgets('sin peso corporal pide apuntarlo', (tester) async {
    final noWeight = {
      'bodyWeightKg': null,
      'muscles': [muscle('CHEST', 'missing_body_weight')],
    };
    await pump(tester, () async => MuscleRanks.fromJson(noWeight));

    expect(find.text('Apunta tu peso corporal para poder calcular tus rangos.'), findsOneWidget);
    expect(find.text('Sin rango'), findsOneWidget);
  });

  testWidgets('si falla la carga dice el error y deja reintentar', (tester) async {
    await pump(tester, () async => throw ApiException('No se pudo cargar', 500));

    expect(find.text('No se pudo cargar'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('cabe en 320 con la letra al 150 %', (tester) async {
    tester.view.physicalSize = const Size(320, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)), child: child!),
      home: Scaffold(body: SingleChildScrollView(child: MuscleRanksCard(refreshKey: 'a', loader: () async => MuscleRanks.fromJson(json)))),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
