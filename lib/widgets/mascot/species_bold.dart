import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'face.dart';
import 'model.dart';
import 'species_parts.dart';
import 'strokes.dart';

// Las de Con carácter: proporción media, párpados, media sonrisa y cada una su gesto

const _c = PetFamily.bold;

final Map<PetSpecies, Species> boldPets = {
  PetSpecies.rana: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF7CC04F), c: Color(0xFFEEF5CC), o: Color(0xFF1F4517)),
    head: HeadShape.frog,
    geo: const {'hy': 45, 'hw': 23.5, 'hh': 17.5, 'ty': 59, 'sw': 13.5, 'wy': 70, 'ww': 13, 'by': 81, 'bw': 14, 'lx': 12, 'lw': 11.5, 'fx': 11, 'fh': 4.2},
    ears: (k) => both((l) => [Layer(oval(l * k.u(.52), -k.v(.7), k.u(.35)), k.k.f, k.k.s)]),
    legs: (k) {
      final g = k.g;
      final z = math.min(1.0, g.t);
      return both((l) => [
            Layer(
                limb([
                  [50 + l * 7, g.by - 5],
                  [50 + l * lerp(11, 23, z), lerp(84, 72, z)],
                  [50 + l * lerp(11, 19.5, z), lerp(86, 80, z)],
                  [50 + l * lerp(9, 14, z), 89],
                ], [g.lw * 1.1, g.lw * 1.25, g.lw * .9, g.lw * .66]),
                k.k.f,
                k.k.s),
            Layer(
                curve([
                  [50 + l * lerp(3, 6, z), 92.6],
                  [50 + l * lerp(9, 13, z), 87],
                  [50 + l * lerp(17, 25, z), 90.4],
                  [50 + l * lerp(17, 26, z), 93.6],
                  [50 + l * lerp(9, 14, z), 93.8],
                ]),
                k.k.f,
                k.k.s),
          ]);
    },
    headband: const [-.62, -.3, .1],
    eye: const Eye(u: .52, v: -.76, rx: 5, ry: 4.8, lid: .36, tilt: 0, browTilt: 0, brow: 0, iris: Color(0xFFD79A1C)),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.09), -k.v(.06), 1 * k.q, .8 * k.q), k.k.o);
      }
    },
    mouth: const MouthStyle(kind: Mouth.wide, v: .22, w: 14),
    cheeks: const [.82, .5, 4],
    crown: const [0, -.72, .62],
  ),
  PetSpecies.zori: Species(
    family: _c,
    coat: const Coat(f: Color(0xFFEA773C), c: Color(0xFFFFF4E6), o: Color(0xFF451A0B), pa: Color(0xFF54301F)),
    head: HeadShape.wedge,
    geo: const {'hw': 21, 'hh': 17.6, 'hy': 39},
    ears: (k) => pointedEars(k, u: .58, v: -.52, a: .35, h: 1.16, d: .2, inner: const Color(0xFF54301F), fine: true),
    marks: jowls,
    eye: const Eye(lid: .4, tilt: .14, browTilt: .1, browRaise: 2.4, brow: 2, iris: Color(0xFF3F9A62), v: -.02),
    snout: (k) => drawNose(k, 2.9, 2.3, .44),
    mouth: const MouthStyle(kind: Mouth.half, v: .68, w: 4.6),
    tail: tail(const [[0, 0], [15, -2], [28, 7], [28, 28]], const [6, 17, 19, 3], tip: const Color(0xFFFFF4E6), r: 11),
  ),
  PetSpecies.michi: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF83838E), c: Color(0xFFECE9E4), o: Color(0xFF212127), a: Color(0xFF55555F)),
    head: HeadShape.feline,
    geo: const {'hw': 22, 'hh': 18},
    ears: (k) {
      final ears = pointedEars(k, u: .6, v: -.56, a: .35, h: .9, d: .14, inner: pink);
      // La izquierda va mellada
      ears[0] = Layer(
          curve([
            [-k.u(.25), -k.v(.76), 1],
            [-k.u(.47), -k.v(1.24)],
            [-k.u(.72), -k.v(1.46), 1],
            [-k.u(.8), -k.v(1.2), 1],
            [-k.u(.74), -k.v(1.1), 1],
            [-k.u(.9), -k.v(.98), 1],
            [-k.u(.95), -k.v(.22), 1],
          ], .3),
          k.k.f,
          k.k.s);
      return ears;
    },
    marks: (k) {
      final c = k.pen, a = k.k.a!;
      for (final l in sides) {
        c.line([l * k.u(.26), -k.v(1), l * k.u(.2), -k.v(.6)], 2.3, a);
        for (final [bx, by, d, e] in const [[1.06, .02, .76, .06], [1.06, .34, .78, .3]]) {
          c.line([l * k.u(bx), k.v(by), l * k.u(d), k.v(e)], 2, a);
        }
      }
      c.line([0, -k.v(1), 0, -k.v(.52)], 2.4, a);
    },
    muzzle: (k) => whiskerPads(k, .5, .84),
    eye: const Eye(lid: .48, tilt: .06, browTilt: .04, brow: 2.5, iris: Color(0xFFCFDA4E), slit: true, browArch: .2),
    snout: (k) => drawNose(k, 2.6, 2, .3, const Color(0xFFEE8391)),
    mouth: const MouthStyle(kind: Mouth.flat, cheerful: Mouth.kitty, v: .56, w: 4.2),
    tail: tail(const [[0, 0], [13, 0], [22, 10], [17, 25]], const [6, 6, 5.8, 4.8], rings: const [.35, .55, .75], ringWidth: 3, ringColor: const Color(0xFF55555F), tip: const Color(0xFF55555F), r: 5),
  ),
  PetSpecies.perro: Species(
    family: _c,
    coat: const Coat(f: Color(0xFFE0AD69), c: Color(0xFFFFF6E6), o: Color(0xFF43260D), a: Color(0xFF93592B)),
    head: HeadShape.round,
    geo: const {'hw': 21, 'hh': 18.6},
    ears: (k) {
      final a = k.k.a!, shade = mix(k.k.a!, k.k.o, .28);
      return [
        Layer(limb([[-k.u(.62), -k.v(.6)], [-k.u(1.12), -k.v(.42)], [-k.u(1.24), k.v(.42)]], [k.u(.42), k.u(.56), k.u(.42)]), a, shade),
        Layer(limb([[k.u(.58), -k.v(.62)], [k.u(.8), -k.v(1.24)], [k.u(1.3), -k.v(1.02)]], [k.u(.46), k.u(.46), k.u(.22)]), a, shade),
      ];
    },
    marks: (k) {
      k.pen.fill(oval(k.u(.5), k.v(0), k.u(.42), k.v(.5), -.2), k.k.a!);
      k.pen.fill(mirror(const [[0, -1.1], [.16, -1.1], [.13, -.3], [.3, .2], [0, .4]], k.u(1), k.v(1)), k.k.c);
    },
    muzzle: (k) => muzzle(k, .5, .52, .44),
    eye: const Eye(kind: EyeKind.big, rx: 3.8, ry: 4.5, lid: 0, tilt: 0, browTilt: -.14, brow: 1.8, browGap: 2.6, iris: Color(0xFF8A5426)),
    snout: (k) => drawNose(k, 4, 3.1, .28),
    mouth: const MouthStyle(kind: Mouth.tongue, v: .58, w: 4.6),
    tail: tail(const [[0, 0], [12, 5], [16, 19]], const [6.4, 5.8, 4]),
  ),
  PetSpecies.buho: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF8F6E52), c: Color(0xFFF4E6CC), o: Color(0xFF2A1A0C), a: Color(0xFF6A4E38), pa: Color(0xFF8F6E52), pie: Color(0xFFF2A03D)),
    head: HeadShape.round,
    geo: const {'hy': 40, 'hw': 22.5, 'hh': 18.6, 'ty': 57, 'nw': 13, 'sw': 16.5, 'wy': 71, 'ww': 17.5, 'by': 85, 'bw': 14.5, 'aw': 9, 'lw': 7, 'lx': 6.6, 'fx': 7.4, 'fh': 3.8},
    cub: const {'nw': 9},
    wing: true,
    ears: (k) => pointedEars(k, u: .66, v: -.44, a: .3, h: .92, d: .3, inner: const Color(0xFF6A4E38), fine: true),
    marks: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.4), k.v(.04), k.u(.5), k.v(.58)), k.k.c);
      }
      k.pen.fill(mirror(const [[0, -1.1], [.34, -1.1], [.2, -.56], [0, -.02]], k.u(1), k.v(1)), k.k.a!);
    },
    eye: const Eye(kind: EyeKind.ring, u: .4, v: .02, rx: 6, ry: 6, lid: .14, tilt: .26, browTilt: .4, brow: 3.2, browLength: 6.6, browGap: .4, iris: Color(0xFFFFC52A), lidColor: Color(0xFF6A4E38)),
    beak: const Beak(.4, 3.4, 3.6),
    belly: (k) {
      final g = k.g;
      k.pen.fill(oval(50, g.wy + 3, g.ww * .7, (g.by - g.ty) * .5), k.k.c);
      for (final [x, y] in const [[-6, -4], [0, -4], [6, -4], [-3, 1], [3, 1], [-6, 6], [0, 6], [6, 6], [-3, 11], [3, 11]]) {
        k.pen.line([50 + x - 1.8, g.wy + y - 1, 50 + x, g.wy + y + 1.6, 50 + x + 1.8, g.wy + y - 1], 1.3, const Color(0xFFC39C70));
      }
    },
  ),
  PetSpecies.erizo: Species(
    family: _c,
    faceScale: 1.2,
    coat: const Coat(f: Color(0xFFF5DDBC), c: Color(0xFFFFF7E8), o: Color(0xFF2F1E17), a: Color(0xFF7A5341)),
    head: HeadShape.wedge,
    geo: const {'hy': 42, 'hw': 18.6, 'hh': 16.4, 'ty': 57},
    cub: const {'hy': 60, 'hw': 20, 'hh': 17},
    nape: (k) {
      Path spikes(int n, double r0, double r1, double z) {
        final pts = <List<num>>[];
        for (var i = 0; i <= n * 2; i++) {
          final f = math.pi * 1.13 * (i / (n * 2)) - math.pi * 1.065;
          final up = math.max(0, -math.sin(f));
          final r = i.isOdd ? (r1 + up * .42) * z : r0;
          pts.add([math.cos(f) * k.u(r), k.v(.12) + math.sin(f) * k.v(r * 1.02), 1]);
        }
        pts.add([0, k.v(.7)]);
        return curve(pts);
      }

      k.pen.outlined(k.k.o, [Layer(spikes(9, 1.12, 1.56, 1), k.k.a!, mix(k.k.a!, k.k.o, .34))], 2);
      k.pen.fill(spikes(8, .9, 1.3, .96), mix(k.k.a!, const Color(0xFFE8B98A), .3));
    },
    behind: (k) {
      final g = k.g;
      final pts = <List<num>>[];
      const n = 9;
      for (var i = 0; i <= n * 2; i++) {
        final f = math.pi * (i / (n * 2)) * 1.3 - math.pi * .15;
        final r = i.isOdd ? 1.62 : 1.16;
        pts.add([50 + math.cos(f) * g.sw * r, lerp(g.ty, g.by, .5) + math.sin(f) * (g.by - g.ty) * .52 * r * .9, 1]);
      }
      pts.add([50, g.ty]);
      k.pen.outlined(k.k.o, [Layer(curve(pts), k.k.a!, mix(k.k.a!, k.k.o, .34))], 2);
    },
    ears: (k) => roundEars(k, .84, -.46, .22, const Color(0xFFF2B5A0)),
    marks: (k) => k.pen.fill(oval(0, k.v(.66), k.u(.7), k.v(.5)), k.k.c),
    eye: const Eye(lid: .34, tilt: .24, browTilt: .26, brow: 2.4, iris: Color(0xFF5B4AA8), v: -.02),
    snout: (k) => drawNose(k, 3.3, 2.8, .36),
    mouth: const MouthStyle(kind: Mouth.half, v: .68, w: 4.6, fang: true),
    // El pendiente
    over: (k) {
      for (final (w, color) in const [(3.0, dark), (1.5, Color(0xFFD7DBE1))]) {
        k.pen.stroke(oval(k.u(.99), -k.v(.26), 2.3), color, w);
      }
    },
    crown: const [0, -1.06, .9],
  ),
  PetSpecies.pulpo: Species(
    family: _c,
    coat: const Coat(f: Color(0xFFAE72D4), c: Color(0xFFEFD9FA), o: Color(0xFF371651)),
    head: HeadShape.octopus,
    geo: const {'hy': 40, 'hw': 23.5, 'hh': 21.5, 'ty': 60, 'nw': 13, 'sw': 14, 'wy': 70, 'ww': 13, 'by': 79, 'bw': 13, 'aw': 8.6, 'fw': 5.6, 'mr': 3.4},
    cub: const {'nw': 9},
    bothWeights: true,
    weight: .72,
    legs: (k) {
      final y = k.g.by - 6, z = lerp(.72, 1, math.min(1, k.g.t));
      return [
        for (final (l, d, a) in const [(-1, 30, 6), (1, 30, 6), (-1, 18, 0), (1, 18, 0), (-1, 6, -1), (1, 6, -1)])
          Layer(
              limb([
                [50 + l * d * .3, y],
                [50 + l * d * .78 * z, lerp(y, 90, .66)],
                [50 + l * d * z, 90.4 - a * .2],
                [50 + l * (d + 5) * z, 87.6 - a],
              ], const [9, 8.6, 6.4, 2.6]),
              k.k.f,
              k.k.s),
      ];
    },
    belly: (k) {},
    // Las ventosas
    front: (k) {
      final z = lerp(.72, 1, math.min(1, k.g.t));
      for (final l in sides) {
        for (final [x, y, r] in const [[24.0, 88.0, 1.4], [28.0, 88.6, 1.1], [15.0, 89.4, 1.4], [19.0, 90.0, 1.1]]) {
          k.pen.fill(oval(50 + l * x * z, y, r, r * .8), k.k.c);
        }
      }
    },
    marks: (k) {
      for (final [u, v, r] in const [[.5, -.68, .13], [.72, -.4, .09], [.3, -.86, .07]]) {
        k.pen.fill(oval(k.u(u), k.v(v), k.u(r)), mix(k.k.f, k.k.c, .5));
      }
    },
    eye: const Eye(lid: .28, tilt: -.04, browTilt: -.04, browRaise: 2.2, brow: 2, iris: Color(0xFFF0B429), v: .12, u: .4),
    mouth: const MouthStyle(kind: Mouth.half, v: .58, w: 5),
  ),
  PetSpecies.tortuga: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF97C675), c: Color(0xFFF8EFCB), o: Color(0xFF1F3B19), ce: Color(0xFFFFFDF4), ca: Color(0xFFA9743D)),
    head: HeadShape.round,
    geo: const {'hy': 35, 'hw': 18.6, 'hh': 16.4, 'ty': 57, 'sw': 13.5, 'wy': 70, 'ww': 14, 'by': 82, 'bw': 14, 'lw': 11, 'lx': 8.6},
    behind: _shell,
    neck: (k) => limb([[50, k.g.ty + 5], [50, k.g.hy + k.g.hh * .4]], const [14, 12]),
    belly: (k) {
      final c = k.pen, g = k.g;
      c.fill(oval(50, lerp(g.ty, g.by, .56), g.ww * .8, (g.by - g.ty) * .52), k.k.c);
      final y = lerp(g.ty, g.by, .5);
      const line = Color(0xFFD2BE86);
      c.line([50, g.ty, 50, g.by + 3], 1.3, line);
      for (final d in const [-5, 3, 10]) {
        c.line([50 - g.ww, y + d, 50 + g.ww, y + d], 1.3, line);
      }
    },
    eye: const Eye(lid: .46, tilt: -.1, browTilt: -.34, brow: 3.2, browLength: 5.8, browGap: 1.6, iris: Color(0xFF6B4520), v: .02),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * 1.6 * k.q, k.v(.26), .8 * k.q), k.k.o);
      }
    },
    mouth: const MouthStyle(kind: Mouth.smile, v: .46, w: 5.4),
    // La perilla
    over: (k) {
      if (k.g.t <= .4) return;
      final beard = curve([[-k.u(.24), k.v(.84), 1], [k.u(.24), k.v(.84), 1], [k.u(.16), k.v(1.2)], [0, k.v(1.5), 1], [-k.u(.16), k.v(1.2)]]);
      k.pen.stroke(beard, k.k.o, 2.6);
      k.pen.fill(beard, const Color(0xFFFFFDF4));
    },
    medal: const Offset(0, 4),
    tail: tail(const [[0, -4], [9, -6]], const [5, 1.6]),
  ),
  PetSpecies.delfin: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF62B4E2), c: Color(0xFFEEF8FD), o: Color(0xFF0F3A57)),
    head: HeadShape.dolphin,
    geo: const {'hy': 38, 'hw': 21, 'hh': 19.4, 'ty': 57, 'nw': 13, 'sw': 15.5, 'wy': 70, 'ww': 13.5, 'by': 86, 'bw': 8, 'aw': 8.6},
    cub: const {'nw': 9},
    wing: true,
    nape: (k) => k.pen.outlined(
        k.k.o,
        [Layer(curve([[-k.u(.3), -k.v(.7), 1], [-k.u(.06), -k.v(1.14)], [k.u(.3), -k.v(1.62), 1], [k.u(.34), -k.v(1.2)], [k.u(.46), -k.v(.7), 1]]), k.k.f, k.k.s)],
        2),
    legs: finLegs,
    marks: (k) => k.pen.fill(mirror(const [[0, .34], [.5, .3], [1.2, .52], [1, 1.3], [0, 1.3]], k.u(1), k.v(1)), k.k.c),
    eye: const Eye(kind: EyeKind.big, u: .54, v: -.06, rx: 3.8, ry: 4.7, lid: 0, tilt: 0, browTilt: -.18, brow: 1.8, browGap: 2.8, iris: Color(0xFF2F7FB0)),
    muzzle: (k) {
      final c = k.pen, f = k.k.f;
      c.outlined(mix(f, k.k.o, .42), [Layer(oval(0, k.v(.42), k.u(.46), k.v(.3)), mix(f, white, .3), mix(f, white, .08))], 1);
      c.fill(oval(-k.u(.12), k.v(.24), k.u(.16), k.v(.07), -.15), const Color.fromRGBO(255, 255, 255, .6));
    },
    mouth: const MouthStyle(kind: Mouth.wide, v: .52, w: 10.4),
    crown: const [-.2, -.94, .92, -.12],
  ),
  PetSpecies.mapache: Species(
    family: _c,
    coat: const Coat(f: Color(0xFF9C9FAB), c: Color(0xFFF4F3F0), o: Color(0xFF1F2128), a: Color(0xFF3A3C47), pa: Color(0xFF4B4D59)),
    head: HeadShape.wedge,
    geo: const {'hw': 21, 'hh': 17.8},
    ears: (k) => both((l) => [
          Layer(oval(l * k.u(.68), -k.v(.8), k.u(.32)), k.k.a!),
          Layer(oval(l * k.u(.68), -k.v(.76), k.u(.19)), k.k.c, null, true),
        ]),
    marks: (k) {
      k.pen.fill(mirror(const [[0, -.2], [.28, -.44], [.74, -.46], [1.3, -.1], [1.2, .6], [.5, 1.2], [0, 1.2]], k.u(1), k.v(1)), k.k.c);
      k.pen.fill(mirror(const [[0, -.04], [.24, -.22], [.66, -.28], [1.02, .06], [.96, .4], [.56, .42], [.28, .26], [0, .18]], k.u(1), k.v(1)), k.k.a!);
      k.pen.fill(mirror(const [[0, -1.1], [.12, -1.1], [.09, -.2], [.14, .3], [0, .4]], k.u(1), k.v(1)), k.k.a!);
    },
    muzzle: (k) => muzzle(k, .58, .36, .34, const Color(0xFFF4F3F0)),
    eye: const Eye(lid: .32, tilt: .2, browTilt: .18, browRaise: 2.2, brow: 2.1, browGap: 4.2, iris: Color(0xFFC98F2E), light: Color(0xFFF4F3F0), lidColor: Color(0xFF2A2C35), v: .06),
    snout: (k) => drawNose(k, 3, 2.4, .4),
    mouth: const MouthStyle(kind: Mouth.half, v: .68, w: 4.4, fang: true),
    tail: tail(const [[0, 0], [15, -2], [27, 7], [27, 27]], const [7, 14, 16, 7], rings: const [.22, .44, .66, .9], ringWidth: 5, ringColor: const Color(0xFF3A3C47)),
  ),
  PetSpecies.ballena: Species(
    family: _c,
    faceScale: 1.04,
    coat: const Coat(f: Color(0xFF5089C4), c: Color(0xFFE8F2FB), o: Color(0xFF0F2C4A)),
    head: HeadShape.whale,
    geo: const {'hy': 47, 'hw': 27, 'hh': 22.5, 'ty': 62, 'nw': 17, 'sw': 20, 'wy': 76, 'ww': 21, 'by': 89, 'bw': 16, 'aw': 9.4},
    cub: const {'hy': 60, 'nw': 12},
    wing: true,
    legs: (k) => [],
    marks: (k) {
      k.pen.fill(mirror(const [[0, .26], [.6, .18], [1.2, -.04], [1.2, 1.3], [0, 1.3]], k.u(1), k.v(1)), k.k.c);
      for (final u in const [-.66, -.4, -.14, .14, .4, .66]) {
        k.pen.line([k.u(u), k.v(.52), k.u(u * .94), k.v(1.2)], 1.3, const Color(0xFFA9C6E2));
      }
    },
    belly: (k) {
      final g = k.g;
      k.pen.fill(oval(50, g.wy, g.ww * .84, g.by - g.wy + 1), k.k.c);
      for (final u in const [-.6, -.36, -.12, .12, .36, .6]) {
        k.pen.line([50 + u * g.ww, g.ty, 50 + u * g.ww * .8, g.by + 4], 1.3, const Color(0xFFA9C6E2));
      }
    },
    eye: const Eye(kind: EyeKind.big, u: .62, v: -.14, rx: 3.3, ry: 3.9, lid: .26, tilt: -.06, browTilt: -.2, brow: 1.8, iris: Color(0xFF2C5E92)),
    mouth: const MouthStyle(kind: Mouth.wide, v: .1, w: 14.6),
    cheeks: const [.84, .14, 3.4],
    over: _spout,
    crown: const [-.5, -.86, .8, -.4],
    medal: const Offset(0, 9),
    tail: tail(const [[-2, -2], [16, -2], [29, 6], [33, 17]], const [15, 11, 7, 5], fin: true),
  ),
};

