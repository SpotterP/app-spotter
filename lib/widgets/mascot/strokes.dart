import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

// Los trazos con los que se dibujan las mascotas, sobre una caja de 100 x 100 con los pies en (50, 93).
// Son el porte de `mascota.js` del prototipo: los puntos se escriben igual, como [x, y] o [x, y, 1] (esquina).

const tau = math.pi * 2;

typedef Points = List<List<num>>;

// Como en el prototipo, admite t fuera de 0..1: el campeón crece un poco más que el atleta
double lerp(num a, num b, num t) => a + (b - a) * t.toDouble();

// Mezcla de dos colores canal a canal
Color mix(Color a, Color b, double t) {
  final p = a.toARGB32(), q = b.toARGB32();
  int channel(int shift) => lerp((p >> shift) & 0xFF, (q >> shift) & 0xFF, t).round();
  return Color.fromARGB(255, channel(16), channel(8), channel(0));
}

// Elipse girada `angle` radianes
Path oval(num x, num y, num rx, [num? ry, num angle = 0]) {
  final h = (ry ?? rx).toDouble();
  final path = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: rx * 2.0, height: h * 2));
  final cos = math.cos(angle), sin = math.sin(angle);
  return path.transform(Float64List.fromList([cos, sin, 0, 0, -sin, cos, 0, 0, 0, 0, 1, 0, x.toDouble(), y.toDouble(), 0, 1]));
}

// Curva cerrada y suave que pasa por los puntos
Path curve(Points pts, [double tension = .36]) {
  final n = pts.length;
  List<num> at(int i) => pts[(i + n) % n];
  bool corner(List<num> p) => p.length > 2 && p[2] != 0;
  Offset direction(int i) {
    if (corner(at(i))) return Offset.zero;
    final a = at(i - 1), b = at(i + 1);
    final x = (b[0] - a[0]).toDouble(), y = (b[1] - a[1]).toDouble();
    var l = math.sqrt(x * x + y * y);
    if (l == 0) l = 1;
    return Offset(x / l, y / l);
  }

  final path = Path()..moveTo(pts[0][0].toDouble(), pts[0][1].toDouble());
  for (var i = 0; i < n; i++) {
    final a = at(i), b = at(i + 1);
    final dx = (b[0] - a[0]).toDouble(), dy = (b[1] - a[1]).toDouble();
    final length = math.sqrt(dx * dx + dy * dy) * tension;
    final u = direction(i), v = direction(i + 1);
    path.cubicTo(a[0] + u.dx * length, a[1] + u.dy * length, b[0] - v.dx * length, b[1] - v.dy * length, b[0].toDouble(), b[1].toDouble());
  }
  return path..close();
}

// La mitad derecha de una forma, de arriba abajo, y su reflejo
Path mirror(Points half, [num w = 1, num h = 1, num x = 0, num y = 0]) => curve([
      for (final p in half) [x + p[0] * w, y + p[1] * h, p.length > 2 ? p[2] : 0],
      for (final p in half.reversed)
        if (p[0] > 1e-6) [x - p[0] * w, y + p[1] * h, p.length > 2 ? p[2] : 0],
    ]);

// Los puntos de una línea suave que pasa por `pts`
List<Offset> spline(Points pts, [int steps = 9]) {
  final result = <Offset>[];
  final n = pts.length;
  for (var i = 0; i < n - 1; i++) {
    final a = pts[math.max(0, i - 1)], b = pts[i], d = pts[i + 1], e = pts[math.min(n - 1, i + 2)];
    for (var j = 0; j < steps; j++) {
      final t = j / steps, u = t * t, v = u * t;
      double axis(int z) => .5 * (2 * b[z] + (d[z] - a[z]) * t + (2 * a[z] - 5 * b[z] + 4 * d[z] - e[z]) * u + (3 * b[z] - a[z] - 3 * d[z] + e[z]) * v);
      result.add(Offset(axis(0), axis(1)));
    }
  }
  result.add(Offset(pts[n - 1][0].toDouble(), pts[n - 1][1].toDouble()));
  return result;
}

