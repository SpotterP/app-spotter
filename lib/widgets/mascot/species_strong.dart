import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'face.dart';
import 'model.dart';
import 'species_parts.dart';
import 'strokes.dart';

// Las Fuertes: hombros anchos, cabeza pequeña, cejas y mandíbula

const _s = PetFamily.strong;

// Ruta de un brazo que pasa de `from` a `to` según crece
List<Offset> _growing(List<Offset> from, List<Offset> to, int l, double t) =>
    [for (var i = 0; i < 3; i++) Offset(50 + l * lerp(from[i].dx, to[i].dx, t), lerp(from[i].dy, to[i].dy, t))];

final Map<PetSpecies, Species> strongPets = {
  PetSpecies.osi: Species(
    family: _s,
    coat: const Coat(f: Color(0xFFC58A55), c: Color(0xFFFBE9D0), o: Color(0xFF4A2C17)),
    head: HeadShape.bear,
    geo: const {'hy': 30.5, 'hw': 20, 'hh': 17.6, 'sw': 25, 'ww': 18.5, 'bw': 17, 'by': 79},
    ears: (k) => roundEars(k, .76, -.74, .34),
    eye: const Eye(rx: 4.1, ry: 4.1, lid: .08, tilt: .06, browTilt: -.1, brow: 2.8, browGap: 2.9, iris: Color(0xFF5E3819), v: -.04),
    muzzle: (k) => muzzle(k, .5, .5, .42),
    snout: (k) => drawNose(k, 4, 3.2, .3),
    mouth: const MouthStyle(kind: Mouth.firm, v: .62, w: 5),
  ),
  PetSpecies.mono: Species(
    family: _s,
    coat: const Coat(f: Color(0xFF5D6676), c: Color(0xFFA9948A), o: Color(0xFF1C2029), ce: Color(0xFF1C2029)),
    head: HeadShape.gorilla,
    geo: const {'hy': 31, 'hw': 18.5, 'hh': 17.6, 'ty': 42, 'nw': 12, 'sw': 29, 'wy': 66, 'ww': 20, 'by': 79, 'bw': 16.5, 'aw': 17.5, 'fw': 16, 'mr': 8.6, 'lw': 14.5},
    ears: (k) => roundEars(k, .98, .02, .22, const Color(0xFFA9948A)),
    route: (k, l, x, y) => [
      Offset(50 + l * x, y),
      Offset(50 + l * lerp(x + 3, x + 9, k.g.t), lerp(k.g.wy - 2, 64, k.g.t)),
      Offset(50 + l * lerp(x + 1, x + 7.4, k.g.t), lerp(k.g.wy + 5, 84, k.g.t)),
    ],
    marks: (k) {
      final c = k.pen;
      final face = mirror(const [[0, -.5], [.46, -.56], [.74, -.16], [.6, .2], [.74, .58], [.46, .98], [0, 1.02]], k.u(1), k.v(1));
      c.fill(face, mix(const Color(0xFFA9948A), k.k.o, .22));
      c.clipped(face, () {
        c.canvas.translate(-1.4, -1.6);
        c.fill(face, const Color(0xFFBBA59A));
      });
    },
    eye: const Eye(u: .33, v: -.1, rx: 3.9, ry: 3.3, lid: .16, tilt: .22, browTilt: .26, brow: 4.6, browLength: 6.4, browGap: 1.5, iris: Color(0xFF6B3A18), lidColor: Color(0xFF8C776D)),
    snout: (k) {
      final q = k.q;
      for (final l in sides) {
        k.pen.fill(oval(l * 2.5 * q, k.v(.28), 1.7 * q, 1.2 * q, l * .5), const Color(0xFF2A2320));
      }
      k.pen.line([-4.6 * q, k.v(.16), 0, k.v(.02), 4.6 * q, k.v(.16)], 1.3 * q, mix(const Color(0xFFA9948A), k.k.o, .55));
    },
    mouth: const MouthStyle(kind: Mouth.firm, v: .62, w: 7),
  ),
  PetSpecies.elefante: Species(
    family: _s,
    faceScale: 1.34,
    coat: const Coat(f: Color(0xFF8FA5C0), c: Color(0xFFDCE6F0), o: Color(0xFF26344A)),
    head: HeadShape.elephant,
    noMuscle: true,
    geo: const {'hy': 32, 'hw': 18.5, 'hh': 18, 'sw': 23.5, 'ww': 20, 'bw': 18.5, 'by': 79, 'lw': 15.5},
    ears: (k) => both((l) {
      Path ear(double z, [double dx = 0]) => curve([
            [l * k.u(.5 + dx), -k.v(.72 * z)],
            [l * k.u(1.15 * z + dx), -k.v(1.06 * z)],
            [l * k.u(1.8 * z + dx * .5), -k.v(.72 * z)],
            [l * k.u(1.96 * z + dx * .4), k.v(.1)],
            [l * k.u(1.62 * z + dx * .5), k.v(.86 * z)],
            [l * k.u(1.16 * z + dx), k.v(.98 * z)],
            [l * k.u(.6 + dx), k.v(.42)],
          ]);
      return [Layer(ear(1), k.k.f, k.k.s), Layer(ear(.76, .16), const Color(0xFFF0B9BE), null, true)];
    }),
    eye: const Eye(u: .5, v: -.14, rx: 3.8, ry: 3.9, lid: .12, tilt: -.06, browTilt: -.04, brow: 2.6, iris: Color(0xFF4B3524), lashes: true),
    mouth: const MouthStyle(kind: Mouth.smile, v: .5, w: 9.4),
    behindMouth: _trunk,
    tail: tail(const [[0, 0], [20, -2], [33, 3], [36, 12]], const [5, 4.4, 4, 3], tuft: const Color(0xFF4E607A)),
  ),
  PetSpecies.dinosaurio: Species(
    family: _s,
    coat: const Coat(f: Color(0xFF62A866), c: Color(0xFFF4E8BC), o: Color(0xFF1C3B22), pu: Color(0xFFF2A23C)),
    head: HeadShape.dino,
    weight: .74,
    belt: 0,
    medal: const Offset(-1, -2),
    geo: const {'hy': 35, 'hw': 21, 'hh': 20, 'ty': 54, 'nw': 12, 'sw': 16.5, 'wy': 68, 'ww': 17, 'by': 80, 'bw': 18.5, 'aw': 7.4, 'fw': 6.6, 'mr': 4.4, 'lw': 17, 'lx': 11, 'fx': 11, 'fh': 5},
    noMuscle: true,
    route: (k, l, x, y) => [Offset(50 + l * (x - 1), y + 2), Offset(50 + l * (x + 7), y + 7), Offset(50 + l * (x + 5.4), y + 13.5)],
    nape: (k) {
      final c = k.pen;
      for (final [u, v, a, r] in const [[-.56, -.86, .3, -.5], [.56, -.86, .3, .5], [0.0, -.96, .36, 0.0]]) {
        c.saved(() {
          c.canvas.translate(k.u(u), k.v(v));
          c.canvas.rotate(r);
          final plate = curve([[-k.u(a), k.v(.3), 1], [-k.u(a * .5), -k.v(.22)], [0, -k.v(.44)], [k.u(a * .5), -k.v(.22)], [k.u(a), k.v(.3), 1]]);
          c.outlined(k.k.o, [Layer(plate, k.k.pu!, mix(k.k.pu!, k.k.o, .28))], 1.9);
        });
      }
    },
    marks: (k) {
      k.pen.fill(mirror(const [[0, .34], [.6, .3], [1.1, .5], [1.1, 1.2], [0, 1.2]], k.u(1), k.v(1)), k.k.c);
      for (final [u, v, r] in const [[-.4, -.62, .1], [.12, -.76, .08], [.46, -.56, .11]]) {
        k.pen.fill(oval(k.u(u), k.v(v), k.u(r)), mix(k.k.f, k.k.o, .3));
      }
    },
    eye: const Eye(u: .5, v: -.2, rx: 4.3, ry: 3.8, lid: .2, tilt: .3, browTilt: .34, brow: 3.4, iris: Color(0xFFD98A1E), slit: true),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.2), k.v(.16), 1.7 * k.q, 1.2 * k.q, l * .5), ink);
      }
    },
    mouth: const MouthStyle(kind: Mouth.jaw, v: .46, w: 13),
    tail: tail(const [[-4, -3], [14, -2], [25, 8], [30, 22]], const [19, 15, 9, 3]),
  ),
  PetSpecies.tigre: Species(
    family: _s,
    coat: const Coat(f: Color(0xFFF29B3C), c: Color(0xFFFFF4E2), o: Color(0xFF42210A), a: Color(0xFF33200F)),
    head: HeadShape.feline,
    geo: const {'hy': 30, 'hw': 19.6, 'hh': 16.8, 'sw': 22.5, 'ww': 13.5, 'bw': 15.5, 'lw': 14.6, 'aw': 13.4, 'fw': 11.6},
    ears: (k) => both((l) => [
          Layer(oval(l * k.u(.74), -k.v(.76), k.u(.31)), k.k.a!),
          Layer(oval(l * k.u(.72), -k.v(.68), k.u(.24)), k.k.f, null, true),
          Layer(oval(l * k.u(.72), -k.v(.66), k.u(.14)), k.k.c, null, true),
        ]),
    marks: (k) {
      final c = k.pen, coat = k.k;
      c.fill(mirror(const [[0, .3], [.4, .2], [.86, .26], [1.2, .5], [1, 1.2], [0, 1.2]], k.u(1), k.v(1)), coat.c);
      for (final l in sides) {
        c.fill(oval(l * k.u(.44), -k.v(.3), k.u(.26), k.v(.17), l * .2), coat.c);
        for (final [a, b, d, e] in const [[1.06, -.12, .72, -.04], [1.08, .2, .74, .2], [1.04, .52, .74, .42]]) {
          c.line([l * k.u(a), k.v(b), l * k.u(d), k.v(e)], 2.1, coat.a!);
        }
        c.line([l * k.u(.26), -k.v(1), l * k.u(.2), -k.v(.62)], 2.3, coat.a!);
      }
      c.line([0, -k.v(1), 0, -k.v(.5)], 2.5, coat.a!);
    },
    muzzle: (k) => whiskerPads(k, .46),
    eye: const Eye(iris: Color(0xFFE3A41C), lid: .2, tilt: .3, browTilt: .32, brow: 2.6, lashes: false),
    snout: (k) => drawNose(k, 3.5, 2.7, .24, const Color(0xFFD9655E)),
    mouth: const MouthStyle(kind: Mouth.firm, v: .56, w: 5.4, fang: true),
    fur: (k) {
      final g = k.g;
      for (final l in sides) {
        for (final y in const [12, 20, 28]) {
          k.pen.line([50 + l * (g.sw + 2), g.ty + y - 1, 50 + l * (g.ww * .72), g.ty + y + 1.6], 2.4, k.k.a!);
        }
      }
    },
    armMark: armStripes,
    tail: tail(const [[0, 0], [20, -2], [34, 6], [35, 25]], const [6.8, 6.6, 6.2, 5.4], rings: const [.52, .66, .8], ringWidth: 3, ringColor: const Color(0xFF33200F), tip: const Color(0xFF33200F), r: 5),
  ),
  PetSpecies.leon: Species(
    family: _s,
    faceScale: 1.14,
    coat: const Coat(f: Color(0xFFEAB65C), c: Color(0xFFFFF0D0), o: Color(0xFF47270D), ce: Color(0xFF6E3518), me: Color(0xFFA9552B)),
    head: HeadShape.feline,
    geo: const {'hy': 33.5, 'hw': 17.6, 'hh': 15.6, 'sw': 24.5},
    cub: const {'hw': 20, 'hh': 17.6},
    nape: (k) {
      final z = lerp(.82, 1, k.g.t);
      const n = 15;
      final mane = <List<num>>[];
      for (var i = 0; i < n * 2; i++) {
        final f = -math.pi / 2 + (i / (n * 2)) * tau;
        final up = math.max(0, -math.sin(f));
        final r = i.isOdd ? 1.36 : 1.68 + up * .16;
        mane.add([math.cos(f) * k.u(r * z), k.v(.1) + math.sin(f) * k.v(r * z * 1.02)]);
      }
      final inner = <List<num>>[for (final [x, y] in mane) [x * .78, k.v(.06) + (y - k.v(.06)) * .78]];
      k.pen.outlined(k.k.o, [Layer(curve(mane, .3), k.k.me!, mix(k.k.me!, k.k.o, .32))], 2, -2, -2.4);
      k.pen.fill(curve(inner, .3), mix(k.k.me!, const Color(0xFFF0A050), .3));
    },
    ears: (k) => roundEars(k, .82, -.7, .25),
    muzzle: (k) => whiskerPads(k, .48),
    eye: const Eye(iris: Color(0xFF7A4A1C), lid: .24, tilt: .16, browTilt: .16, brow: 3.4),
    snout: (k) => drawNose(k, 3.6, 2.8, .24, const Color(0xFF6B3420)),
    mouth: const MouthStyle(kind: Mouth.half, v: .6, w: 5.4),
    crown: const [0, -1.24, .92],
    tail: tail(const [[0, 0], [20, -2], [34, 5], [36, 16]], const [5.4, 5, 4.6, 4], tuft: const Color(0xFFA9552B)),
  ),
  PetSpecies.lobo: Species(
    family: _s,
    faceScale: 1.06,
    coat: const Coat(f: Color(0xFF7D8BA2), c: Color(0xFFEEF3F8), o: Color(0xFF1F2735), a: Color(0xFF59677D)),
    head: HeadShape.wedge,
    geo: const {'hy': 31.5, 'hw': 19, 'hh': 17, 'sw': 24, 'ww': 14},
    ears: (k) => pointedEars(k, u: .56, v: -.56, a: .31, h: 1.08, d: .18, inner: const Color(0xFF59677D), fine: true),
    marks: (k) {
      k.pen.fill(mirror(const [[0, -1.1], [.5, -1.1], [.3, -.6], [.1, -.3], [0, .06]], k.u(1), k.v(1)), k.k.a!);
      k.pen.fill(mirror(const [[0, .04], [.2, .12], [.42, -.06], [.72, -.02], [1.3, .3], [.9, .62], [.45, 1.1], [0, 1.2]], k.u(1), k.v(1)), k.k.c);
    },
    eye: const Eye(iris: Color(0xFF6FC7EC), lid: .24, tilt: .4, browTilt: .42, brow: 2.9, v: -.08),
    snout: (k) => drawNose(k, 3.9, 3, .36),
    mouth: const MouthStyle(kind: Mouth.firm, v: .66, w: 4.8, fang: true),
    // La cicatriz de la ceja
    over: (k) => k.pen.line([-k.u(.62), -k.v(.52), -k.u(.38), k.v(.3)], 1.5 * k.q, const Color(0xFFF7DDD6)),
    front: (k) {
      final y = k.g.ty + 3;
      k.pen.fill(
          curve([[40, y - 3, 1], [60, y - 3, 1], [58, y + 5, 1], [54.4, y + 3.6, 1], [50, y + 10, 1], [45.6, y + 3.6, 1], [42, y + 5, 1]]),
          k.k.c);
    },
    tail: tail(const [[0, 0], [19, -4], [34, 4], [38, 25]], const [7, 15, 18, 3], tip: const Color(0xFFEEF3F8), r: 11),
  ),
  PetSpecies.dragon: Species(
    family: _s,
    faceScale: 1.16,
    coat: const Coat(f: Color(0xFFD54C40), c: Color(0xFFFFE2AE), o: Color(0xFF451012), a: Color(0xFFF2A23C), cu: Color(0xFFFFF0D2)),
    head: HeadShape.bear,
    geo: const {'hy': 34, 'hw': 18.4, 'hh': 16.2, 'ty': 47, 'sw': 22.5, 'ww': 15.5, 'bw': 15.5},
    behind: _dragonWings,
    ears: (k) => both((l) => [
          Layer(curve([[l * k.u(.86), -k.v(.2), 1], [l * k.u(1.34), -k.v(.44), 1], [l * k.u(1.18), -k.v(.1)], [l * k.u(1.44), k.v(.1), 1], [l * k.u(.9), k.v(.3), 1]], .3), k.k.a!, mix(k.k.a!, k.k.o, .24)),
          Layer(limb([[l * k.u(.42), -k.v(.72)], [l * k.u(.8), -k.v(1.2)], [l * k.u(.74), -k.v(1.78)]], [k.u(.38), k.u(.3), 1.4]), k.k.cu!, mix(k.k.cu!, k.k.o, .2)),
        ]),
    marks: (k) {
      for (final [u, v, r] in const [[0.0, -.78, .13], [-.26, -.7, .1], [.26, -.7, .1], [0.0, -.5, .1]]) {
        k.pen.fill(oval(k.u(u), k.v(v), k.u(r), k.v(r * 1.2)), mix(k.k.f, k.k.o, .3));
      }
    },
    muzzle: (k) => muzzle(k, .56, .62, .44),
    snout: (k) {
      for (final l in sides) {
        k.pen.fill(oval(l * 3.2 * k.q, k.v(.36), 1.6 * k.q, 1.2 * k.q, l * .5), k.k.o);
      }
    },
    eye: const Eye(iris: Color(0xFFFFC52A), slit: true, lid: .22, tilt: .38, browTilt: .42, brow: 3.3, v: -.12),
    mouth: const MouthStyle(kind: Mouth.firm, v: .66, w: 6.4, fang: true),
    belly: bellyPlates,
    tail: tail(const [[-3, -3], [17, -6], [33, 0], [40, 12]], const [15, 12, 8, 4.4], arrow: const Color(0xFFF2A23C), turn: -.35),
  ),
  PetSpecies.hipopotamo: Species(
    family: _s,
    coat: const Coat(f: Color(0xFFAB94C8), c: Color(0xFFD3C2E3), o: Color(0xFF36284C)),
    head: HeadShape.hippo,
    geo: const {'hy': 31.5, 'hw': 20.5, 'hh': 18, 'sw': 26, 'wy': 67, 'ww': 24.5, 'by': 80, 'bw': 21.5, 'lw': 17, 'lx': 11, 'aw': 15.4, 'fw': 13.6},
    noMuscle: true,
    belt: 2,
    ears: (k) => roundEars(k, .56, -.94, .18, const Color(0xFFF4B9C4)),
    muzzle: (k) {
      k.pen.fill(oval(0, k.v(.58), k.u(1), k.v(.54)), mix(k.k.c, k.k.o, .16));
      k.pen.fill(oval(-.6, k.v(.55), k.u(.97), k.v(.49)), k.k.c);
      for (final l in sides) {
        k.pen.fill(oval(l * k.u(.34), k.v(.27), 2.1 * k.q, 1.6 * k.q, l * .4), k.k.o);
      }
    },
    eye: const Eye(u: .4, v: -.3, rx: 3.7, ry: 3.4, lid: .26, tilt: .16, browTilt: .16, brow: 3, iris: Color(0xFF5A3A2A)),
    mouth: const MouthStyle(kind: Mouth.firm, v: .7, w: 11.5),
    // Los dos dientes de abajo
    over: (k) {
      if (k.pose.mouth != Mouth.normal && k.pose.mouth != Mouth.straight) return;
      final q = k.q;
      for (final l in sides) {
        final tooth = roundedBox(l * 6.4 * q - 1.8 * q, k.v(.7) - 2.4 * q, 3.6 * q, 4.6 * q, 1.1 * q);
        k.pen.fill(tooth, const Color(0xFFFFF8E6));
        k.pen.stroke(tooth, k.k.o, q);
      }
    },
    tail: tail(const [[0, 0], [9, 2]], const [5, 2]),
  ),
  PetSpecies.canguro: Species(
    family: _s,
    faceScale: 1.2,
    coat: const Coat(f: Color(0xFFD29564), c: Color(0xFFFBE8CE), o: Color(0xFF44240D), ma: Color(0xFFDB4A40)),
    head: HeadShape.equine,
    geo: const {'hy': 34.5, 'hw': 16.4, 'hh': 15.4, 'ty': 50, 'sw': 18.5, 'wy': 65, 'ww': 13, 'by': 79, 'bw': 18.5, 'aw': 10.6, 'fw': 9.4, 'mr': 8.8, 'lw': 18, 'lx': 10.6, 'fx': 13, 'fh': 4.8},
    noWeight: true,
    wrist: .7,
    belt: 0,
    // En guardia, como boxeando
    route: (k, l, x, y) => _growing(
      [Offset(x, y), Offset(k.g.ww + 3.6, k.g.wy), Offset(k.g.ww + 1.4, k.g.wy + 5)],
      [Offset(x, y), Offset(k.g.sw + 9, k.g.wy + 1), Offset(k.g.sw + 1.4, k.g.ty + 6)],
      l,
      math.min(1, k.g.t * 1.2),
    ),
    ears: (k) => pointedEars(k, u: .5, v: -.62, a: .27, h: 1.2, d: .34, inner: const Color(0xFFF5BFA8)),
    muzzle: (k) => muzzle(k, .6, .62, .46),
    eye: const Eye(iris: Color(0xFF7A4420), lid: .14, tilt: .16, browTilt: .14, brow: 2.2, lashes: true, rx: 4.8, ry: 4.6),
    snout: (k) => drawNose(k, 3.2, 2.5, .42),
    mouth: const MouthStyle(kind: Mouth.half, v: .74, w: 4.4),
    crown: const [0, -.9, .82],
    front: _pouch,
    medal: const Offset(0, -1),
    tail: tail(const [[-4, -4], [13, -6], [27, -3], [34, 6]], const [15, 12, 8, 4]),
  ),
};

