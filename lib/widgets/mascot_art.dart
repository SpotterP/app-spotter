import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';

// La mascota dibujada a mano con CustomPaint (sin imágenes), sobre una cuadrícula de 100x100
class MascotIllustration extends StatefulWidget {
  final PetSpecies species;
  final PetStage stage;
  final double size;
  // Respira un par de veces al aparecer o al cambiar. Con "reducir movimiento" se queda quieta
  final bool animate;
  final String? semanticLabel;

  const MascotIllustration({super.key, required this.species, required this.stage, this.size = 88, this.animate = true, this.semanticLabel});

  @override
  State<MascotIllustration> createState() => _MascotIllustrationState();
}

class _MascotIllustrationState extends State<MascotIllustration> with SingleTickerProviderStateMixin {
  static const _breaths = 2;
  // Se para sola: menos de 5 segundos de movimiento, así no hace falta un botón para pausarla
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 4400));
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final first = !_controller.isAnimating && _controller.value == 0;
    if (first || reduce != _reduceMotion) {
      _reduceMotion = reduce;
      _play();
    }
  }

  @override
  void didUpdateWidget(MascotIllustration old) {
    super.didUpdateWidget(old);
    if (old.species != widget.species || old.stage != widget.stage || old.animate != widget.animate) _play();
  }

  void _play() {
    if (widget.animate && !_reduceMotion) {
      _controller.forward(from: 0);
    } else {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? '${petSpeciesNames[widget.species]}, ${petNames[widget.stage]}',
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final breath = math.sin(_controller.value * _breaths * math.pi);
            return Transform.scale(scaleY: 1 + 0.035 * breath * breath, alignment: Alignment.bottomCenter, child: child);
          },
          child: CustomPaint(painter: _MascotPainter(widget.species, widget.stage, accent: context.palette.accent, accentPressed: context.palette.accentPressed)),
        ),
      ),
    );
  }
}

class _Coat {
  final Color fur;
  final Color cream;
  final Color line;
  const _Coat(this.fur, this.cream, this.line);
}

const _coats = {
  PetSpecies.osi: _Coat(Color(0xFFC68B59), Color(0xFFFFF3E0), Color(0xFF8A5A34)),
  PetSpecies.zori: _Coat(Color(0xFFE07A5F), Color(0xFFFFF3E0), Color(0xFFA34A34)),
  PetSpecies.michi: _Coat(Color(0xFF6E6A63), Color(0xFFF5F0E6), Color(0xFF45423D)),
  PetSpecies.dragon: _Coat(Color(0xFF5E9E6E), Color(0xFFF2E6C9), Color(0xFF2F623F)),
  PetSpecies.panda: _Coat(Color(0xFFF2EDE3), Color(0xFFFFFFFF), Color(0xFF2E2E2A)),
  PetSpecies.perro: _Coat(Color(0xFFC98B4B), Color(0xFFF7E8C8), Color(0xFF7A4E24)),
  PetSpecies.gato: _Coat(Color(0xFFE9E2D4), Color(0xFFFFFFFF), Color(0xFF6B6459)),
  PetSpecies.tigre: _Coat(Color(0xFFE8993C), Color(0xFFFFF1DA), Color(0xFF8A4A12)),
  PetSpecies.zorro: _Coat(Color(0xFFE07A5F), Color(0xFFFFF3E0), Color(0xFFA34A34)),
  PetSpecies.lobo: _Coat(Color(0xFF7C8797), Color(0xFFE7ECF1), Color(0xFF464E5C)),
  PetSpecies.conejo: _Coat(Color(0xFFEFE8DE), Color(0xFFFFFFFF), Color(0xFF8B8175)),
  PetSpecies.leon: _Coat(Color(0xFFD9A441), Color(0xFFF7E8C8), Color(0xFF8A5A24)),
  PetSpecies.elefante: _Coat(Color(0xFF9AA3AD), Color(0xFFF2EFE9), Color(0xFF5C6672)),
  PetSpecies.jirafa: _Coat(Color(0xFFE8C15A), Color(0xFFFFF1DA), Color(0xFF8A6420)),
  PetSpecies.mono: _Coat(Color(0xFF9A6B4F), Color(0xFFE8CBA8), Color(0xFF5F3F2A)),
  PetSpecies.rana: _Coat(Color(0xFF6FAE5A), Color(0xFFE9F2D8), Color(0xFF3F7A33)),
  PetSpecies.tortuga: _Coat(Color(0xFF6E9E6B), Color(0xFFF2E6C9), Color(0xFF3F5F3C)),
  PetSpecies.buho: _Coat(Color(0xFFA98457), Color(0xFFF5E9D2), Color(0xFF6B4A2E)),
  PetSpecies.pinguino: _Coat(Color(0xFF3C4A5A), Color(0xFFFFFFFF), Color(0xFF232D3A)),
  PetSpecies.ballena: _Coat(Color(0xFF5B8FB8), Color(0xFFF2E6C9), Color(0xFF33608A)),
  PetSpecies.delfin: _Coat(Color(0xFF7FA6C4), Color(0xFFEAF2F7), Color(0xFF4A6E8E)),
  PetSpecies.pulpo: _Coat(Color(0xFFA374C4), Color(0xFFE8D8F2), Color(0xFF6B4A8E)),
  PetSpecies.abeja: _Coat(Color(0xFFF2C53D), Color(0xFFFFF3D0), Color(0xFF8A6A1A)),
  PetSpecies.mariposa: _Coat(Color(0xFF4A4550), Color(0xFFE8E2F0), Color(0xFF2E2A36)),
  PetSpecies.dinosaurio: _Coat(Color(0xFF5E9E6E), Color(0xFFF2E6C9), Color(0xFF2F623F)),
  PetSpecies.unicornio: _Coat(Color(0xFFF7F1E8), Color(0xFFFFFFFF), Color(0xFFB8A898)),
  PetSpecies.koala: _Coat(Color(0xFF9AA3AD), Color(0xFFF2EDE3), Color(0xFF5C6672)),
  PetSpecies.hipopotamo: _Coat(Color(0xFFB39BC8), Color(0xFFE8DCF2), Color(0xFF7A6A8E)),
  PetSpecies.canguro: _Coat(Color(0xFFB9804F), Color(0xFFF2E0C4), Color(0xFF7A4E2A)),
  PetSpecies.erizo: _Coat(Color(0xFFE8DCC4), Color(0xFFFFF6E0), Color(0xFF8A6A4A)),
  PetSpecies.mapache: _Coat(Color(0xFF8D8F96), Color(0xFFE8E6E0), Color(0xFF55565C)),
};

