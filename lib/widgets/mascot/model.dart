import 'dart:ui';

import '../../utils/streak_pet.dart';
import 'strokes.dart';

// Las piezas de una mascota: colores, proporciones de cada familia, gestos y lo que dibuja cada especie

const ink = Color(0xFF1B1512);
const pink = Color(0xFFF59AA8);
const gold = [Color(0xFFFFEB9A), Color(0xFFFFD012), Color(0xFFD9A300), Color(0xFF6B4F00)];

// Cómo está la cara y si tiene los brazos arriba
enum Eyes { normal, lively, sad, tired, happy, closed, squeezed }

enum Mouth { normal, smile, kitty, half, firm, teeth, tongue, open, wide, jaw, flat, straight, sad, twisted, effort }

class Pose {
  const Pose({this.eyes = Eyes.normal, this.mouth = Mouth.normal, this.arms});

  final Eyes eyes;
  final Mouth mouth;
  // Con valor, los dos brazos suben hasta ese punto (x desde el centro, y)
  final Offset? arms;

  @override
  bool operator ==(Object other) => other is Pose && other.eyes == eyes && other.mouth == mouth && other.arms == arms;

  @override
  int get hashCode => Object.hash(eyes, mouth, arms);
}

// f pelo, c claro, o contorno, pa patas; el resto son detalles de cada especie
class Coat {
  const Coat({
    required this.f,
    required this.c,
    required this.o,
    this.a,
    this.pa,
    this.pie,
    this.ce,
    this.me,
    this.ma,
    this.cu,
    this.pu,
    this.ca,
    this.an,
    this.b,
    this.c1,
    this.c2,
    this.c3,
    this.hu,
    this.spot,
  });

  final Color f, c, o;
  final Color? a, pa, pie, ce, me, ma, cu, pu, ca, an, b, c1, c2, c3, hu, spot;

  // La sombra del pelo
  Color get s => mix(f, o, .24);
}

// h: cabeza, t: hombros, w: cintura, b: cadera (alto en y, medio ancho en w), a y f: brazo y antebrazo,
// m: mano, l: pierna, x: separación, p: pie
const _families = <PetFamily, Map<String, double>>{
  PetFamily.cute: {'hy': 45, 'hw': 26, 'hh': 22, 'ty': 63, 'nw': 7, 'sw': 11.5, 'wy': 76, 'ww': 14.5, 'by': 87.5, 'bw': 14.5, 'aw': 8.4, 'fw': 7.6, 'mr': 4.7, 'lw': 9.5, 'lx': 7.2, 'fx': 7.6, 'fh': 4.4},
  PetFamily.bold: {'hy': 38, 'hw': 21.5, 'hh': 18.5, 'ty': 55, 'nw': 6, 'sw': 14, 'wy': 68, 'ww': 12, 'by': 80, 'bw': 12.5, 'aw': 8.2, 'fw': 7.4, 'mr': 4.8, 'lw': 9.6, 'lx': 7, 'fx': 8, 'fh': 4.4},
  PetFamily.strong: {'hy': 29.5, 'hw': 18, 'hh': 16.5, 'ty': 44, 'nw': 9.5, 'sw': 24, 'wy': 65, 'ww': 14.5, 'by': 78, 'bw': 14.5, 'aw': 14.5, 'fw': 12.4, 'mr': 7, 'lw': 14, 'lx': 8.6, 'fx': 9, 'fh': 4.6},
};

const _cub = <String, double>{'hy': 57, 'hw': 23.5, 'hh': 20, 'ty': 72.5, 'nw': 6, 'sw': 10.5, 'wy': 81, 'ww': 12.5, 'by': 88.5, 'bw': 12.5, 'aw': 7.6, 'fw': 7, 'mr': 4.4, 'lw': 8.5, 'lx': 6.4, 'fx': 6.8, 'fh': 4};

const _growth = {PetStage.egg: .58, PetStage.baby: 0.0, PetStage.young: .58, PetStage.adult: 1.0, PetStage.champion: 1.07};

// Las medidas del cuerpo: de cachorro al cuerpo de su familia según la etapa
class Geo {
  Geo(Species species, PetStage stage)
      : t = _growth[stage]!,
        _values = {
          for (final MapEntry(:key, :value) in _families[species.family]!.entries)
            key: lerp(species.cub[key] ?? _cub[key] ?? species.geo[key] ?? value, species.geo[key] ?? value, _growth[stage]!),
        };

  final double t;
  final Map<String, double> _values;

