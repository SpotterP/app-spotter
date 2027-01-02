import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rest_alert.dart';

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
// El tiempo general, el de cada ejercicio y si está activado se guardan en el móvil.
class RestTimer extends ChangeNotifier {
  // Tiempos rápidos que enseña la pantalla
  static const quickTimes = [Duration(seconds: 60), Duration(seconds: 90), Duration(seconds: 120), Duration(seconds: 180)];
  static const maxTime = Duration(minutes: 60);
  // Lo que suben y bajan los botones, y lo mínimo que puede durar el descanso de un ejercicio
  static const step = Duration(seconds: 15);

  static const _secondsKey = 'rest_seconds';
  static const _autoStartKey = 'rest_auto_start';
  static const _byExerciseKey = 'rest_by_exercise';

  // La hora y los avisos se pueden cambiar para probarlo sin esperar de verdad
  final DateTime Function() _now;
  final VoidCallback _onFinished;
  final Future<bool> Function() _onStarted;
  final Future<bool> Function(Duration delay) _onScheduled;
  final Future<void> Function() _onCancelled;

  static Future<void> _noopCancel() async {}

  RestTimer({
    DateTime Function()? now,
    VoidCallback? onFinished,
    Future<bool> Function()? onStarted,
    Future<bool> Function(Duration delay)? onScheduled,
    Future<void> Function()? onCancelled,
  })  : _now = now ?? DateTime.now,
        _onFinished = onFinished ?? RestAlert.ring,
        _onStarted = onStarted ?? RestAlert.prepare,
        _onScheduled = onScheduled ?? (onStarted != null ? (_) => onStarted() : RestAlert.schedule),
        _onCancelled = onCancelled ?? (onStarted != null ? _noopCancel : RestAlert.cancel);

  // Tiempo elegido (por defecto 3 minutos)
  Duration selected = const Duration(minutes: 3);

  // Si el temporizador está activado: arranca solo al apuntar una serie
  bool autoStart = true;

  // Los ejercicios que tienen un descanso distinto del general (id del ejercicio -> segundos)
  final Map<String, int> _byExercise = {};

  // Cuánto dura el descanso que se está haciendo (o el último que se hizo)
  Duration? _duration;

  Duration get duration => _duration ?? selected;

  // El descanso de un ejercicio: el suyo, o el general si no se ha cambiado
  Duration timeFor(String exerciseId) {
    final seconds = _byExercise[exerciseId];
    return seconds == null ? selected : Duration(seconds: seconds);
  }

  RestTimerState state = RestTimerState.idle;

  // Si el aviso del descanso no se puede programar (por ejemplo, en la web o sin plugin),
  // se marca aquí y el panel del descanso lo enseña para que se pueda poner otra alarma
  bool _alertUnavailable = false;

  bool get alertUnavailable => _alertUnavailable;

  DateTime? _endsAt;
  Duration _pausedRemaining = Duration.zero;
  Timer? _ticker;

  // La hora en la que acaba el descanso en marcha (null si no está en marcha)
  DateTime? get endsAt => state == RestTimerState.running ? _endsAt : null;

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
    autoStart = prefs.getBool(_autoStartKey) ?? true;

    // Los descansos de cada ejercicio. Si lo guardado no se entiende, se ignora
    try {
      final saved = jsonDecode(prefs.getString(_byExerciseKey) ?? '{}') as Map<String, dynamic>;
      for (final entry in saved.entries) {
        final value = entry.value;
        if (value is int && value > 0 && value <= maxTime.inSeconds) _byExercise[entry.key] = value;
      }
    } catch (_) {}
    notifyListeners();
  }

  // Sube o baja el descanso de un ejercicio (nunca menos de 15 segundos ni más de 60 minutos) y lo guarda
  Future<void> adjustFor(String exerciseId, Duration delta) async {
    var time = timeFor(exerciseId) + delta;
    if (time < step) time = step;
    if (time > maxTime) time = maxTime;

    _byExercise[exerciseId] = time.inSeconds;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_byExerciseKey, jsonEncode(_byExercise));
  }

  // Elige el tiempo general y lo guarda. Si hay un descanso en marcha, no lo cambia: vale para el siguiente
  Future<void> select(Duration time) async {
    if (time <= Duration.zero || time > maxTime) return;

    selected = time;
    if (state == RestTimerState.finished) state = RestTimerState.idle;
    if (state == RestTimerState.idle) _duration = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_secondsKey, time.inSeconds);
  }

  // Activa o desactiva el temporizador. Al desactivarlo se para el descanso que hubiera
  Future<void> setAutoStart(bool value) async {
    autoStart = value;
    if (!value) {
      _ticker?.cancel();
      _onCancelled();
      state = RestTimerState.idle;
    } else {
      _onStarted();
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoStartKey, value);
  }

  void _scheduleAlert(Duration delay) {
    _onScheduled(delay).then((available) {
      if (!available && state == RestTimerState.running) {
        _alertUnavailable = true;
        notifyListeners();
      }
    });
  }

  // Empieza la cuenta atrás con el tiempo que se diga o, si no, con el general
  void start([Duration? time]) {
    _duration = time ?? selected;
    _endsAt = _now().add(_duration!);
    state = RestTimerState.running;
    // Descanso nuevo: se olvida si el aviso anterior no podía sonar
    _alertUnavailable = false;
    // Se programa el aviso para segundo plano y se comprueba si puede sonar; el descanso sigue igual
    _scheduleAlert(_duration!);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    notifyListeners();
  }

  void pause() {
    if (state != RestTimerState.running) return;

    _pausedRemaining = remaining;
    state = RestTimerState.paused;
    _ticker?.cancel();
    _onCancelled();
    notifyListeners();
  }

  void resume() {
    if (state != RestTimerState.paused) return;

    _endsAt = _now().add(_pausedRemaining);
    state = RestTimerState.running;
    _scheduleAlert(_pausedRemaining);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
    notifyListeners();
  }

  // Vuelve a empezar la cuenta atrás con el mismo tiempo
  void reset() => start(duration);

  // Alarga o acorta el descanso que está en marcha o en pausa
  void adjust(Duration delta) {
    if (state == RestTimerState.running) {
      _endsAt = _endsAt!.add(delta);
      // Si al acortarlo ya no queda nada, termina y avisa; si sigue, reprograma el aviso
      tick();
      if (state == RestTimerState.running) {
        _scheduleAlert(remaining);
      }
    } else if (state == RestTimerState.paused) {
      final left = _pausedRemaining + delta;
      if (left <= Duration.zero) return;
      _pausedRemaining = left > maxTime ? maxTime : left;
    }
    notifyListeners();
  }

  // Cierra el temporizador sin avisar
  void cancel() {
    _ticker?.cancel();
    _onCancelled();
    state = RestTimerState.idle;
    _alertUnavailable = false;
    notifyListeners();
  }

  // Mira si ya se ha acabado el tiempo. Lo llama el reloj interno cada poco, y se avisa una sola vez
  void tick() {
    if (state != RestTimerState.running) return;

    if (remaining == Duration.zero) {
      _ticker?.cancel();
      state = RestTimerState.finished;
      _alertUnavailable = false;
      _onFinished();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    if (state == RestTimerState.running) {
      _onCancelled();
    }
    super.dispose();
  }
}