const _ink = Color(0xFF2A1F1A);
const _blush = Color(0x99FF7F8A);
const _pink = Color(0xFFF2A0A8);
const _metal = Color(0xFF9A9A92);
// Marcas propias de algunas especies: panda, rayas de tigre y oreja caída de perro
const _pandaDark = Color(0xFF33322E);
const _pandaEarInner = Color(0xFF4B4A44);
const _tigreStripe = Color(0xFF3B2A1A);
const _perroEar = Color(0xFFA96F35);
// Marcas y piezas de las 20 especies nuevas
const _lionMane = Color(0xFFB26B2E);
const _turtleShell = Color(0xFF8A6A3F);
const _hedgeSpine = Color(0xFF6B4A2F);
const _giraffeSpot = Color(0xFFB07B36);
const _beeStripe = Color(0xFF33322E);
const _beakOrange = Color(0xFFF2A03D);
const _beakLine = Color(0xFFB36B1E);
const _unicornHorn = Color(0xFFFFD012);
const _unicornMane = Color(0xFFF2A0A8);
const _waterBlue = Color(0xFF9FCBE8);
const _koalaNose = Color(0xFF3E3D3A);

class _MascotPainter extends CustomPainter {
  final PetSpecies species;
  final PetStage stage;
  final Color accent;
  final Color accentPressed;

  _MascotPainter(this.species, this.stage, {required this.accent, required this.accentPressed});

