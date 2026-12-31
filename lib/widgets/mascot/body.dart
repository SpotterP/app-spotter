import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'face.dart';
import 'model.dart';
import 'species.dart';
import 'strokes.dart';

// El cuerpo, el equipo de cada etapa, el huevo y la mascota entera

const _iron = Color(0xFFC9CED6);
const _dark = Color(0xFF14161B);
const _leather = Color(0xFF3A3F49);

bool _grown(PetStage stage) => stage == PetStage.adult || stage == PetStage.champion;

Path _box(double x, double y, double w, double h, double radius) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)));

Path _torsoShape(Geo g) => mirror([
      [0, g.ty - 4.6],
      [g.nw, g.ty - 3.6],
      [g.sw * .74, g.ty - .4],
      [g.sw, g.ty + 5.6],
      [lerp(g.sw, g.ww, .46), lerp(g.ty, g.wy, .7)],
      [g.ww, g.wy],
      [g.bw, g.by - 3.4],
      [g.bw * .62, g.by + 2.4],
      [0, g.by + 3.2],
    ], 1, 1, 50, 0);

List<Layer> _legs(Ctx k) {
  final g = k.g, coat = k.k;
  final custom = k.species.legs;
  if (custom != null) return custom(k);
  return both((l) => [
        Layer(
          limb([
            [50 + l * g.lx * .84, g.by - 5],
            [50 + l * (g.lx + .9), (g.by + 90) / 2],
            [50 + l * (g.lx + 1.2), 89.4],
          ], [g.lw, g.lw * .95, g.lw * .76]),
          coat.pa ?? coat.f,
          coat.pa != null ? mix(coat.pa!, coat.o, .3) : coat.s,
        ),
        Layer(oval(50 + l * (g.lx + 2.2), 90.2, g.fx, g.fh), coat.pie ?? coat.pa ?? coat.f, mix(coat.pie ?? coat.pa ?? coat.f, coat.o, .26)),
      ]);
}

void _belly(Ctx k) {
  final g = k.g;
  final custom = k.species.belly;
  if (custom != null) return custom(k);
  if (k.species.family != PetFamily.strong) {
    k.pen.fill(oval(50, lerp(g.wy, g.by, .34), g.bw * .68, (g.by - g.ty) * .44), k.k.c);
    return;
  }
  k.pen.fill(
      mirror([
        [0, g.ty + 2.5],
        [g.sw * .5, g.ty + 4],
        [g.sw * .56, g.ty + 12],
        [g.ww * .62, g.wy - 1],
        [g.bw * .6, g.by - 4],
        [0, g.by - .5],
      ], 1, 1, 50, 0),
      k.k.c);
}

// El músculo se va marcando según crece
void _muscle(Ctx k, Color color) {
  final c = k.pen, g = k.g;
  final f = math.min(1.0, math.max(0.0, (g.t - .3) / .6));
  if (f <= 0) return;
  final y = g.ty + 11.5;
  c.alpha = f;
  c.line([50 - g.sw * .5, y - 1.5, 50 - g.sw * .27, y + 5.2, 50, y + 1, 50 + g.sw * .27, y + 5.2, 50 + g.sw * .5, y - 1.5], 1.5, color);
  c.line([50, y + 1, 50, y + 13], 1.2, color);
  for (final d in const [6.2, 10.6]) {
    c.line([50 - g.ww * .32, y + d - .6, 50, y + d + .7, 50 + g.ww * .32, y + d - .6], 1.1, color);
  }
  c.alpha = 1;
}

