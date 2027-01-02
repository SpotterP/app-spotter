import 'dart:async';

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/exercise_stats_panel.dart';
import 'package:app_spotter/widgets/progress/value_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Estadísticas por ejercicio: el modelo que lee la API y el panel con su gráfica.
// La API se sustituye por una función que devuelve lo que pide cada test.
void main() {
  // Lo que devuelve GET /users/me/progress/exercises/:id, con seis entrenamientos subiendo de peso
  Map<String, dynamic> statsJson({String id = 'e1', String name = 'Press banca', int sessions = 6}) {
    final days = [for (var i = 0; i < sessions; i++) DateTime.utc(2026, 10, 19).add(Duration(days: 7 * i))];
    final weights = [62.5, 65, 67.5, 70, 72.5, 77.5];

    return {
      'exercise': {'_id': id, 'name': name, 'category': 'CHEST'},
      'maxWeight': sessions == 0 ? 0 : weights[sessions - 1],
      'bestSet': sessions == 0 ? null : {'reps': 3, 'weight': 77.5, 'date': days.last.toIso8601String()},
      'estimatedOneRepMax': sessions == 0 ? 0 : 85.3,
      'totalVolume': sessions == 0 ? 0 : 7185,
      'totalSets': sessions * 3,
      'sessions': sessions,
      'points': [
        for (var i = 0; i < sessions; i++)
          {'date': days[i].toIso8601String(), 'sets': 3, 'maxWeight': weights[i], 'volume': 1000 + i * 100, 'estimatedOneRepMax': weights[i] + 6},
      ],
    };
  }

  group('modelo', () {
    test('ExerciseStats lee los récords y los puntos', () {
      final stats = ExerciseStats.fromJson(statsJson());

      expect(stats.id, 'e1');
      expect(stats.name, 'Press banca');
      expect(stats.maxWeight, 77.5);
      expect(stats.bestSet!.reps, 3);
      expect(stats.bestSet!.weight, 77.5);
      expect(stats.totalVolume, 7185);
      expect(stats.sessions, 6);
      expect(stats.points.length, 6);
      expect(stats.points.first.maxWeight, 62.5);
      expect(stats.points.first.sets, 3);
      expect(stats.points.first.date.isBefore(stats.points.last.date), isTrue);
    });

    test('un ejercicio sin hacer viene a 0, sin mejor serie y sin puntos', () {
      final stats = ExerciseStats.fromJson(statsJson(sessions: 0));

      expect(stats.maxWeight, 0);
      expect(stats.bestSet, isNull);
      expect(stats.sessions, 0);
      expect(stats.points, isEmpty);
    });

    test('el resumen de progreso guarda el id de cada ejercicio, que hace falta para pedir sus estadísticas', () {
      final progress = Progress.fromJson({
        'totalSessions': 2,
        'trainedDays': ['2026-11-01'],
        'exercises': [
          {'exercise': {'_id': 'abc', 'name': 'Sentadilla'}, 'timesDone': 2},
        ],
      });

      expect(progress.exercises.single.id, 'abc');
      expect(progress.exercises.single.name, 'Sentadilla');
    });
  });

  group('panel', () {
    late ValueNotifier<String> exercise;

    // Abre el panel en una pantalla alta. La clave de recarga es un objeto: si cambia, el panel vuelve a pedir
    Future<ValueNotifier<Object>> open(
      WidgetTester tester,
      Future<ExerciseStats> Function(String id) loader, {
      bool settle = true,
    }) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final key = ValueNotifier<Object>(Object());
      exercise = ValueNotifier('e1');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: Listenable.merge([key, exercise]),
                builder: (_, __) => ExerciseStatsPanel(
                  exerciseId: exercise.value,
                  name: exercise.value == 'e1' ? 'Press banca' : 'Sentadilla',
                  refreshKey: key.value,
                  loader: loader,
                  now: () => DateTime(2026, 12, 31),
                ),
              ),
            ),
          ),
        ),
      );
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
      }

      return key;
    }

    Future<ExerciseStats> answer(String id) async => ExerciseStats.fromJson(statsJson(id: id, name: id == 'e1' ? 'Press banca' : 'Sentadilla'));

    testWidgets('pide su ejercicio y enseña sus datos y su gráfica', (tester) async {
      final asked = <String>[];
      await open(tester, (id) {
        asked.add(id);
        return answer(id);
      });

      expect(asked, ['e1']);
      expect(find.text('77.5 kg × 3'), findsOneWidget);
      expect(find.text('85.3 kg'), findsOneWidget);
      expect(find.text('6 veces'), findsOneWidget);
      expect(find.text('15 kg más que la primera vez'), findsOneWidget);
      expect(find.byType(ValueLine), findsOneWidget);
    });

    testWidgets('al tocar la gráfica la cabecera enseña el punto más cercano', (tester) async {
      await open(tester, answer);

      final chart = find.descendant(of: find.byType(ValueLine), matching: find.byType(GestureDetector));
      final topLeft = tester.getTopLeft(chart);
      final size = tester.getSize(chart);

      // Cerca del borde izquierdo: el primero
      await tester.tapAt(topLeft + const Offset(9, 90));
      await tester.pump();
      expect(find.text('La primera vez'), findsOneWidget);
      expect(find.text('El 19 de octubre'), findsOneWidget);
      expect(find.textContaining('62.5'), findsWidgets);

      // Cerca del borde derecho de la línea: el último otra vez
      await tester.tapAt(topLeft + Offset(size.width - 50, 90));
      await tester.pump();
      expect(find.text('15 kg más que la primera vez'), findsOneWidget);

      // Arrastrando el dedo se recorren los días
      await tester.dragFrom(topLeft + Offset(size.width - 50, 90), Offset(-size.width, 0));
      await tester.pump();
      expect(find.text('La primera vez'), findsOneWidget);
    });

    testWidgets('Volumen cambia lo que enseña la gráfica, no los datos', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, answer);

      expect(find.bySemanticsLabel(RegExp('^Peso máximo de Press banca')), findsOneWidget);
      expect(find.textContaining('7185 kg'), findsNothing);

      await tester.tap(find.text('Volumen'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('^Volumen \\(repeticiones × peso\\) de Press banca')), findsOneWidget);
      expect(find.textContaining('En total llevas 7185 kg'), findsOneWidget);
      // Los datos de abajo siguen siendo los mismos
      expect(find.text('77.5 kg × 3'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('la tabla tiene los mismos datos', (tester) async {
      await open(tester, answer);

      expect(find.text('Peso máx.'), findsNothing);
      await tester.tap(find.text('Ver como tabla'));
      await tester.pumpAndSettle();

      expect(find.text('Peso máx.'), findsOneWidget);
      expect(find.text('Series'), findsOneWidget);
      // Una fila por entrenamiento, con el peso máximo de cada uno
      expect(find.text('67.5 kg'), findsOneWidget);
      expect(find.text('Ocultar la tabla'), findsOneWidget);
      expect(find.text('1500 kg'), findsOneWidget);
    });

    testWidgets('veo mi máximo estimado y su evolución en la gráfica', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, answer);

      expect(find.text('85.3 kg'), findsOneWidget);
      expect(find.text('Máximo estimado'), findsOneWidget);

      await tester.tap(find.text('Máximo'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('^1RM estimado de Press banca')), findsOneWidget);
      expect(find.textContaining('12 repeticiones o menos'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('si ninguna serie vale para estimar el máximo, se explica en vez de dibujar ceros', (tester) async {
      final json = statsJson();
      json['estimatedOneRepMax'] = 0;
      for (final point in json['points'] as List) {
        point['estimatedOneRepMax'] = 0;
      }
      await open(tester, (id) async => ExerciseStats.fromJson(json));

      expect(find.text('Máximo estimado'), findsNothing);
      await tester.tap(find.text('Máximo'));
      await tester.pumpAndSettle();

      expect(find.byType(ValueLine), findsNothing);
      expect(find.text('Para estimar tu 1RM hace falta alguna serie de 12 repeticiones o menos.'), findsOneWidget);
    });

    testWidgets('si el ejercicio no se ha hecho, lo dice y no dibuja la gráfica ni datos vacíos', (tester) async {
      await open(tester, (id) async => ExerciseStats.fromJson(statsJson(sessions: 0)));

      expect(find.text('Todavía no has hecho este ejercicio.'), findsOneWidget);
      expect(find.byType(ValueLine), findsNothing);
      expect(find.text('Máximo estimado'), findsNothing);
      expect(find.text('Tu mejor serie'), findsNothing);
      expect(find.text('Ver como tabla'), findsNothing);
    });

    testWidgets('al cambiar de ejercicio pide ese', (tester) async {
      final handle = tester.ensureSemantics();
      final asked = <String>[];
      await open(tester, (id) {
        asked.add(id);
        return answer(id);
      });

      exercise.value = 'e2';
      await tester.pumpAndSettle();

      expect(asked, ['e1', 'e2']);
      expect(find.bySemanticsLabel(RegExp('^Peso máximo de Sentadilla')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('si cambia la clave de recarga vuelve a pedir, y mientras tanto deja lo que había apagado', (tester) async {
      final completer = Completer<ExerciseStats>();
      var calls = 0;
      final key = await open(tester, (id) {
        calls++;
        // La primera vez contesta enseguida; la segunda se queda esperando
        return calls == 1 ? answer(id) : completer.future;
      });

      expect(calls, 1);
      expect(find.text('6 veces'), findsOneWidget);

      // Llega un entrenamiento nuevo: la pantalla de progreso cambia la clave
      key.value = Object();
      await tester.pump();

      expect(calls, 2);
      // Lo de antes sigue ahí, apagado, y no sale ningún círculo de carga
      expect(find.text('6 veces'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final opacity = tester.widget<Opacity>(find.ancestor(of: find.text('6 veces'), matching: find.byType(Opacity)).first);
      expect(opacity.opacity, lessThan(1));

      // Llegan las cifras nuevas
      final fresh = statsJson();
      fresh['maxWeight'] = 80;
      fresh['sessions'] = 7;
      completer.complete(ExerciseStats.fromJson(fresh));
      await tester.pumpAndSettle();

      expect(find.text('7 veces'), findsOneWidget);
      expect(find.text('6 veces'), findsNothing);
      final after = tester.widget<Opacity>(find.ancestor(of: find.text('7 veces'), matching: find.byType(Opacity)).first);
      expect(after.opacity, 1);
    });

    testWidgets('una respuesta atrasada de otro ejercicio no pisa la del ejercicio elegido', (tester) async {
      final first = Completer<ExerciseStats>();
      final second = Completer<ExerciseStats>();
      await open(tester, (id) => id == 'e1' ? first.future : second.future, settle: false);

      // Se cambia de ejercicio antes de que conteste el primero
      exercise.value = 'e2';
      await tester.pump();

      final sentadilla = statsJson(id: 'e2', name: 'Sentadilla');
      sentadilla['sessions'] = 2;
      second.complete(ExerciseStats.fromJson(sentadilla));
      await tester.pumpAndSettle();
      expect(find.text('2 veces'), findsOneWidget);

      // El primero llega tarde: no debe tapar al segundo
      first.complete(ExerciseStats.fromJson(statsJson()));
      await tester.pumpAndSettle();

      expect(find.text('2 veces'), findsOneWidget);
      expect(find.text('6 veces'), findsNothing);
    });

    testWidgets('si la API falla, enseña el error', (tester) async {
      await open(tester, (id) async => throw ApiException('Internal server error', 500));

      expect(find.text('Internal server error'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(ValueLine), findsNothing);
    });

    testWidgets('sin peso y con solo parte del historial, compara con la fecha y no con la primera vez', (tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final json = statsJson();
      json['maxWeight'] = 0;
      json['estimatedOneRepMax'] = 0;

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExerciseStatsPanel(
              exerciseId: 'e1',
              name: 'Dominadas',
              refreshKey: 'a',
              loader: (id) async => ExerciseStats.fromJson(json),
              reps: [LinePoint(DateTime(2026, 11, 3), 6), LinePoint(DateTime(2026, 11, 10), 9)],
              now: () => DateTime(2026, 12, 31),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Peso'), findsNothing);
      expect(find.text('3 reps más que el 3 de noviembre'), findsOneWidget);
      expect(find.textContaining('primera vez'), findsNothing);
    });
  });
}
