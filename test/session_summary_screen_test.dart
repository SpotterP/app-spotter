import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Abre el final del entreno, deja que se cargue la mancuerna y entra en el resumen
Future<void> openSummary(WidgetTester tester) async {
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ver el resumen'));
  await tester.pumpAndSettle();
}

// Baja por el resumen hasta que se vea, lejos del botón Guardar
Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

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

    await openSummary(tester);

    expect(find.text('Nuevo récord'), findsOneWidget);
    expect(find.text('Prensa · 100 kg × 10'), findsOneWidget);
    expect(find.text('Nuevo logro'), findsOneWidget);
    expect(find.text('10 entrenos completados'), findsOneWidget);
    // Lo levantado, el tiempo y las series
    expect(find.text('2.000'), findsOneWidget);
    expect(find.text('45 min, 2 series'), findsOneWidget);
    await reveal(tester, find.text('Cuádriceps'));
    expect(find.text('Has trabajado'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('session-note-input')));
    await tester.enterText(find.byKey(const ValueKey('session-note-input')), 'Muy buenas sensaciones');
    await reveal(tester, find.textContaining('Sin conexión se queda en el móvil'));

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

    await openSummary(tester);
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
    await openSummary(tester);
    await tester.tap(find.byTooltip('Volver al entreno'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    // Elige "Bien" (4) y agujetas en Piernas (2) -> Guardar entreno
    await openSummary(tester);
    await reveal(tester, find.text('Bien'));
    await tester.tap(find.text('Bien'));
    await tester.pump();
    await reveal(tester, find.byKey(const ValueKey('soreness-LEGS')));
    await tester.tap(find.byKey(const ValueKey('soreness-LEGS')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('2'));
    await tester.tap(find.text('2'));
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
