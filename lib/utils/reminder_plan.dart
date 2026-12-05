import '../models/workout.dart';

// Un aviso de la semana: el día (1 = lunes ... 7 = domingo, como DateTime.monday) y lo que dice
class ReminderSlot {
  final int weekday;
  final String title;
  final String body;

  ReminderSlot({required this.weekday, required this.title, required this.body});
}

// Los avisos que hay que programar: uno por cada día que tiene alguna rutina, con los nombres de las rutinas
// de ese día. Un día sin rutina no tiene aviso. La hora la pone quien programa los avisos
List<ReminderSlot> reminderPlan(List<Workout> workouts) {
  final slots = <ReminderSlot>[];

  for (var i = 0; i < weekDays.length; i++) {
    final names = workouts.where((w) => w.days.contains(weekDays[i].$1)).map((w) => w.name).toList();
    if (names.isEmpty) continue;

    slots.add(ReminderSlot(weekday: i + 1, title: 'Hoy toca entrenar', body: names.join(', ')));
  }

  return slots;
}
