import 'dart:math' as math;

import 'package:flutter/material.dart';

// La mancuerna vista de frente: barra, agarre moleteado, dos topes y un disco por ejercicio a cada lado.
// Los discos son de acero (tres tonos de arriba abajo y un filo de luz), igual en los cuatro temas

const darkSteel = [Color(0xFF4B505A), Color(0xFF121419), Color(0xFF2B2E36)];
const lightSteel = [Color(0xFFFFFFFF), Color(0xFF8E96A2), Color(0xFF5C636E)];

class DumbbellShape {
  // Centro de la barra y media empuñadura
  final Offset center;
  final double grip;
  // Alto del disco mayor, sitio para discos a cada lado, ancho ideal de disco y grosor de la barra
  final double plateHeight;
  final double room;
  final double plateWidth;
  final double thickness;

  const DumbbellShape({required this.center, required this.grip, required this.plateHeight, required this.room, required this.plateWidth, required this.thickness});
}

void _piece(Canvas canvas, Rect rect, double radius, List<Color> colors) {
  final paint = Paint();
  if (colors.length == 1) {
    paint.color = colors.first;
  } else {
    paint.shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(rect);
  }
  canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(math.min(radius, rect.shortestSide / 2))), paint);
}

// heights: el alto de cada disco de 0 a 1, del más pesado al más ligero. progress(i): 0 aún fuera, 1 puesto
void paintDumbbell(
  Canvas canvas,
  DumbbellShape s, {
  required List<double> heights,
  required List<Color> plate,
  required List<Color> bar,
  required List<Color> handle,
  required Color knurl,
  required Color shine,
  double Function(int)? progress,
}) {
  final n = heights.length;
  // Con muchos ejercicios los discos adelgazan para caber
  final step = n == 0 ? 0.0 : math.min(s.plateWidth + 3, s.room / n);
  final width = step - math.min(3, step * .3);
  final length = n == 0 ? 16.0 : n * step + 6;
  final g = s.thickness;
  final c = s.center;

  _piece(canvas, Rect.fromLTWH(c.dx - s.grip - 6 - length, c.dy - g * .42, 2 * (s.grip + 6 + length), g * .84), 4, bar);
  final grip = Rect.fromLTWH(c.dx - s.grip, c.dy - g / 2, s.grip * 2, g);
  _piece(canvas, grip, 4, handle);

  // El moleteado: dos tandas de rayas cruzadas
  canvas.save();
  final knurled = Rect.fromLTWH(grip.left + 4, grip.top, grip.width - 8, g);
  canvas.clipRRect(RRect.fromRectAndRadius(knurled, Radius.circular(g / 3)));
  final line = Paint()
    ..color = knurl
    ..strokeWidth = .8;
  for (var x = knurled.left - g; x < knurled.right + g; x += 3.6) {
    canvas.drawLine(Offset(x, knurled.top), Offset(x + g, knurled.bottom), line);
    canvas.drawLine(Offset(x + g, knurled.top), Offset(x, knurled.bottom), line);
  }
  canvas.restore();

  for (final side in const [-1.0, 1.0]) {
    _piece(canvas, Rect.fromLTWH(c.dx + side * (s.grip + 2) - 3.5, c.dy - g * 1.5, 7, g * 3), 3, plate);
  }

  for (var i = 0; i < n; i++) {
    final q = progress?.call(i) ?? 1;
    if (q <= 0) continue;
    final h = s.plateHeight * heights[i];
    final distance = s.grip + 9 + i * step + width / 2 + (1 - q) * 210;
    for (final side in const [-1.0, 1.0]) {
      final x = c.dx + side * distance - width / 2;
      _piece(canvas, Rect.fromLTWH(x, c.dy - h / 2, width, h), width * .32, plate);
      _piece(canvas, Rect.fromLTWH(x + width * .24, c.dy - h / 2 + 1.5, width * .52, 1.6), .8, [shine]);
    }
  }
}

// La mancuerna quieta y ya cargada, para el detalle de un entreno: de acero claro en oscuro y oscuro en claro
class LoadedDumbbell extends StatelessWidget {
  final List<double> heights;
  final double height;

  const LoadedDumbbell({super.key, required this.heights, this.height = 108});

  @override
  Widget build(BuildContext context) {
    final count = heights.length;

    return Semantics(
      container: true,
      image: true,
      label: 'La mancuerna de ese día, con ${count == 1 ? '1 disco' : '$count discos'} por lado',
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _LoadedPainter(heights, dark: Theme.of(context).brightness == Brightness.dark),
      ),
    );
  }
}

class _LoadedPainter extends CustomPainter {
  final List<double> heights;
  final bool dark;

  _LoadedPainter(this.heights, {required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.height / 92;
    // En pantallas estrechas la empuñadura se acorta para dejar sitio a los discos
    final grip = math.min(40 * k, size.width * .13);

    paintDumbbell(
      canvas,
      DumbbellShape(
        center: size.center(Offset.zero),
        grip: grip,
        plateHeight: size.height - 4,
        room: size.width / 2 - grip - 16 * k,
        plateWidth: 17 * k,
        thickness: 9 * k,
      ),
      heights: heights,
      plate: dark ? lightSteel : darkSteel,
      bar: [dark ? const Color(0xFF6E7480) : const Color(0xFF9AA2AE)],
      handle: [dark ? const Color(0xFF6E7480) : const Color(0xFF9AA2AE)],
      knurl: dark ? const Color(0x8C0A0A0C) : const Color(0x99FFFFFF),
      shine: dark ? Colors.white : const Color(0x80FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_LoadedPainter old) => old.dark != dark || old.heights.join() != heights.join();
}
