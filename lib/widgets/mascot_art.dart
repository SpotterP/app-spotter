import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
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
          child: CustomPaint(painter: _MascotPainter(widget.species, widget.stage)),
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
};

const _ink = Color(0xFF2A1F1A);
const _blush = Color(0x99FF7F8A);
const _pink = Color(0xFFF2A0A8);
const _metal = Color(0xFF9A9A92);

class _MascotPainter extends CustomPainter {
  final PetSpecies species;
  final PetStage stage;

  _MascotPainter(this.species, this.stage);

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

    _tail(canvas);
    _shape(canvas, _oval(50, baby ? 80 : 74, bodyWidth, baby ? 24 : 36), coat.fur);
    canvas.drawPath(_oval(50, baby ? 83 : 78, bodyWidth * 0.55, baby ? 15 : 23), _fill(coat.cream));
    for (final side in [-1.0, 1.0]) {
      _shape(canvas, _oval(50 + side * (strong ? 15 : 11), 90, 15, 9), coat.fur);
      _shape(canvas, _oval(50 + side * bodyWidth / 2, baby ? 80 : 74, 11, baby ? 13 : 19), coat.fur);
    }

    _ears(canvas, head, radius);
    final headPath = _oval(head.dx, head.dy, radius * 2.1, radius * 1.85);
    _shape(canvas, headPath, coat.fur);
    _face(canvas, head, baby);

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
        break;
      case PetSpecies.zori:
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
    }
  }

  void _ears(Canvas canvas, Offset head, double r) {
    for (final side in [-1.0, 1.0]) {
      if (species == PetSpecies.osi) {
        final center = head + Offset(side * r * 0.74, -r * 0.7);
        _shape(canvas, _oval(center.dx, center.dy, r * 0.68, r * 0.68), coat.fur);
        canvas.drawCircle(center, r * 0.18, _fill(coat.cream));
        continue;
      }
      final tall = species == PetSpecies.zori ? 1.32 : 1.18;
      Path ear(double s) => Path()
        ..moveTo(head.dx + side * r * (0.98 - 0.1 * s), head.dy - r * 0.2)
        ..quadraticBezierTo(head.dx + side * r * (1.0 - 0.06 * s), head.dy - r * (tall - 0.2 * s), head.dx + side * r * (0.82 - 0.1 * s), head.dy - r * (tall - 0.2 * s))
        ..quadraticBezierTo(head.dx + side * r * 0.5, head.dy - r * 1.05, head.dx + side * r * (0.22 + 0.16 * s), head.dy - r * 0.72)
        ..close();
      _shape(canvas, ear(0), coat.fur);
      canvas.drawPath(ear(1), _fill(species == PetSpecies.michi ? _pink : coat.cream));
    }
  }

  void _face(Canvas canvas, Offset head, bool baby) {
    final x = head.dx;
    final y = head.dy;

    switch (species) {
      case PetSpecies.osi:
        canvas.drawPath(_oval(x, y + 12, 24, 18), _fill(coat.cream));
      case PetSpecies.zori:
        final cheeks = Path()
          ..moveTo(x - 27, y + 3)
          ..quadraticBezierTo(x - 10, y + 3, x, y + 11)
          ..quadraticBezierTo(x + 10, y + 3, x + 27, y + 3)
          ..quadraticBezierTo(x + 22, y + 24, x, y + 24)
          ..quadraticBezierTo(x - 22, y + 24, x - 27, y + 3)
          ..close();
        canvas.drawPath(cheeks, _fill(coat.cream));
      case PetSpecies.michi:
        canvas.drawPath(_oval(x, y + 13, 26, 17), _fill(coat.cream));
        for (final side in [-1.0, 1.0]) {
          for (final dy in [10.0, 15.0]) {
            canvas.drawLine(Offset(x + side * 18, y + dy), Offset(x + side * 32, y + dy + (dy - 12.5) * 0.8), _stroke(coat.cream, 1.1));
          }
        }
    }

    final eyeRadius = baby ? 6.2 : 5.0;
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(x + side * 11.5, y + 1);
      // Sobre el pelo gris el ojo necesita un borde claro para verse
      if (species == PetSpecies.michi) canvas.drawCircle(eye, eyeRadius + 1.5, _fill(coat.cream));
      canvas.drawCircle(eye, eyeRadius, _fill(_ink));
      canvas.drawCircle(eye + Offset(eyeRadius * 0.32, -eyeRadius * 0.36), eyeRadius * 0.36, _fill(Colors.white));
      canvas.drawCircle(eye + Offset(-eyeRadius * 0.34, eyeRadius * 0.38), eyeRadius * 0.17, _fill(Colors.white));
      canvas.drawOval(Rect.fromCenter(center: Offset(x + side * 18, y + 10), width: 9, height: 5.5), _fill(_blush));
    }

    final nose = species == PetSpecies.michi ? _pink : _ink;
    canvas.drawPath(_oval(x, y + 8.5, 6, 4.2), _fill(nose));
    if (species == PetSpecies.michi) {
      final mouth = Path()
        ..moveTo(x - 6, y + 12.5)
        ..quadraticBezierTo(x - 3, y + 17, x, y + 12.5)
        ..quadraticBezierTo(x + 3, y + 17, x + 6, y + 12.5);
      canvas.drawPath(mouth, _stroke(_ink, 1.4));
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
    canvas.drawPath(band, _fill(AppColors.spot));
    canvas.drawPath(band, _stroke(AppColors.spotPressed, 1.4));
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
    canvas.drawPath(crown, _fill(AppColors.spot));
    canvas.drawPath(crown, _stroke(const Color(0xFFB38F00), 1.6));
    canvas.drawCircle(Offset(50, base - 1), 2.2, _fill(_pink));
  }

  void _medal(Canvas canvas) {
    final ribbon = Path()
      ..moveTo(40, 67)
      ..lineTo(50, 79)
      ..lineTo(60, 67);
    canvas.drawPath(ribbon, _stroke(const Color(0xFF3A6EA5), 3.2));
    canvas.drawCircle(const Offset(50, 81), 5.5, _fill(AppColors.spot));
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
      Paint()..shader = RadialGradient(colors: [AppColors.spot.withValues(alpha: 0.55), AppColors.spot.withValues(alpha: 0)]).createShader(const Rect.fromLTWH(0, 2, 100, 100)),
    );
    for (final (x, y, r) in [(12.0, 26.0, 6.0), (88.0, 34.0, 5.0), (86.0, 10.0, 3.5), (9.0, 58.0, 3.5)]) {
      final sparkle = Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x, y, x + r, y)
        ..quadraticBezierTo(x, y, x, y + r)
        ..quadraticBezierTo(x, y, x - r, y)
        ..quadraticBezierTo(x, y, x, y - r)
        ..close();
      canvas.drawPath(sparkle, _fill(AppColors.spotPressed));
    }
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.species != species || old.stage != stage;
}
