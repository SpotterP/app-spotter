import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El entrenamiento a medias: se guarda en el móvil y se recupera igual
TrainingDraft sample({String userId = 'u1'}) {
  final squat = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10);
  squat.sets.add(ActiveSet(reps: 10, weight: 60));
  squat.sets.add(ActiveSet(reps: 8, weight: 62.5));
  final free = ActiveExercise(exercise: Exercise(id: 'e2', name: 'Plancha'));

  return TrainingDraft(userId: userId, workoutId: 'w1', workoutName: 'Pierna', startedAt: DateTime(2026, 12, 5, 18), exercises: [squat, free]);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('un borrador se guarda y se recupera con sus series', () async {
    await TrainingDraftStore.save(sample());

    final draft = await TrainingDraftStore.load('u1');

    expect(draft, isNotNull);
    expect(draft!.workoutName, 'Pierna');
    expect(draft.startedAt, DateTime(2026, 12, 5, 18));
    expect(draft.exercises.length, 2);
    expect(draft.exercises.first.exercise.name, 'Sentadilla');
    expect(draft.exercises.first.plannedSets, 4);
    expect(draft.exercises.first.sets.map((s) => (s.reps, s.weight)), [(10, 60.0), (8, 62.5)]);
    expect(draft.exercises.last.plannedSets, isNull);
    expect(draft.doneSets, 2);
  });

  test('el RPE de cada serie se guarda y se recupera, y un borrador antiguo sin RPE sale sin él', () async {
    final draft = sample();
    draft.exercises.first.sets.add(ActiveSet(reps: 6, weight: 70, rpe: 8));
    await TrainingDraftStore.save(draft);

    final loaded = await TrainingDraftStore.load('u1');

    expect(loaded!.exercises.first.sets.map((s) => s.rpe), [null, null, 8]);
  });

  test('el tipo de cada serie se guarda y se recupera, y un borrador antiguo sin tipo es normal', () async {
    final draft = sample();
    draft.exercises.first.sets.add(ActiveSet(reps: 12, weight: 30, type: 'WARMUP'));
    await TrainingDraftStore.save(draft);

    final loaded = await TrainingDraftStore.load('u1');

    expect(loaded!.exercises.first.sets.map((s) => s.type), ['NORMAL', 'NORMAL', 'WARMUP']);

    // Un borrador viejo no trae 'type'
    final old = exercisesFromJson([
      {
        'exercise': {'_id': 'e1', 'name': 'Sentadilla', 'category': 'LEGS'},
        'sets': [
          {'reps': 10, 'weight': 60}
        ],
      }
    ]);
    expect(old!.single.sets.single.type, 'NORMAL');
  });

  test('un entrenamiento libre no tiene rutina', () async {
    await TrainingDraftStore.save(TrainingDraft(userId: 'u1', workoutId: null, workoutName: null, startedAt: DateTime(2026, 12, 5), exercises: []));

    final draft = await TrainingDraftStore.load('u1');

    expect(draft!.workoutId, isNull);
    expect(draft.exercises, isEmpty);
  });

  test('sin borrador, load da null', () async {
    expect(await TrainingDraftStore.load('u1'), isNull);
  });

  test('el borrador de otra persona no se ofrece', () async {
    await TrainingDraftStore.save(sample(userId: 'u2'));

    expect(await TrainingDraftStore.load('u1'), isNull);
  });

  test('clear lo borra', () async {
    await TrainingDraftStore.save(sample());
    await TrainingDraftStore.clear();

    expect(await TrainingDraftStore.load('u1'), isNull);
  });

  test('un texto roto se ignora en vez de romper la app', () async {
    SharedPreferences.setMockInitialValues({'trainingDraft': '{no es json'});
    expect(await TrainingDraftStore.load('u1'), isNull);

    SharedPreferences.setMockInitialValues({'trainingDraft': '{"userId":"u1"}'});
    expect(await TrainingDraftStore.load('u1'), isNull);
  });
}
