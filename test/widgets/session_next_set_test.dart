import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/session/session_rows.dart';
import 'package:app_spotter/widgets/session/set_rows.dart';
import 'package:flutter_test/flutter_test.dart';

// Qué serie toca: en orden, alternando dentro de una superserie y dando la vuelta al final
SetRows _rows(String name, {int sets = 2, int? group}) {
  final rows = SetRows(ActiveExercise(exercise: Exercise(id: name, name: name), plannedSets: sets, plannedReps: 10, supersetGroup: group));
  addTearDown(rows.dispose);
  return rows;
}

void _done(SetRows rows, int i) {
  rows.rows[i].weight.text = '20';
  rows.mark(i);
}

(String, int)? _next(List<SetRows> all, int from) {
  final place = nextSet(all, from);
  return place == null ? null : (place.rows.exercise.exercise.name, place.index);
}

void main() {
  test('sigue en el ejercicio que se está haciendo y pasa al siguiente al acabarlo', () {
    final a = _rows('A');
    final b = _rows('B');

    _done(a, 0);
    expect(_next([a, b], 0), ('A', 1));

    _done(a, 1);
    expect(_next([a, b], 0), ('B', 0));
  });

  test('en una superserie toca el que lleva menos series', () {
    final a = _rows('A', group: 1);
    final b = _rows('B', group: 1);

    _done(a, 0);
    expect(_next([a, b], 0), ('B', 0));

    _done(b, 0);
    expect(_next([a, b], 1), ('A', 1));
  });

  test('si quedó algo atrás, da la vuelta; con todo hecho no toca nada', () {
    final a = _rows('A', sets: 1);
    final b = _rows('B', sets: 1);

    _done(b, 0);
    expect(_next([a, b], 1), ('A', 0));

    _done(a, 0);
    expect(_next([a, b], 0), isNull);
    expect(_next([], 0), isNull);
  });
}
