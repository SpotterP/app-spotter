import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/line_chart.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:app_spotter/widgets/progress_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La tarjeta de arriba del Progreso: la mascota con la racha semanal, los récords, la gráfica del volumen por semana,
// el mensaje sin entrenamientos y el error con su botón de reintentar. La API se sustituye por una función.
void main() {
  final summary = ProgressSummary(
    streak: 3,
    weeklyStreak: 3,
    weekSessions: 2,
    weeklyGoal: 3,
    records: [
      ProgressRecord(exerciseId: 'e1', name: 'Sentadilla', weight: 85, date: DateTime(2026, 12, 2)),
      ProgressRecord(exerciseId: 'e2', name: 'Press banca', weight: 62.5, date: DateTime(2026, 11, 25)),
    ],
    weeks: [
      WeekVolume(weekStart: DateTime(2026, 11, 23), volume: 1800),
      WeekVolume(weekStart: DateTime(2026, 11, 30), volume: 2400),
    ],
  );

  Future<void> pump(WidgetTester tester, Future<ProgressSummary> Function() loader) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: ProgressSummaryCard(refreshKey: 'a', loader: loader))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('veo mi mascota con mi racha semanal arriba, sin los días seguidos', (tester) async {
    await pump(tester, () async => summary);

    expect(find.text('Novato'), findsOneWidget);
    expect(find.text('Llevas 3 semanas de racha'), findsOneWidget);
    expect(find.text('3 días seguidos'), findsNothing);
  });

  testWidgets('veo el mejor peso de cada ejercicio con su fecha', (tester) async {
    await pump(tester, () async => summary);

    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('85 kg'), findsOneWidget);
    expect(find.text('2/12/2026'), findsOneWidget);
    expect(find.text('Press banca'), findsOneWidget);
    expect(find.text('62.5 kg'), findsOneWidget);
    expect(find.text('25/11/2026'), findsOneWidget);
  });

  testWidgets('veo la gráfica del volumen por semana con un punto por semana', (tester) async {
    await pump(tester, () async => summary);

    final chart = tester.widget<LineChart>(find.byType(LineChart));

    expect(find.text('Volumen por semana'), findsOneWidget);
    expect(chart.points.map((p) => p.value), [1800, 2400]);
    expect(chart.points.first.date, DateTime(2026, 11, 23));
  });

  testWidgets('sin entrenamientos veo un mensaje que me anima a hacer el primero', (tester) async {
    await pump(tester, () async => ProgressSummary(streak: 0, records: [], weeks: []));

    expect(find.textContaining('Haz tu primer entreno'), findsOneWidget);
    expect(tester.widget<MascotIllustration>(find.byType(MascotIllustration)).stage.index, 0);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('si falla la carga veo el mensaje y puedo reintentar', (tester) async {
    var attempts = 0;

    await pump(tester, () async {
      attempts++;
      if (attempts == 1) throw ApiException('No se pudo cargar el progreso', 500);
      return summary;
    });

    expect(find.text('No se pudo cargar el progreso'), findsOneWidget);
    expect(find.text('Novato'), findsNothing);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('No se pudo cargar el progreso'), findsNothing);
    expect(find.text('Novato'), findsOneWidget);
  });
}
