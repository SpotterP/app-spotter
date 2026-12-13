import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/exercise_media.dart';

Widget _wrap(Exercise exercise) => MaterialApp(home: Scaffold(body: ExerciseMedia(exercise: exercise)));

void main() {
  group('Exercise.fromJson', () {
    test('lee mediaUrl y mediaType', () {
      final exercise = Exercise.fromJson({
        '_id': 'e1',
        'name': 'Sentadilla búlgara',
        'category': 'LEGS',
        'mediaUrl': 'http://files/exercise-media/bulgara.gif',
        'mediaType': 'GIF',
      });

      expect(exercise.mediaUrl, 'http://files/exercise-media/bulgara.gif');
      expect(exercise.mediaType, 'GIF');
      expect(exercise.hasMedia, isTrue);
    });

    test('sin imagen, mediaUrl y mediaType son null', () {
      final exercise = Exercise.fromJson({'_id': 'e2', 'name': 'Remo con barra', 'category': 'BACK', 'mediaUrl': null, 'mediaType': null});

      expect(exercise.mediaUrl, isNull);
      expect(exercise.mediaType, isNull);
      expect(exercise.hasMedia, isFalse);
    });

    test('una respuesta sin los campos sigue funcionando', () {
      final exercise = Exercise.fromJson({'_id': 'e3', 'name': 'Press', 'category': 'CHEST'});

      expect(exercise.hasMedia, isFalse);
    });

    test('una dirección vacía cuenta como sin imagen', () {
      final exercise = Exercise.fromJson({'_id': 'e4', 'name': 'Press', 'mediaUrl': '', 'mediaType': 'IMAGE'});

      expect(exercise.hasMedia, isFalse);
    });
  });

  group('ExerciseMedia', () {
    testWidgets('sin imagen enseña un hueco con el nombre, sin imagen rota', (tester) async {
      await tester.pumpWidget(_wrap(Exercise(id: 'e2', name: 'Remo con barra', category: 'BACK')));

      expect(find.text('Remo con barra'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('con imagen enseña el indicador de carga mientras llega', (tester) async {
      await tester.pumpWidget(_wrap(Exercise(id: 'e1', name: 'Sentadilla búlgara', mediaUrl: 'http://files/bulgara.gif', mediaType: 'GIF')));

      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('si la imagen falla, vuelve al hueco con el nombre y nunca una imagen rota', (tester) async {
      await tester.pumpWidget(_wrap(Exercise(id: 'e1', name: 'Sentadilla búlgara', mediaUrl: 'http://files/bulgara.gif', mediaType: 'GIF')));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump();

      expect(find.text('Sentadilla búlgara'), findsOneWidget);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}
