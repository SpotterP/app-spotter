import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';

import 'set_helpers.dart';

// Tests del temporizador de descanso. La hora es falsa: se adelanta a mano, sin esperar de verdad.
void main() {
  // Los tests del entrenamiento no usan el plugin de avisos real: simulan uno disponible
  useAvailableRestAlert();

  late DateTime clock;
  late int finishedCount;
  late RestTimer timer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    clock = DateTime(2026, 1, 1, 10, 0, 0);
    finishedCount = 0;
    timer = RestTimer(now: () => clock, onFinished: () => finishedCount++, onStarted: () async => true);
  });

  tearDown(() => timer.dispose());

  void pass(int seconds) {
    clock = clock.add(Duration(seconds: seconds));
    timer.tick();
  }

  test('formatRest enseña minutos y segundos', () {
    expect(formatRest(const Duration(minutes: 3)), '3:00');
    expect(formatRest(const Duration(seconds: 5)), '0:05');
    expect(formatRest(const Duration(seconds: 90)), '1:30');
  });

  test('formatRest redondea hacia arriba: recién empezado enseña el tiempo entero', () {
    expect(formatRest(const Duration(milliseconds: 89990)), '1:30');
    expect(formatRest(const Duration(milliseconds: 100)), '0:01');
    expect(formatRest(Duration.zero), '0:00');
  });

  test('por defecto son 3 minutos y está parado', () {
    expect(timer.selected, const Duration(minutes: 3));
    expect(timer.state, RestTimerState.idle);
    expect(timer.remaining, const Duration(minutes: 3));
  });

  test('al empezar cuenta hacia atrás', () {
    timer.start();
    expect(timer.state, RestTimerState.running);
    expect(timer.remaining, const Duration(minutes: 3));

    pass(1);
    expect(timer.remaining, const Duration(minutes: 2, seconds: 59));
  });

  test('si pasa mucho tiempo de golpe (móvil bloqueado) el tiempo que queda es el correcto', () {
    timer.start();

    pass(100);

    expect(timer.remaining, const Duration(seconds: 80));
  });

  test('al llegar a cero acaba, avisa una sola vez y queda listo para otra vez', () {
    timer.start();

    pass(179);
    expect(timer.state, RestTimerState.running);
    expect(finishedCount, 0);

    pass(1);
    expect(timer.state, RestTimerState.finished);
    expect(timer.remaining, Duration.zero);
    expect(finishedCount, 1);

    // Otro tick no vuelve a avisar
    pass(5);
    expect(finishedCount, 1);

    timer.start();
    expect(timer.state, RestTimerState.running);
    expect(timer.remaining, const Duration(minutes: 3));
  });

  test('pausa y seguir conservan lo que quedaba', () {
    timer.start();
    pass(30);

    timer.pause();
    expect(timer.state, RestTimerState.paused);

    // Mientras está en pausa el tiempo no baja
    pass(60);
    expect(timer.remaining, const Duration(seconds: 150));

    timer.resume();
    pass(10);
    expect(timer.remaining, const Duration(seconds: 140));
  });

  test('reiniciar vuelve a empezar con el tiempo elegido y cancelar lo cierra', () {
    timer.start();
    pass(100);

    timer.reset();
    expect(timer.state, RestTimerState.running);
    expect(timer.remaining, const Duration(minutes: 3));

    timer.cancel();
    expect(timer.state, RestTimerState.idle);
    expect(timer.remaining, const Duration(minutes: 3));
    expect(finishedCount, 0);
  });

  test('está activado por defecto', () async {
    await timer.load();
    expect(timer.autoStart, isTrue);
  });

  test('cada ejercicio puede tener su descanso, que se guarda; los demás siguen con el general', () async {
    await timer.select(const Duration(seconds: 90));
    await timer.adjustFor('sentadilla', RestTimer.step);

    expect(timer.timeFor('sentadilla'), const Duration(seconds: 105));
    expect(timer.timeFor('press'), const Duration(seconds: 90));

    final reopened = RestTimer(now: () => clock, onFinished: () {}, onStarted: () async => true);
    await reopened.load();
    expect(reopened.timeFor('sentadilla'), const Duration(seconds: 105));
    reopened.dispose();
  });

  test('el descanso de un ejercicio no baja de 15 segundos', () async {
    await timer.select(const Duration(seconds: 30));
    await timer.adjustFor('sentadilla', -const Duration(seconds: 90));

    expect(timer.timeFor('sentadilla'), const Duration(seconds: 15));
  });

  test('el descanso en marcha se alarga y se acorta', () {
    timer.start(const Duration(seconds: 60));

    timer.adjust(RestTimer.step);
    expect(timer.remaining, const Duration(seconds: 75));

    timer.adjust(-RestTimer.step);
    expect(timer.remaining, const Duration(seconds: 60));

    timer.pause();
    timer.adjust(RestTimer.step);
    expect(timer.remaining, const Duration(seconds: 75));
  });

  test('si el aviso no se puede programar, el temporizador lo marca y el descanso sigue', () async {
    final t = RestTimer(now: () => clock, onFinished: () {}, onStarted: () async => false);
    addTearDown(t.dispose);

    t.start();
    // Se deja resolver la comprobación de disponibilidad
    await Future<void>.delayed(Duration.zero);

    expect(t.alertUnavailable, isTrue);
    expect(t.state, RestTimerState.running);

    // El descanso sigue su curso
    clock = clock.add(const Duration(seconds: 30));
    t.tick();
    expect(t.remaining, const Duration(minutes: 2, seconds: 30));

    // Al empezar un descanso nuevo se reinicia, y vuelve a marcarlo si el aviso sigue sin poder sonar
    t.start(const Duration(seconds: 10));
    await Future<void>.delayed(Duration.zero);
    expect(t.alertUnavailable, isTrue);

    // Al cancelar se reinicia
    t.cancel();
    expect(t.alertUnavailable, isFalse);

    // Y al terminar el descanso también
    t.start(const Duration(seconds: 5));
    await Future<void>.delayed(Duration.zero);
    expect(t.alertUnavailable, isTrue);
    clock = clock.add(const Duration(seconds: 5));
    t.tick();
    expect(t.state, RestTimerState.finished);
    expect(t.alertUnavailable, isFalse);
  });

  test('si el aviso se puede programar, el temporizador no lo marca', () async {
    final t = RestTimer(now: () => clock, onFinished: () {}, onStarted: () async => true);
    addTearDown(t.dispose);

    t.start();
    await Future<void>.delayed(Duration.zero);

    expect(t.alertUnavailable, isFalse);
    expect(t.state, RestTimerState.running);
  });

  test('si al acortarlo no queda nada, termina y avisa', () {
    timer.start(const Duration(seconds: 10));

    timer.adjust(-RestTimer.step);

    expect(timer.state, RestTimerState.finished);
    expect(finishedCount, 1);
  });

  test('desactivarlo para el descanso en marcha sin avisar', () async {
    timer.start();

    await timer.setAutoStart(false);
    pass(200);

    expect(timer.state, RestTimerState.idle);
    expect(finishedCount, 0);
  });

  test('el tiempo elegido se guarda y se recupera, y también el arrancar solo', () async {
    await timer.select(const Duration(minutes: 1, seconds: 30));
    await timer.setAutoStart(true);

    // Un temporizador nuevo, como en otro entrenamiento, lee lo guardado
    final reopened = RestTimer(now: () => clock, onFinished: () {}, onStarted: () async => true);
    await reopened.load();

    expect(reopened.selected, const Duration(seconds: 90));
    expect(reopened.autoStart, isTrue);
    reopened.dispose();
  });

  test('no deja elegir 0 ni más de 60 minutos; cambiar el general no toca el descanso en marcha', () async {
    await timer.select(Duration.zero);
    await timer.select(const Duration(minutes: 61));
    expect(timer.selected, const Duration(minutes: 3));

    timer.start();
    await timer.select(const Duration(minutes: 1));
    expect(timer.selected, const Duration(minutes: 1));
    expect(timer.remaining, const Duration(minutes: 3));
  });

  // Los ajustes de arriba y la cuenta atrás de abajo, juntos como en el entrenamiento
  Widget both() => MaterialApp(home: Scaffold(body: Column(children: [RestTimerSettings(timer: timer), RestTimerPanel(timer: timer)])));

  testWidgets('se elige 1:30 y se empieza', (tester) async {
    await tester.pumpWidget(both());

    await tester.tap(find.text('1:30'));
    await tester.pump();
    await tester.tap(find.text('Empezar'));
    await tester.pump();

    expect(find.text('Descansando'), findsOneWidget);
    expect(timer.remaining, const Duration(seconds: 90));
    expect(find.text('Pausa'), findsOneWidget);

    await tester.tap(find.text('+15 s'));
    await tester.pump();
    expect(find.text('1:45'), findsOneWidget);
    // Corta la cuenta atrás para que no quede un reloj sin cerrar al acabar el test
    timer.cancel();
  });

  testWidgets('en el panel se ve el aviso al acabar el descanso', (tester) async {
    await tester.pumpWidget(both());

    timer.start();
    pass(180);
    await tester.pump();

    expect(find.text('¡Descanso terminado!'), findsOneWidget);
    expect(find.text('Otra vez 3:00'), findsOneWidget);
    expect(finishedCount, 1);
  });

  testWidgets('se puede escribir un tiempo propio', (tester) async {
    await tester.pumpWidget(both());

    await tester.tap(find.text('Otro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Minutos'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Segundos'), '15');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(timer.selected, const Duration(minutes: 2, seconds: 15));
    expect(find.text('2:15'), findsOneWidget);
  });

  testWidgets('un tiempo propio de 0 no se acepta', (tester) async {
    await tester.pumpWidget(both());

    await tester.tap(find.text('Otro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(find.text('Escribe un tiempo entre 0:01 y 60:00'), findsOneWidget);
    expect(timer.selected, const Duration(minutes: 3));
  });

  group('dentro del entrenamiento', trainingScreenTests);
}

// El temporizador dentro del entrenamiento: arranca solo al apuntar una serie si Marta lo ha activado
void trainingScreenTests() {
  Workout workout() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
      );

  Future<void> open(WidgetTester tester) async {
    // Pantalla alta, para que quepan los ajustes, el ejercicio y la cuenta atrás
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addSet(WidgetTester tester) async {
    await tickSet(tester, weight: '60');
  }

  // Cierra el descanso para que no quede el reloj en marcha al acabar el test
  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  }

  testWidgets('arriba salen los ajustes, activado y con 3:00, y todavía no hay cuenta atrás', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester);

    expect(find.text('Temporizador de descanso'), findsOneWidget);
    expect(find.text('Descanso: 3:00'), findsOneWidget);
    expect(find.text('Descansando'), findsNothing);
  });

  testWidgets('al apuntar una serie empieza el descanso con el tiempo elegido', (tester) async {
    SharedPreferences.setMockInitialValues({'rest_seconds': 90});
    await open(tester);

    await addSet(tester);

    expect(find.text('Descansando'), findsOneWidget);
    expect(find.text('Descanso: 1:30'), findsOneWidget);
    expect(find.text('-15 s'), findsOneWidget);
    await close(tester);
  });

  testWidgets('el descanso subido junto a las series es el que se usa', (tester) async {
    SharedPreferences.setMockInitialValues({'rest_seconds': 90});
    await open(tester);

    await tester.tap(find.text('Descanso: 1:30'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Más descanso'));
    await tester.pump();
    await tester.tap(find.text('Hecho').last);
    await tester.pumpAndSettle();
    expect(find.text('Descanso: 1:45'), findsOneWidget);

    await addSet(tester);

    expect(find.text('1:45'), findsOneWidget);
    await close(tester);
  });

  testWidgets('apagado arriba, apuntar una serie no empieza nada y no sale el descanso del ejercicio', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await addSet(tester);

    expect(find.text('Descansando'), findsNothing);
    expect(find.textContaining('Descanso:'), findsNothing);
  });
}
