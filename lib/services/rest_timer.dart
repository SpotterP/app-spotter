import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// En qué punto está el temporizador de descanso
enum RestTimerState { idle, running, paused, finished }

// Pone un tiempo en minutos y segundos, por ejemplo 3:00 o 0:05.
// Los milisegundos se redondean hacia arriba: al empezar enseña 3:00 y no 2:59, y enseña 0:01 hasta el final
String formatRest(Duration time) {
  final seconds = (time.inMilliseconds / 1000).ceil();
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

// Temporizador de descanso entre series: se elige el tiempo y cuenta hacia atrás.
// El tiempo que queda se calcula con la hora en la que acaba, no restando un segundo cada vez:
// así sigue bien aunque el móvil se bloquee o la pantalla tarde en refrescarse.
// El último tiempo elegido y la opción de arrancar solo se guardan en el móvil.
class RestTimer extends ChangeNotifier {
  // Tiempos rápidos que enseña la pantalla
  static const quickTimes = [Duration(seconds: 60), Duration(seconds: 90), Duration(seconds: 120), Duration(seconds: 180)];
  static const maxTime = Duration(minutes: 60);

  static const _secondsKey = 'rest_seconds';
  static const _autoStartKey = 'rest_auto_start';

  // La hora y el aviso se pueden cambiar para probarlo sin esperar de verdad
  final DateTime Function() _now;
  final VoidCallback _onFinished;

  RestTimer({DateTime Function()? now, VoidCallback? onFinished})
      : _now = now ?? DateTime.now,
        _onFinished = onFinished ?? HapticFeedback.vibrate;

  // Tiempo elegido (por defecto 3 minutos)
  Duration selected = const Duration(minutes: 3);

  // Si es true, el temporizador arranca solo al apuntar una serie
  bool autoStart = false;

  RestTimerState state = RestTimerState.idle;

  DateTime? _endsAt;
  Duration _pausedRemaining = Duration.zero;
  Timer? _ticker;

  // Lo que queda: la cuenta atrás en marcha, lo que había al pausar, o el tiempo elegido
  Duration get remaining {
    switch (state) {
      case RestTimerState.running:
        final left = _endsAt!.difference(_now());
        return left.isNegative ? Duration.zero : left;
      case RestTimerState.paused:
        return _pausedRemaining;
      case RestTimerState.finished:
        return Duration.zero;
      case RestTimerState.idle:
        return selected;
    }
  }

  // Lee del móvil el último tiempo y la opción de arrancar solo
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final seconds = prefs.getInt(_secondsKey);

    if (seconds != null && seconds > 0 && seconds <= maxTime.inSeconds) {
      selected = Duration(seconds: seconds);
    }
    autoStart = prefs.getBool(_autoStartKey) ?? false;
    notifyListeners();
  }

  // Elige un tiempo y lo guarda. Solo se puede cambiar con el temporizador parado
  Future<void> select(Duration time) async {
    if (state == RestTimerState.running || state == RestTimerState.paused) return;
    if (time <= Duration.zero || time > maxTime) return;

    selected = time;
    state = RestTimerState.idle;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondsKey, time.inSeconds);
  }

  Future<void> setAutoStart(bool value) async {
    autoStart = value;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoStartKey, value);
  }

  // Empieza la cuenta atrás con el tiempo elegido (también vale para empezar otra vez)
  void start() {
    _endsAt = _now().add(selected);
    state = RestTimerState.running;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    notifyListeners();
  }

  void pause() {
    if (state != RestTimerState.running) return;

    _pausedRemaining = remaining;
    state = RestTimerState.paused;
    _ticker?.cancel();
    notifyListeners();
  }

  void resume() {
    if (state != RestTimerState.paused) return;

    _endsAt = _now().add(_pausedRemaining);
    state = RestTimerState.running;
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    notifyListeners();
  }

  // Vuelve a empezar la cuenta atrás con el tiempo elegido
  void reset() => start();

  // Cierra el temporizador sin avisar
  void cancel() {
    _ticker?.cancel();
    state = RestTimerState.idle;
    notifyListeners();
  }

  // Mira si ya se ha acabado el tiempo. Lo llama el reloj interno cada poco, y se avisa una sola vez
  void tick() {
    if (state != RestTimerState.running) return;

    if (remaining == Duration.zero) {
      _ticker?.cancel();
      state = RestTimerState.finished;
      _onFinished();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
