import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout.dart';
import '../utils/reminder_plan.dart';

// Lo que sabe hacer el móvil con los avisos. La app real usa LocalReminderNotifier (local_reminder_notifier.dart);
// los tests ponen uno falso para no depender de un móvil
abstract class ReminderNotifier {
  // false si este sitio no puede programar avisos (por ejemplo, el navegador)
  bool get isSupported;

  // Pide permiso para enseñar avisos. false si el usuario no lo da
  Future<bool> requestPermission();

  // Quita todos los avisos programados
  Future<void> cancelAll();

  // Programa un aviso que se repite cada semana ese día a esa hora
  Future<void> scheduleWeekly(
      {required ReminderSlot slot, required int hour, required int minute});
}

// Lo que ha elegido el usuario: si quiere el recordatorio y a qué hora
class ReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;

  const ReminderSettings(
      {this.enabled = false, this.hour = 18, this.minute = 0});
}

// Cómo salió intentar activar el recordatorio
enum ReminderResult { ok, noPermission, notSupported }

// El recordatorio de entreno: guarda la elección en el móvil y programa un aviso por cada día con rutina
class ReminderService {
  final ReminderNotifier notifier;

  ReminderService(this.notifier);

  // Lo que se guardó la última vez. Por defecto, apagado y a las 18:00
  Future<ReminderSettings> settings() async {
    final prefs = await SharedPreferences.getInstance();

    return ReminderSettings(
      enabled: prefs.getBool('reminderEnabled') ?? false,
      hour: prefs.getInt('reminderHour') ?? 18,
      minute: prefs.getInt('reminderMinute') ?? 0,
    );
  }

  Future<void> _save(ReminderSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('reminderEnabled', s.enabled);
    await prefs.setInt('reminderHour', s.hour);
    await prefs.setInt('reminderMinute', s.minute);
  }

  // Quita los avisos viejos y programa los de las rutinas de ahora
  Future<void> _schedule(List<Workout> workouts, int hour, int minute) async {
    await notifier.cancelAll();

    for (final slot in reminderPlan(workouts)) {
      await notifier.scheduleWeekly(slot: slot, hour: hour, minute: minute);
    }
  }

  // Activa el recordatorio a esa hora. Si el móvil no da permiso, se queda apagado
  Future<ReminderResult> enable(List<Workout> workouts,
      {required int hour, required int minute}) async {
    if (!notifier.isSupported) return ReminderResult.notSupported;
    if (!await notifier.requestPermission()) return ReminderResult.noPermission;

    await _schedule(workouts, hour, minute);
    await _save(ReminderSettings(enabled: true, hour: hour, minute: minute));
    return ReminderResult.ok;
  }

  // Apaga el recordatorio: ya no llega ningún aviso
  Future<void> disable() async {
    final s = await settings();

    await notifier.cancelAll();
    await _save(
        ReminderSettings(enabled: false, hour: s.hour, minute: s.minute));
  }

  // Cambia la hora. Si el recordatorio está encendido, reprograma los avisos; si no, solo se guarda
  Future<void> changeTime(List<Workout> workouts,
      {required int hour, required int minute}) async {
    final s = await settings();

    if (s.enabled) await _schedule(workouts, hour, minute);
    await _save(
        ReminderSettings(enabled: s.enabled, hour: hour, minute: minute));
  }

  // Se llama cuando cambian las rutinas o los días de la semana: si el recordatorio está encendido,
  // reprograma los avisos para que sigan los días nuevos
  Future<void> sync(List<Workout> workouts) async {
    final s = await settings();

    if (s.enabled && notifier.isSupported) {
      await _schedule(workouts, s.hour, s.minute);
    }
  }
}