// Por dónde pasa cada brazo: en reposo según la familia, o hacia arriba
List<Offset> _armRoute(Ctx k, int l) {
  final g = k.g, s = k.species;
  final sx = g.sw - 1 - g.aw * .14, sy = g.ty + 5.6;
  final up = k.pose.arms;
  if (up != null) {
    final stretch = math.min(1.0, math.max(0.0, (sy - up.dy - 34) / 24));
    return [
      Offset(50 + l * sx, sy),
      Offset(50 + l * lerp(math.max(up.dx, g.sw) + 4 + g.aw * .1, (sx + up.dx) / 2 + 3.4, stretch), lerp(sy, up.dy, lerp(.36, .5, stretch)) + 2),
      Offset(50 + l * up.dx, up.dy),
    ];
  }
  final custom = s.route;
  if (custom != null) return custom(k, l, sx, sy);
  final base = [Offset(sx, sy), Offset(g.ww + 3.4, g.wy), Offset(g.ww + 1.2, g.wy + 6.4)];
  final t = math.min(1.0, g.t * 1.3);
  final grown = switch (s.family) {
    PetFamily.strong => [Offset(sx, sy + .6), Offset(g.sw + 5.6, lerp(g.ty, g.wy, .84)), Offset(g.sw + 1.6, g.wy + 11.5)],
    PetFamily.bold => l < 0
        ? [Offset(sx, sy), Offset(g.sw + 8.6, g.wy - .6), Offset(g.ww + 1, g.wy + 5.4)]
        : [Offset(sx, sy), Offset(g.sw + 3.6, g.wy - 1.4), Offset(g.sw + 3.4, g.wy + 9.4)],
    PetFamily.cute => base,
  };
  return [for (var i = 0; i < 3; i++) Offset(50 + l * lerp(base[i].dx, grown[i].dx, t), lerp(base[i].dy, grown[i].dy, t))];
}

List<double> _armWidths(Ctx k) {
  final g = k.g;
  if (k.species.wing) return [g.aw, g.aw * 1.35, g.aw * 1.05, k.pose.arms != null ? 6 : 3.4];
  if (k.species.family == PetFamily.strong) return [g.aw * .92, g.aw * 1.06, g.aw * .84, g.fw, g.fw * .8];
  return [g.aw, g.aw, g.fw];
}

// Un anillo alrededor de un miembro, a una altura f de 0 a 1
void _band(Pen c, Points pts, List<double> widths, double f, double width, Color color, Color border) {
  final line = spline(pts);
  final i = (f * (line.length - 1)).round();
  final side = normalAt(line, i);
  final w = thickness(widths, f) + .5;
  for (final (size, paint) in [(width + 2, border), (width, color)]) {
    final reach = side * (w + (size > width ? .8 : 0));
    final path = Path()
      ..moveTo(line[i].dx + reach.dx, line[i].dy + reach.dy)
      ..lineTo(line[i].dx - reach.dx, line[i].dy - reach.dy);
    c.stroke(path, paint, size, cap: StrokeCap.butt);
  }
}

void _arm(Ctx k, int l) {
  final c = k.pen, g = k.g, coat = k.k, s = k.species;
  final route = _armRoute(k, l);
  final pts = [for (final p in route) <num>[p.dx, p.dy]];
  final widths = _armWidths(k);
  final color = coat.pa ?? coat.f;
  final shade = coat.pa != null ? mix(coat.pa!, coat.o, .3) : coat.s;
  final m = route.last;
  final up = k.pose.arms != null;
  final strong = s.family == PetFamily.strong;
  final holds = !up && (l > 0 || s.bothWeights) && _grown(k.stage) && !s.noWeight;
  if (holds) _dumbbell(c, m.dx, m.dy + 1, s.weight ?? (strong ? 1.2 : (s.family == PetFamily.bold ? .95 : .8)));
  final hand = oval(m.dx, m.dy, g.mr * (up ? 1.08 : 1));
  c.outlined(coat.o, [Layer(limb(pts, widths), color, shade), if (!s.wing && coat.ma == null) Layer(hand, color, shade)], 1.9, -1.4, -1.2);
  c.fill(oval(route[0].dx - l * 1.2, route[0].dy + .6, widths[0] * .44), color);
  s.armMark?.call(k, pts, widths, l);
  if (_grown(k.stage)) _band(c, pts, widths, s.wrist ?? .84, strong ? 4.6 : 3.4, gold[1], gold[3]);
  if (coat.ma != null && !s.wing) c.outlined(coat.o, [Layer(hand, coat.ma!, mix(coat.ma!, coat.o, .3))], 1.9, -1.4, -1.2);
  if (!s.wing) {
    for (final d in strong ? const [-.42, 0.0, .42] : const [-.3, .3]) {
      c.line(
        up ? [m.dx + d * g.mr, m.dy - g.mr * .5, m.dx + d * g.mr, m.dy + g.mr * .16] : [m.dx + d * g.mr, m.dy + g.mr * .16, m.dx + d * g.mr, m.dy + g.mr * .74],
        1.2,
        coat.ma != null ? mix(coat.ma!, coat.o, .55) : mix(color, coat.o, .62),
      );
    }
  }
}

