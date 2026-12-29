import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../utils/heart_rate_math.dart';

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

// La persona ha dicho que no a la cámara
class CameraDeniedException implements Exception {}

// La cámara con la que se miden las pulsaciones. Los tests ponen una falsa
abstract class PulseCamera {
  // Abre la cámara de atrás con el flash encendido y avisa con el color de cada fotograma
  Future<void> start(void Function(PulseFrame frame) onFrame);

  // Apaga el flash y suelta la cámara
  Future<void> stop();
}

// La cámara de verdad. El vídeo no se guarda ni se envía: de cada fotograma solo queda su color medio
class PhonePulseCamera implements PulseCamera {
  CameraController? _controller;

  @override
  Future<void> start(void Function(PulseFrame frame) onFrame) async {
    final cameras = await availableCameras();
    final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => throw CameraException('NoCamera', 'El móvil no tiene cámara de atrás'));
    final controller = CameraController(back, ResolutionPreset.low,
        enableAudio: false, imageFormatGroup: _ios ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420);
    _controller = controller;

    try {
      // La primera vez abre el diálogo de permiso
      await controller.initialize();
    } on CameraException catch (e) {
      if (e.code.startsWith('CameraAccess')) throw CameraDeniedException();
      rethrow;
    }

    final clock = Stopwatch()..start();
    await controller.startImageStream((image) => onFrame(averageColor(image, clock.elapsedMicroseconds / 1000000)));
    try {
      await controller.setFlashMode(FlashMode.torch);
    } on CameraException {
      // Un móvil sin flash: con mucha luz puede salir igual, y si no, la señal no será fiable
    }
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    // Al soltar la cámara también se apaga el flash
    await controller?.dispose();
  }
}

// El color medio de un fotograma, en el momento time (en segundos)
PulseFrame averageColor(CameraImage image, double time) {
  final width = image.width, height = image.height;

  // iPhone: los tres colores vienen juntos, en el orden azul, verde y rojo
  if (image.format.group == ImageFormatGroup.bgra8888) {
    final plane = image.planes.first;
    return (
      time: time,
      red: _average(plane, width, height, 4, 2),
      green: _average(plane, width, height, 4, 1),
      blue: _average(plane, width, height, 4, 0),
    );
  }

  // Android (YUV): la luz por un lado y el color por otro, a la mitad de tamaño. Se pasa a rojo, verde y azul
  final [yPlane, uPlane, vPlane] = image.planes;
  final y = _average(yPlane, width, height, yPlane.bytesPerPixel ?? 1);
  final u = _average(uPlane, width ~/ 2, height ~/ 2, uPlane.bytesPerPixel ?? 1) - 128;
  final v = _average(vPlane, width ~/ 2, height ~/ 2, vPlane.bytesPerPixel ?? 1) - 128;
  return (time: time, red: y + 1.402 * v, green: y - 0.344 * u - 0.714 * v, blue: y + 1.772 * u);
}

// La media de uno de cada 4 píxeles, que es suficiente. step son los bytes que ocupa cada píxel
double _average(Plane plane, int width, int height, int step, [int offset = 0]) {
  var sum = 0, count = 0;
  for (var y = 0; y < height; y += 4) {
    for (var x = 0; x < width; x += 4) {
      sum += plane.bytes[y * plane.bytesPerRow + x * step + offset];
      count++;
    }
  }
  return sum / count;
}
