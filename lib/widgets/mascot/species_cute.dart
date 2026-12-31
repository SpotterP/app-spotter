import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'face.dart';
import 'model.dart';
import 'species_parts.dart';
import 'strokes.dart';

// Las Monas: cabeza grande, cuerpo pequeño y redondo, ojos grandes y mofletes

const _m = PetFamily.cute;

final Map<PetSpecies, Species> cutePets = {
  PetSpecies.conejo: Species(
    family: _m,
    faceScale: 1.08,
    coat: const Coat(f: Color(0xFFFBEDE8), c: white, o: Color(0xFF6B4450)),
    head: HeadShape.bun,
    geo: const {'hy': 53, 'hw': 24, 'hh': 20, 'ty': 69, 'wy': 79, 'by': 88},
    cub: const {'hy': 61, 'hw': 21, 'hh': 17.6, 'ty': 75},
    // Una oreja de pie y la otra doblada
    ears: (k) {
      final up = <List<num>>[[-k.u(.38), -k.v(.5)], [-k.u(.52), -k.v(1.4)], [-k.u(.46), -k.v(2.1)]];
      final folded = <List<num>>[[k.u(.38), -k.v(.5)], [k.u(.48), -k.v(1.36)], [k.u(.74), -k.v(1.84)], [k.u(1.18), -k.v(1.42)]];
      return [
        Layer(limb(up, [k.u(.42), k.u(.52), k.u(.34)]), k.k.f, k.k.s),
        Layer(limb(up, [k.u(.18), k.u(.27), k.u(.12)]), pink, null, true),
        Layer(limb(folded, [k.u(.42), k.u(.52), k.u(.48), k.u(.26)]), k.k.f, k.k.s),
        Layer(limb(folded, [k.u(.18), k.u(.27), k.u(.24), k.u(.08)]), pink, null, true),
      ];
    },
    eye: const Eye(iris: Color(0xFFC0527A)),
    crown: const [-.1, -.9, .74, -.08],
    mouth: const MouthStyle(kind: Mouth.teeth, v: .5, w: 3.6),
    snout: (k) => drawNose(k, 2.3, 1.9, .36, const Color(0xFFF0708A)),
    tail: pompom(),
  ),
  PetSpecies.jirafa: Species(
    family: _m,
    faceScale: 1.26,
    coat: const Coat(f: Color(0xFFF5CB68), c: Color(0xFFFFF3DA), o: Color(0xFF5D3A12), ma: Color(0xFF9A5F26), pie: Color(0xFF9A5F26)),
    head: HeadShape.equine,
    geo: const {'hy': 27, 'hw': 17.5, 'hh': 16.5, 'ty': 62, 'wy': 74, 'by': 86, 'nw': 6.5},
    cub: const {'hy': 53, 'hw': 20, 'hh': 18.5},
    neck: (k) => limb([[50, k.g.ty + 6], [50, (k.g.ty + k.g.hy) / 2 + 4], [50, k.g.hy + k.g.hh * .4]], const [16, 12, 11]),
    fur: (k) {
      for (final [x, y, r] in const [[-9.0, 6.0, 3.4], [8.0, 10.0, 4.0], [-6.0, 17.0, 3.0], [9.0, 20.0, 3.0], [-12.0, 14.0, 2.6]]) {
        k.pen.fill(oval(50 + x, k.g.ty + y, r, r * .84, .4), const Color(0xFFB9722F));
      }
    },
    // Las manchas del cuello
    front: (k) {
      final g = k.g;
      if (g.ty - g.hy - g.hh <= 6) return;
      for (final [d, f, r] in const [[-3.0, .2, 2.4], [3.0, .42, 2.6], [-3.0, .62, 2.3], [3.2, .8, 2.0]]) {
        k.pen.fill(oval(50 + d, lerp(g.hy + g.hh, g.ty, f), r, r * .85), const Color(0xFFB9722F));
      }
    },
    ears: (k) => [
      ...both((l) {
        Path ear(double z) => curve([[l * k.u(.7), -k.v(.62), 1], [l * k.u(1.2), -k.v(.98 * z)], [l * k.u(1.7 * z), -k.v(.86)], [l * k.u(1.24), -k.v(.42)]]);
        return [Layer(ear(1), k.k.f, k.k.s), Layer(ear(.86), const Color(0xFFF7B9A8), null, true)];
      }),
      ...both((l) => [
            Layer(limb([[l * k.u(.34), -k.v(.8)], [l * k.u(.4), -k.v(1.36)]], const [3.6, 3.2]), k.k.f, k.k.s),
            Layer(oval(l * k.u(.41), -k.v(1.44), k.u(.17)), const Color(0xFF9A5F26), const Color(0xFF7A4718)),
          ]),
    ],
    marks: (k) {
      for (final [u, v, r] in const [[-.1, -.62, .16], [.56, -.4, .13], [-.62, -.2, .12]]) {
        k.pen.fill(oval(k.u(u), k.v(v), k.u(r), k.v(r * .8)), const Color(0xFFD9973F));
      }
    },
    muzzle: (k) => muzzle(k, .66, .64, .42, const Color(0xFFFFF3DA)),
    eye: const Eye(u: .5, v: -.02, rx: 4.6, ry: 5.8, iris: Color(0xFF8A4A1E), lashes: true),
    mouth: const MouthStyle(kind: Mouth.smile, v: .74, w: 4.4),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.24), k.v(.5), 1.3 * k.q, 1 * k.q), const Color(0xFF8A5A2C));
      }
    },
    cheeks: const [.66, .34, 3.8],
    tail: tail(const [[0, 0], [11, 3], [16, 12]], const [4.6, 3.8, 3], tuft: const Color(0xFF9A5F26)),
  ),
  PetSpecies.gato: Species(
    family: _m,
    coat: const Coat(f: Color(0xFFFCF2E0), c: white, o: Color(0xFF5A412E), a: Color(0xFFF2B87C)),
    head: HeadShape.bun,
    geo: const {'hy': 47, 'hw': 25, 'hh': 20.4},
    ears: (k) {
      final ears = pointedEars(k, u: .6, v: -.56, a: .35, h: .92, d: .12, inner: pink);
      ears[0].color = const Color(0xFF8C6A56);
      ears[0].shade = const Color(0xFF6F5141);
      ears[2].color = k.k.a!;
      ears[2].shade = mix(k.k.a!, k.k.o, .24);
      return ears;
    },
    marks: (k) {
      k.pen.fill(curve([[-k.u(1.1), -k.v(1.1)], [-k.u(.2), -k.v(1.1)], [-k.u(.24), -k.v(.62)], [-k.u(.6), -k.v(.3)], [-k.u(1.1), -k.v(.26)]]), const Color(0xFF8C6A56));
      k.pen.fill(curve([[k.u(1.1), -k.v(1.1)], [k.u(.14), -k.v(1.1)], [k.u(.22), -k.v(.54)], [k.u(.58), -k.v(.26)], [k.u(1.1), -k.v(.1)]]), k.k.a!);
    },
    eye: const Eye(iris: Color(0xFF3FA79A), rx: 5, ry: 6),
    snout: (k) {
      drawNose(k, 2, 1.6, .38, const Color(0xFFF0708A));
      for (final l in sides) {
        for (final [a, b] in const [[.42, .5], [.56, .62]]) {
          k.pen.line([l * k.u(.7), k.v(a), l * k.u(1.12), k.v(b - .1)], .9, const Color(0xFFB79C86));
        }
      }
    },
    mouth: const MouthStyle(kind: Mouth.kitty, v: .52, w: 3.2),
    // El cascabel, hasta que le toca la medalla
    front: (k) {
      if (k.stage == PetStage.champion) return;
      final c = k.pen, y = k.g.ty + 6.5;
      c.fill(oval(50, y, 4), gold[3]);
      c.fill(oval(50, y, 2.8), gold[1]);
      c.fill(oval(49.2, y - .9, 1), gold[0]);
      c.line([50, y + .4, 50, y + 2.4], 1, gold[3]);
    },
    tail: tail(const [[0, 0], [13, 0], [21, 11], [15, 25]], const [6.4, 6.4, 6.2, 5], tip: const Color(0xFFF2B87C), r: 7),
  ),
  PetSpecies.zorro: Species(
    family: _m,
    faceScale: 1.08,
    coat: const Coat(f: Color(0xFFF6D6A2), c: Color(0xFFFFFAEF), o: Color(0xFF5C3A1A)),
    head: HeadShape.bun,
    geo: const {'hy': 53.5, 'hw': 22.5, 'hh': 18.4, 'ty': 68, 'wy': 78, 'by': 88},
    cub: const {'hy': 62, 'hw': 20, 'hh': 16.6, 'ty': 75},
    ears: (k) => pointedEars(k, u: .7, v: -.34, a: .46, h: 1.86, d: .5, inner: const Color(0xFFF9BFA6)),
    marks: (k) => k.pen.fill(mirror(const [[0, .1], [.24, .3], [.6, .12], [1.2, .1], [1.1, 1.2], [0, 1.2]], k.u(1), k.v(1)), k.k.c),
    eye: const Eye(iris: Color(0xFF8A5426), rx: 5, ry: 6.2),
    snout: (k) => drawNose(k, 2.5, 2, .4),
    mouth: const MouthStyle(kind: Mouth.smile, v: .56, w: 3.2),
    crown: const [0, -.86, .8],
    tail: tail(const [[0, 0], [13, -1], [24, 6], [25, 22]], const [6, 14, 15, 3], tip: const Color(0xFF8A5A2E), r: 7.5),
  ),
  PetSpecies.panda: Species(
    family: _m,
    coat: const Coat(f: Color(0xFFFBF8F2), c: white, o: Color(0xFF222228), pa: Color(0xFF3B3C46), a: Color(0xFF3B3C46)),
    head: HeadShape.bun,
    geo: const {'hy': 46, 'hw': 26, 'hh': 21.4, 'sw': 12.5, 'ww': 16.5, 'bw': 16},
    ears: (k) => both((l) => [
          Layer(oval(l * k.u(.72), -k.v(.8), k.u(.29)), k.k.a!, const Color(0xFF2A2B33)),
          Layer(oval(l * k.u(.72), -k.v(.76), k.u(.15)), const Color(0xFF565763), null, true),
        ]),
    marks: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.5), k.v(.22), k.u(.32), k.v(.5), l * .55), k.k.a!);
      }
    },
    eye: const Eye(iris: Color(0xFFA0673C), ring: .75, ringColor: Color(0xFFFBF8F2), light: Color(0xFFFBF8F2), rx: 3.7, ry: 4.5, u: .45, lidColor: Color(0xFF3B3C46)),
    snout: (k) => drawNose(k, 2.9, 2.2, .4),
    mouth: const MouthStyle(kind: Mouth.smile, v: .56, w: 3.6),
    fur: (k) => k.pen.fill(Path()..addRect(Rect.fromLTWH(0, k.g.ty - 8, 100, 15)), k.k.a!),
    tail: pompom(const Color(0xFF3B3C46)),
  ),
  PetSpecies.koala: Species(
    family: _m,
    faceScale: 1.24,
    coat: const Coat(f: Color(0xFFADB8CE), c: Color(0xFFF5F7FB), o: Color(0xFF2E3649)),
    head: HeadShape.bun,
    geo: const {'hy': 47, 'hw': 22.6, 'hh': 20},
    ears: (k) => both((l) {
      final x = l * k.u(1.02), y = -k.v(.52), r = k.u(.52);
      final pts = <List<num>>[];
      for (var i = 0; i < 18; i++) {
        final f = i / 18 * tau, z = i.isOdd ? .95 : 1.05;
        pts.add([x + math.cos(f) * r * z, y + math.sin(f) * r * z]);
      }
      return [Layer(curve(pts), k.k.f, k.k.s), Layer(oval(x + l * k.u(.04), y + k.u(.06), r * .6), const Color(0xFFF7CFDA), null, true)];
    }),
    eye: const Eye(iris: Color(0xFF6E5C96), lid: .36, tilt: -.05, u: .5, v: .1),
    // La nariz grande, por encima de la boca
    behindMouth: (k) {
      k.pen.fill(oval(0, k.v(.26), k.u(.17), k.v(.27)), const Color(0xFF2A2E3B));
      k.pen.fill(oval(-k.u(.05), k.v(.12), k.u(.05), k.v(.08), -.3), const Color.fromRGBO(255, 255, 255, .55));
    },
    mouth: const MouthStyle(kind: Mouth.smile, v: .66, w: 3.4),
    cheeks: const [.74, .52, 4.4],
  ),
  PetSpecies.pinguino: Species(
    family: _m,
    coat: const Coat(f: Color(0xFF4F6EA2), c: white, o: Color(0xFF111C35), pie: Color(0xFFF6A431)),
    head: HeadShape.round,
    geo: const {'hy': 46, 'hw': 24.5, 'hh': 20.6, 'ty': 63, 'nw': 12, 'sw': 15.5, 'wy': 76, 'ww': 18, 'by': 88, 'bw': 15.5, 'aw': 8.6, 'lw': 6, 'fx': 8.2, 'fh': 3.8},
    cub: const {'nw': 9, 'ww': 14.5, 'bw': 13},
    wing: true,
    marks: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.38), k.v(.14), k.u(.46), k.v(.56)), k.k.c);
      }
      k.pen.fill(oval(0, k.v(.6), k.u(.72), k.v(.5)), k.k.c);
    },
    eye: const Eye(iris: Color(0xFF3F68B8), rx: 4.6, ry: 5.8, v: .1),
    beak: const Beak(.38, 3.6, 2.9),
    belly: (k) => k.pen.fill(oval(50, k.g.wy + 2, k.g.ww * .74, (k.g.by - k.g.ty) * .56), k.k.c),
    // La bufanda
    front: (k) {
      if (k.stage == PetStage.champion) return;
      final c = k.pen, g = k.g, y = g.hy + g.hh - 1.6;
      for (final (w, color) in const [(10.4, Color(0xFF4A1210)), (7.2, Color(0xFFE2554B))]) {
        c.line([50 - g.sw * .98, y - 1, 50, y + 8.4, 50 + g.sw * .98, y - 1], w, color);
        c.line([56, y + 6, 57.4, y + 15], w * .92, color);
      }
      c.line([54, y + 14.6, 60.6, y + 14.2], 1.6, gold[1]);
    },
    medal: const Offset(0, 1),
  ),
  PetSpecies.unicornio: Species(
    family: _m,
    faceScale: 1.1,
    coat: const Coat(f: Color(0xFFFEF9FC), c: white, o: Color(0xFF64456F), pie: Color(0xFFC9A8EA), c1: Color(0xFFF78FBA), c2: Color(0xFFB896F4), c3: Color(0xFF7FCDF2)),
    head: HeadShape.equine,
    geo: const {'hy': 47, 'hw': 23.6, 'hh': 20},
    cub: const {'hy': 59, 'hw': 22, 'hh': 19},
    // La crin
    nape: (k) {
      final coat = k.k;
      final widths = [k.u(.4), k.u(.56), k.u(.6), k.u(.46), k.u(.12)];
      k.pen.outlined(
          coat.o,
          [
            Layer(limb([[k.u(.1), -k.v(.86)], [k.u(.86), -k.v(.9)], [k.u(1.2), -k.v(.1)], [k.u(1.02), k.v(.72)], [k.u(1.3), k.v(1.3)]], widths), coat.c2!, mix(coat.c2!, coat.o, .22)),
            Layer(limb([[0, -k.v(.9)], [-k.u(.86), -k.v(.92)], [-k.u(1.2), -k.v(.1)], [-k.u(1), k.v(.7)], [-k.u(1.28), k.v(1.24)]], widths), coat.c1!, mix(coat.c1!, coat.o, .22)),
          ],
          2);
    },
    ears: (k) => pointedEars(k, u: .56, v: -.7, a: .19, h: .62, d: .1, inner: pink),
    muzzle: (k) => muzzle(k, .68, .54, .4, const Color(0xFFFDE6F0)),
    eye: const Eye(iris: Color(0xFFA45BC8), lashes: true, u: .46, v: .06, rx: 4.8, ry: 6),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.18), k.v(.56), 1 * k.q, .8 * k.q), const Color(0xFFC98BAA));
      }
    },
    mouth: const MouthStyle(kind: Mouth.smile, v: .76, w: 3.6),
    cheeks: const [.68, .42, 4.2],
    over: _hornAndFringe,
    crown: const [-.5, -.94, .7, -.42],
    tail: (k, x, y, z) {
      final coat = k.k;
      k.pen.outlined(
          coat.o,
          [
            Layer(limb([[x, y], [x - 13 * z, y + 1], [x - 21 * z, y - 9 * z], [x - 26 * z, y - 1 * z]], [6 * z, 11 * z, 10 * z, 2]), coat.c2!, mix(coat.c2!, coat.o, .22)),
            Layer(limb([[x, y - 2], [x - 12 * z, y - 4 * z], [x - 17 * z, y - 16 * z], [x - 24 * z, y - 17 * z]], [6 * z, 9 * z, 8 * z, 2]), coat.c1!, mix(coat.c1!, coat.o, .22)),
          ],
          1.9);
    },
  ),
  PetSpecies.mariposa: Species(
    family: _m,
    faceScale: 1.08,
    coat: const Coat(f: Color(0xFFB7A2F0), c: Color(0xFFFBF0FF), o: Color(0xFF33245E), a: Color(0xFFF789B2), b: Color(0xFFFFD15C)),
    head: HeadShape.bun,
    geo: const {'hy': 49, 'hw': 22.4, 'hh': 19, 'aw': 6.8, 'fw': 6.2, 'mr': 4, 'lw': 8},
    cub: const {'aw': 6.4},
    behind: _butterflyWings,
    nape: antennae,
    marks: (k) => k.pen.fill(mirror(const [[0, -.12], [.3, -.36], [.72, -.3], [.96, .16], [.72, .78], [0, 1.02]], k.u(1), k.v(1)), k.k.c),
    eye: const Eye(iris: Color(0xFFD9558E), lashes: true),
    mouth: const MouthStyle(kind: Mouth.smile, v: .52, w: 3.2),
  ),
  PetSpecies.abeja: Species(
    family: _m,
    faceScale: 1.08,
    coat: const Coat(f: Color(0xFFFDCF49), c: Color(0xFFFFF6D8), o: Color(0xFF422C08), a: Color(0xFF3D2E1B), an: Color(0xFFC98F2C), pa: Color(0xFF4A3823)),
    head: HeadShape.bun,
    geo: const {'hy': 47, 'hw': 24, 'hh': 20, 'ww': 16, 'bw': 14, 'aw': 6.8, 'fw': 6.2, 'mr': 4, 'lw': 8},
    cub: const {'aw': 6.4},
    behind: (k) {
      final c = k.pen, z = lerp(.66, 1, math.min(1, k.g.t)), y = k.g.ty + 5;
      c.alpha = .92;
      for (final l in sides) {
        c.outlined(
            const Color(0xFF5E7C98),
            [
              Layer(oval(50 + l * 21 * z, y + 9 * z, 12 * z, 7.4 * z, l * .5), const Color(0xFFD3E9FA)),
              Layer(oval(50 + l * 25 * z, y - 7 * z, 18 * z, 10 * z, -l * .5), const Color(0xFFE6F4FF), const Color(0xFFC3DEF3)),
            ],
            1.5);
      }
      c.alpha = 1;
    },
    nape: antennae,
    // Las rayas
    fur: (k) {
      for (final d in const [.36, .68, .98]) {
        final y = lerp(k.g.ty, k.g.by, d);
        k.pen.line([30, y - 2, 50, y + 2.6, 70, y - 2], 4.4, k.k.a!);
      }
    },
    belly: (k) {},
    eye: const Eye(iris: Color(0xFFB26A1C)),
    mouth: const MouthStyle(kind: Mouth.smile, v: .52, w: 3.4),
    // El aguijón
    tail: (k, x, y, z) => k.pen.outlined(k.k.o, [Layer(curve([[x + 1, y - 4, 1], [x - 10 * z, y + 2, 1], [x + 1, y + 3, 1]], .1), k.k.a!)], 1.8),
  ),
};