void _dumbbell(Pen c, double x, double y, double e) {
  for (final (w, color) in const [(4.6, _dark), (2.4, _iron)]) {
    c.line([x - 11 * e, y, x + 11 * e, y], w * e, color);
  }
  for (final l in sides) {
    for (final (d, h, w) in const [(8.6, 15.0, 4.4), (13.0, 11.5, 3.8)]) {
      final plate = _box(x + l * d * e - w * e / 2, y - h * e / 2, w * e, h * e, 1.5 * e);
      c.shade(plate, ui.Gradient.linear(Offset(0, y - h * e / 2), Offset(0, y + h * e / 2), const [Color(0xFF8D95A2), _leather, Color(0xFF23262D)], const [0, .45, 1]));
      c.stroke(plate, _dark, 1.3 * e);
    }
  }
}

void _headband(Ctx k) {
  final c = k.pen;
  final spec = k.species.headband ??
      switch (k.species.family) {
        PetFamily.cute => const [-.64, -.38],
        PetFamily.bold => const [-.7, -.42],
        PetFamily.strong => const [-.76, -.46],
      };
  final a = spec[0], b = spec[1], f = spec.length > 2 ? spec[2] : .16;
  c.clipped(k.head, () {
    final path = Path()
      ..moveTo(-k.u(1.3), k.v(a + f))
      ..quadraticBezierTo(0, k.v(a - f), k.u(1.3), k.v(a + f))
      ..lineTo(k.u(1.3), k.v(b + f))
      ..quadraticBezierTo(0, k.v(b - f), -k.u(1.3), k.v(b + f))
      ..close();
    c.stroke(path, gold[3], 3);
    c.fill(path, gold[2]);
    c.clipped(path, () {
      c.canvas.translate(0, -1.5);
      c.fill(path, gold[1]);
      c.canvas.translate(0, -k.v(b - a) + 2.6);
      c.fill(path, gold[0]);
    });
  });
}

void _crown(Ctx k) {
  final c = k.pen;
  final spec = k.species.crown ?? const [0, -.92];
  final size = (spec.length > 2 ? spec[2] : 1.0) * lerp(.7, k.q, .6);
  c.saved(() {
    c.canvas.translate(k.u(spec[0]), k.v(spec[1]));
    c.canvas.rotate(spec.length > 3 ? spec[3] : 0);
    c.canvas.scale(size);
    final path = curve([
      [-13, 3.5, 1],
      [-15.5, -10, 1],
      [-7, -4, 1],
      [0, -14.5, 1],
      [7, -4, 1],
      [15.5, -10, 1],
      [13, 3.5, 1],
      [0, 6],
    ]);
    c.stroke(path, gold[3], 3.8);
    c.shade(path, ui.Gradient.linear(const Offset(0, -14), const Offset(0, 6), [gold[0], gold[1], gold[2]], const [0, .5, 1]));
    for (final [x, y] in const [[-15.5, -10.6], [0.0, -15.2], [15.5, -10.6]]) {
      c.fill(oval(x, y, 3), gold[3]);
      c.fill(oval(x, y, 1.9), gold[0]);
    }
    c.fill(oval(0, -1.4, 3), gold[3]);
    c.fill(oval(0, -1.4, 2), const Color(0xFFF4F6F9));
  });
}

