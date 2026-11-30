import 'package:app_spotter/utils/chart_math.dart';
import 'package:flutter_test/flutter_test.dart';

// Las cuentas de la gráfica de líneas: marcas del eje, punto más cercano y reparto de fechas
void main() {
  group('niceTicks', () {
    test('pone marcas redondas que cubren el rango', () {
      final result = niceTicks(62, 87);

      expect(result.min, lessThanOrEqualTo(62));
      expect(result.max, greaterThanOrEqualTo(87));
      expect(result.ticks.first, result.min);
      expect(result.ticks.last, result.max);
      expect(result.ticks, [60, 70, 80, 90]);
    });

    test('usa pasos de 1, 2 o 5 por una potencia de 10', () {
      expect(niceTicks(0, 100).ticks, [0, 50, 100]);
      expect(niceTicks(0, 10).ticks, [0, 5, 10]);
      expect(niceTicks(0, 1000).ticks, [0, 500, 1000]);
      expect(niceTicks(0, 40).ticks, [0, 10, 20, 30, 40]);
    });

    test('con un solo valor abre un rango alrededor', () {
      final result = niceTicks(80, 80);

      expect(result.min, lessThan(80));
      expect(result.max, greaterThan(80));
      expect(result.ticks.length, greaterThanOrEqualTo(2));
    });

    test('con cero abre el rango sin romperse', () {
      final result = niceTicks(0, 0);

      expect(result.ticks.length, greaterThanOrEqualTo(2));
      expect(result.ticks.every((tick) => tick.isFinite), isTrue);
    });

    test('no deja ruido de decimales en las marcas', () {
      expect(niceTicks(0, 0.3, count: 3).ticks, [0, 0.1, 0.2, 0.3]);
      expect(niceTicks(0, 0.9).ticks, [0, 0.5, 1]);
    });
  });

  group('nearestIndex', () {
    test('da el índice del valor más cercano', () {
      expect(nearestIndex([10, 50, 90], 12), 0);
      expect(nearestIndex([10, 50, 90], 60), 1);
      expect(nearestIndex([10, 50, 90], 1000), 2);
    });

    test('sin valores da -1', () {
      expect(nearestIndex([], 5), -1);
    });
  });

  group('spreadLabels', () {
    test('con espacio de sobra, todos los puntos llevan fecha', () {
      expect(spreadLabels([0, 100, 200, 300], 90), [0, 1, 2, 3]);
    });

    test('salta los puntos que se pisarían con la fecha anterior', () {
      expect(spreadLabels([0, 40, 80, 300], 90), [0, 3]);
    });

    test('el primero siempre sale; si el último se pisa con el anterior, se quita el anterior', () {
      expect(spreadLabels([0, 100, 150], 90), [0, 2]);
      expect(spreadLabels([0, 100, 200, 250], 90), [0, 1, 3]);
    });

    test('con un solo punto, solo ese; sin puntos, ninguno', () {
      expect(spreadLabels([50], 90), [0]);
      expect(spreadLabels([], 90), isEmpty);
    });

    test('con dos puntos muy juntos solo sale el primero: las dos fechas se pisarían', () {
      expect(spreadLabels([0, 30], 90), [0]);
      expect(spreadLabels([0, 90], 90), [0, 1]);
    });

    test('nunca deja dos fechas a menos de minGap, y el primero siempre sale', () {
      final xs = <double>[0, 20, 60, 140, 170, 260, 300, 310];
      final chosen = spreadLabels(xs, 90);

      for (var i = 1; i < chosen.length; i++) {
        expect(xs[chosen[i]] - xs[chosen[i - 1]], greaterThanOrEqualTo(90));
      }
      expect(chosen.first, 0);
      expect(chosen.last, xs.length - 1);
    });
  });
}