  double get hy => _values['hy']!;
  double get hw => _values['hw']!;
  double get hh => _values['hh']!;
  double get ty => _values['ty']!;
  double get nw => _values['nw']!;
  double get sw => _values['sw']!;
  double get wy => _values['wy']!;
  double get ww => _values['ww']!;
  double get by => _values['by']!;
  double get bw => _values['bw']!;
  double get aw => _values['aw']!;
  double get fw => _values['fw']!;
  double get mr => _values['mr']!;
  double get lw => _values['lw']!;
  double get lx => _values['lx']!;
  double get fx => _values['fx']!;
  double get fh => _values['fh']!;
}

enum HeadShape { bun, round, bear, wedge, feline, gorilla, dino, frog, equine, hippo, elephant, octopus, dolphin, whale }

// La mitad derecha de cada cabeza, en proporción a su ancho y su alto
const headShapes = <HeadShape, Points>{
  HeadShape.bun: [[0, -1], [.56, -.88], [.93, -.34], [1, .3], [.72, .84], [0, 1]],
  HeadShape.round: [[0, -1], [.7, -.74], [1, -.02], [.74, .72], [0, 1]],
  HeadShape.bear: [[0, -1], [.6, -.91], [.93, -.38], [1, .26], [.8, .8], [.38, 1], [0, 1.02]],
  HeadShape.wedge: [[0, -.92], [.5, -.9], [.88, -.42], [1.12, .32, 1], [.8, .5], [.42, .9], [0, 1.05]],
  HeadShape.feline: [[0, -.95], [.55, -.92], [.93, -.4], [1.03, .18], [.88, .66], [.46, .98], [0, 1.02]],
  HeadShape.gorilla: [[0, -1.16], [.4, -1.02], [.78, -.5], [.96, .15], [.86, .74], [.42, 1.03], [0, 1.06]],
  HeadShape.dino: [[0, -.95], [.5, -.92], [.8, -.5], [.86, -.05], [1.02, .3], [1, .78], [.6, 1.04], [0, 1.08]],
  HeadShape.frog: [[0, -.66], [.55, -.72], [.98, -.2], [1.08, .3], [.74, .84], [0, 1]],
  HeadShape.equine: [[0, -1], [.56, -.88], [.86, -.36], [.8, .16], [.78, .66], [.44, 1.06], [0, 1.1]],
  HeadShape.hippo: [[0, -1], [.5, -.94], [.74, -.42], [.94, .1], [1.04, .62], [.66, 1.04], [0, 1.08]],
  HeadShape.elephant: [[0, -1], [.58, -.94], [.93, -.46], [.94, .1], [.7, .62], [.4, .92], [0, .98]],
  HeadShape.octopus: [[0, -1.08], [.62, -.94], [.99, -.3], [.92, .34], [.7, .84], [0, 1]],
  HeadShape.dolphin: [[0, -1], [.6, -.88], [.95, -.3], [.92, .3], [.64, .76], [.36, 1.02], [0, 1.08]],
  HeadShape.whale: [[0, -.96], [.56, -.9], [.94, -.42], [1.06, .14], [.98, .64], [.7, 1], [0, 1.1]],
};

enum EyeKind { big, sharp, ring }

// u y v: posición en la cara; par: párpado; inc: inclinación; ceja: grosor (0, sin ceja)
class Eye {
  const Eye({this.kind, this.u, this.v, this.rx, this.ry, this.iris, this.lid, this.tilt, this.browTilt, this.brow, this.browLength, this.browGap, this.browRaise, this.browArch, this.lidColor, this.line, this.light, this.ring, this.ringColor, this.slit, this.lashes});

  final EyeKind? kind;
  final double? u, v, rx, ry, lid, tilt, browTilt, brow, browLength, browGap, browRaise, browArch, ring;
  final Color? iris, lidColor, line, light, ringColor;
  final bool? slit, lashes;

  // Lo que dice la especie manda sobre lo de su familia
  Eye over(Eye own) => Eye(
        kind: own.kind ?? kind,
        u: own.u ?? u,
        v: own.v ?? v,
        rx: own.rx ?? rx,
        ry: own.ry ?? ry,
        iris: own.iris ?? iris,
        lid: own.lid ?? lid,
        tilt: own.tilt ?? tilt,
        browTilt: own.browTilt ?? browTilt,
        brow: own.brow ?? brow,
        browLength: own.browLength ?? browLength,
        browGap: own.browGap ?? browGap,
        browRaise: own.browRaise ?? browRaise,
        browArch: own.browArch ?? browArch,
        lidColor: own.lidColor ?? lidColor,
        line: own.line ?? line,
        light: own.light ?? light,
        ring: own.ring ?? ring,
        ringColor: own.ringColor ?? ringColor,
        slit: own.slit ?? slit,
        lashes: own.lashes ?? lashes,
      );
}

