// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/calendar_screen.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/widgets/reminder_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// El recordatorio de entreno en la pantalla: el interruptor, la hora y los mensajes (tarjeta #102)
void main() {
  late FakeNotifier phone;
  late ReminderService service;

  final pierna =
      Workout(id: 'w1', name: 'Pierna', days: ['MONDAY'], exercises: []);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    phone = FakeNotifier();
    service = ReminderService(phone);
  });

  Future<void> openCard(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
        // Hora de 24 horas, como en España: así se puede escribir 20:45
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
        home: Scaffold(
            body: ReminderCard(
                service: service, loadWorkouts: () async => [pierna]))));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'apagado no enseña la hora; al activarlo programa el aviso del lunes a las 18:00 y enseña la hora',
      (tester) async {
    await openCard(tester);
    expect(find.text('Hora del aviso'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(phone.scheduled, ['1 18:00 Pierna']);
    expect(find.text('Hora del aviso'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
  });

  testWidgets('lo desactiva y ya no hay avisos ni hora', (tester) async {
    await openCard(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(phone.scheduled, isEmpty);
    expect(find.text('Hora del aviso'), findsNothing);
  });

  testWidgets(
      'sin permiso de notificaciones sale un mensaje que explica cómo darlo y el interruptor se queda apagado',
      (tester) async {
    phone.allowed = false;
    await openCard(tester);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(
        find.textContaining(
            'Ajustes > Aplicaciones > Spotter > Notificaciones'),
        findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(phone.scheduled, isEmpty);
  });

  testWidgets('en un sitio sin avisos (el navegador) lo dice', (tester) async {
    phone.isSupported = false;
    await openCard(tester);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Los recordatorios solo funcionan en la app del móvil'),
        findsOneWidget);
  });

  testWidgets('elige otra hora y los avisos se reprograman a esa hora',
      (tester) async {
    await openCard(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hora del aviso'));
    await tester.pumpAndSettle();
    // El selector de hora de Material: se aceptan los valores que trae. Hay que cambiar la hora a mano
    // en su teclado, así que se pasa al modo de escribir
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '20');
    await tester.enterText(fields.at(1), '45');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(phone.scheduled, ['1 20:45 Pierna']);
    expect(find.text('20:45'), findsOneWidget);
  });

  testWidgets(
      'al abrir el Calendario con el recordatorio encendido, los avisos siguen los días de ahora',
      (tester) async {
    await service.enable([pierna], hour: 18, minute: 0);
    final jueves = {
      '_id': 'w1',
      'name': 'Pierna',
      'days': ['THURSDAY'],
      'exercises': <dynamic>[]
    };
    final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async => {
              'workouts': [jueves]
            });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
            home: Scaffold(body: CalendarScreen(reminders: service)))));
    await tester.pumpAndSettle();

    expect(phone.scheduled, ['4 18:00 Pierna']);
  });
}
