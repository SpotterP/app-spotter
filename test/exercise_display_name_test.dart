import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/progress_summary_card.dart';
import 'package:flutter/material.dart';

void main() {
  final exercise = Exercise.fromJson({'_id': '1', 'name': 'Press de banca', 'nameEn': 'Bench press', 'nameCa': 'Press de banc'});

  test('en catalán enseña nameCa y en inglés nameEn', () {
    expect(exercise.displayName(const Locale('ca')), 'Press de banc');
    expect(exercise.displayName(const Locale('en', 'US')), 'Bench press');
  });

  test('en español o en cualquier otro idioma enseña name', () {
    expect(exercise.displayName(const Locale('es')), 'Press de banca');
    expect(exercise.displayName(const Locale('fr')), 'Press de banca');
  });

  test('si falta la traducción (null o vacía) vuelve a name', () {
    final sin = Exercise.fromJson({'_id': '2', 'name': 'Dominadas', 'nameEn': null, 'nameCa': '  '});
    expect(sin.displayName(const Locale('en')), 'Dominadas');
    expect(sin.displayName(const Locale('ca')), 'Dominadas');
    expect(localizedName('Remo', null, null, const Locale('ca')), 'Remo');
  });

  test('solo nameEn null o solo nameCa vacío también vuelven a name', () {
    expect(localizedName('Remo', null, 'Rem', const Locale('en')), 'Remo');
    expect(localizedName('Remo', 'Row', '', const Locale('ca')), 'Remo');
  });

  test('los modelos de progreso, sesión y músculos leen nameEn y nameCa', () {
    final ex = {'_id': 'x', 'name': 'Remo', 'nameEn': 'Row', 'nameCa': 'Rem'};
    final progress = Progress.fromJson({'exercises': [{'exercise': ex, 'timesDone': 1}]});
    final summary = ProgressSummary.fromJson({'streak': 1, 'records': [{'exercise': ex, 'weight': 5, 'date': '2026-12-01T10:00:00Z'}]});
    final muscle = MuscleExercise.fromJson({..._without(ex), 'sets': 2});

    expect(progress.exercises.first.displayName(const Locale('ca')), 'Rem');
    expect(summary.records.first.displayName(const Locale('en')), 'Row');
    expect(muscle.displayName(const Locale('ca')), 'Rem');
    expect(muscle.displayName(const Locale('es')), 'Remo');
  });

  testWidgets('la pantalla usa el idioma del móvil', (tester) async {
    final summary = ProgressSummary(
      streak: 1,
      records: [ProgressRecord(exerciseId: 'e', name: 'Remo', nameEn: 'Row', nameCa: 'Rem', weight: 50, date: DateTime(2026, 12, 2))],
      weeks: [],
    );
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    Future<void> pump() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: ProgressSummaryCard(refreshKey: Object(), loader: () async => summary))),
      ));
      await tester.pumpAndSettle();
    }

    tester.platformDispatcher.localeTestValue = const Locale('ca');
    await pump();
    expect(find.text('Rem'), findsOneWidget);

    tester.platformDispatcher.localeTestValue = const Locale('fr');
    await pump();
    expect(find.text('Remo'), findsOneWidget);
  });
}

Map<String, dynamic> _without(Map<String, dynamic> m) => Map.of(m);