const familyEyes = {
  PetFamily.cute: Eye(kind: EyeKind.big, u: .47, v: .16, rx: 4.7, ry: 5.9, iris: Color(0xFF8A5A3A)),
  PetFamily.bold: Eye(kind: EyeKind.sharp, u: .44, v: .02, rx: 5.1, ry: 4.6, iris: Color(0xFF7A4A22), lid: .3, tilt: .1, brow: 1.9),
  PetFamily.strong: Eye(kind: EyeKind.sharp, u: .45, v: -.04, rx: 5, ry: 3.9, iris: Color(0xFF8A5420), lid: .22, tilt: .34, brow: 3.2),
};

// La boca de cada cual cuando está bien; con los demás ánimos, el mismo gesto para todas
class MouthStyle {
  const MouthStyle({this.kind, this.u, this.v, this.w, this.width, this.cheerful, this.fang});

  final Mouth? kind, cheerful;
  final double? u, v, w, width;
  final bool? fang;

  MouthStyle over(MouthStyle own) => MouthStyle(kind: own.kind ?? kind, u: own.u ?? u, v: own.v ?? v, w: own.w ?? w, width: own.width ?? width, cheerful: own.cheerful ?? cheerful, fang: own.fang ?? fang);
}

const familyMouths = {
  PetFamily.cute: MouthStyle(kind: Mouth.smile, v: .5, w: 4),
  PetFamily.bold: MouthStyle(kind: Mouth.half, v: .56, w: 5.4),
  PetFamily.strong: MouthStyle(kind: Mouth.firm, v: .62, w: 6),
};

class Beak {
  const Beak(this.v, this.w, this.h);

  final double v, w, h;
}

// Lo que hace falta para dibujar una mascota concreta
class Ctx {
  Ctx(this.pen, this.species, this.stage, this.pose, {this.faceOnly = false}) : g = Geo(species, stage);

  final Pen pen;
  final Species species;
  final PetStage stage;
  final Pose pose;
  final Geo g;
  // Solo la cara, para los avatares
  final bool faceOnly;
  // Agranda los rasgos cuando la cara va sola
  double scale = 1;
  // La forma de la cabeza y la del tronco, para recortar dentro
  late Path head;
  late Path torso;

  Coat get k => species.coat;
  double u(num value) => value * g.hw * scale;
  double v(num value) => value * g.hh * scale;
  double get q => g.hw / 22 * scale;
}

typedef Draw = void Function(Ctx k);
typedef Layers = List<Layer> Function(Ctx k);
typedef Tail = void Function(Ctx k, double x, double y, double z);
typedef Route = List<Offset> Function(Ctx k, int l, double sx, double sy);
typedef ArmMark = void Function(Ctx k, Points route, List<double> widths, int l);

class Species {
  const Species({
    required this.family,
    required this.coat,
    required this.head,
    this.geo = const {},
    this.cub = const {},
    this.faceScale,
    this.eye = const Eye(),
    this.mouth = const MouthStyle(),
    this.beak,
    this.ears,
    this.nape,
    this.marks,
    this.muzzle,
    this.snout,
    this.over,
    this.behindMouth,
    this.behind,
    this.belly,
    this.fur,
    this.front,
    this.neck,
    this.legs,
    this.route,
    this.armMark,
    this.tail,
    this.cheeks = const [],
    this.headband,
    this.crown,
    this.medal = Offset.zero,
    this.weight,
    this.bothWeights = false,
    this.noWeight = false,
    this.noMuscle = false,
    this.belt,
    this.wrist,
    this.wing = false,
  });

  final PetFamily family;
  final Coat coat;
  final HeadShape head;
  final Map<String, double> geo, cub;
  final double? faceScale;
  final Eye eye;
  final MouthStyle mouth;
  final Beak? beak;
  final Layers? ears;
  // nuca, marcas, morro, hocico, sobre, tras la boca, atrás del cuerpo, panza, pelaje y delante
  final Draw? nape, marks, muzzle, snout, over, behindMouth, behind, belly, fur, front;
  final Path Function(Ctx k)? neck;
  final Layers? legs;
  final Route? route;
  final ArmMark? armMark;
  final Tail? tail;
  // Mofletes (u, v, radio), cinta (arriba, abajo, curva) y corona (u, v, tamaño, giro)
  final List<double> cheeks;
  final List<double>? headband, crown;
  final Offset medal;
  final double? weight, wrist;
  final bool bothWeights, noWeight, noMuscle, wing;
  // 0: nunca lleva cinturón; 2: ya lo lleva de atleta
  final int? belt;
}
