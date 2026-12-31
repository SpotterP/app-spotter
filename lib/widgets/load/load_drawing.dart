import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';

// Alto y ancho de cada disco visto de lado, en la barra del dibujo pequeño
final _plateHeights = {25.0: 52.0, 20.0: 52.0, 15.0: 45.0, 10.0: 37.0, 5.0: 29.0, 2.5: 22.0, 1.25: 18.0};
final _plateWidths = {25.0: 15.0, 20.0: 13.0, 15.0: 12.0, 10.0: 11.0, 5.0: 9.0, 2.5: 7.0, 1.25: 6.0};

// El dibujo pequeño de lo que hay que preparar, en un solo color: la barra con sus discos,
// las mancuernas, la pila de placas, la polea o la persona con su lastre
class LoadDrawing extends StatelessWidget {
  const LoadDrawing({super.key, required this.equipment, required this.weight, required this.plates, required this.color});

  final Equipment equipment;
  final double weight;
  // Los discos de cada lado, para la barra y la máquina de discos
  final List<double> plates;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final width = switch (equipment) {
      Equipment.barbell || Equipment.plateMachine => 112.0,
      Equipment.dumbbell => 96.0,
      Equipment.stack => 58.0,
      Equipment.cable => 98.0,
      Equipment.bodyweight => 74.0,
    };
    // En pantallas estrechas se encoge para dejar sitio a la frase
    final scale = MediaQuery.sizeOf(context).width < 360 ? 0.75 : 1.0;

    return ExcludeSemantics(
      child: SizedBox(
        width: width * scale,
        height: 59 * scale,
        child: FittedBox(
          child: CustomPaint(size: Size(width, 59), painter: _LoadPainter(equipment, weight, plates, color)),
        ),
      ),
    );
  }
}

class _LoadPainter extends CustomPainter {
  const _LoadPainter(this.equipment, this.weight, this.plates, this.color);

  final Equipment equipment;
  final double weight;
  final List<double> plates;
  final Color color;

  Paint _fill([double opacity = 1]) => Paint()..color = color.withValues(alpha: color.a * opacity);

  Paint _stroke(double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round;

  void _box(Canvas canvas, double x, double y, double width, double height, double radius, [double opacity = 1]) {
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), Radius.circular(radius)), _fill(opacity));
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (equipment) {
      case Equipment.barbell || Equipment.plateMachine:
        _barbell(canvas);
      case Equipment.dumbbell:
        _dumbbell(canvas, 0, 1);
        _dumbbell(canvas, 31, 30);
      case Equipment.stack:
        _stack(canvas);
      case Equipment.cable:
        _stack(canvas);
        _pulley(canvas);
      case Equipment.bodyweight:
        _body(canvas);
    }
  }

  void _barbell(Canvas canvas) {
    _box(canvas, 0, 26, 112, 7, 3, 0.35);
    _box(canvas, 16, 19, 6, 21, 2);
    var x = 24.0;
    for (final plate in plates.take(6)) {
      final height = _plateHeights[plate] ?? 18;
      final width = _plateWidths[plate] ?? 6;
      _box(canvas, x, 29.5 - height / 2, width, height, 3.5);
      x += width + 2;
    }
  }

  void _dumbbell(Canvas canvas, double x, double y) {
    canvas.save();
    canvas.translate(x, y);
    _box(canvas, 17, 10, 30, 8, 2, 0.4);
    final ends = Path()
      ..addPolygon(const [Offset(0, 9), Offset(3, 4), Offset(11, 4), Offset(11, 24), Offset(3, 24), Offset(0, 19)], true)
      ..addRect(const Rect.fromLTWH(13, 2, 7, 24))
      ..addPolygon(const [Offset(64, 9), Offset(61, 4), Offset(53, 4), Offset(53, 24), Offset(61, 24), Offset(64, 19)], true)
      ..addRect(const Rect.fromLTWH(44, 2, 7, 24));
    canvas.drawPath(ends, _fill());
    canvas.restore();
  }

  // Siete placas; las que se levantan van rellenas y la última lleva el pasador
  void _stack(Canvas canvas) {
    final used = math.min(7, math.max(1, (weight / 10).round()));
    for (var i = 0; i < 7; i++) {
      _box(canvas, 2, 8 + i * 7.2, 38, 5.7, 1.7, i < used ? 1 : 0.28);
    }
    _box(canvas, 37, 9 + (used - 1) * 7.2, 13, 3.7, 1.8);
    canvas.drawCircle(Offset(52, 10.8 + (used - 1) * 7.2), 3.8, _fill());
    canvas.drawRect(const Rect.fromLTWH(19.5, 0, 3, 9), _fill());
  }

  void _pulley(Canvas canvas) {
    canvas.drawLine(const Offset(21, 1.5), const Offset(74, 1.5), _stroke(3));
    canvas.drawCircle(const Offset(76, 10), 7, _stroke(4));
    canvas.drawLine(const Offset(83, 11), const Offset(83, 30), _stroke(2.6));
    canvas.drawPath(Path()..addPolygon(const [Offset(83, 30), Offset(73, 47), Offset(93, 47)], true), _stroke(4));
  }

  void _body(Canvas canvas) {
    canvas.drawCircle(const Offset(24, 12), 9, _fill());
    canvas.drawPath(
      Path()
        ..moveTo(4, 55)
        ..cubicTo(5, 35, 12, 26, 24, 26)
        ..cubicTo(36, 26, 43, 35, 44, 55)
        ..close(),
      _fill(),
    );
    if (weight <= 0) return;
    canvas.drawLine(const Offset(44, 44), const Offset(56, 44), _stroke(3));
    canvas.drawCircle(const Offset(62, 45), 8.25, _stroke(9.5));
  }

  @override
  bool shouldRepaint(_LoadPainter old) =>
      old.equipment != equipment || old.weight != weight || old.color != color || platesLabel(old.plates) != platesLabel(plates);
}
