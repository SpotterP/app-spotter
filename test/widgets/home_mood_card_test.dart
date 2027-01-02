import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/home/mood_card.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// "¿Cómo vienes hoy?" de Entrenar: las caras, la hoja del sueño y la línea del día ya apuntado
void main() {
  late Map<String, dynamic> saved;
  late bool failSave;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    saved = {};
    failSave = false;
  });

  Future<void> open(WidgetTester tester, {double width = 390, double scale = 1}) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/users/me/readiness/signals')) {
        if (failSave) throw Exception('sin red');
        saved.addAll(Map<String, dynamic>.from(body!));
        return {'signal': {}};
      }
      final full = saved['mood'] != null && saved['sleepHours'] != null;
      return {
        'readiness': {
          'level': full ? 'GREEN' : null,
          'summary': full ? 'Llegas descansado.' : '',
          'signals': [
            if (saved['mood'] != null) {'key': 'mood', 'value': saved['mood'], 'reason': 'Tu ánimo es bueno'},
            if (saved['sleepHours'] != null) {'key': 'sleep', 'value': saved['sleepHours'], 'reason': 'Has dormido lo suficiente'},
          ],
          'missing': [if (saved['sleepHours'] == null) 'sleep', 'hrv', if (saved['mood'] == null) 'mood'],
          'note': '',
        },
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: const Scaffold(body: SingleChildScrollView(child: MoodCard())),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('tocar una cara guarda el ánimo, pregunta el sueño y queda en una línea', (tester) async {
    await open(tester);
    expect(find.byType(MascotFace), findsNWidgets(5));

    await tester.tap(find.byKey(const ValueKey('mood-2')));
    await tester.pumpAndSettle();
    expect(saved['mood'], 2);
    expect(find.text('7 H 30 MIN'), findsOneWidget);

    await tester.tap(find.byTooltip('Media hora menos'));
    await tester.pump();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(saved['sleepHours'], 7.0);
    expect(find.text('Mal, 7 h de sueño'), findsOneWidget);
    expect(find.text('Llegas con fuerzas'), findsOneWidget);
    expect(find.byKey(const ValueKey('mood-1')), findsNothing);
    expect(find.textContaining('Readiness'), findsNothing);

    // Al volver a abrir no se pregunta otra vez
    await open(tester);
    expect(find.byKey(const ValueKey('mood-1')), findsNothing);
    expect(find.text('Mal, 7 h de sueño'), findsOneWidget);
  });

  testWidgets('la línea del día abre el porqué y lo que falta', (tester) async {
    saved = {'mood': 4, 'sleepHours': 7.5};
    await open(tester);

    await tester.tap(find.text('Bien, 7 h 30 min de sueño'));
    await tester.pumpAndSettle();

    expect(find.text('Llegas descansado.'), findsOneWidget);
    expect(find.text('Has dormido lo suficiente'), findsOneWidget);
    expect(find.textContaining('tu HRV de hoy'), findsOneWidget);
  });

  testWidgets('si no se puede guardar lo dice y no pregunta el sueño', (tester) async {
    failSave = true;
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('mood-3')));
    await tester.pumpAndSettle();

    expect(find.text('No se ha podido guardar el dato. Prueba otra vez.'), findsOneWidget);
    expect(find.text('Listo'), findsNothing);
  });

  testWidgets('a 320 px con la letra al 130 % las caras y la hoja no se salen', (tester) async {
    await open(tester, width: 320, scale: 1.3);
    await tester.tap(find.byKey(const ValueKey('mood-5')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Listo'), findsOneWidget);
  });
}
