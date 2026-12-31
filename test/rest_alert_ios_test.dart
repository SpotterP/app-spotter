// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:app_spotter/services/rest_alert.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tests de la tarjeta #275: aviso sonoro al acabar el descanso en iPhone
// (primer plano, segundo plano y parada del temporizador al avisar).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('la notificación de iOS pide sonido, banner, lista e interrupción sensible al tiempo', () {
    expect(RestAlert.iosDetails.presentAlert, isTrue);
    expect(RestAlert.iosDetails.presentBanner, isTrue);
    expect(RestAlert.iosDetails.presentList, isTrue);
    expect(RestAlert.iosDetails.presentSound, isTrue);
    expect(RestAlert.iosDetails.interruptionLevel, InterruptionLevel.timeSensitive);
  });

  test('AppDelegate de iOS asigna el delegate de UNUserNotificationCenter para sonar en primer plano', () {
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(appDelegate, contains('UNUserNotificationCenter.current().delegate'));
  });

  test('programa el aviso al iniciar/reanudar/ajustar y lo cancela al pausar o cancelar', () async {
    var clock = DateTime(2026, 1, 1, 10, 0, 0);
    final scheduled = <Duration>[];
    var cancelCount = 0;
    var finishedCount = 0;

    final timer = RestTimer(
      now: () => clock,
      onFinished: () => finishedCount++,
      onScheduled: (delay) async {
        scheduled.add(delay);
        return true;
      },
      onCancelled: () async => cancelCount++,
    );
    addTearDown(timer.dispose);

    // Al empezar, programa el aviso para segundo plano por la duración del descanso
    timer.start(const Duration(seconds: 90));
    await Future<void>.delayed(Duration.zero);
    expect(scheduled, [const Duration(seconds: 90)]);
    expect(cancelCount, 0);

    // Al alargar +15 s, reprograma el aviso con el nuevo tiempo restante
    clock = clock.add(const Duration(seconds: 30));
    timer.adjust(const Duration(seconds: 15));
    await Future<void>.delayed(Duration.zero);
    expect(scheduled.last, const Duration(seconds: 75));

    // Al pausar, cancela el aviso pendiente para que no suene mientras está en pausa
    timer.pause();
    expect(cancelCount, 1);

    // Al reanudar, vuelve a programar el aviso por lo que faltaba
    timer.resume();
    await Future<void>.delayed(Duration.zero);
    expect(scheduled.last, const Duration(seconds: 75));

    // Al llegar a cero, suena una sola vez y el temporizador se detiene
    clock = clock.add(const Duration(seconds: 75));
    timer.tick();
    expect(timer.state, RestTimerState.finished);
    expect(timer.remaining, Duration.zero);
    expect(finishedCount, 1);

    // Ticks posteriores no vuelven a sonar ni reactivan el reloj
    clock = clock.add(const Duration(seconds: 10));
    timer.tick();
    expect(timer.state, RestTimerState.finished);
    expect(finishedCount, 1);

    // Al cancelar un descanso en marcha, cancela el aviso programado sin avisar
    timer.start(const Duration(seconds: 60));
    timer.cancel();
    expect(cancelCount, 2);
    expect(finishedCount, 1);
  });
}
