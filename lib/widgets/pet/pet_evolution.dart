import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../utils/streak_pet.dart';
import '../mascot_art.dart';

// La animación de crecer: la de antes tiembla, un destello y sale la de ahora con los brazos arriba

const evolutionTime = Duration(milliseconds: 2300);
// Cuándo cambia una por la otra, en segundos
const _swap = 1.55;
const _side = 330.0;
const _floor = _side - 26;
const _zoom = 2.7;

class PetEvolutionPainter extends CustomPainter {
  PetEvolutionPainter({required this.clock, required this.species, required this.from, required this.to, required this.still}) : super(repaint: clock);

  final Animation<double> clock;
  final PetSpecies species;
  final PetStage from, to;
  // Con "reducir movimiento": solo el final
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final t = still ? evolutionTime.inMilliseconds / 1000 : clock.value * evolutionTime.inMilliseconds / 1000;
    final grown = t >= _swap, d = t - _swap;
    final tremble = grown ? 0.0 : math.sin(t * t * 7) * .035 * t;
    final bounce = grown && !still ? math.exp(-5 * d) * math.cos(15 * d) * .22 : 0.0;
    final shake = grown ? 0.0 : math.sin(t * 46) * 2.2 * math.min(1, t);

    canvas.save();
    canvas.scale(size.width / _side);
    canvas.drawOval(Rect.fromCenter(center: const Offset(_side / 2, _floor + 2), width: 160, height: 20), Paint()..color = const Color.fromRGBO(18, 17, 13, .16));
    canvas.save();
    canvas.translate(_side / 2 + shake, _floor);
    canvas.scale(_zoom * (1 + tremble + bounce * .7), _zoom * (1 - tremble + bounce));
    canvas.translate(-50, -93);
    paintMascot(
      canvas,
      species: species,
      stage: grown ? to : from,
      pose: grown
          ? const MascotPose(eyes: MascotEyes.happy, mouth: MascotMouth.open, arms: Offset(36, 24), shadow: false, aura: false)
          : const MascotPose(shadow: false, aura: false),
    );
    canvas.restore();

    final light = still ? 0.0 : (grown ? math.max(0.0, 1 - d / .5) : math.min(1.0, math.max(0.0, (t - 1.2) / .35)));
    if (light > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, _side, _side),
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(_side / 2, _floor - 134),
            158,
            [Color.fromRGBO(255, 255, 255, light), Color.fromRGBO(255, 248, 214, light * .8), const Color.fromRGBO(255, 248, 214, 0)],
            const [0, .6, 1],
          ),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PetEvolutionPainter old) => old.species != species || old.from != from || old.to != to || old.still != still;
}
