import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'model.dart';
import 'strokes.dart';

// Ojos, boca, pico, mofletes, nariz y orejas

const _white = Color(0xFFFFFFFF);
const _tongue = Color(0xFFF0707F);

// Las dos orejas, ojos o mejillas: primero la izquierda (-1) y luego la derecha (1)
List<T> both<T>(List<T> Function(int l) build) => [...build(-1), ...build(1)];

const sides = [-1, 1];

void drawEyes(Ctx k) {
  final c = k.pen;
  final s = k.species;
  final e = familyEyes[s.family]!.over(s.eye);
  final q = k.q;
  final type = k.pose.eyes;
  final line = e.line ?? ink;
  var lid = e.lid ?? 0, tilt = e.tilt ?? 0, cy = 0.0, brow = e.brow ?? 0;
  var browTilt = e.browTilt ?? tilt;
  switch (type) {
    case Eyes.lively:
      lid *= .4;
      tilt *= .5;
      browTilt *= .4;
      cy = -1.7 * q;
    case Eyes.sad:
      lid = math.max(.3, lid * .7);
      tilt = browTilt = -.55;
      cy = -.4 * q;
      if (brow == 0) brow = 1.7;
    case Eyes.tired:
      lid = .58;
      tilt = -.05;
      browTilt = -.1;
      cy = 1.1 * q;
      if (brow == 0) brow = 1.7;
    case Eyes.happy:
      browTilt = -.12;
      cy = -2.2 * q;
    case Eyes.closed:
      browTilt = -.05;
      cy = .8 * q;
    case Eyes.squeezed:
      browTilt = .5;
      cy = 1.8 * q;
    case Eyes.normal:
  }
  for (final l in sides) {
    final x = l * k.u(e.u!), y = k.v(e.v!), big = type == Eyes.lively ? 1.07 : 1;
    final rx = e.rx! * q * big, ry = e.ry! * q * big, width = 2.5 * q;
    switch (type) {
      case Eyes.happy:
        c.line([x - rx, y + ry * .4, x, y - ry * 1.3, x + rx, y + ry * .4], width, e.light ?? line);
      case Eyes.closed:
        c.line([x - rx, y, x, y + ry * 1.05, x + rx, y], width, e.light ?? line);
      case Eyes.squeezed:
        c.line([x + l * rx * .95, y - ry * .8, x - l * rx * .75, y], width, e.light ?? line);
        c.line([x - l * rx * .75, y, x + l * rx * .95, y + ry * .8], width, e.light ?? line);
      case Eyes.normal || Eyes.lively || Eyes.sad || Eyes.tired:
        final round = e.kind == EyeKind.big, ring = e.kind == EyeKind.ring;
        final path = round || ring
            ? oval(x, y, rx, ry)
            : curve([
                [x - l * rx, y + ry * .34, 1],
                [x - l * rx * .3, y - ry * .82],
                [x + l * rx * .5, y - ry * .9],
                [x + l * rx * 1.04, y - ry * .16, 1],
                [x + l * rx * .45, y + ry * .86],
                [x - l * rx * .35, y + ry * .9],
              ]);
        final rim = e.ring ?? 0;
        if (rim != 0) c.fill(oval(x, y, rx + rim * q, ry + rim * q), e.ringColor ?? k.k.c);
        c.fill(path, round ? ink : (ring ? e.iris! : const Color(0xFFFFFBF2)));
        c.clipped(path, () {
          final ix = round ? x : x - l * rx * .06, ir = ry * (round ? .8 : .84);
          if (round) {
            c.alpha = .85;
            c.fill(oval(x, y + ry * .56, rx * .84, ry * .58), e.iris!);
            c.alpha = 1;
            c.fill(oval(x, y + ry * .02, rx * .62, ry * .56), ink);
          } else {
            if (!ring) c.fill(oval(ix, y + ry * .04, ir), e.iris!);
            final slit = e.slit ?? false;
            c.fill(oval(ix, y + ry * .04, slit ? ir * .24 : ir * .54, slit ? ir * .86 : ir * .54), ink);
          }
          c.fill(oval(ix - rx * (round ? .26 : .16), y - ry * .36, rx * (round ? .36 : .24)), _white);
          if (round) c.fill(oval(x + rx * .34, y + ry * .4, rx * .18), _white);
          if (lid > .03) {
            final y0 = y - ry * 1.25 + lid * ry * 2.1, d = tilt * rx * 1.3;
            final cover = Path()
              ..moveTo(x - l * rx * 1.4, y0 + d)
              ..lineTo(x + l * rx * 1.4, y0 - d)
              ..lineTo(x + l * rx * 1.4, y - ry * 3)
              ..lineTo(x - l * rx * 1.4, y - ry * 3)
              ..close();
            c.fill(cover, e.lidColor ?? k.k.s);
            c.line([x - l * rx * 1.4, y0 + d, x + l * rx * 1.4, y0 - d], 2.2 * q, line);
          }
        });
        if (!round) c.stroke(path, line, 1.5 * q);
        if (type == Eyes.tired) c.line([x - rx * .7, y + ry * 1.35, x, y + ry * 1.75, x + rx * .7, y + ry * 1.35], 1.1 * q, mix(k.k.f, k.k.o, .5));
        if (e.lashes ?? false) {
          for (final [a, b] in const [[.62, -.86], [1.0, -.42]]) {
            c.line([x + l * rx * a * .92, y + ry * b * .92, x + l * (rx * a + 2.3 * q), y + ry * b - 1.9 * q], 1.6 * q, line);
          }
        }
    }
    if (brow != 0) {
      final length = (e.browLength ?? 5.2) * q;
      final raise = l > 0 && type == Eyes.normal ? -(e.browRaise ?? 0) * q : 0.0;
      final by = y - ry - (e.browGap ?? 2.4) * q + cy + raise, d = browTilt * length;
      c.line([x - l * length, by + d, x + l * length * .1, by - (e.browArch ?? 1) * q - d * .2, x + l * length, by - d * .8], brow * q, k.k.ce ?? line);
    }
  }
}

