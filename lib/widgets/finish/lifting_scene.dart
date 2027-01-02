import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/dumbbell_load.dart';
import '../../utils/streak_pet.dart';
import '../mascot_art.dart';
import 'dumbbell_painter.dart';

// La escena del final: la mascota sujeta la mancuerna, van entrando los discos (cada uno la hunde
// un poco) y al final la sube. Se dibuja sobre un lienzo de 390x318 que se ajusta al hueco

const sceneSize = Size(390, 318);

const _ground = 306.0;
// Cuánto se amplía la mascota, que se dibuja sobre 100x100
const _zoom = 1.78;

class LiftingScene extends StatelessWidget {
  final DumbbellLoad load;
  // El segundo de la animación en el que está
  final double time;
  final PetSpecies species;
  final PetStage stage;

  const LiftingScene({super.key, required this.load, required this.time, required this.species, required this.stage});

  @override
  Widget build(BuildContext context) {
    final accent = context.palette.accent;
    Color shade(double amount) => Color.lerp(accent, Colors.black, amount)!;

    return CustomPaint(
      size: sceneSize,
      painter: _ScenePainter(load: load, time: time, species: species, stage: stage, bar: [shade(.35), shade(.56), shade(.46)]),
    );
  }
}

class _ScenePainter extends CustomPainter {
  final DumbbellLoad load;
  final double time;
  final PetSpecies species;
  final PetStage stage;
  final List<Color> bar;

  _ScenePainter({required this.load, required this.time, required this.species, required this.stage, required this.bar});

  @override
  void paint(Canvas canvas, Size size) {
    final n = load.plates.length;
    final top = n == 0 ? 0.0 : load.plates.first.kg;
    var carried = 0.0;
    var sink = 0.0;
    for (var i = 0; i < n; i++) {
      // Lo que se hunde al caer este disco, con su rebote
      final since = time - plateDelay - (i + .72) * plateStep(n);
      if (since <= 0) continue;
      carried += load.plates[i].kg / load.totalKg;
      sink += (.03 + .05 * load.plates[i].kg / top) * math.exp(-7 * since) * math.cos(26 * since);
    }

    // La subida, con un poco de rebote al llegar arriba
    final s = (time - plateDelay - n * plateStep(n)) / .42;
    final rise = s <= 0 ? 0.0 : (s >= 1 ? 1.0 : 1 + 2.2 * math.pow(s - 1, 3) + 1.2 * math.pow(s - 1, 2));
    final egg = stage == PetStage.egg;
    // El huevo aún no tiene brazos: la lleva encima y al acabar da un salto
    final jump = egg && s > 0 && s < 2 ? math.sin(math.pi * s / 2) * mascotJump(species, stage) : 0.0;
    final scaleY = 1 - .075 * carried * (1 - rise) - sink;
    final scaleX = 1 + .035 * carried * (1 - rise) + sink * .5;
    final (low, high) = mascotBarHeights(species, stage);
    final barHeight = lerpDouble(low, high, rise)!;
    final shake = rise < 1 && carried > .55 ? math.sin(time * 70) * .9 : 0.0;
    final x = size.width / 2;

    // Un destello al subirla, detrás de todo. Se apaga antes de que acabe la animación
    final since = s * .42;
    final light = since > 0 ? math.max(0.0, 1 - since / .5) : 0.0;
    if (light > 0) {
      final flash = Rect.fromCircle(center: Offset(x, _ground - 134), radius: 158);
      canvas.drawCircle(
        flash.center,
        flash.width / 2,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: light),
              const Color(0xFFFFF8D6).withValues(alpha: light * .8),
              const Color(0x00FFF8D6),
            ],
            stops: const [0, .6, 1],
          ).createShader(flash),
      );
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, _ground + 1), width: (62 - jump) * scaleX * 2, height: 16),
      Paint()..color = const Color(0x2912110D),
    );

    // Primero la mancuerna, para que las manos queden por delante
    paintDumbbell(
      canvas,
      DumbbellShape(
        center: Offset(x + shake, _ground - jump - (93 - barHeight) * _zoom * scaleY),
        grip: 78,
        plateHeight: 168,
        room: 104,
        plateWidth: 21,
        thickness: 11,
      ),
      heights: [for (final plate in load.plates) load.plateHeight(plate.kg)],
      plate: darkSteel,
      bar: bar,
      handle: darkSteel,
      knurl: const Color(0x4DFFFFFF),
      shine: const Color(0x6BFFFFFF),
      progress: (i) => plateProgress(i, time, n),
    );

    // La cara: aprieta mientras carga y se alegra al subirla
    final (eyes, mouth) = rise > .5
        ? (MascotEyes.happy, MascotMouth.open)
        : carried > .5
            ? (MascotEyes.closed, MascotMouth.crooked)
            : (MascotEyes.normal, carried > .2 ? MascotMouth.flat : MascotMouth.normal);

    canvas.save();
    canvas.translate(x + shake, _ground - jump);
    canvas.scale(_zoom * scaleX, _zoom * scaleY);
    canvas.translate(-50, -93);
    paintMascot(
      canvas,
      species: species,
      stage: stage,
      pose: MascotPose(eyes: eyes, mouth: mouth, arms: Offset(34, barHeight), shadow: false, aura: false),
    );
    canvas.restore();

    // Las gotas de sudor mientras aguanta
    if (carried > .5 && rise < .4 && !egg) {
      for (var k = 0; k < 3; k++) {
        final z = (time * 2.2 + k * .33) % 1;
        final side = k.isOdd ? 1.0 : -1.0;
        canvas.save();
        canvas.translate(x + side * (46 + z * 26), _ground - 150 * scaleY - 12 * k + z * 26);
        canvas.rotate(side * .5);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 6, height: 9.2),
          Paint()..color = const Color(0xFF3A7ABE).withValues(alpha: .85 * (1 - z)),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.time != time || old.species != species || old.stage != stage || old.load != load || old.bar.first != bar.first;
}