// El cuerno y el flequillo del unicornio
void _hornAndFringe(Ctx k) {
  final c = k.pen, coat = k.k, q = k.q;
  final horn = curve([[-3.6 * q, -k.v(.7), 1], [0, -k.v(1.86), 1], [3.6 * q, -k.v(.7), 1]], .1);
  c.stroke(horn, gold[3], 3.8);
  c.fill(horn, gold[1]);
  c.clipped(horn, () {
    for (final v in const [-.9, -1.14, -1.38, -1.62]) {
      c.line([-5 * q, k.v(v + .1), 5 * q, k.v(v - .06)], 1.4, gold[2]);
    }
  });
  c.outlined(
      coat.o,
      [
        Layer(curve([[-k.u(.06), -k.v(.98), 1], [k.u(.4), -k.v(.92)], [k.u(.62), -k.v(.44), 1], [k.u(.26), -k.v(.52)], [k.u(.02), -k.v(.62)]]), coat.c3!, mix(coat.c3!, coat.o, .2)),
        Layer(curve([[k.u(.08), -k.v(1), 1], [-k.u(.42), -k.v(.96)], [-k.u(.7), -k.v(.36), 1], [-k.u(.3), -k.v(.44)], [k.u(.04), -k.v(.6)]]), coat.c1!, mix(coat.c1!, coat.o, .2)),
      ],
      1.7);
}