// El caparazón
void _shell(Ctx k) {
  final c = k.pen, coat = k.k, g = k.g;
  final grown = math.min(1.0, g.t);
  final y = lerp(g.ty, g.by, .46), rx = lerp(20, 30, grown), ry = lerp(15, 22.5, grown);
  final ca = coat.ca!;
  c.outlined(coat.o, [Layer(oval(50, y, rx, ry), mix(ca, const Color(0xFFF0C27A), .45), mix(ca, coat.o, .12))], 2);
  final inner = oval(50, y, rx - 3.4, ry - 3.4);
  c.fill(inner, ca);
  c.clipped(inner, () {
    for (final l in sides) {
      for (final d in const [-.62, -.05, .5]) {
        final bend = d < -.3 ? -.3 : (d > .3 ? .3 : 0.0);
        c.line([50 + l * rx * .5, y + ry * d, 50 + l * rx, y + ry * (d + bend)], 1.8, mix(ca, coat.o, .45));
      }
    }
  });
}

// El chorro de la ballena
void _spout(Ctx k) {
  final c = k.pen, y = -k.v(.98);
  const edge = Color(0xFF0F2C4A), water = Color(0xFFA6DCF7);
  for (final l in sides) {
    c.line([0, y, l * 2, y - 8, l * 8, y - 8.6], 4.6, edge);
    c.line([0, y, l * 2, y - 8, l * 8, y - 8.6], 2.6, water);
    for (final (w, color) in const [(3.0, edge), (2.0, water)]) {
      c.fill(oval(l * 9.4, y - 5.4, w, w * 1.2), color);
    }
  }
}
