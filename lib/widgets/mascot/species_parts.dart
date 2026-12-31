import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'face.dart';
import 'model.dart';
import 'strokes.dart';

// Piezas que comparten varias especies: colas, morros, alas, antenas...

const white = Color(0xFFFFFFFF);
const dark = Color(0xFF14161B);

Path roundedBox(double x, double y, double w, double h, double radius) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)));

// Cola de pompón
Tail pompom([Color? color]) => (k, x, y, z) {
      final base = color ?? k.k.c;
      k.pen.outlined(k.k.o, [Layer(oval(x - 8.5 * z, y - 1, 6.6 * z), base, mix(base, k.k.o, .2))], 1.9);
    };

// Cola larga, con punta, anillos, aleta, flecha o borla. Las medidas van desde el arranque, hacia la izquierda
Tail tail(Points p, List<double> w, {Color? color, Color? tip, double r = 0, List<double>? rings, double ringWidth = 0, Color? ringColor, Color? arrow, double turn = 0, Color? tuft, bool fin = false}) => (k, x, y, z) {
      final c = k.pen, coat = k.k;
      final pts = [for (final [a, b] in p) <num>[x - a * z, y - b * z]];
      final widths = [for (final value in w) value * z];
      final path = limb(pts, widths);
      final base = color ?? coat.f;
      final end = Offset(pts.last[0].toDouble(), pts.last[1].toDouble());
      c.outlined(coat.o, [Layer(path, base, mix(base, coat.o, .26))], 1.9);
      if (tip != null) c.clipped(path, () => c.fill(oval(end.dx, end.dy, r * z), tip));
      if (fin) {
        c.outlined(
            coat.o,
            both((l) => [
                  Layer(
                      curve([
                        [end.dx - l * 1.5, end.dy + 4 * z, 1],
                        [end.dx + l * 7 * z, end.dy - 2 * z],
                        [end.dx + l * 13 * z, end.dy - 8 * z, 1],
                        [end.dx + l * 5 * z, end.dy - 9 * z],
                        [end.dx - l * 1.5, end.dy - 4 * z, 1],
                      ]),
                      coat.f,
                      coat.s),
                ]),
            1.9);
        c.fill(oval(end.dx, end.dy + 1, widths.last * .5, 4 * z), coat.f);
      }
      if (rings != null) {
        c.clipped(path, () {
          final line = spline(pts);
          for (final f in rings) {
            final i = (f * (line.length - 1)).round();
            final n = normalAt(line, i) * 14;
            c.line([line[i].dx + n.dx, line[i].dy + n.dy, line[i].dx - n.dx, line[i].dy - n.dy], ringWidth * z, ringColor!);
          }
        });
      }
      if (arrow != null) {
        c.saved(() {
          c.canvas.translate(end.dx, end.dy);
          c.canvas.rotate(turn);
          c.outlined(
              coat.o,
              [
                Layer(
                    curve([
                      [0, -11 * z, 1],
                      [7.5 * z, 2 * z, 1],
                      [0, -.6 * z],
                      [-7.5 * z, 2 * z, 1],
                    ]),
                    arrow,
                    mix(arrow, coat.o, .3)),
              ],
              1.9);
        });
      }
      if (tuft != null) {
        c.outlined(
            coat.o,
            [
              Layer(
                  curve([
                    [end.dx, end.dy + 5 * z],
                    [end.dx - 5 * z, end.dy - 1 * z],
                    [end.dx - 1.5 * z, end.dy - 9 * z, 1],
                    [end.dx + 4.4 * z, end.dy - 1 * z],
                  ]),
                  tuft,
                  mix(tuft, coat.o, .3)),
            ],
            1.8);
      }
    };

// El morro claro
void muzzle(Ctx k, [double v = .5, double a = .5, double b = .4, Color? color]) {
  final base = color ?? k.k.c;
  k.pen.fill(oval(0, k.v(v), k.u(a), k.v(b)), mix(base, k.k.o, .16));
  k.pen.fill(oval(-.5, k.v(v) - .9, k.u(a) - .5, k.v(b) - .7), base);
}

// Dos bultos de bigotes, para felinos
void whiskerPads(Ctx k, [double v = .46, double e = 1]) {
  for (final l in sides) {
    k.pen.fill(oval(l * k.u(.2 * e), k.v(v), k.u(.29 * e), k.v(.27 * e)), k.k.c);
  }
  k.pen.fill(oval(0, k.v(v + .24 * e), k.u(.24 * e), k.v(.2 * e)), k.k.c);
}

void jowls(Ctx k) => k.pen.fill(mirror(const [[0, .34], [.24, .2], [.5, -.02], [.8, -.04], [1.3, .26], [.9, .62], [.45, 1.1], [0, 1.2]], k.u(1), k.v(1)), k.k.c);

void armStripes(Ctx k, Points route, List<double> widths, int l) {
  final line = spline(route);
  k.pen.clipped(limb(route, widths), () {
    for (final f in const [.26, .42, .58]) {
      final i = (f * (line.length - 1)).round();
      final n = normalAt(line, i) * (thickness(widths, f) * -l);
      k.pen.line([line[i].dx + n.dx * 1.2, line[i].dy + n.dy * 1.2, line[i].dx + n.dx * .1, line[i].dy + n.dy * .1], 2.4, k.k.a!);
    }
  });
}

// Las placas de la tripa del dragón
void bellyPlates(Ctx k) {
  final g = k.g;
  k.pen.fill(
      mirror([
        [0, g.ty + 1],
        [g.sw * .44, g.ty + 3],
        [g.ww * .66, g.wy - 6],
        [g.bw * .62, g.by - 5],
        [0, g.by + 1],
      ], 1, 1, 50, 0),
      k.k.c);
  for (var y = g.ty + 9; y < g.by; y += 6) {
    k.pen.line([50 - g.ww, y - 1, 50, y + 2.4, 50 + g.ww, y - 1], 1.5, mix(k.k.c, k.k.o, .3));
  }
}

void antennae(Ctx k) {
  final color = k.k.an ?? k.k.a!;
  k.pen.outlined(
      k.k.o,
      both((l) => [
            Layer(limb([[l * k.u(.24), -k.v(.8)], [l * k.u(.42), -k.v(1.36)], [l * k.u(.78), -k.v(1.5)]], const [1.4, 1.2, 1.2]), color),
            Layer(oval(l * k.u(.84), -k.v(1.48), k.u(.1)), color),
          ]),
      1.1);
}

// Sin piernas: se apoya en la cola
List<Layer> finLegs(Ctx k) {
  final g = k.g;
  final z = lerp(.74, 1, math.min(1, g.t));
  return both((l) => [
        Layer(
            curve([
              [50 - l * 2, g.by - 2, 1],
              [50 + l * 8 * z, 87],
              [50 + l * 21 * z, 88.6, 1],
              [50 + l * 15 * z, 93.4],
              [50 + l * 4 * z, 92.4],
              [50 - l * 2, 93.6],
            ]),
            k.k.f,
            k.k.s),
      ]);
}