// Vector perpendicular a la línea en el punto i
Offset normalAt(List<Offset> line, int i) {
  final d = line[math.min(line.length - 1, i + 1)] - line[math.max(0, i - 1)];
  var l = d.distance;
  if (l == 0) l = 1;
  return Offset(-d.dy / l, d.dx / l);
}

// Medio grosor a la altura f (0 a 1) de un miembro
double thickness(List<num> widths, double f) {
  final z = f * (widths.length - 1);
  final a = z.floor();
  final t = z - a;
  return lerp(widths[a], widths[math.min(widths.length - 1, a + 1)], t * t * (3 - 2 * t)) / 2;
}

// Brazo, pierna, cola o tentáculo: una línea con el grosor que se le diga a lo largo
Path limb(Points pts, List<num> widths) {
  final line = spline(pts);
  final n = line.length;
  final path = Path();
  final back = <Offset>[];
  for (var i = 0; i < n; i++) {
    final side = normalAt(line, i) * thickness(widths, i / (n - 1));
    final p = line[i] + side;
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    back.add(line[i] - side);
  }
  final end = normalAt(line, n - 1);
  path.arcTo(Rect.fromCircle(center: line[n - 1], radius: thickness(widths, 1)), math.atan2(end.dy, end.dx), -math.pi, false);
  for (var i = n - 1; i >= 0; i--) {
    path.lineTo(back[i].dx, back[i].dy);
  }
  final start = normalAt(line, 0);
  path.arcTo(Rect.fromCircle(center: line[0], radius: thickness(widths, 0)), math.atan2(start.dy, start.dx) + math.pi, -math.pi, false);
  return path..close();
}

// Una pieza de `outlined`: camino, color, sombra y si va sin contorno
class Layer {
  Layer(this.path, this.color, [this.shade, this.bare = false]);

  final Path path;
  Color color;
  Color? shade;
  final bool bare;
}

// El lienzo con el vocabulario del prototipo. `alpha` vale para cada trazo suelto, como globalAlpha
class Pen {
  Pen(this.canvas);

  final Canvas canvas;
  double alpha = 1;

  Color _faded(Color color) => alpha == 1 ? color : color.withValues(alpha: color.a * alpha);

  void fill(Path path, Color color) => canvas.drawPath(path, Paint()..color = _faded(color));

  void shade(Path path, ui.Shader shader) => canvas.drawPath(path, Paint()..shader = shader);

  void stroke(Path path, Color color, num width, {StrokeCap cap = StrokeCap.round}) => canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _faded(color)
          ..strokeWidth = width.toDouble()
          ..strokeCap = cap
          ..strokeJoin = StrokeJoin.round,
      );

  // Línea recta con 4 números; con más, tramos curvos [control x, control y, x, y]
  void line(List<num> p, num width, Color color) {
    final path = Path()..moveTo(p[0].toDouble(), p[1].toDouble());
    if (p.length == 4) {
      path.lineTo(p[2].toDouble(), p[3].toDouble());
    } else {
      for (var i = 2; i < p.length; i += 4) {
        path.quadraticBezierTo(p[i].toDouble(), p[i + 1].toDouble(), p[i + 2].toDouble(), p[i + 3].toDouble());
      }
    }
    stroke(path, color, width);
  }

  // Varias piezas con un solo contorno por fuera; la sombra asoma por abajo a la derecha
  void outlined(Color border, List<Layer> layers, [double g = 2, double dx = -1.7, double dy = -1.8]) {
    for (final layer in layers) {
      if (!layer.bare) stroke(layer.path, border, g * 2);
    }
    for (final layer in layers) {
      fill(layer.path, layer.shade ?? layer.color);
      if (layer.shade != null) {
        clipped(layer.path, () {
          canvas.translate(dx, dy);
          fill(layer.path, layer.color);
        });
      }
    }
  }

  void saved(void Function() draw) {
    canvas.save();
    draw();
    canvas.restore();
  }

  void clipped(Path clip, void Function() draw) => saved(() {
        canvas.clipPath(clip);
        draw();
      });
}