void _medal(Ctx k) {
  final c = k.pen, g = k.g;
  final move = k.species.medal;
  final x = 50 + move.dx, y = g.ty + (k.species.family == PetFamily.strong ? 13.6 : 14) + move.dy, w = math.min(g.nw + 2, 10.0);
  for (final (width, color) in const [(5.0, _dark), (3.0, Color(0xFFD7DBE1))]) {
    c.line([x - w, g.ty - 1 + move.dy * .5, x, y - 3.4], width, color);
    c.line([x + w, g.ty - 1 + move.dy * .5, x, y - 3.4], width, color);
  }
  c.fill(oval(x, y, 6.6), gold[3]);
  c.shade(oval(x, y, 5.1), ui.Gradient.linear(Offset(0, y - 5), Offset(0, y + 5), [gold[0], gold[1], gold[2]], const [0, .5, 1]));
  c.fill(oval(x, y, 2.3), gold[3]);
  c.fill(oval(x, y, 1.1), gold[1]);
}

void _belt(Ctx k) {
  final c = k.pen, g = k.g;
  final y = lerp(g.wy, g.by, .56);
  c.clipped(k.torso, () {
    final strap = Path()..addRect(Rect.fromLTWH(0, y - 3.6, 100, 7.2));
    c.stroke(strap, _dark, 3);
    c.fill(strap, _leather);
    c.line([0, y - 2.4, 100, y - 2.4], 1, const Color(0xFF7C8490));
  });
  final buckle = _box(45, y - 5, 10, 10, 2.4);
  c.stroke(buckle, gold[3], 3);
  c.fill(buckle, gold[1]);
  c.fill(_box(47.6, y - 2.4, 4.8, 4.8, 1.2), _leather);
}

// El resplandor dorado del campeón
void _glow(Pen c) => c.canvas.drawRect(
      const Rect.fromLTWH(-6, -6, 112, 112),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(50, 52),
          56,
          const [Color.fromRGBO(255, 214, 60, .34), Color.fromRGBO(255, 208, 18, .13), Color.fromRGBO(255, 208, 18, 0)],
          // Del radio 6 al 56
          const [6 / 56, 31 / 56, 1],
        ),
    );

// La cabeza, con sus orejas y sus gestos
void drawHead(Ctx k) {
  final c = k.pen, s = k.species, coat = k.k;
  c.saved(() {
    c.canvas.translate(50, k.g.hy);
    s.nape?.call(k);
    final ears = s.ears?.call(k) ?? <Layer>[];
    if (k.faceOnly) k.scale = s.faceScale ?? 1;
    k.head = mirror(headShapes[s.head]!, k.u(1), k.v(1));
    c.outlined(coat.o, [...ears, Layer(k.head, coat.f, coat.s)], 2, -k.u(.1), -k.v(.12));
    c.clipped(k.head, () {
      s.marks?.call(k);
      c.fill(oval(-k.u(.44), -k.v(.66), k.u(.3), k.v(.13), -.5), const Color.fromRGBO(255, 255, 255, .26));
    });
    if (k.stage == PetStage.young || k.stage == PetStage.adult) _headband(k);
    s.muzzle?.call(k);
    if (s.family == PetFamily.cute || s.cheeks.isNotEmpty) {
      s.cheeks.isEmpty ? drawCheeks(k) : drawCheeks(k, s.cheeks[0], s.cheeks[1], s.cheeks[2]);
    }
    if (s.behindMouth != null) {
      drawMouth(k);
      s.behindMouth!(k);
      drawEyes(k);
    } else {
      drawEyes(k);
      drawMouth(k);
      s.snout?.call(k);
    }
    s.over?.call(k);
    if (k.stage == PetStage.champion) _crown(k);
  });
}

void _tail(Ctx k) => k.species.tail?.call(k, 50 - k.g.bw * .5, k.g.by - 4, lerp(.78, 1, k.g.t));