void drawMouth(Ctx k) {
  if (k.species.beak != null) return _drawBeak(k);
  final c = k.pen;
  final s = k.species;
  final e = familyMouths[s.family]!.over(s.mouth);
  final q = k.q;
  final lively = k.pose.eyes == Eyes.lively;
  final x = k.u(e.u ?? 0), y = k.v(e.v!), w = e.w! * q * (lively ? 1.28 : 1), g = (e.width ?? 1.7) * q;
  final type = k.pose.mouth == Mouth.normal ? (lively ? e.cheerful : null) ?? e.kind! : k.pose.mouth;
  final fang = e.fang ?? false;

  void tooth(double z, [double h = 3.4]) {
    const fy = .3;
    final path = Path()
      ..moveTo(z - 1.3 * q, y + fy * q)
      ..lineTo(z + 1.3 * q, y + fy * q)
      ..lineTo(z, y + (fy + h) * q)
      ..close();
    c.fill(path, _white);
    c.stroke(path, ink, .8 * q);
  }

  switch (type) {
    case Mouth.smile:
      c.line([x - w, y, x, y + w * 1.05, x + w, y], g, ink);
    case Mouth.kitty:
      c.line([x - w * 1.1, y - w * .1, x - w * .55, y + w * .95, x, y, x + w * .55, y + w * .95, x + w * 1.1, y - w * .1], g, ink);
    case Mouth.half:
      c.line([x - w * .75, y + w * .12, x + w * .25, y + w * .72, x + w, y - w * .3], g, ink);
      c.line([x + w * .86, y - w * .56, x + w * 1.22, y - w * .34, x + w * 1.14, y + w * .04], g * .75, ink);
      if (fang) tooth(x + w * .42);
    case Mouth.firm:
      c.line([x - w, y - w * .02, x, y + w * .42, x + w, y - w * .02], g, ink);
      if (fang) {
        tooth(x - w * .56);
        tooth(x + w * .56);
      }
    case Mouth.teeth:
      c.line([x - w, y, x, y + w * .7, x + w, y], g, ink);
      final teeth = _box(x - 2.3 * q, y + .6 * q, 4.6 * q, 4.4 * q, 1.2 * q);
      c.fill(teeth, _white);
      c.stroke(teeth, k.k.o, q);
      c.line([x, y + .8 * q, x, y + 4.6 * q], .8 * q, k.k.o);
    case Mouth.tongue || Mouth.open:
      final path = curve([
        [x - w * 1.25, y - w * .12, 1],
        [x, y + w * .1],
        [x + w * 1.25, y - w * .12, 1],
        [x + w * .8, y + w * 1.15],
        [x, y + w * 1.6],
        [x - w * .8, y + w * 1.15],
      ]);
      c.fill(path, const Color(0xFF4A1420));
      c.clipped(path, () {
        if (s.family != PetFamily.cute) c.fill(_box(x - w, y - w * .4, w * 2, w * .72, w * .18), _white);
        c.fill(oval(x, y + w * 1.35, w * .72, w * .62), _tongue);
      });
      c.stroke(path, ink, g * .8);
      if (type == Mouth.tongue) {
        final tongue = curve([
          [x - w * .42, y + w * .95, 1],
          [x + w * .42, y + w * .95, 1],
          [x + w * .44, y + w * 1.9],
          [x, y + w * 2.25],
          [x - w * .44, y + w * 1.9],
        ]);
        c.fill(tongue, _tongue);
        c.stroke(tongue, ink, g * .7);
        c.line([x, y + w * 1.1, x, y + w * 1.8], g * .5, const Color(0xFFC84A5C));
      }
    case Mouth.wide:
      c.line([x - w, y - w * .02, x, y + w * .62, x + w, y - w * .02], g * 1.1, ink);
      for (final l in sides) {
        c.line([x + l * w * .9, y - w * .16, x + l * w * 1.1, y - w * .02, x + l * w * 1.02, y + w * .14], g * .75, ink);
      }
    case Mouth.jaw:
      c.line([x - w * .95, y - w * .1, x, y + w * .3, x + w * .95, y - w * .1], g * 1.1, ink);
      for (final d in const [-.62, -.34, .34, .62]) {
        final h = y + w * (.1 - .2 * d * d);
        final path = Path()
          ..moveTo(x + w * d - 1.7 * q, h - .2 * q)
          ..lineTo(x + w * d + 1.7 * q, h - .2 * q)
          ..lineTo(x + w * d, h + 3.6 * q)
          ..close();
        c.fill(path, _white);
        c.stroke(path, ink, .9 * q);
      }
    case Mouth.flat || Mouth.straight:
      c.line([x - w * .8, y + w * .3, x + w * .8, y + w * .3], g, ink);
    case Mouth.sad:
      c.line([x - w * .95, y + w * .78, x, y - w * .24, x + w * .95, y + w * .78], g, ink);
    case Mouth.twisted:
      c.line([x - w * .9, y + w * .62, x - w * .25, y - w * .1, x + w * .12, y + w * .36, x + w * .5, y + w * .7, x + w * .9, y + w * .2], g, ink);
    case Mouth.effort:
      final path = _box(x - w * 1.1, y - w * .16, w * 2.2, w * .98, w * .26);
      c.fill(path, _white);
      c.stroke(path, ink, g * .85);
      for (final d in const [-.55, 0.0, .55]) {
        c.line([x + w * d, y - w * .1, x + w * d, y + w * .76], g * .5, ink);
      }
      c.line([x - w * 1.04, y + w * .33, x + w * 1.04, y + w * .33], g * .5, ink);
    case Mouth.normal:
  }
}

