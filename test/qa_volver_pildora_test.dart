import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_palette.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// QA #349 (S3): el botón «Volver» de la píldora del entreno minimizado debe leerse con contraste
// suficiente en los cuatro temas, en claro y en oscuro. El bug: el backgroundBuilder del tema
// (app_theme.dart) pinta siempre el degradado del botón principal y pisa el backgroundColor
// propio del botón de training_bar.dart, así que el texto acababa sobre su mismo color.
// Aquí se pinta el botón de verdad y se mide el píxel del fondo con el color del texto.

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  SharedPreferences.setMockInitialValues({});

  setUp(() {
    TrainingDraftStore.current.value = null;
  });

  TrainingDraft draft() {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
    exercise.sets.addAll([ActiveSet(reps: 10, weight: 60)]);
    return TrainingDraft(
      userId: 'u1',
      workoutId: 'w1',
      workoutName: 'Pierna',
      startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      exercises: [exercise],
    );
  }

  for (final theme in VisualTheme.values) {
    for (final brightness in Brightness.values) {
      final name = '${theme.label} ${brightness == Brightness.light ? 'claro' : 'oscuro'}';

      testWidgets('el botón «Volver» de la píldora contrasta en $name', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.runAsync(() => TrainingDraftStore.save(draft()));
        final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {
              'sessions': <dynamic>[],
              'workouts': <dynamic>[],
            });
        auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
        auth.token = 't';
        auth.refreshToken = 'r';

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.theme(theme, brightness),
            home: Scaffold(
              body: RepaintBoundary(key: boundaryKey, child: const TrainingBar()),
            ),
          ),
        ));
        // Como al reabrir la app: el borrador se carga del móvil
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pumpAndSettle();

        final button = find.widgetWithText(FilledButton, 'Volver');
        final rect = tester.getRect(button);
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
        final origin = tester.getRect(find.byKey(boundaryKey)).topLeft;
        final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
        expect(image, isNotNull);

        // Un píxel del fondo, dentro del borde izquierdo del botón y a su altura central
        final data = await tester.runAsync(() => image!.toByteData());
        expect(data, isNotNull);
        final x = (rect.left + 5 - origin.dx).round();
        final y = (rect.center.dy - origin.dy).round();
        final offset = (y * image!.width + x) * 4;
        final painted = Color.fromARGB(data!.getUint8(offset + 3), data.getUint8(offset), data.getUint8(offset + 1), data.getUint8(offset + 2));
        image.dispose();
        final palette = AppPalette.ofTheme(theme, brightness);
        int byte(double component) => (component * 255).round();

        // El fondo pintado es el propio del botón (la tinta), no el degradado del tema
        expect((data.getUint8(offset) - byte(palette.onButton.r)).abs(), lessThanOrEqualTo(2));
        expect((data.getUint8(offset + 1) - byte(palette.onButton.g)).abs(), lessThanOrEqualTo(2));
        expect((data.getUint8(offset + 2) - byte(palette.onButton.b)).abs(), lessThanOrEqualTo(2));
        // Y el texto («Volver», en el color del botón) contrasta con él
        expect(contrast(painted, palette.buttonMid), greaterThanOrEqualTo(4.5),
            reason: 'el texto de «Volver» no contrasta en $name');
      });
    }
  }
}