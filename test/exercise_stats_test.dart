import 'dart:async';

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/exercise_stats_panel.dart';
import 'package:app_spotter/widgets/line_chart.dart';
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
    final exercises = [
      ProgressExercise(id: 'e1', name: 'Press banca', timesDone: 6),
      ProgressExercise(id: 'e2', name: 'Sentadilla', timesDone: 2),
    ];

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

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder<Object>(
                valueListenable: key,
                builder: (_, refreshKey, __) => ExerciseStatsPanel(exercises: exercises, refreshKey: refreshKey, loader: loader),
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

    testWidgets('pide el primer ejercicio y enseña sus cifras y su gráfica', (tester) async {
      final asked = <String>[];
      await open(tester, (id) {
        asked.add(id);
        return answer(id);
      });

      expect(asked, ['e1']);
      expect(find.text('Estadísticas por ejercicio'), findsOneWidget);
      // El peso máximo sale en la cifra y también como etiqueta del último punto de la gráfica
      expect(find.text('77.5 kg'), findsWidgets);
      expect(find.text('3 × 77.5 kg'), findsOneWidget);
      expect(find.text('7185 kg'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
    });

    testWidgets('al tocar la gráfica sale el tooltip del punto más cercano, y al tocarlo otra vez se quita', (tester) async {
      await open(tester, answer);

      final topLeft = tester.getTopLeft(find.byType(LineChart));
      final size = tester.getSize(find.byType(LineChart));

      // Cerca del borde derecho: el último punto (23 nov / 30 nov según el día de la semana, pero el último)
      await tester.tapAt(topLeft + Offset(size.width - 24, 120));
      await tester.pump();
      expect(find.text('3 series'), findsOneWidget);
      expect(find.text('77.5 kg'), findsWidgets);

      // Cerca del borde izquierdo: el primero. Solo hay un tooltip a la vez
      await tester.tapAt(topLeft + const Offset(56, 120));
      await tester.pump();
      expect(find.text('3 series'), findsOneWidget);
      expect(find.text('62.5 kg'), findsWidgets);

      // Tocar el mismo punto otra vez lo quita
      await tester.tapAt(topLeft + const Offset(56, 120));
      await tester.pump();
      expect(find.text('3 series'), findsNothing);
    });

    testWidgets('Volumen cambia lo que enseña la gráfica, no las cifras', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, answer);

      expect(find.bySemanticsLabel(RegExp('^Peso máximo de Press banca')), findsOneWidget);

      await tester.tap(find.text('Volumen'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('^Volumen \\(repeticiones × peso\\) de Press banca')), findsOneWidget);
      // Las cifras de arriba siguen siendo las mismas
      expect(find.text('7185 kg'), findsOneWidget);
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
      expect(find.text('1500 kg'), findsOneWidget);
    });

    testWidgets('veo mi 1RM estimado y su evolución en la gráfica', (tester) async {
      await open(tester, (id) async => ExerciseStats.fromJson(statsJson(id: id)));

      expect(find.text('85.3 kg'), findsOneWidget);
      expect(find.text('1RM estimado'), findsOneWidget);

      await tester.tap(find.text('1RM').first);
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('^1RM estimado de Press banca')), findsOneWidget);
    });

    testWidgets('sin haber hecho el ejercicio no sale un 1RM vacío', (tester) async {
      await open(tester, (id) async => ExerciseStats.fromJson(statsJson(id: id, sessions: 0)));

      expect(find.text('1RM estimado'), findsNothing);
      expect(find.text('Todavía no has hecho este ejercicio.'), findsOneWidget);
    });

    testWidgets('si el ejercicio no se ha hecho, lo dice y no dibuja la gráfica', (tester) async {
      await open(tester, (id) async => ExerciseStats.fromJson(statsJson(sessions: 0)));

      expect(find.text('Todavía no has hecho este ejercicio.'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('al elegir otro ejercicio pide ese', (tester) async {
      final handle = tester.ensureSemantics();
      final asked = <String>[];
      await open(tester, (id) {
        asked.add(id);
        return answer(id);
      });

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sentadilla').last);
      await tester.pumpAndSettle();

      expect(asked, ['e1', 'e2']);
      expect(find.bySemanticsLabel(RegExp('^Peso máximo de Sentadilla')), findsOneWidget);
      expect(find.text('Sentadilla'), findsWidgets);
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
      expect(find.text('7185 kg'), findsOneWidget);

      // Llega un entrenamiento nuevo: la pantalla de progreso cambia la clave
      key.value = Object();
      await tester.pump();

      expect(calls, 2);
      // Lo de antes sigue ahí, apagado, y no sale ningún círculo de carga
      expect(find.text('7185 kg'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final opacity = tester.widget<Opacity>(find.ancestor(of: find.text('7185 kg'), matching: find.byType(Opacity)).first);
      expect(opacity.opacity, lessThan(1));

      // Llegan las cifras nuevas
      final fresh = statsJson();
      fresh['maxWeight'] = 80;
      fresh['totalVolume'] = 7665;
      completer.complete(ExerciseStats.fromJson(fresh));
      await tester.pumpAndSettle();

      expect(find.text('7665 kg'), findsOneWidget);
      expect(find.text('7185 kg'), findsNothing);
      final after = tester.widget<Opacity>(find.ancestor(of: find.text('7665 kg'), matching: find.byType(Opacity)).first);
      expect(after.opacity, 1);
    });

    testWidgets('una respuesta atrasada de otro ejercicio no pisa la del ejercicio elegido', (tester) async {
      final first = Completer<ExerciseStats>();
      final second = Completer<ExerciseStats>();
      await open(tester, (id) => id == 'e1' ? first.future : second.future, settle: false);

      // Se elige otro ejercicio antes de que conteste el primero
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Sentadilla').last);
      await tester.pump();

      final sentadilla = statsJson(id: 'e2', name: 'Sentadilla');
      sentadilla['totalVolume'] = 500;
      second.complete(ExerciseStats.fromJson(sentadilla));
      await tester.pumpAndSettle();
      expect(find.text('500 kg'), findsOneWidget);

      // El primero llega tarde: no debe tapar al segundo
      first.complete(ExerciseStats.fromJson(statsJson()));
      await tester.pumpAndSettle();

      expect(find.text('500 kg'), findsOneWidget);
      expect(find.text('7185 kg'), findsNothing);
    });

    testWidgets('si la API falla, enseña el error', (tester) async {
      await open(tester, (id) async => throw ApiException('Internal server error', 500));

      expect(find.text('Internal server error'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
    });
  });
}
