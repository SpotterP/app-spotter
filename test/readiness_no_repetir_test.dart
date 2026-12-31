// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/readiness_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tarjeta app-spotter#294 «No volver a mostrar el formulario de readiness una vez rellenado»:
// el día sin datos se pinta el formulario activo (ánimo 1-5 y horas dormidas); el día ya
// rellenado NO vuelve a montar el formulario sino que se ve el resumen del día con lo
// guardado y lo que falta (como el HRV), y al volver a abrir la app el resumen se mantiene.
void main() {
  // Lo que la API tiene guardado del día (ánimo y horas dormidas) y lo que se le ha mandado
  late Map<String, dynamic> saved;
  late List<Map<String, dynamic>> posted;

  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    saved = {};
    posted = [];
  });

  // La readiness de hoy según lo guardado: como la API, las señales que hay y lo que falta
  Map<String, dynamic> readinessAhora() {
    final sleep = saved['sleepHours'];
    final mood = saved['mood'];
    final lleno = sleep != null && mood != null;
    return {
      'readiness': {
        'date': '2026-12-30',
        'level': lleno ? 'GREEN' : null,
        'enoughData': false,
        'recommendation': null,
        'summary': lleno ? 'Llegas descansado.' : 'Faltan datos para valorar tu descanso.',
        'signals': [
          if (sleep != null)
            {'key': 'sleep', 'value': sleep, 'unit': 'h', 'effect': 'NEUTRAL', 'reason': 'Has dormido $sleep h'},
          if (mood != null)
            {'key': 'mood', 'value': mood, 'unit': '/5', 'effect': 'NEUTRAL', 'reason': 'Tu ánimo es $mood de 5'},
        ],
        'missing': [
          if (sleep == null) 'sleep',
          'hrv',
          if (mood == null) 'mood',
        ],
        'note': '',
      },
    };
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/users/me/sessions/days')) return {'days': <String>[]};
      if (path.startsWith('/users/me/readiness/signals')) {
        posted.add(Map<String, dynamic>.from(body!));
        if (body['mood'] != null) saved['mood'] = body['mood'];
        if (body['sleepHours'] != null) saved['sleepHours'] = (body['sleepHours'] as num).toDouble();
        return {'signal': {}};
      }
      if (path.startsWith('/users/me/readiness')) return readinessAhora();
      return {'workouts': <dynamic>[], 'sessions': <dynamic>[], 'templates': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.dark(),
        // La tarjeta de la sesión; Entrenar tiene la suya (home_mood_card_test)
        home: Scaffold(body: SingleChildScrollView(child: ReadinessCard(canAdjust: false, onApply: (_) {}))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('el día sin datos se pinta el formulario activo con ánimo 1-5 y horas dormidas', (tester) async {
    await open(tester);

    expect(find.text('¿Cómo te sientes hoy?'), findsOneWidget);
    for (var mood = 1; mood <= 5; mood++) {
      expect(find.byKey(ValueKey('mood-$mood')), findsOneWidget, reason: 'botón de ánimo $mood');
    }
    expect(find.byKey(const ValueKey('sleep-field')), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('el día ya rellenado no vuelve a montar el formulario: se ve el resumen con lo guardado y lo que falta', (tester) async {
    saved = {'mood': 4, 'sleepHours': 7.5};

    await open(tester);

    // No hay ningún formulario activo: sin prompt, sin botones de ánimo, sin campo ni Guardar
    expect(find.text('¿Cómo te sientes hoy?'), findsNothing);
    for (var mood = 1; mood <= 5; mood++) {
      expect(find.byKey(ValueKey('mood-$mood')), findsNothing, reason: 'botón de ánimo $mood');
    }
    expect(find.byKey(const ValueKey('sleep-field')), findsNothing);
    expect(find.text('Guardar'), findsNothing);

    // En su lugar, el resumen del día: la lectura, lo guardado y el aviso de lo que falta
    expect(find.text('Llegas descansado.'), findsOneWidget);
    expect(find.text('Ánimo 4 de 5'), findsOneWidget);
    expect(find.text('7,5 h de sueño'), findsOneWidget);
    expect(find.textContaining('Te falta: tu HRV de hoy'), findsOneWidget);
  });

  testWidgets('el readiness rellenado queda como pendiente del dashboard, no como formulario abierto', (tester) async {
    saved = {'mood': 3, 'sleepHours': 8};

    await open(tester);

    // Como el HRV de hoy: lo que hay guardado del día y lo que sigue pendiente
    expect(find.text('Ánimo 3 de 5'), findsOneWidget);
    expect(find.text('8 h de sueño'), findsOneWidget);
    expect(find.textContaining('Te falta: tu HRV de hoy'), findsOneWidget);
    // Y nada de formulario abierto
    expect(find.text('¿Cómo te sientes hoy?'), findsNothing);
    expect(find.byKey(const ValueKey('sleep-field')), findsNothing);
    expect(find.text('Guardar'), findsNothing);
  });

  testWidgets('guardar hoy y volver a abrir la app mantiene el resumen sin reabrir el formulario', (tester) async {
    await open(tester);

    // El día estaba vacío: sale el formulario activo
    expect(find.text('Guardar'), findsOneWidget);

    // Se rellena con el ánimo y las horas dormidas y se guarda
    await tester.tap(find.byKey(const ValueKey('mood-3')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('sleep-field')), '7,5');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(posted.map((b) => b.keys.where((k) => k == 'mood' || k == 'sleepHours')).expand((k) => k), containsAll(<String>['mood', 'sleepHours']));

    // Al guardar, el formulario pasa a resumen en la misma pantalla
    expect(find.text('Guardar'), findsNothing);
    expect(find.byKey(const ValueKey('sleep-field')), findsNothing);
    expect(find.text('Ánimo 3 de 5'), findsOneWidget);
    expect(find.text('7,5 h de sueño'), findsOneWidget);

    // Se vuelve a abrir la app y se entra en el inicio: el dato guardado se mantiene
    await open(tester);
    expect(find.text('Guardar'), findsNothing);
    expect(find.byKey(const ValueKey('sleep-field')), findsNothing);
    expect(find.text('Ánimo 3 de 5'), findsOneWidget);
    expect(find.text('7,5 h de sueño'), findsOneWidget);
    expect(find.textContaining('Te falta: tu HRV de hoy'), findsOneWidget);
  });
}