// La trompa y los colmillos; la trompa sube para celebrar
void _trunk(Ctx k) {
  final c = k.pen, coat = k.k;
  final up = k.pose.mouth == Mouth.open || k.stage == PetStage.champion;
  for (final l in sides) {
    final tusk = limb([[l * k.u(.36), k.v(.5)], [l * k.u(.52), k.v(.95)], [l * k.u(.82), k.v(1.02)]], const [4, 3.4, 1.2]);
    c.outlined(coat.o, [Layer(tusk, const Color(0xFFFFF8E8), const Color(0xFFE2D3B4))], 1.5);
  }
  final pts = up
      ? <List<num>>[[0, -k.v(.04)], [k.u(.06), k.v(.62)], [k.u(.6), k.v(1.12)], [k.u(1.18), k.v(.72)], [k.u(1.06), k.v(.1)]]
      : <List<num>>[[0, -k.v(.04)], [0, k.v(.62)], [-k.u(.04), k.v(1.2)], [-k.u(.5), k.v(1.5)], [-k.u(.86), k.v(1.24)]];
  final widths = [k.u(.5), k.u(.46), k.u(.4), k.u(.34), k.u(.3)];
  c.outlined(coat.o, [Layer(limb(pts, widths), coat.f, coat.s)], 1.9);
  c.fill(oval(0, -k.v(.06), k.u(.3), k.v(.24)), coat.f);
  final line = spline(pts);
  for (final f in const [.3, .44, .58, .72]) {
    final i = (f * (line.length - 1)).round();
    final n = normalAt(line, i) * (thickness(widths, f) * .86);
    c.line([line[i].dx + n.dx, line[i].dy + n.dy, line[i].dx - n.dx, line[i].dy - n.dy], 1.1, mix(coat.f, coat.o, .42));
  }
}

