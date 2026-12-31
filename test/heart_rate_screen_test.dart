import 'dart:math';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/heart_rate_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/pulse_camera.dart';
import 'package:app_spotter/utils/heart_rate_math.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Una cámara falsa: los fotogramas los manda el test
class FakeCamera implements PulseCamera {
  void Function(PulseFrame frame)? onFrame;
  // El fallo al abrirla, si lo hay
  Object? failure;
  bool on = false;
  int _sent = 0;

  @override
  Future<void> start(void Function(PulseFrame frame) onFrame) async {
    if (failure != null) throw failure!;
    this.onFrame = onFrame;
    on = true;
  }

  @override
  Future<void> stop() async => on = false;

  // Pasan unos segundos a 30 fotogramas por segundo, con un pulso de 62 (o sin pulso) o sin el dedo puesto
  Future<void> run(WidgetTester tester, int seconds, {bool finger = true, bool beating = true}) async {
    for (var i = 0; i < seconds * 30; i++) {
      final time = _sent++ / 30;
      final wave = beating ? 3 * sin(2 * pi * time * 62 / 60) : 0;
      if (on) {
        onFrame!(finger
            ? (time: time, red: 180.0 + wave, green: 30, blue: 20)
            : (time: time, red: 120, green: 110, blue: 100));
      }
      await tester.pump(Duration(microseconds: i % 30 == 29 ? 1000000 - 29 * 33333 : 33333));
    }
  }
}

// La pantalla "Pulsaciones", con la API y la cámara falsas
void main() {
  late FakeCamera camera;
  late List<Map<String, dynamic>> stored;
  late List<Object?> posts;
  String? rejectWith;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    camera = FakeCamera();
    stored = [];
    posts = [];
    rejectWith = null;
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      expect(path, '/users/me/heart-rate');
      if (method == 'POST') {
        posts.add(body);
        if (rejectWith != null) throw ApiException(rejectWith!, 422);
        final saved = {'_id': 'h${posts.length}', ...body as Map<String, dynamic>, 'createdAt': '2026-12-29T10:15:00.000Z'};
        stored.insert(0, saved);
        return {'heartRate': saved};
      }
      return {'heartRates': [...stored]};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(home: HeartRateScreen(camera: camera)),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.text('Empezar a medir'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('se avisa de que es orientativo y no sirve para diagnosticar', (tester) async {
    await open(tester);

    expect(find.textContaining('no sirve para diagnosticar'), findsOneWidget);
    expect(find.text('Todavía no has guardado ninguna medición.'), findsOneWidget);
  });

  testWidgets('con el dedo quieto baja la cuenta atrás, salen 62 pulsaciones y las guardo en mi historial', (tester) async {
    await open(tester);
    await start(tester);
    expect(find.text('20'), findsOneWidget);

    // El primer segundo es para comprobar que el dedo está quieto
    await camera.run(tester, 11);
    expect(find.textContaining('Midiendo'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);

    await camera.run(tester, 10);
    expect(find.text('62'), findsOneWidget);
    expect(find.text('pulsaciones por minuto'), findsOneWidget);
    expect(camera.on, isFalse);
    expect(posts, isEmpty);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(posts, [{'bpm': 62, 'date': dayKey(DateTime.now())}]);
    expect(find.text('62 ppm'), findsOneWidget);
    // No se puede guardar dos veces la misma
    expect(find.text('Guardar'), findsNothing);
    expect(find.text('Guardado'), findsOneWidget);
  });

  testWidgets('si quito el dedo, sale el aviso, la cuenta vuelve a empezar y no hay resultado', (tester) async {
    await open(tester);
    await start(tester);
    await camera.run(tester, 15);

    await camera.run(tester, 2, finger: false);
    expect(find.textContaining('Coloca bien el dedo'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);

    await camera.run(tester, 10);
    expect(find.text('pulsaciones por minuto'), findsNothing);
    expect(find.textContaining('Midiendo'), findsOneWidget);
  });

  testWidgets('si nunca pongo el dedo, al minuto se apaga la cámara y puedo repetir', (tester) async {
    await open(tester);
    await start(tester);
    await camera.run(tester, 61, finger: false);

    expect(find.text('No se han podido medir tus pulsaciones'), findsOneWidget);
    expect(camera.on, isFalse);
  });

  testWidgets('si la señal no es fiable, me lo dice y puedo repetir', (tester) async {
    await open(tester);
    await start(tester);
    await camera.run(tester, 21, beating: false);

    expect(find.text('No se han podido medir tus pulsaciones'), findsOneWidget);
    expect(find.text('Guardar'), findsNothing);

    await tester.tap(find.text('Repetir'));
    await tester.pump();
    await tester.pump();
    await camera.run(tester, 21);
    expect(find.text('62'), findsOneWidget);
  });

  testWidgets('sin permiso de cámara explica cómo darlo', (tester) async {
    camera.failure = CameraDeniedException();
    await open(tester);
    await start(tester);

    expect(find.textContaining('Ajustes > Aplicaciones > Spotter > Permisos > Cámara'), findsOneWidget);
    expect(find.text('Empezar a medir'), findsOneWidget);
  });

  testWidgets('si la cámara no se abre, lo dice y puedo volver a intentarlo', (tester) async {
    camera.failure = Exception('ocupada');
    await open(tester);
    await start(tester);

    expect(find.textContaining('No se ha podido abrir la cámara'), findsOneWidget);
    expect(find.text('Empezar a medir'), findsOneWidget);
  });

  testWidgets('si la API no guarda la medición, sale su mensaje y no pierdo el resultado', (tester) async {
    rejectWith = 'No se ha podido guardar';
    await open(tester);
    await start(tester);
    await camera.run(tester, 21);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('No se ha podido guardar'), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('al salir de la app o de la pantalla a medias, se apaga la cámara', (tester) async {
    await open(tester);
    await start(tester);
    await camera.run(tester, 3);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(camera.on, isFalse);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();

    await start(tester);
    expect(camera.on, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(camera.on, isFalse);
  });

  testWidgets('el historial enseña mis mediciones, con su día', (tester) async {
    stored = [
      {'_id': 'h2', 'bpm': 58, 'date': '2026-12-28', 'createdAt': '2026-12-28T10:00:00.000Z'},
      {'_id': 'h1', 'bpm': 71, 'date': '2026-12-20', 'createdAt': '2026-12-20T10:00:00.000Z'},
    ];
    await open(tester);

    expect(find.text('58 ppm'), findsOneWidget);
    expect(find.textContaining('28/12/2026'), findsOneWidget);
    expect(find.text('71 ppm'), findsOneWidget);
  });
}
