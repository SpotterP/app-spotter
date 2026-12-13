import 'dart:io';

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:flutter_test/flutter_test.dart';

// Los dibujos de la figura del cuerpo: que cada músculo tenga su trazado, que cada id del dibujo
// sepa a qué grupo pertenece y que al tocar un punto salga el músculo que toca.
void main() {
  BodyShapes load(String name) => parseBodyShapes(File('assets/body/$name.svg').readAsStringSync());

  final front = load('body-front');
  final back = load('body-back');

  test('todos los ids de los dibujos son músculos conocidos, con su grupo', () {
    for (final id in [...front.muscles.keys, ...back.muscles.keys]) {
      expect(bodyMuscles.containsKey(id), true, reason: 'el id $id no está en bodyMuscles');
    }
  });

  test('cada músculo conocido sale en el frente o en la espalda', () {
    final drawn = {...front.muscles.keys, ...back.muscles.keys};

    expect(drawn, bodyMuscles.keys.toSet());
  });

  test('el frente y la espalda tienen sus músculos propios', () {
    expect(front.muscles.keys, containsAll(['UPPER_CHEST', 'ABS', 'QUADS', 'BICEPS']));
    expect(front.muscles.keys, isNot(contains('LATS')));
    expect(back.muscles.keys, containsAll(['LATS', 'GLUTES', 'TRICEPS', 'HAMSTRINGS']));
    expect(back.muscles.keys, isNot(contains('ABS')));
  });

  // Busca un punto de cada vista que caiga dentro de un músculo (recorre el dibujo en una cuadrícula)
  Offset? pointOf(BodyShapes shapes, String id) {
    for (var y = 0.0; y < bodyViewBox.height; y += 1) {
      for (var x = 0.0; x < bodyViewBox.width / 2; x += 1) {
        final p = Offset(x, y);
        if (shapes.muscleAt(p) == id) return p;
      }
    }
    return null;
  }

  test('al tocar un punto sale el músculo que hay ahí, a la izquierda y a la derecha (espejo)', () {
    for (final shapes in [front, back]) {
      for (final id in shapes.muscles.keys) {
        final p = pointOf(shapes, id);

        expect(p, isNotNull, reason: 'no se encuentra ningún punto de $id');
        expect(shapes.muscleAt(p!), id);
        expect(shapes.muscleAt(Offset(bodyViewBox.width - p.dx, p.dy)), id, reason: '$id en el lado derecho');
      }
    }
  });

  test('tocar fuera del cuerpo no da ningún músculo', () {
    expect(front.muscleAt(const Offset(5, 5)), isNull);
    expect(back.muscleAt(const Offset(195, 420)), isNull);
  });
}