Path _box(double x, double y, double w, double h, double radius) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)));

// El pico: se abre, sonríe o se tuerce según el ánimo
void _drawBeak(Ctx k) {
  final c = k.pen;
  final e = k.species.beak!;
  final q = k.q;
  final y = k.v(e.v), w = e.w * q, h = e.h * q;
  final mouth = k.pose.mouth;
  const color = Color(0xFFF6A431);
  final edge = mix(color, k.k.o, .62);
  final open = mouth == Mouth.open;
  c.saved(() {
    c.canvas.translate(0, y);
    if (mouth == Mouth.twisted) c.canvas.rotate(.16);
    if (open) {
      final inside = curve([
        [-w * .8, h * .1, 1],
        [w * .8, h * .1, 1],
        [w * .46, h * 1.5],
        [0, h * 1.9],
        [-w * .46, h * 1.5],
      ]);
      c.stroke(inside, edge, 2.4 * q);
      c.fill(inside, const Color(0xFF7A2B22));
      c.fill(oval(0, h * 1.36, w * .38, h * .4), _tongue);
    }
    final beak = curve([
      [0, -h * .8],
      [w * .7, -h * .42],
      [w, h * .16, 1],
      [w * .42, h * .5],
      [0, h * (open ? .62 : 1.12)],
      [-w * .42, h * .5],
      [-w, h * .16, 1],
      [-w * .7, -h * .42],
    ]);
    c.stroke(beak, edge, 2.4 * q);
    c.fill(beak, mix(color, k.k.o, .18));
    c.clipped(beak, () {
      c.canvas.translate(-.9 * q, -.9 * q);
      c.fill(beak, color);
    });
    final z = mouth == Mouth.normal ? const [-.5, 1.4] : (mouth == Mouth.sad ? const [.9, 1.4] : null);
    if (z != null) {
      for (final l in sides) {
        c.line([l * w * 1.04, h * .2, l * w * z[1], h * .3, l * w * 1.56, h * z[0]], 1.5 * q, ink);
      }
    }
    if (mouth == Mouth.effort || mouth == Mouth.straight) c.line([-w * .8, h * .18, w * .8, h * .18], 1.2 * q, edge);
  });
}

