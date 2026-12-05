import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/utils/reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

// Qué avisos salen según las rutinas de la semana (tarjeta #102)
void main() {
  Workout rutina(String nombre, List<String> dias) => Workout(id: nombre, name: nombre, days: dias, exercises: []);

  test('Marta tiene Pierna los lunes: un aviso el lunes con el nombre de la rutina', () {
    final plan = reminderPlan([rutina('Pierna', ['MONDAY'])]);

    expect(plan.length, 1);
    expect(plan.first.weekday, DateTime.monday);
    expect(plan.first.title, 'Hoy toca entrenar');
    expect(plan.first.body, 'Pierna');
  });

  test('un día con dos rutinas lleva un solo aviso con las dos', () {
    final plan = reminderPlan([
      rutina('Día de pecho', ['MONDAY']),
      rutina('Pierna', ['MONDAY', 'THURSDAY']),
    ]);

    expect(plan.map((s) => s.weekday).toList(), [DateTime.monday, DateTime.thursday]);
    expect(plan.first.body, 'Día de pecho, Pierna');
    expect(plan.last.body, 'Pierna');
  });

  test('un día sin rutina no tiene aviso, y sin ninguna rutina no hay avisos', () {
    final plan = reminderPlan([rutina('Pierna', ['MONDAY'])]);

    expect(plan.any((s) => s.weekday == DateTime.tuesday), isFalse);
    expect(reminderPlan([]), isEmpty);
    expect(reminderPlan([rutina('Pierna', [])]), isEmpty);
  });

  test('los avisos salen de lunes a domingo', () {
    final plan = reminderPlan([rutina('Todo', ['SUNDAY', 'WEDNESDAY', 'MONDAY'])]);

    expect(plan.map((s) => s.weekday).toList(), [DateTime.monday, DateTime.wednesday, DateTime.sunday]);
  });
}
