import 'package:app_spotter/utils/equipment.dart';
import 'package:app_spotter/utils/weight_load.dart';
import 'package:flutter_test/flutter_test.dart';

// Discos, mancuernas, placas y lastre: como se pone el peso en el gimnasio
void main() {
  group('discos', () {
    test('en la barra van por lado, primero los grandes', () {
      final load = platesFor(Equipment.barbell, 57.5);

      expect(load.plates, [15, 2.5, 1.25]);
      expect(load.base, 20);
      expect(load.missing, 0);
      expect(platesLabel(load.plates), '15 + 2,5 + 1,25');
    });

    test('tres o más iguales se agrupan', () {
      expect(platesLabel(const [20, 20, 20, 5, 5]), '3 × 20 + 5 + 5');
    });

    test('barras de 20, 15 y 10, y peso menor que la barra', () {
      expect(barWeights, [20, 15, 10]);
      expect(platesFor(Equipment.barbell, 40, bar: 15).plates, [10, 2.5]);
      expect(platesFor(Equipment.barbell, 15).lighter, isTrue);
    });

    test('lo que no sale justo se dice', () {
      expect(platesFor(Equipment.barbell, 61).missing, 0.5);
      expect(loadSummary(Equipment.barbell, 61).detail, 'No sale justo: sobran 1 kg');
    });

    test('los puestos a mano se respetan mientras sumen el peso', () {
      expect(platesFor(Equipment.barbell, 60, chosen: const [10, 10]).plates, [10, 10]);
      expect(platesFor(Equipment.barbell, 70, chosen: const [10, 10]).plates, [25]);
    });

    test('al cambiar de barra con los discos a mano, cambia el total', () {
      expect(weightWithPlates(Equipment.barbell, const [10, 10], bar: 15), 55);
    });

    test('máquina de discos sin barra y lastre en un solo sitio', () {
      expect(platesFor(Equipment.plateMachine, 100).plates, [25, 25]);
      expect(platesFor(Equipment.bodyweight, 10).plates, [10]);
      expect(weightWithPlates(Equipment.bodyweight, const [10, 5]), 15);
    });
  });

  group('subir y bajar', () {
    test('las mancuernas saltan a la siguiente del perchero', () {
      expect(nextWeight(Equipment.dumbbell, 10, 1), 12);
      expect(nextWeight(Equipment.dumbbell, 12, -1), 10);
      expect(nextWeight(Equipment.dumbbell, 50, 1), 51);
      expect(nextWeight(Equipment.dumbbell, 1, -1), 1);
    });

    test('lo demás de 2,5 en 2,5 y sin bajar de cero', () {
      expect(nextWeight(Equipment.barbell, 57.5, 1), 60);
      expect(nextWeight(null, 54.4, 1), 56.9);
      expect(nextWeight(Equipment.stack, 0, -1), 0);
    });

    test('sin peso se parte del de inicio de cada material', () {
      expect(nextWeight(Equipment.barbell, null, 1), 20);
      expect(nextWeight(Equipment.dumbbell, null, 1), 5);
      expect(nextWeight(Equipment.stack, null, 1), 10);
    });
  });

  test('qué se prepara según el material', () {
    expect(loadSummary(Equipment.barbell, 57.5), (title: '15 + 2,5 + 1,25 por lado', detail: 'Barra de 20 kg'));
    expect(loadSummary(Equipment.barbell, 20).title, 'Solo la barra');
    expect(loadSummary(Equipment.dumbbell, 14), (title: 'Una en cada mano', detail: '28 kg entre las dos'));
    expect(loadSummary(Equipment.stack, 37.5, height: 3), (title: 'Pasador en 35 y 2,5 más', detail: 'Asiento en el 3'));
    expect(loadSummary(Equipment.cable, 35, lastHeight: 7.5).detail, 'Polea en el 7,5 la última vez');
    expect(loadSummary(Equipment.stack, 35).detail, 'Toca para apuntar el asiento');
    expect(loadSummary(Equipment.cable, 35).detail, 'Toca para apuntar la altura');
    expect(loadSummary(Equipment.bodyweight, 0).title, 'Con tu propio peso');
    expect(loadSummary(Equipment.bodyweight, 10).title, '10 kg colgados');
  });

  test('en el descanso se dice qué cambiar', () {
    expect(loadChange(Equipment.barbell, 60, 65), 'Añade 2,5 por lado');
    expect(loadChange(Equipment.barbell, 65, 60), 'Quita 2,5 por lado');
    expect(loadChange(Equipment.dumbbell, 14, 16), 'Coge las de 16');
    expect(loadChange(Equipment.cable, 30, 35), 'Mueve el pasador a 35');
    expect(loadChange(Equipment.stack, 30, 30), 'Con lo mismo');
    expect(loadChange(Equipment.bodyweight, 0, 0), '');
  });
}