// Orejas redondas
List<Layer> roundEars(Ctx k, double u, double v, double r, [Color? inner]) => both((l) => [
      Layer(oval(l * k.u(u), k.v(v), k.u(r)), k.k.f, k.k.s),
      Layer(oval(l * k.u(u), k.v(v) + k.u(r * .14), k.u(r * .56)), inner ?? k.k.c, null, true),
    ]);

// Oreja de punta: a, medio ancho; h, alto; d, cuánto se abre
List<Layer> pointedEars(Ctx k, {double u = .58, double v = -.62, double a = .36, double h = 1, double d = .24, Color? inner, bool fine = false}) => both((l) {
      Path ear(double z) => curve([
            [l * k.u(u - a * z), k.v(v - .2), 1],
            [l * k.u(u - a * .55 * z + d * .45), k.v(v - .2 - h * .56 * z)],
            [l * k.u(u + d), k.v(v - h * (z < 1 ? .8 : 1)), fine ? 1 : 0],
            [l * k.u(u + a * .82 * z + d * .5), k.v(v - h * .42 * z)],
            [l * k.u(u + a * z), k.v(v + .34), 1],
          ]);
      return [Layer(ear(1), k.k.f, k.k.s), Layer(ear(.58), inner ?? k.k.c, null, true)];
    });

void drawNose(Ctx k, double w, double h, double v, [Color color = ink]) {
  final y = k.v(v), a = w * k.q, b = h * k.q;
  k.pen.fill(
      curve([
        [-a, y - b * .55],
        [0, y - b * .75],
        [a, y - b * .55],
        [a * .5, y + b * .5],
        [0, y + b * .85],
        [-a * .5, y + b * .5],
      ]),
      color);
  k.pen.fill(oval(-a * .3, y - b * .38, a * .3, b * .17, -.2), const Color(0x99FFFFFF));
}

void drawCheeks(Ctx k, [double u = .72, double v = .5, double r = 4.4]) {
  for (final l in sides) {
    k.pen.fill(oval(l * k.u(u), k.v(v), r * k.q, r * .62 * k.q), const Color.fromRGBO(255, 104, 126, .34));
  }
}