void _drawBody(Ctx k) {
  final c = k.pen, s = k.species, coat = k.k, g = k.g;
  k.torso = _torsoShape(g);
  s.behind?.call(k);
  _tail(k);
  c.outlined(coat.o, [..._legs(k), if (s.neck != null) Layer(s.neck!(k), coat.f, coat.s), Layer(k.torso, coat.f, coat.s)], 2);
  c.clipped(k.torso, () {
    _belly(k);
    s.fur?.call(k);
    c.fill(oval(50, g.hy + g.hh * .72, g.hw * .92, g.hh * .6), const Color.fromRGBO(20, 12, 8, .16));
  });
  final strong = s.family == PetFamily.strong;
  if (strong && !s.noMuscle) _muscle(k, mix(s.belly != null ? coat.f : coat.c, coat.o, .42));
  if (s.belt != 0 && (k.stage == PetStage.champion && strong || s.belt == 2 && k.stage == PetStage.adult)) _belt(k);
  s.front?.call(k);
  if (k.stage == PetStage.champion) _medal(k);
  for (final l in sides) {
    _arm(k, l);
  }
}

void _egg(Ctx k) {
  final c = k.pen, coat = k.k;
  final shell = curve([[50, 11], [69, 27], [81, 58], [72, 85], [50, 93], [28, 85], [19, 58], [31, 27]]);
  final base = coat.hu ?? coat.c;
  c.outlined(coat.o, [Layer(shell, base, mix(base, coat.o, .16))], 2, -4, -3.4);
  c.clipped(shell, () {
    final spot = coat.spot ?? coat.f;
    for (final [x, y, r] in const [[31.0, 71.0, 6.5], [69.0, 77.0, 8.0], [62.0, 25.0, 5.0], [44.0, 86.0, 4.0], [76.0, 53.0, 3.6], [35.0, 31.0, 3.4]]) {
      c.fill(oval(x, y, r, r * .86, .4), spot);
    }
    c.fill(oval(36, 26, 5, 9, .5), const Color.fromRGBO(255, 255, 255, .5));
    final crack = curve([[22, 52, 1], [31, 43, 1], [39, 49, 1], [49, 40, 1], [59, 49, 1], [69, 42, 1], [79, 51, 1], [70, 61, 1], [60, 58, 1], [50, 66, 1], [40, 59, 1], [30, 62, 1]]);
    c.stroke(crack, coat.o, 3.4);
    c.fill(crack, const Color(0xFF1A1512));
  });
}

// La mascota entera, sin sombra, sobre la caja de 100 x 100
void drawPet(Canvas canvas, PetSpecies id, PetStage stage, Pose pose, {bool aura = true}) {
  final pen = Pen(canvas);
  final species = petArt[id]!;
  if (stage == PetStage.champion && aura) _glow(pen);
  if (stage != PetStage.egg) {
    final k = Ctx(pen, species, stage, pose);
    _drawBody(k);
    drawHead(k);
    return;
  }
  // En el huevo solo asoman los ojos por la grieta
  _egg(Ctx(pen, species, stage, pose));
  final eye = familyEyes[species.family]!.over(species.eye);
  final shy = Species(
    family: species.family,
    coat: species.coat,
    head: species.head,
    eye: species.eye.over(Eye(u: .42, v: 0, ring: 0, line: const Color(0xFFF6E9D8), brow: 0, rx: math.min(5, eye.rx!), ry: math.min(5.2, eye.ry!))),
  );
  pen.saved(() {
    canvas.translate(50, 52.5);
    drawEyes(_EggCtx(pen, shy, stage, pose));
  });
}

// Los ojos del huevo van a un tamaño fijo, sin depender de la cabeza
class _EggCtx extends Ctx {
  _EggCtx(super.pen, super.species, super.stage, super.pose);

  @override
  double u(num value) => value * 21;
  @override
  double v(num value) => 0;
  @override
  double get q => 1;
}
