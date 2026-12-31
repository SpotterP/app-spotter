import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/elapsed_time.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });

  tearDown(() {
    TrainingDraftStore.current.value = null;
  });

  TrainingDraft buildDraft({String userId = 'u1', int doneSets = 2, int plannedSets = 4}) {
    final exercise = ActiveExercise(
      exercise: Exercise(id: 'e1', name: 'Sentadilla'),
      plannedSets: plannedSets,
      plannedReps: 10,
    );
    for (var i = 0; i < doneSets; i++) {
      exercise.sets.add(ActiveSet(reps: 10, weight: 60));
    }
    return TrainingDraft(
      userId: userId,
      workoutId: 'w1',
      workoutName: 'Pierna',
      startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      exercises: [exercise],
    );
  }

  Future<void> pumpBar(
    WidgetTester tester, {
    required TrainingDraft draft,
    bool dark = false,
    bool disableAnimations = false,
    double textScale = 1.0,
  }) async {
    await tester.runAsync(() => TrainingDraftStore.save(draft));
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {});
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 800),
              disableAnimations: disableAnimations,
              textScaler: TextScaler.linear(textScale),
            ),
            child: const Scaffold(bottomNavigationBar: TrainingBar()),
          ),
        ),
      ),
    );
  }

  testWidgets('muestra pildora oscura estilo Live Activity con ecualizador, tiempo tabular y progreso de series', (tester) async {
    await pumpBar(tester, draft: buildDraft(doneSets: 2, plannedSets: 4), dark: false);

    // La píldora es de oro: el degradado del botón principal
    final pill = tester.widget<DecoratedBox>(
      find.descendant(of: find.byType(TrainingBar), matching: find.byType(DecoratedBox)).first,
    );
    expect((pill.decoration as BoxDecoration).gradient, isNotNull);
    expect(find.byKey(const ValueKey('training_bar_equalizer')), findsOneWidget);
    expect(find.byKey(const ValueKey('training_bar_progress')), findsOneWidget);

    final elapsed = tester.widget<ElapsedTime>(find.byType(ElapsedTime));
    expect(elapsed.style?.fontFeatures, contains(const FontFeature.tabularFigures()));

    expect(find.text('Entrenamiento '), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.textContaining('2/4 series'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('las barras del ecualizador se quedan estaticas cuando disableAnimations es true', (tester) async {
    await pumpBar(tester, draft: buildDraft(), disableAnimations: true);

    List<double> barHeights() {
      final eq = find.byKey(const ValueKey('training_bar_equalizer'));
      final boxes = find.descendant(of: eq, matching: find.byType(AnimatedContainer));
      return [
        for (var i = 0; i < boxes.evaluate().length; i++) tester.getSize(boxes.at(i)).height,
      ];
    }

    final before = barHeights();
    expect(before.length, 3);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 400));

    final after = barHeights();
    expect(after, equals(before));
  });

  testWidgets('mantiene semantica accesible y tamano tactil minimo en 1.5x', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester, draft: buildDraft(), textScale: 1.5);

    final node = find.bySemanticsLabel(RegExp('^Entrenamiento en curso'));
    expect(node, findsOneWidget);
    expect(
      tester.getSemantics(node),
      isSemantics(
        label: 'Entrenamiento en curso. Sentadilla. Volver al entrenamiento',
        isButton: true,
        isLiveRegion: true,
        hasTapAction: true,
      ),
    );
    expect(tester.getSize(node).height, greaterThanOrEqualTo(48));
    expect(find.byTooltip('Abrir entrenamiento'), findsOneWidget);
    expect(find.byTooltip('Descartar entrenamiento'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('descartar entrenamiento pide confirmacion y limpia el borrador', (tester) async {
    await pumpBar(tester, draft: buildDraft());

    await tester.tap(find.byTooltip('Descartar entrenamiento'));
    await tester.pumpAndSettle();
    expect(find.text('Descartar entrenamiento'), findsOneWidget);

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Abrir entrenamiento'), findsNothing);
    expect(TrainingDraftStore.current.value, isNull);
  });
}
