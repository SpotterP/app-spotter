import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/models/recovery.dart';
import 'package:flutter_test/flutter_test.dart';

// La recuperación de cada grupo según las horas desde su último entrenamiento
// (pierna, pecho y espalda: 72 h; hombro, brazo y core: 48 h)
void main() {
  final now = DateTime(2026, 12, 3, 18);
  DateTime ago(num hours) => now.subtract(Duration(minutes: (hours * 60).round()));

  group('pierna (72 h)', () {
    test('recién entrenada: cargada', () => expect(recoveryState('LEGS', ago(0), now), RecoveryState.loaded));
    test('a las 35 h sigue cargada', () => expect(recoveryState('LEGS', ago(35), now), RecoveryState.loaded));
    test('a las 36 h, casi recuperada', () => expect(recoveryState('LEGS', ago(36), now), RecoveryState.almost));
    test('a las 71 h, casi recuperada', () => expect(recoveryState('LEGS', ago(71), now), RecoveryState.almost));
    test('a las 72 h, recuperada', () => expect(recoveryState('LEGS', ago(72), now), RecoveryState.recovered));
    test('hace 8 días: sin datos', () => expect(recoveryState('LEGS', ago(8 * 24), now), RecoveryState.noData));
    test('justo 7 días: todavía cuenta como recuperada', () => expect(recoveryState('LEGS', ago(7 * 24), now), RecoveryState.recovered));
  });

  group('brazo (48 h)', () {
    test('a las 23 h, cargado', () => expect(recoveryState('ARMS', ago(23), now), RecoveryState.loaded));
    test('a las 24 h, casi recuperado', () => expect(recoveryState('ARMS', ago(24), now), RecoveryState.almost));
    test('a las 47 h, casi recuperado', () => expect(recoveryState('ARMS', ago(47), now), RecoveryState.almost));
    test('a las 48 h, recuperado', () => expect(recoveryState('ARMS', ago(48), now), RecoveryState.recovered));
  });

  test('sin fecha o el cardio: sin datos', () {
    expect(recoveryState('CHEST', null, now), RecoveryState.noData);
    expect(recoveryState('CARDIO', ago(2), now), RecoveryState.noData);
  });

  test('las horas que faltan se redondean hacia arriba y nunca dan 0 si no está recuperado', () {
    expect(hoursToRecover('LEGS', ago(10), now), 62);
    expect(hoursToRecover('LEGS', ago(71.5), now), 1);
    expect(hoursToRecover('LEGS', ago(72), now), 0);
    expect(hoursToRecover('ARMS', ago(30), now), 18);
    expect(hoursToRecover('ARMS', null, now), 0);
  });

  test('se piden los últimos 7 días, hasta un minuto después de ahora', () {
    final range = recoveryRange(now);
    expect(range.from, DateTime(2026, 11, 26, 18));
    expect(range.to, DateTime(2026, 12, 3, 18, 1));
  });

  test('los seis grupos de la figura, cada uno con su estado y sin el cardio', () {
    final muscles = PeriodMuscles(
      from: now.subtract(const Duration(days: 7)),
      to: now,
      totalSessions: 4,
      groups: [
        MuscleGroup(category: 'LEGS', sets: 9, volume: 0, lastDate: ago(10), exercises: []),
        MuscleGroup(category: 'CHEST', sets: 7, volume: 0, lastDate: ago(50), exercises: []),
        MuscleGroup(category: 'ARMS', sets: 6, volume: 0, lastDate: ago(60), exercises: []),
        MuscleGroup(category: 'CARDIO', sets: 2, volume: 0, lastDate: ago(1), exercises: []),
      ],
    );

    final result = {for (final g in groupsRecovery(muscles, now)) g.category: g};

    expect(result.keys, unorderedEquals(['CHEST', 'BACK', 'LEGS', 'SHOULDERS', 'ARMS', 'CORE']));
    expect(result['LEGS']!.state, RecoveryState.loaded);
    expect(result['LEGS']!.hoursLeft, 62);
    expect(result['CHEST']!.state, RecoveryState.almost);
    expect(result['ARMS']!.state, RecoveryState.recovered);
    expect(result['ARMS']!.hoursLeft, 0);
    expect(result['BACK']!.state, RecoveryState.noData);
    expect(result['BACK']!.lastDate, isNull);
  });

  test('sin datos todavía (null): todos los grupos en gris', () {
    expect(groupsRecovery(null, now).every((g) => g.state == RecoveryState.noData), isTrue);
  });

  test('el tono de la figura: gris, rojo, naranja y verde', () {
    expect(recoveryLevel(RecoveryState.noData), 0);
    expect(recoveryLevel(RecoveryState.loaded), 1);
    expect(recoveryLevel(RecoveryState.almost), 2);
    expect(recoveryLevel(RecoveryState.recovered), 3);
  });
}