  _Coat get coat => _coats[species]!;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    if (stage == PetStage.champion) _aura(canvas);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 94), width: 58, height: 8), _fill(const Color(0x33000000)));
    if (stage == PetStage.egg) {
      _egg(canvas);
    } else {
      _creature(canvas);
    }
    canvas.restore();
  }

  Paint _fill(Color color) => Paint()..color = color;

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas canvas, Path path, Color color, {double width = 1.6}) {
    canvas.drawPath(path, _fill(color));
    canvas.drawPath(path, _stroke(coat.line, width));
  }

  Path _oval(double x, double y, double w, double h) => Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

  void _egg(Canvas canvas) {
    canvas.drawCircle(
      const Offset(50, 56),
      46,
      Paint()..shader = RadialGradient(colors: [coat.fur.withValues(alpha: 0.35), coat.fur.withValues(alpha: 0)]).createShader(const Rect.fromLTWH(4, 10, 92, 92)),
    );
    final egg = Path()
      ..moveTo(50, 12)
      ..cubicTo(70, 12, 83, 44, 83, 62)
      ..cubicTo(83, 83, 68, 93, 50, 93)
      ..cubicTo(32, 93, 17, 83, 17, 62)
      ..cubicTo(17, 44, 30, 12, 50, 12)
      ..close();
    _shape(canvas, egg, coat.cream, width: 2);
    for (final (x, y, r) in [(32.0, 68.0, 6.0), (67.0, 74.0, 7.5), (62.0, 28.0, 4.5), (42.0, 82.0, 3.5), (74.0, 55.0, 3.0), (36.0, 30.0, 2.5)]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 1.7), _fill(coat.fur.withValues(alpha: 0.85)));
    }
    // La rendija por la que se asoma
    final crack = Path()
      ..moveTo(21, 50)
      ..lineTo(31, 43)
      ..lineTo(40, 49)
      ..lineTo(50, 41)
      ..lineTo(60, 49)
      ..lineTo(69, 43)
      ..lineTo(79, 50)
      ..lineTo(68, 60)
      ..lineTo(50, 63)
      ..lineTo(32, 60)
      ..close();
    canvas.drawPath(crack, _fill(_ink));
    canvas.drawPath(crack, _stroke(coat.line, 1.6));
    for (final x in [42.0, 58.0]) {
      canvas.drawCircle(Offset(x, 53), 4.5, _fill(Colors.white));
      canvas.drawCircle(Offset(x, 53.5), 2.8, _fill(_ink));
      canvas.drawCircle(Offset(x + 1.2, 52), 1.1, _fill(Colors.white));
    }
  }

  void _creature(Canvas canvas) {
    final baby = stage == PetStage.baby;
    final strong = stage == PetStage.adult || stage == PetStage.champion;
    final scale = switch (stage) { PetStage.baby => 0.76, PetStage.young => 0.88, PetStage.adult => 0.95, _ => 1.0 };

    canvas.save();
    // Crece desde el suelo
    canvas.translate(50, 93);
    canvas.scale(scale);
    canvas.translate(-50, -93);

    final bodyWidth = baby ? 40.0 : (strong ? 50.0 : 44.0);
    final head = baby ? const Offset(50, 54) : const Offset(50, 44);
    final radius = baby ? 29.0 : 27.0;
    // El panda lleva brazos y piernas negros como las manchas de su pelo
    final limb = species == PetSpecies.panda ? _pandaDark : coat.fur;

    // Las alitas membranosas van detrás del cuerpo, solo en adulto y campeón
    if (species == PetSpecies.dragon && strong) _wings(canvas);
    // Las alas de abeja y mariposa van siempre detrás del cuerpo
    if (species == PetSpecies.abeja) _beeWings(canvas);
    if (species == PetSpecies.mariposa) _butterflyWings(canvas);
    _tail(canvas);
    // Las púas del erizo asoman por detrás del cuerpo
    if (species == PetSpecies.erizo) _spines(canvas);
    _shape(canvas, _oval(50, baby ? 80 : 74, bodyWidth, baby ? 24 : 36), coat.fur);
    canvas.drawPath(_oval(50, baby ? 83 : 78, bodyWidth * 0.55, baby ? 15 : 23), _fill(coat.cream));
    if (species == PetSpecies.tortuga) _shell(canvas); // caparazón con placas
    if (species == PetSpecies.canguro) _pouch(canvas); // bolsa crema
    if (species == PetSpecies.jirafa) _spots(canvas); // manchas marrones
    if (species == PetSpecies.abeja) _stripes(canvas); // rayas negras
    if (species == PetSpecies.pulpo) {
      _tentacles(canvas); // tentáculos en vez de pies y bracitos
    } else {
      for (final side in [-1.0, 1.0]) {
        // El conejo y el canguro tienen pies más grandes; el pingüino, naranjas
        final footWidth = switch (species) { PetSpecies.conejo => 19.0, PetSpecies.canguro => 21.0, _ => 15.0 };
        final footHeight = switch (species) { PetSpecies.conejo => 10.0, PetSpecies.canguro => 11.0, _ => 9.0 };
        final foot = species == PetSpecies.pinguino ? _beakOrange : limb;
        _shape(canvas, _oval(50 + side * (strong ? 15 : 11), 90, footWidth, footHeight), foot);
        _shape(canvas, _oval(50 + side * bodyWidth / 2, baby ? 80 : 74, 11, baby ? 13 : 19), limb);
      }
    }
    if (species == PetSpecies.delfin) _dorsalFin(canvas); // aleta pectoral

    if (species == PetSpecies.leon) _mane(canvas, head, radius); // melena detrás de las orejas
    _ears(canvas, head, radius);
    final headPath = _oval(head.dx, head.dy, radius * 2.1, radius * 1.85);
    _shape(canvas, headPath, coat.fur);
    if (species == PetSpecies.unicornio) {
      _forelock(canvas, head, radius); // melena rosa
      _horn(canvas, head, radius); // cuerno dorado
    }
    _face(canvas, head, baby);
    if (species == PetSpecies.ballena) _spout(canvas, head, radius); // chorro de agua sobre la cabeza

    if (stage == PetStage.young || stage == PetStage.adult) _sweatband(canvas, headPath, head, radius);
    if (stage == PetStage.champion) {
      _crown(canvas, head.dy - radius * 0.92);
      _medal(canvas);
    }
    if (strong) _dumbbell(canvas, Offset(50 + bodyWidth / 2 + 3, 75));
    canvas.restore();
  }

  void _tail(Canvas canvas) {
    switch (species) {
      case PetSpecies.osi:
      case PetSpecies.panda:
      case PetSpecies.rana:
      case PetSpecies.buho:
      case PetSpecies.pinguino:
      case PetSpecies.pulpo:
      case PetSpecies.abeja:
      case PetSpecies.mariposa:
      case PetSpecies.koala:
      case PetSpecies.erizo:
        break; // sin cola visible
      case PetSpecies.zori:
      case PetSpecies.zorro:
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(8, 92, 2, 68, 14, 52)
          ..cubicTo(20, 64, 32, 66, 38, 74)
          ..close();
        _shape(canvas, tail, coat.fur);
        final tip = Path()
          ..moveTo(14, 52)
          ..cubicTo(9, 58, 7, 64, 8, 69)
          ..quadraticBezierTo(15, 64, 20, 63)
          ..quadraticBezierTo(16, 58, 14, 52)
          ..close();
        _shape(canvas, tip, coat.cream, width: 1);
      case PetSpecies.michi:
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(10, 88, 8, 70, 18, 56);
        canvas.drawPath(tail, _stroke(coat.line, 10));
        canvas.drawPath(tail, _stroke(coat.fur, 7.5));
      case PetSpecies.gato: // cola larga
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(6, 90, 0, 62, 14, 44)
          ..cubicTo(17, 53, 25, 63, 38, 76)
          ..close();
        _shape(canvas, tail, coat.fur);
      case PetSpecies.dragon: // gruesa con punta de flecha crema
        final tail = Path()
          ..moveTo(36, 86)
          ..cubicTo(10, 94, 0, 66, 16, 48)
          ..cubicTo(24, 58, 32, 64, 40, 74)
          ..close();
        _shape(canvas, tail, coat.fur);
        final tip = Path()
          ..moveTo(16, 48)
          ..lineTo(5, 53)
          ..lineTo(9, 65)
          ..lineTo(14, 58)
          ..lineTo(22, 62)
          ..close();
        _shape(canvas, tip, coat.cream, width: 1);
      case PetSpecies.perro: // corta y curva
        final tail = Path()
          ..moveTo(34, 84)
          ..quadraticBezierTo(20, 78, 17, 60);
        canvas.drawPath(tail, _stroke(coat.line, 9));
        canvas.drawPath(tail, _stroke(coat.fur, 6.5));
      case PetSpecies.tigre: // poblada con rayas
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(12, 90, 6, 66, 16, 50)
          ..cubicTo(22, 60, 30, 66, 38, 76)
          ..close();
        _shape(canvas, tail, coat.fur);
        for (final (x1, y1, x2, y2) in [(13.0, 74.0, 21.0, 71.0), (9.0, 63.0, 17.0, 60.0), (11.0, 53.0, 19.0, 51.0)]) {
          canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke(_tigreStripe, 3));
        }
      case PetSpecies.lobo: // poblada con punta crema
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(8, 92, 2, 66, 14, 50)
          ..cubicTo(20, 62, 32, 66, 38, 76)
          ..close();
        _shape(canvas, tail, coat.fur);
        final tip = Path()
          ..moveTo(14, 50)
          ..cubicTo(9, 56, 7, 62, 8, 68)
          ..quadraticBezierTo(15, 62, 21, 62)
          ..quadraticBezierTo(17, 56, 14, 50)
          ..close();
        _shape(canvas, tip, coat.cream, width: 1);
      case PetSpecies.conejo: // rabo pompón
        canvas.drawCircle(const Offset(18, 80), 8, _fill(coat.cream));
        canvas.drawCircle(const Offset(18, 80), 8, _stroke(coat.line, 1.6));
      case PetSpecies.leon: // cola con mecha oscura
        final tail = Path()
          ..moveTo(34, 84)
          ..quadraticBezierTo(18, 80, 14, 62);
        canvas.drawPath(tail, _stroke(coat.line, 8));
        canvas.drawPath(tail, _stroke(coat.fur, 5.5));
        canvas.drawCircle(const Offset(14, 60), 5, _fill(_lionMane));
        canvas.drawCircle(const Offset(14, 60), 5, _stroke(const Color(0xFF7A4A1A), 1.2));
      case PetSpecies.elefante: // cola fina con mecha crema
        final tail = Path()
          ..moveTo(34, 84)
          ..quadraticBezierTo(20, 82, 16, 68);
        canvas.drawPath(tail, _stroke(coat.line, 6));
        canvas.drawPath(tail, _stroke(coat.fur, 4));
        final tip = Path()
          ..moveTo(16, 68)
          ..quadraticBezierTo(12, 62, 15, 58)
          ..quadraticBezierTo(19, 62, 18, 67)
          ..close();
        _shape(canvas, tip, coat.cream, width: 1);
      case PetSpecies.jirafa: // cola con mecha marrón
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(12, 90, 6, 66, 16, 50)
          ..cubicTo(22, 60, 30, 66, 38, 76)
          ..close();
        _shape(canvas, tail, coat.fur);
        final tip = Path()
          ..moveTo(16, 50)
          ..cubicTo(11, 56, 9, 62, 10, 68)
          ..quadraticBezierTo(17, 62, 23, 62)
          ..quadraticBezierTo(19, 56, 16, 50)
          ..close();
        _shape(canvas, tip, _giraffeSpot, width: 1);
      case PetSpecies.mono: // cola rizada
        final tail = Path()
          ..moveTo(36, 84)
          ..cubicTo(18, 90, 8, 78, 16, 70)
          ..cubicTo(22, 64, 30, 70, 24, 76);
        canvas.drawPath(tail, _stroke(coat.line, 9));
        canvas.drawPath(tail, _stroke(coat.fur, 6.5));
      case PetSpecies.tortuga: // colita pequeña
      case PetSpecies.hipopotamo: // colita pequeña
        final tail = Path()
          ..moveTo(30, 86)
          ..quadraticBezierTo(22, 88, 20, 82)
          ..quadraticBezierTo(26, 82, 30, 84)
          ..close();
        _shape(canvas, tail, coat.fur, width: 1.4);
      case PetSpecies.ballena: // aleta caudal de dos lóbulos
        _shape(canvas, _oval(26, 84, 18, 8), coat.fur); // pedúnculo
        final upper = Path()
          ..moveTo(20, 84)
          ..quadraticBezierTo(8, 74, 2, 80)
          ..quadraticBezierTo(10, 84, 20, 86)
          ..close();
        _shape(canvas, upper, coat.fur);
        final lower = Path()
          ..moveTo(20, 86)
          ..quadraticBezierTo(8, 94, 2, 90)
          ..quadraticBezierTo(10, 86, 20, 84)
          ..close();
        _shape(canvas, lower, coat.fur);
      case PetSpecies.delfin: // aleta caudal pequeña
        _shape(canvas, _oval(28, 84, 14, 7), coat.fur);
        final upper = Path()
          ..moveTo(22, 84)
          ..quadraticBezierTo(12, 76, 6, 81)
          ..quadraticBezierTo(14, 84, 22, 86)
          ..close();
        _shape(canvas, upper, coat.fur, width: 1.5);
        final lower = Path()
          ..moveTo(22, 86)
          ..quadraticBezierTo(12, 92, 6, 89)
          ..quadraticBezierTo(14, 85, 22, 84)
          ..close();
        _shape(canvas, lower, coat.fur, width: 1.5);
      case PetSpecies.dinosaurio: // cola larga con placas dorsales crema
        final tail = Path()
          ..moveTo(36, 86)
          ..cubicTo(12, 94, 2, 70, 12, 54)
          ..cubicTo(20, 64, 30, 70, 40, 78)
          ..close();
        _shape(canvas, tail, coat.fur);
        for (final (x, y, s) in [(16.0, 76.0, 5.0), (22.0, 68.0, 6.0), (28.0, 62.0, 6.0)]) {
          final plate = Path()
            ..moveTo(x - s, y + s * 0.6)
            ..lineTo(x, y - s)
            ..lineTo(x + s, y + s * 0.6)
            ..close();
          _shape(canvas, plate, coat.cream, width: 1.2);
        }
      case PetSpecies.unicornio: // cola con melena rosa ondeando
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(8, 92, 2, 68, 14, 52)
          ..cubicTo(20, 64, 32, 66, 38, 74)
          ..close();
        _shape(canvas, tail, coat.fur);
        final mane = Path()
          ..moveTo(14, 52)
          ..cubicTo(8, 58, 6, 66, 8, 72)
          ..quadraticBezierTo(16, 64, 24, 64)
          ..quadraticBezierTo(18, 58, 14, 52)
          ..close();
        canvas.drawPath(mane, _fill(_unicornMane));
        canvas.drawPath(mane, _stroke(const Color(0xFFC87880), 1.2));
      case PetSpecies.canguro: // cola gruesa y apoyada
        final tail = Path()
          ..moveTo(34, 86)
          ..quadraticBezierTo(14, 86, 8, 66);
        canvas.drawPath(tail, _stroke(coat.line, 12));
        canvas.drawPath(tail, _stroke(coat.fur, 9));
      case PetSpecies.mapache: // cola con anillos
        final tail = Path()
          ..moveTo(34, 84)
          ..cubicTo(12, 90, 6, 66, 16, 50)
          ..cubicTo(22, 60, 30, 66, 38, 76)
          ..close();
        _shape(canvas, tail, coat.fur);
        for (final (x1, y1, x2, y2) in [(13.0, 74.0, 22.0, 71.0), (9.0, 63.0, 18.0, 60.0), (11.0, 53.0, 20.0, 51.0)]) {
          canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke(_pandaDark, 5));
        }
    }
  }

  // Alitas membranosas del dragón, detrás del cuerpo
  void _wings(Canvas canvas) {
    for (final side in [-1.0, 1.0]) {
      final wing = Path()
        ..moveTo(50 + side * 12, 64)
        ..quadraticBezierTo(50 + side * 46, 30, 50 + side * 40, 64)
        ..quadraticBezierTo(50 + side * 30, 58, 50 + side * 26, 70)
        ..quadraticBezierTo(50 + side * 18, 64, 50 + side * 12, 72)
        ..close();
      _shape(canvas, wing, coat.cream);
    }
  }

  void _ears(Canvas canvas, Offset head, double r) {
    for (final side in [-1.0, 1.0]) {
      if (species == PetSpecies.osi || species == PetSpecies.tigre || species == PetSpecies.leon || species == PetSpecies.mono || species == PetSpecies.mapache) {
        // Oreja redonda con interior crema
        final center = head + Offset(side * r * 0.74, -r * 0.7);
        _shape(canvas, _oval(center.dx, center.dy, r * 0.68, r * 0.68), coat.fur);
        canvas.drawCircle(center, r * 0.18, _fill(coat.cream));
        continue;
      }
      if (species == PetSpecies.panda) {
        // Oreja redonda negra con interior gris oscuro
        final center = head + Offset(side * r * 0.74, -r * 0.7);
        _shape(canvas, _oval(center.dx, center.dy, r * 0.68, r * 0.68), _pandaDark);
        canvas.drawCircle(center, r * 0.16, _fill(_pandaEarInner));
        continue;
      }
      if (species == PetSpecies.perro) {
        // Oreja caída a los lados, girada un poco hacia fuera
        canvas.save();
        canvas.translate(head.dx + side * r * 0.95, head.dy + r * 0.3);
        canvas.rotate(side * 0.2);
        _shape(canvas, _oval(0, 0, r * 0.6, r * 1.04), _perroEar);
        canvas.restore();
        continue;
      }
      if (species == PetSpecies.dragon) {
        // Cuernos crema curvos, en vez de orejas
        final horn = Path()
          ..moveTo(head.dx + side * r * 0.5, head.dy - r * 0.7)
          ..quadraticBezierTo(head.dx + side * r * 1.0, head.dy - r * 1.0, head.dx + side * r * 0.62, head.dy - r * 1.45)
          ..quadraticBezierTo(head.dx + side * r * 0.34, head.dy - r * 1.0, head.dx + side * r * 0.16, head.dy - r * 0.72)
          ..close();
        _shape(canvas, horn, coat.cream);
        continue;
      }
      // Sin orejas (rana, tortuga, pingüino, ballena, delfín, pulpo, dinosaurio, erizo)
      if (species == PetSpecies.rana ||
          species == PetSpecies.tortuga ||
          species == PetSpecies.pinguino ||
          species == PetSpecies.ballena ||
          species == PetSpecies.delfin ||
          species == PetSpecies.pulpo ||
          species == PetSpecies.dinosaurio ||
          species == PetSpecies.erizo) {
        continue;
      }
      if (species == PetSpecies.elefante) {
        // Oreja redonda grande a los lados con interior crema
        canvas.save();
        canvas.translate(head.dx + side * r * 1.12, head.dy + r * 0.05);
        canvas.rotate(side * 0.15);
        _shape(canvas, _oval(0, 0, r * 1.24, r * 1.5), coat.fur);
        canvas.drawPath(_oval(0, 0, r * 0.68, r * 0.9), _fill(coat.cream));
        canvas.restore();
        continue;
      }
      if (species == PetSpecies.jirafa) {
        // Osículos (se dibujan una sola vez) y orejitas a los lados
        if (side == -1) {
          for (final s2 in [-1.0, 1.0]) {
            final stalk = Path()
              ..moveTo(head.dx + s2 * r * 0.35, head.dy - r * 0.8)
              ..lineTo(head.dx + s2 * r * 0.45, head.dy - r * 1.3);
            canvas.drawPath(stalk, _stroke(coat.line, 4.5));
            canvas.drawPath(stalk, _stroke(coat.fur, 2.5));
            final bulb = Offset(head.dx + s2 * r * 0.45, head.dy - r * 1.32);
            canvas.drawCircle(bulb, r * 0.16, _fill(coat.fur));
            canvas.drawCircle(bulb, r * 0.16, _stroke(coat.line, 1.4));
          }
        }
        canvas.save();
        canvas.translate(head.dx + side * r * 0.85, head.dy - r * 0.45);
        canvas.rotate(side * 0.5);
        final ear = _oval(0, 0, r * 0.56, r * 0.32);
        canvas.drawPath(ear, _fill(coat.fur));
        canvas.drawPath(ear, _stroke(coat.line, 1.4));
        canvas.restore();
        continue;
      }
      if (species == PetSpecies.buho) {
        // Orejitas de pluma
        final tuft = Path()
          ..moveTo(head.dx + side * r * 0.35, head.dy - r * 0.85)
          ..lineTo(head.dx + side * r * 0.62, head.dy - r * 1.25)
          ..lineTo(head.dx + side * r * 0.18, head.dy - r * 0.95)
          ..close();
        _shape(canvas, tuft, coat.fur, width: 1.4);
        continue;
      }
      if (species == PetSpecies.abeja || species == PetSpecies.mariposa) {
        // Antenas con bolita
        final antenna = Path()
          ..moveTo(head.dx + side * r * 0.3, head.dy - r * 0.8)
          ..quadraticBezierTo(head.dx + side * r * 0.5, head.dy - r * 1.2, head.dx + side * r * 0.55, head.dy - r * 1.35);
        canvas.drawPath(antenna, _stroke(coat.line, 2));
        canvas.drawCircle(Offset(head.dx + side * r * 0.55, head.dy - r * 1.38), 2.4, _fill(coat.line));
        continue;
      }
      if (species == PetSpecies.koala) {
        // Orejas grandes y peludas con interior crema
        final center = Offset(head.dx + side * r * 1.0, head.dy - r * 0.5);
        canvas.drawCircle(center, r * 0.55, _fill(coat.fur));
        canvas.drawCircle(center, r * 0.55, _stroke(coat.line, 1.6));
        canvas.drawCircle(center, r * 0.28, _fill(coat.cream));
        continue;
      }
      if (species == PetSpecies.hipopotamo) {
        // Orejitas redondas arriba
        final center = Offset(head.dx + side * r * 0.5, head.dy - r * 0.82);
        canvas.drawCircle(center, r * 0.2, _fill(coat.fur));
        canvas.drawCircle(center, r * 0.2, _stroke(coat.line, 1.4));
        canvas.drawCircle(center, r * 0.1, _fill(coat.cream));
        continue;
      }
      // Orejas alargadas y puntiagudas (zori, zorro, michi, gato, lobo, conejo, unicornio, canguro)
      final tall = switch (species) {
        PetSpecies.zori || PetSpecies.zorro => 1.32,
        PetSpecies.michi || PetSpecies.gato => 1.18,
        PetSpecies.lobo => 1.28,
        PetSpecies.unicornio => 1.18,
        PetSpecies.canguro => 1.5,
        _ => 1.55, // conejo: orejas muy largas
      };
      // El interior rosa es para los gato y conejo; el resto, crema
      final inner = (species == PetSpecies.michi || species == PetSpecies.gato || species == PetSpecies.conejo) ? _pink : coat.cream;
      Path ear(double s) => Path()
        ..moveTo(head.dx + side * r * (0.98 - 0.1 * s), head.dy - r * 0.2)
        ..quadraticBezierTo(head.dx + side * r * (1.0 - 0.06 * s), head.dy - r * (tall - 0.2 * s), head.dx + side * r * (0.82 - 0.1 * s), head.dy - r * (tall - 0.2 * s))
        ..quadraticBezierTo(head.dx + side * r * 0.5, head.dy - r * 1.05, head.dx + side * r * (0.22 + 0.16 * s), head.dy - r * 0.72)
        ..close();
      _shape(canvas, ear(0), coat.fur);
      canvas.drawPath(ear(1), _fill(inner));
    }
  }

  void _face(Canvas canvas, Offset head, bool baby) {
    final x = head.dx;
    final y = head.dy;

    // La rana tiene ojos saltones sobre la cabeza y boca ancha, sin nariz
    if (species == PetSpecies.rana) {
      final ey = y - (baby ? 17 : 21);
      for (final side in [-1.0, 1.0]) {
        final ex = x + side * 12;
        canvas.drawCircle(Offset(ex, ey), 8, _fill(coat.fur));
        canvas.drawCircle(Offset(ex, ey), 8, _stroke(coat.line, 1.6));
        canvas.drawCircle(Offset(ex, ey), 5, _fill(Colors.white));
        canvas.drawCircle(Offset(ex, ey + 1), 3, _fill(_ink));
        canvas.drawCircle(Offset(ex + 1, ey - 0.5), 1.1, _fill(Colors.white));
      }
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(_oval(x + side * 3, y + 4, 2, 2.4), _fill(_ink)); // fosas
      }
      final mouth = Path()
        ..moveTo(x - 13, y + 9)
        ..quadraticBezierTo(x, y + 19, x + 13, y + 9);
      canvas.drawPath(mouth, _stroke(_ink, 1.8));
      for (final side in [-1.0, 1.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x + side * 17, y + 8), width: 9, height: 5.5), _fill(_blush));
      }
      return;
    }

    // Hocico, mejillas y marcas según la especie
    switch (species) {
      case PetSpecies.osi:
        canvas.drawPath(_oval(x, y + 12, 24, 18), _fill(coat.cream));
      case PetSpecies.zori:
      case PetSpecies.zorro:
        final cheeks = Path()
          ..moveTo(x - 27, y + 3)
          ..quadraticBezierTo(x - 10, y + 3, x, y + 11)
          ..quadraticBezierTo(x + 10, y + 3, x + 27, y + 3)
          ..quadraticBezierTo(x + 22, y + 24, x, y + 24)
          ..quadraticBezierTo(x - 22, y + 24, x - 27, y + 3)
          ..close();
        canvas.drawPath(cheeks, _fill(coat.cream));
      case PetSpecies.michi:
      case PetSpecies.gato:
        canvas.drawPath(_oval(x, y + 13, 26, 17), _fill(coat.cream));
        for (final side in [-1.0, 1.0]) {
          // Bigotes
          for (final dy in [10.0, 15.0]) {
            canvas.drawLine(Offset(x + side * 18, y + dy), Offset(x + side * 32, y + dy + (dy - 12.5) * 0.8), _stroke(coat.cream, 1.1));
          }
        }
      case PetSpecies.panda:
        canvas.drawPath(_oval(x, y + 12, 24, 17), _fill(coat.cream));
        for (final side in [-1.0, 1.0]) {
          // Parche de ojo negro; los ojos se dibujan encima con borde claro
          canvas.save();
          canvas.translate(x + side * 11.5, y + 1);
          canvas.rotate(side * 0.35);
          canvas.drawPath(_oval(0, 0, 13, 17), _fill(_pandaDark));
          canvas.restore();
        }
      case PetSpecies.perro:
        canvas.drawPath(_oval(x, y + 12.5, 26, 18), _fill(coat.cream));
      case PetSpecies.tigre:
        canvas.drawPath(_oval(x, y + 12, 25, 18), _fill(coat.cream));
        final stripes = <(double, double, double, double)>[
          (x - 7, y - 3, x - 9, y - 11), // frente
          (x, y - 4, x, y - 12),
          (x + 7, y - 3, x + 9, y - 11),
        ];
        for (final side in [-1.0, 1.0]) {
          // Mejillas
          stripes.add((x + side * 18, y + 4, x + side * 24, y + 6));
          stripes.add((x + side * 17, y + 14, x + side * 23, y + 16));
        }
        for (final (x1, y1, x2, y2) in stripes) {
          canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke(_tigreStripe, 2.2));
        }
      case PetSpecies.dragon:
        canvas.drawPath(_oval(x, y + 12, 24, 18), _fill(coat.cream)); // hocico; las fosas van con la nariz
      case PetSpecies.lobo:
        canvas.drawPath(_oval(x, y + 12.5, 24, 20), _fill(coat.cream)); // hocico alargado
      case PetSpecies.jirafa:
        canvas.drawPath(_oval(x, y + 12, 24, 17), _fill(coat.cream)); // hocico claro
      case PetSpecies.mono:
        canvas.drawPath(_oval(x, y + 10.5, 26, 19), _fill(coat.cream)); // cara crema
      case PetSpecies.buho:
        canvas.drawPath(_oval(x, y + 3, 42, 36), _fill(coat.cream)); // disco facial
      case PetSpecies.delfin:
        canvas.drawPath(_oval(x + 15, y + 9, 30, 14), _fill(coat.fur)); // hocico
      case PetSpecies.hipopotamo:
        canvas.drawPath(_oval(x, y + 14, 32, 18), _fill(coat.cream)); // hocico grande
      case PetSpecies.mapache:
        canvas.drawPath(_oval(x, y + 1.5, 36, 15), _fill(_pandaDark)); // antifaz negro
        canvas.drawPath(_oval(x, y + 14, 22, 15), _fill(coat.cream)); // hocico crema
      case PetSpecies.conejo:
      case PetSpecies.leon:
      case PetSpecies.rana:
      case PetSpecies.elefante:
      case PetSpecies.tortuga:
      case PetSpecies.pinguino:
      case PetSpecies.ballena:
      case PetSpecies.pulpo:
      case PetSpecies.abeja:
      case PetSpecies.mariposa:
      case PetSpecies.dinosaurio:
      case PetSpecies.unicornio:
      case PetSpecies.koala:
      case PetSpecies.canguro:
      case PetSpecies.erizo:
        break; // sin marcas en el hocico: hablan la nariz, el pico o la trompa
    }

    final eyeRadius = baby ? 6.2 : (species == PetSpecies.buho ? 6.8 : 5.0);
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(x + side * 11.5, y + 1);
      // Sobre pelo u orejas oscuras el ojo necesita un borde claro para verse
      if (species == PetSpecies.michi || species == PetSpecies.panda || species == PetSpecies.pinguino || species == PetSpecies.mariposa) {
        canvas.drawCircle(eye, eyeRadius + 1.5, _fill(coat.cream));
      }
      canvas.drawCircle(eye, eyeRadius, _fill(_ink));
      canvas.drawCircle(eye + Offset(eyeRadius * 0.32, -eyeRadius * 0.36), eyeRadius * 0.36, _fill(Colors.white));
      canvas.drawCircle(eye + Offset(-eyeRadius * 0.34, eyeRadius * 0.38), eyeRadius * 0.17, _fill(Colors.white));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + side * 18, y + 10), width: 9, height: 5.5), _fill(_blush));
    }

    if (species == PetSpecies.dragon) {
      // Fosas nasales en vez de nariz
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(_oval(x + side * 2.8, y + 9, 2.4, 3.2), _fill(_ink));
      }
    } else if (species == PetSpecies.elefante) {
      // Trompa curvada con arrugas y colmillos crema
      final trunk = Path()
        ..moveTo(x - 4.5, y + 3)
        ..cubicTo(x - 7, y + 14, x - 4, y + 22, x + 5, y + 27)
        ..cubicTo(x + 9, y + 22, x + 7, y + 14, x + 4.5, y + 3)
        ..close();
      _shape(canvas, trunk, coat.fur);
      for (final dy in [10.0, 15.0, 20.0]) {
        final wrinkle = Path()
          ..moveTo(x - 4 + dy * 0.08, y + dy)
          ..quadraticBezierTo(x, y + dy + 2, x + 4 - dy * 0.08, y + dy);
        canvas.drawPath(wrinkle, _stroke(coat.line, 1.1));
      }
      for (final side in [-1.0, 1.0]) {
        final tusk = Path()
          ..moveTo(x + side * 7, y + 12)
          ..quadraticBezierTo(x + side * 12, y + 18, x + side * 8, y + 22)
          ..quadraticBezierTo(x + side * 6, y + 17, x + side * 5.5, y + 12)
          ..close();
        canvas.drawPath(tusk, _fill(const Color(0xFFF7F1E8)));
        canvas.drawPath(tusk, _stroke(coat.line, 1.2));
      }
      return; // sin nariz ni boca por defecto
    } else if (species == PetSpecies.buho || species == PetSpecies.pinguino) {
      // Pico naranja
      final beak = Path()
        ..moveTo(x - 4.5, y + 7)
        ..lineTo(x + 4.5, y + 7)
        ..lineTo(x, y + 16)
        ..close();
      canvas.drawPath(beak, _fill(_beakOrange));
      canvas.drawPath(beak, _stroke(_beakLine, 1.2));
      return;
    } else if (species == PetSpecies.koala) {
      // Nariz grande oscura y boca pequeña
      canvas.drawPath(_oval(x, y + 7, 13, 15), _fill(_koalaNose));
      final mouth = Path()
        ..moveTo(x - 4, y + 18)
        ..quadraticBezierTo(x, y + 21, x + 4, y + 18);
      canvas.drawPath(mouth, _stroke(_ink, 1.5));
      return;
    } else if (species == PetSpecies.hipopotamo) {
      // Fosas nasales y boca ancha
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(_oval(x + side * 6.5, y + 10, 3.4, 4.4), _fill(_ink));
      }
      final mouth = Path()
        ..moveTo(x - 10, y + 17)
        ..quadraticBezierTo(x, y + 22, x + 10, y + 17);
      canvas.drawPath(mouth, _stroke(_ink, 1.5));
      return;
    } else {
      final nose = (species == PetSpecies.michi || species == PetSpecies.gato || species == PetSpecies.conejo)
          ? _pink
          : (species == PetSpecies.erizo ? _hedgeSpine : _ink);
      canvas.drawPath(_oval(x, y + 8.5, 6, 4.2), _fill(nose));
    }

    if (species == PetSpecies.michi || species == PetSpecies.gato) {
      final mouth = Path()
        ..moveTo(x - 6, y + 12.5)
        ..quadraticBezierTo(x - 3, y + 17, x, y + 12.5)
        ..quadraticBezierTo(x + 3, y + 17, x + 6, y + 12.5);
      canvas.drawPath(mouth, _stroke(_ink, 1.4));
    } else if (species == PetSpecies.delfin) {
      // Sonrisa sobre el hocico
      final smile = Path()
        ..moveTo(x + 4, y + 12)
        ..quadraticBezierTo(x + 16, y + 16, x + 26, y + 11);
      canvas.drawPath(smile, _stroke(_ink, 1.5));
    } else if (stage == PetStage.champion) {
      final mouth = Path()
        ..moveTo(x - 6, y + 13)
        ..quadraticBezierTo(x, y + 23, x + 6, y + 13)
        ..close();
      canvas.drawPath(mouth, _fill(_ink));
    } else {
      final mouth = Path()
        ..moveTo(x - 5, y + 13)
        ..quadraticBezierTo(x, y + 17.5, x + 5, y + 13);
      canvas.drawPath(mouth, _stroke(_ink, 1.5));
    }

    if (species == PetSpecies.conejo) {
      // Dos dientes pequeños asomando bajo la boca
      for (final dx in [-5.2, 0.4]) {
        final tooth = RRect.fromRectAndRadius(Rect.fromLTWH(x + dx, y + 14.5, 4.8, 6), const Radius.circular(1.6));
        canvas.drawRRect(tooth, _fill(Colors.white));
        canvas.drawRRect(tooth, _stroke(coat.line, 1.2));
      }
    }
  }

  // Melena del león: anillo de pétalos más oscuros alrededor de la cabeza
  void _mane(Canvas canvas, Offset head, double r) {
    for (var i = 0; i < 12; i++) {
      final a = (i / 12) * math.pi * 2;
      final center = Offset(head.dx + math.cos(a) * r * 1.15, head.dy + math.sin(a) * r * 1.0);
      canvas.drawCircle(center, r * 0.34, _fill(_lionMane));
      canvas.drawCircle(center, r * 0.34, _stroke(const Color(0xFF7A4A1A), 1.3));
    }
  }

  // Caparazón de tortuga: óvalo marrón con placas
  void _shell(Canvas canvas) {
    _shape(canvas, _oval(50, 70, 58, 40), _turtleShell, width: 2);
    const line = Color(0xFF5F4A2A);
    canvas.drawLine(const Offset(50, 51), const Offset(50, 89), _stroke(line, 1.6)); // placa central
    canvas.drawLine(const Offset(22, 70), const Offset(78, 70), _stroke(line, 1.6)); // placa lateral
    final chevron = Path()
      ..moveTo(34, 55)
      ..lineTo(50, 63)
      ..moveTo(66, 55)
      ..lineTo(50, 63);
    canvas.drawPath(chevron, _stroke(line, 1.6)); // chevron superior
  }

  // Púas del erizo: triángulos que asoman por detrás del cuerpo
  void _spines(Canvas canvas) {
    for (var i = 0; i <= 12; i++) {
      final a = math.pi + (i / 12) * math.pi; // mitad superior (y hacia abajo)
      final bx = 50 + math.cos(a) * 20;
      final by = 74 + math.sin(a) * 14;
      final tx = 50 + math.cos(a) * 33;
      final ty = 74 + math.sin(a) * 26;
      final px = -math.sin(a) * 3.5;
      final py = math.cos(a) * 3.5;
      final spine = Path()
        ..moveTo(bx + px, by + py)
        ..lineTo(tx, ty)
        ..lineTo(bx - px, by - py)
        ..close();
      canvas.drawPath(spine, _fill(_hedgeSpine));
      canvas.drawPath(spine, _stroke(const Color(0xFF4A3220), 1));
    }
  }

  // Manchas marrones de la jirafa sobre el cuerpo
  void _spots(Canvas canvas) {
    for (final (x, y, w, h) in [(38.0, 68.0, 9.0, 7.0), (58.0, 72.0, 10.0, 8.0), (44.0, 82.0, 8.0, 6.0), (62.0, 84.0, 7.0, 6.0), (50.0, 62.0, 7.0, 6.0)]) {
      canvas.drawPath(_oval(x, y, w, h), _fill(_giraffeSpot));
    }
  }

  // Rayas negras de la abeja sobre el cuerpo
  void _stripes(Canvas canvas) {
    for (final y in [66.0, 74.0, 82.0]) {
      final stripe = Path()
        ..moveTo(29, y)
        ..quadraticBezierTo(50, y - 5, 71, y);
      canvas.drawPath(stripe, _stroke(_beeStripe, 6));
    }
  }

  // Bolsa crema del canguro
  void _pouch(Canvas canvas) {
    _shape(canvas, _oval(50, 84, 20, 13), coat.cream, width: 1.4);
  }

  // Tentáculos rizados del pulpo (sustituyen a pies y bracitos)
  void _tentacles(Canvas canvas) {
    for (final (x0, dir) in [(32.0, -1.0), (41.0, -1.0), (50.0, 1.0), (59.0, 1.0), (68.0, 1.0)]) {
      Path path() => Path()
        ..moveTo(x0, 82)
        ..quadraticBezierTo(x0 + dir * 7, 89, x0 + dir * 3, 93)
        ..quadraticBezierTo(x0, 96, x0 - dir * 4, 93);
      canvas.drawPath(path(), _stroke(coat.line, 7));
      canvas.drawPath(path(), _stroke(coat.fur, 4.5));
    }
  }

  // Alas translúcidas de la abeja (detrás del cuerpo)
  void _beeWings(Canvas canvas) {
    final fill = const Color(0xFFDCEBFF).withValues(alpha: 0.5);
    final stroke = const Color(0xFFAFCBE8).withValues(alpha: 0.5);
    for (final side in [-1.0, 1.0]) {
      for (final (dx, y, w, h, rot) in [(17.0, 58.0, 28.0, 16.0, 0.5), (14.0, 70.0, 20.0, 12.0, 0.4)]) {
        canvas.save();
        canvas.translate(50 + side * dx, y);
        canvas.rotate(side * rot);
        final wing = _oval(0, 0, w, h);
        canvas.drawPath(wing, _fill(fill));
        canvas.drawPath(wing, _stroke(stroke, 1));
        canvas.restore();
      }
    }
  }

  // Alas de color de la mariposa (detrás del cuerpo)
  void _butterflyWings(Canvas canvas) {
    for (final side in [-1.0, 1.0]) {
      // Ala superior morada
      canvas.save();
      canvas.translate(50 + side * 22, 52);
      canvas.rotate(side * 0.35);
      final upper = _oval(0, 0, 38, 48);
      canvas.drawPath(upper, _fill(const Color(0xFF8E7CE0)));
      canvas.drawPath(upper, _stroke(const Color(0xFF5F4FA8), 1.6));
      canvas.restore();
      // Ala inferior rosa
      canvas.save();
      canvas.translate(50 + side * 18, 80);
      canvas.rotate(side * 0.25);
      final lower = _oval(0, 0, 28, 30);
      canvas.drawPath(lower, _fill(_pink));
      canvas.drawPath(lower, _stroke(const Color(0xFFC87880), 1.6));
      canvas.restore();
      // Ojazuelo del ala
      canvas.drawCircle(Offset(50 + side * 22, 50), 4, _fill(const Color(0xFFF7F1E8)));
    }
  }

  // Chorro de agua de la ballena sobre la cabeza
  void _spout(Canvas canvas, Offset head, double r) {
    final bx = head.dx;
    final by = head.dy - r * 0.9;
    for (final side in [-1.0, 1.0]) {
      final jet = Path()
        ..moveTo(bx + side * 2, by)
        ..quadraticBezierTo(bx + side * 5, by - r * 0.3, bx + side * 4, by - r * 0.5);
      canvas.drawPath(jet, _stroke(_waterBlue, 2.2));
    }
    canvas.drawLine(Offset(bx, by), Offset(bx, by - r * 0.55), _stroke(_waterBlue, 2.2));
    for (final (dx, dy, rr) in [(-4.0, -r * 0.55, 1.9), (4.0, -r * 0.55, 1.9), (0.0, -r * 0.62, 2.3)]) {
      canvas.drawCircle(Offset(bx + dx, by + dy), rr, _fill(_waterBlue));
    }
  }

  // Aleta pectoral del delfín (asoma por debajo de la cabeza)
  void _dorsalFin(Canvas canvas) {
    final fin = Path()
      ..moveTo(66, 70)
      ..quadraticBezierTo(78, 74, 72, 82)
      ..quadraticBezierTo(66, 78, 64, 72)
      ..close();
    _shape(canvas, fin, coat.fur);
  }

  // Cuerno dorado del unicornio con espiral
  void _horn(Canvas canvas, Offset head, double r) {
    final cone = Path()
      ..moveTo(head.dx - 3.5, head.dy - r * 0.62)
      ..lineTo(head.dx + 3.5, head.dy - r * 0.62)
      ..lineTo(head.dx, head.dy - r * 1.45)
      ..close();
    canvas.drawPath(cone, _fill(_unicornHorn));
    canvas.drawPath(cone, _stroke(const Color(0xFFB38F00), 1.4));
    for (final t in [0.3, 0.55, 0.8]) {
      final y = head.dy - r * 0.62 - t * r * 0.83;
      final w = 3.5 * (1 - t);
      canvas.drawLine(Offset(head.dx - w, y), Offset(head.dx + w, y - 2), _stroke(const Color(0xFFB38F00), 1.2));
    }
  }

  // Melena rosa del unicornio sobre la cabeza
  void _forelock(Canvas canvas, Offset head, double r) {
    for (final (dx, rr) in [(-6.0, 5.0), (0.0, 6.0), (6.0, 5.0)]) {
      final center = Offset(head.dx + dx, head.dy - r * 0.8);
      canvas.drawCircle(center, rr, _fill(_unicornMane));
      canvas.drawCircle(center, rr, _stroke(const Color(0xFFC87880), 1.3));
    }
  }

  void _sweatband(Canvas canvas, Path headPath, Offset head, double r) {
    final band = Path()
      ..moveTo(head.dx - r * 1.2, head.dy - r * 0.42)
      ..quadraticBezierTo(head.dx, head.dy - r * 0.72, head.dx + r * 1.2, head.dy - r * 0.42)
      ..lineTo(head.dx + r * 1.2, head.dy - r * 0.18)
      ..quadraticBezierTo(head.dx, head.dy - r * 0.46, head.dx - r * 1.2, head.dy - r * 0.18)
      ..close();
    canvas.save();
    canvas.clipPath(headPath);
    canvas.drawPath(band, _fill(accent));
    canvas.drawPath(band, _stroke(accentPressed, 1.4));
    canvas.restore();
  }

  void _crown(Canvas canvas, double base) {
    final crown = Path()
      ..moveTo(37, base + 5)
      ..lineTo(34, base - 9)
      ..lineTo(43, base - 3)
      ..lineTo(50, base - 13)
      ..lineTo(57, base - 3)
      ..lineTo(66, base - 9)
      ..lineTo(63, base + 5)
      ..close();
    canvas.drawPath(crown, _fill(accent));
    canvas.drawPath(crown, _stroke(const Color(0xFFB38F00), 1.6));
    canvas.drawCircle(Offset(50, base - 1), 2.2, _fill(_pink));
  }

  void _medal(Canvas canvas) {
    final ribbon = Path()
      ..moveTo(40, 67)
      ..lineTo(50, 79)
      ..lineTo(60, 67);
    canvas.drawPath(ribbon, _stroke(const Color(0xFF3A6EA5), 3.2));
    canvas.drawCircle(const Offset(50, 81), 5.5, _fill(accent));
    canvas.drawCircle(const Offset(50, 81), 5.5, _stroke(const Color(0xFFB38F00), 1.4));
  }

  void _dumbbell(Canvas canvas, Offset center) {
    canvas.drawLine(center.translate(-9, 0), center.translate(9, 0), _stroke(_metal, 3.5));
    for (final side in [-1.0, 1.0]) {
      final plate = RRect.fromRectAndRadius(Rect.fromCenter(center: center.translate(side * 9, 0), width: 6, height: 15), const Radius.circular(2.5));
      canvas.drawRRect(plate, _fill(const Color(0xFF5A584E)));
      canvas.drawRRect(plate, _stroke(_metal, 1.2));
    }
    // La patita por delante del mango
    _shape(canvas, _oval(center.dx, center.dy, 9, 9), coat.fur);
  }

  void _aura(Canvas canvas) {
    canvas.drawCircle(
      const Offset(50, 52),
      50,
      Paint()..shader = RadialGradient(colors: [accent.withValues(alpha: 0.55), accent.withValues(alpha: 0)]).createShader(const Rect.fromLTWH(0, 2, 100, 100)),
    );
    for (final (x, y, r) in [(12.0, 26.0, 6.0), (88.0, 34.0, 5.0), (86.0, 10.0, 3.5), (9.0, 58.0, 3.5)]) {
      final sparkle = Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x, y, x + r, y)
        ..quadraticBezierTo(x, y, x, y + r)
        ..quadraticBezierTo(x, y, x - r, y)
        ..quadraticBezierTo(x, y, x, y - r)
        ..close();
      canvas.drawPath(sparkle, _fill(accentPressed));
    }
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.species != species || old.stage != stage || old.accent != accent || old.accentPressed != accentPressed;
}
