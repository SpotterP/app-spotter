import 'package:app_spotter/models/progress.dart';
import 'package:flutter_test/flutter_test.dart';

// La API dice si un entrenamiento ya tiene enlace para compartir (campo "shared")
void main() {
  Map<String, dynamic> json([Map<String, dynamic> extra = const {}]) => {
        '_id': 's1',
        'startedAt': '2026-11-20T10:00:00.000Z',
        'exercises': [],
        ...extra,
      };

  test('con shared: true el entrenamiento está compartido', () {
    expect(TrainingSession.fromJson(json({'shared': true})).shared, isTrue);
  });

  test('sin el campo (API antigua) no está compartido', () {
    expect(TrainingSession.fromJson(json()).shared, isFalse);
  });

  test('un valor que no es booleano cuenta como no compartido', () {
    expect(TrainingSession.fromJson(json({'shared': 'yes'})).shared, isFalse);
  });
}
