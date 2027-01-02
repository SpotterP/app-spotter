import 'dart:math';
import 'dart:typed_data';

import 'package:app_spotter/services/pulse_camera.dart';
import 'package:app_spotter/utils/heart_rate_math.dart';
import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

// Los 15 segundos de fotogramas que vería la cámara con el dedo puesto, con ruido.
// Cada latido es una subida grande y otra más pequeña detrás, como en un pulso de verdad
List<PulseFrame> pulse(double bpm, {double strength = 3, double fps = 30}) {
  final random = Random(1);
  return [
    for (var i = 0; i < fps * 15; i++)
      () {
        final time = i / fps;
        final beat = (time * bpm / 60) % 1;
        final blood = exp(-pow((beat - 0.25) / 0.1, 2)) + 0.35 * exp(-pow((beat - 0.6) / 0.1, 2));
        return (time: time, red: 180 - strength * blood + random.nextDouble() * 0.4, green: 30.0, blue: 20.0);
      }()
  ];
}

void main() {
  test('saca las pulsaciones de una señal buena', () {
    for (final bpm in [45, 62, 80, 120, 180]) {
      expect(heartRateFrom(pulse(bpm.toDouble())), closeTo(bpm, 2));
    }
  });

  test('da igual a cuántos fotogramas por segundo vaya la cámara', () {
    for (final fps in [15.0, 24.0, 28.2, 60.0]) {
      expect(heartRateFrom(pulse(62, fps: fps)), closeTo(62, 1));
    }
  });

  test('sin un latido claro no da ningún resultado', () {
    final random = Random(2);
    // Sin latido (solo ruido), con la imagen fija, y con muy pocos fotogramas
    expect(heartRateFrom(pulse(62, strength: 0)), isNull);
    expect(heartRateFrom([for (var i = 0; i < 450; i++) (time: i / 30, red: 180, green: 30, blue: 20)]), isNull);
    expect(heartRateFrom(pulse(62).take(60).toList()), isNull);
    expect(heartRateFrom([]), isNull);

    // La luz cambia sin ritmo, como al mover la mano
    var red = 150.0;
    expect(
        heartRateFrom([
          for (var i = 0; i < 450; i++) (time: i / 30, red: red += random.nextDouble() * 4 - 2, green: 30, blue: 20)
        ]),
        isNull);
  });

  test('si el ritmo cambia a mitad de la medición, no es fiable', () {
    final slow = pulse(60).take(225);
    final fast = pulse(120).skip(225);
    expect(heartRateFrom([...slow, ...fast]), isNull);
  });

  test('reconoce el dedo por el color', () {
    expect(isFingerOn((time: 0, red: 180, green: 30, blue: 20)), isTrue);
    // Una pared con luz cálida, y la cámara tapada sin flash
    expect(isFingerOn((time: 0, red: 200, green: 160, blue: 120)), isFalse);
    expect(isFingerOn((time: 0, red: 8, green: 2, blue: 2)), isFalse);
  });

  group('el color medio de un fotograma', () {
    CameraImage image(ImageFormatGroup group, List<CameraImagePlane> planes) => CameraImage.fromPlatformInterface(
        CameraImageData(format: CameraImageFormat(group, raw: 0), width: 16, height: 16, planes: planes));

    test('en iPhone (BGRA), sin contar el relleno del final de cada fila', () {
      final bytes = Uint8List(80 * 16)..fillRange(0, 80 * 16, 255);
      for (var y = 0; y < 16; y++) {
        for (var x = 0; x < 16; x++) {
          bytes.setAll(y * 80 + x * 4, [20, 30, 180, 255]);
        }
      }

      final color = averageColor(image(ImageFormatGroup.bgra8888, [CameraImagePlane(bytes: bytes, bytesPerRow: 80)]), 1.5);
      expect(color, (time: 1.5, red: 180.0, green: 30.0, blue: 20.0));
    });

    test('en Android (YUV), con los bytes de U y V intercalados', () {
      // El rojo (180, 30, 20) en YUV
      final light = Uint8List(16 * 16)..fillRange(0, 256, 74);
      final u = Uint8List.fromList([for (var i = 0; i < 127; i++) i.isEven ? 98 : 204]);
      final v = Uint8List.fromList([for (var i = 0; i < 127; i++) i.isEven ? 204 : 98]);

      final color = averageColor(
          image(ImageFormatGroup.yuv420, [
            CameraImagePlane(bytes: light, bytesPerRow: 16, bytesPerPixel: 1),
            CameraImagePlane(bytes: u, bytesPerRow: 16, bytesPerPixel: 2),
            CameraImagePlane(bytes: v, bytesPerRow: 16, bytesPerPixel: 2),
          ]),
          0);
      expect(color.red, closeTo(180, 2));
      expect(color.green, closeTo(30, 2));
      expect(color.blue, closeTo(20, 2));
    });
  });
}
