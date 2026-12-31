import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('muestra récord, logro, cifras, músculos trabajados y devuelve nota y agujetas al guardar', (tester) async {
    SessionSummary? result;
    final exercises = [
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS', muscle: 'Cuádriceps'))
        ..sets.addAll([ActiveSet(reps: 10, weight: 100), ActiveSet(reps: 10, weight: 100)]),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () async {
              result = await showSessionSummary(
                context,
                startedAt: DateTime.now().subtract(const Duration(minutes: 45)),
                exercises: exercises,
                recordText: 'Prensa · 100 kg × 10',
                achievementText: '10 entrenos completados',
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('Nuevo récord'), findsOneWidget);
    expect(find.text('Prensa · 100 kg × 10'), findsOneWidget);
    expect(find.text('Nuevo logro'), findsOneWidget);
    expect(find.text('10 entrenos completados'), findsOneWidget);
    expect(find.text('TIEMPO'), findsOneWidget);
    expect(find.text('SERIES'), findsOneWidget);
    expect(find.text('VOLUMEN'), findsOneWidget);
    // Las cifras ruedan como odómetro: se comprueban los valores del KPI, no un Text entero
    expect(
      tester.widgetList<OdometerText>(find.byType(OdometerText)).map((o) => o.value),
      containsAll(['2', '2.000 kg']),
    );
    expect(find.text('Has trabajado'), findsOneWidget);
    expect(find.text('Cuádriceps'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Nota'), 'Muy buenas sensaciones');
    await tester.scrollUntilVisible(
      find.textContaining('Si no hay conexión, se guarda en el móvil'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Si no hay conexión, se guarda en el móvil'), findsOneWidget);

    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.note, 'Muy buenas sensaciones');
  });

  testWidgets('sin nota ni valoración guarda con todo opcional en null/vacío', (tester) async {
    SessionSummary? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () async {
              result = await showSessionSummary(
                context,
                startedAt: DateTime.now().subtract(const Duration(minutes: 20)),
                exercises: [
                  ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'))
                    ..sets.add(ActiveSet(reps: 8, weight: 80)),
                ],
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.note, isNull);
    expect(result!.rating, isNull);
    expect(result!.soreness, isEmpty);
  });

  testWidgets('devuelve valoración, agujetas y al pulsar Volver devuelve null', (tester) async {
    SessionSummary? result = SessionSummary(note: 'sentinel');
    final exercises = [
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'))
        ..sets.add(ActiveSet(reps: 8, weight: 80)),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: FilledButton(
            onPressed: () async {
              result = await showSessionSummary(
                context,
                startedAt: DateTime.now().subtract(const Duration(minutes: 30)),
                exercises: exercises,
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    ));

    // Pulsa Volver -> null
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    // Pulsa estrellas (4) + agujetas en Piernas (2) -> Guardar entreno
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byType(RatingBar));
    await tester.tapAt(Offset(bar.left + bar.width * 0.7, bar.center.dy));
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('soreness-LEGS')), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('soreness-LEGS')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.rating, 4);
    expect(result!.soreness.length, 1);
    expect(result!.soreness.single.category, 'LEGS');
    expect(result!.soreness.single.level, 2);
  });
}