void _dragonWings(Ctx k) {
  final c = k.pen, coat = k.k, a = coat.a!;
  final z = lerp(.5, 1, math.min(1, k.g.t)), y = k.g.ty + 9;
  for (final l in sides) {
    double x(num d) => 50 + l * (8 + d * z);
    double py(num d) => y + d * z;
    final wing = curve([
      [x(0), py(6), 1],
      [x(8), py(-10)],
      [x(27), py(-27), 1],
      [x(38), py(-10)],
      [x(37), py(12), 1],
      [x(29), py(6)],
      [x(24), py(17), 1],
      [x(16), py(10)],
      [x(8), py(18), 1],
    ], .3);
    c.outlined(coat.o, [Layer(wing, a, mix(a, coat.o, .24))], 2);
    for (final [bx, by] in const [[37, 12], [24, 17]]) {
      c.line([x(27), py(-27), x((27 + bx) / 2 - 3), py((by - 27) / 2), x(bx), py(by)], 1.6, mix(a, coat.o, .4));
    }
    c.line([x(0), py(6), x(10), py(-10), x(27), py(-27)], 3.4, coat.f);
  }
}

// La botella y la bolsa del canguro
void _pouch(Ctx k) {
  final c = k.pen, coat = k.k;
  final y = k.g.by - 4, z = lerp(.7, 1, math.min(1, k.g.t));
  if (k.g.t > .4) {
    final bottle = roundedBox(52, y - 15 * z, 6.4 * z, 11 * z, 1.6);
    c.stroke(bottle, dark, 2.6);
    c.fill(bottle, const Color(0xFFC9CED6));
    final cap = roundedBox(51.4, y - 17 * z, 7.6 * z, 4 * z, 1.4);
    c.stroke(cap, dark, 2.6);
    c.fill(cap, const Color(0xFF3A3F49));
  }
  final pouch = curve([[50 - 10.5 * z, y - 6 * z, 1], [50, y - 3.6 * z], [50 + 10.5 * z, y - 6 * z, 1], [50 + 8.6 * z, y + 4 * z], [50, y + 7 * z], [50 - 8.6 * z, y + 4 * z]]);
  c.fill(pouch, mix(coat.c, coat.f, .34));
  c.line([50 - 10.5 * z, y - 6 * z, 50, y - 1.4 * z, 50 + 10.5 * z, y - 6 * z], 1.8, coat.o);
}
