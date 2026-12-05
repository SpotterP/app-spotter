import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/utils/reminder_plan.dart';

// Un móvil falso: apunta los avisos que le piden en vez de enseñarlos
class FakeNotifier implements ReminderNotifier {
  @override
  bool isSupported = true;
  bool allowed = true;
  int cancelled = 0;
  final scheduled = <String>[];

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> cancelAll() async {
    cancelled++;
    scheduled.clear();
  }

  @override
  Future<void> scheduleWeekly(
      {required ReminderSlot slot,
      required int hour,
      required int minute}) async {
    scheduled.add(
        '${slot.weekday} ${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} ${slot.body}');
  }
}
