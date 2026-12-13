import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/soreness.dart';
import 'package:app_spotter/widgets/soreness_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TrainingSession session(String id, DateTime start, [List<Soreness> soreness = const []]) {
  return TrainingSession(id: id, workoutId: null, startedAt: start, exercises: [], soreness: soreness);
}

Widget card(List<TrainingSession> sessions) {
  return MaterialApp(home: Scaffold(body: SorenessCard(sessions: sessions, now: DateTime(2026, 12, 5))));
}

void main() {
  testWidgets('Marta ve Piernas con 3 entrenamientos y su nivel más alto', (tester) async {
    final legs = [Soreness(category: 'LEGS', level: 2)];
    await tester.pumpWidget(card([
      session('s3', DateTime(2026, 12, 3), [Soreness(category: 'LEGS', level: 4)]),
      session('s2', DateTime(2026, 12, 2), legs),
      session('s1', DateTime(2026, 12, 1), legs),
    ]));

    expect(find.text('Piernas'), findsOneWidget);
    expect(find.text('3 entrenamientos · hasta 4 de 5'), findsOneWidget);
  });

  testWidgets('si Piernas duele 3 entrenamientos seguidos, sale el aviso', (tester) async {
    final legs = [Soreness(category: 'LEGS', level: 2)];
    await tester.pumpWidget(card([
      session('s3', DateTime(2026, 12, 3), legs),
      session('s2', DateTime(2026, 12, 2), legs),
      session('s1', DateTime(2026, 12, 1), legs),
    ]));

    expect(find.textContaining('Piernas te ha dolido en tus 3 últimos entrenamientos'), findsOneWidget);
  });

  testWidgets('una molestia que no se repite no enseña aviso', (tester) async {
    await tester.pumpWidget(card([
      session('s2', DateTime(2026, 12, 2), [Soreness(category: 'LEGS', level: 2)]),
      session('s1', DateTime(2026, 12, 1)),
    ]));

    expect(find.text('Piernas'), findsOneWidget);
    expect(find.textContaining('te ha dolido'), findsNothing);
  });

  testWidgets('sin molestias sale un mensaje en vez de una lista vacía', (tester) async {
    await tester.pumpWidget(card([session('s1', DateTime(2026, 12, 1))]));

    expect(find.text('No has anotado molestias en el último mes'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });
}