void _butterflyWings(Ctx k) {
  final c = k.pen, coat = k.k, a = coat.a!, b = coat.b!;
  final z = lerp(.5, 1, math.min(1, k.g.t)), y = k.g.ty + 5;
  for (final l in sides) {
    double x(num d) => 50 + l * (6 + d * z);
    double py(num d) => y + d * z;
    c.outlined(
        coat.o,
        [
          Layer(curve([[x(0), py(2), 1], [x(14), py(4)], [x(30), py(6)], [x(33), py(18)], [x(20), py(25)], [x(6), py(16)]]), b, mix(b, coat.o, .2)),
          Layer(curve([[x(0), py(4), 1], [x(8), py(-18)], [x(25), py(-36)], [x(40), py(-30)], [x(39), py(-10)], [x(26), py(5)]]), a, mix(a, coat.o, .22)),
        ],
        2);
    c.fill(oval(x(28), py(-20), 7 * z, 8.4 * z, l * .5), const Color(0xFFFFD9E8));
    c.fill(oval(x(28), py(-20), 3.6 * z, 4.6 * z, l * .5), coat.f);
    c.fill(oval(x(22), py(14), 4.6 * z, 4 * z), const Color(0xFFFFF3CE));
    for (final [bx, by] in const [[37.0, -30.0], [39.4, -22.0], [38.6, -14.0]]) {
      c.fill(oval(x(bx - 1.6), py(by), 1.5 * z), const Color(0xFFFFF7FB));
    }
  }
}
