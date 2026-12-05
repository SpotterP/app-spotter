import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/local_reminder_notifier.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/utils/reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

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

// El recordatorio de entreno: activarlo, apagarlo y los casos raros (tarjeta #102)
void main() {
  late FakeNotifier phone;
  late ReminderService service;

  Workout rutina(String nombre, List<String> dias) =>
      Workout(id: nombre, name: nombre, days: dias, exercises: []);
  final pierna = rutina('Pierna', ['MONDAY']);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phone = FakeNotifier();
    service = ReminderService(phone);
  });

  test('por defecto está apagado y a las 18:00', () async {
    final s = await service.settings();

    expect(s.enabled, isFalse);
    expect(s.hour, 18);
    expect(s.minute, 0);
  });

  test(
      'Marta lo activa a las 18:00 con Pierna los lunes: un aviso el lunes a las 18:00 con el nombre de la rutina',
      () async {
    final result = await service.enable([pierna], hour: 18, minute: 0);

    expect(result, ReminderResult.ok);
    expect(phone.scheduled, ['1 18:00 Pierna']);
    expect((await service.settings()).enabled, isTrue);
  });

  test(
      'lo que eligió se guarda: al abrir la app otra vez sigue encendido y a la misma hora',
      () async {
    await service.enable([pierna], hour: 7, minute: 30);

    final reopened = await ReminderService(FakeNotifier()).settings();

    expect(reopened.enabled, isTrue);
    expect(reopened.hour, 7);
    expect(reopened.minute, 30);
  });

  test('lo desactiva: se quitan los avisos y se queda apagado', () async {
    await service.enable([pierna], hour: 18, minute: 0);

    await service.disable();

    expect(phone.scheduled, isEmpty);
    expect((await service.settings()).enabled, isFalse);
  });

  test('un día sin rutina no programa aviso', () async {
    await service.enable([pierna], hour: 18, minute: 0);

    expect(phone.scheduled.any((a) => a.startsWith('2 ')), isFalse);
  });

  test('si el móvil no da permiso, no se programa nada y se queda apagado',
      () async {
    phone.allowed = false;

    final result = await service.enable([pierna], hour: 18, minute: 0);

    expect(result, ReminderResult.noPermission);
    expect(phone.scheduled, isEmpty);
    expect((await service.settings()).enabled, isFalse);
  });

  test(
      'donde no se pueden programar avisos (el navegador) lo dice y no pide permiso',
      () async {
    phone.isSupported = false;

    expect(await service.enable([pierna], hour: 18, minute: 0),
        ReminderResult.notSupported);
    expect(phone.scheduled, isEmpty);
  });

  test(
      'si cambia de día la rutina, los avisos la siguen; apagado no programa nada',
      () async {
    await service.sync([pierna]);
    expect(phone.scheduled, isEmpty);

    await service.enable([pierna], hour: 18, minute: 0);
    await service.sync([
      rutina('Pierna', ['THURSDAY'])
    ]);

    expect(phone.scheduled, ['4 18:00 Pierna']);
  });

  test(
      'cambiar la hora con el recordatorio encendido reprograma los avisos; apagado solo la guarda',
      () async {
    await service.changeTime([pierna], hour: 9, minute: 15);
    expect(phone.scheduled, isEmpty);
    expect((await service.settings()).hour, 9);

    await service.enable([pierna], hour: 9, minute: 15);
    await service.changeTime([pierna], hour: 20, minute: 45);

    expect(phone.scheduled, ['1 20:45 Pierna']);
  });

  group('el próximo día del aviso', () {
    setUpAll(() {
      tz_data.initializeTimeZones();
    });

    tz.Location madrid() => tz.getLocation('Europe/Madrid');

    test('si hoy es ese día y la hora aún no ha pasado, es hoy', () {
      // Lunes 7 dic 2026, 10:00
      final next = nextWeekday(
          tz.TZDateTime(madrid(), 2026, 12, 7, 10), DateTime.monday, 18, 0);

      expect(next, tz.TZDateTime(madrid(), 2026, 12, 7, 18));
    });

    test('si hoy es ese día pero la hora ya pasó, es el de la semana que viene',
        () {
      final next = nextWeekday(
          tz.TZDateTime(madrid(), 2026, 12, 7, 19), DateTime.monday, 18, 0);

      expect(next, tz.TZDateTime(madrid(), 2026, 12, 14, 18));
    });

    test('desde un sábado, el lunes es dentro de dos días', () {
      final next = nextWeekday(
          tz.TZDateTime(madrid(), 2026, 12, 5, 12), DateTime.monday, 18, 0);

      expect(next, tz.TZDateTime(madrid(), 2026, 12, 7, 18));
      expect(next.weekday, DateTime.monday);
    });
  });
}
