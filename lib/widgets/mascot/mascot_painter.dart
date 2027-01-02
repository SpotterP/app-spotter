import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../utils/streak_pet.dart';
import 'body.dart';
import 'face_frames.dart';
import 'model.dart';
import 'species.dart';
import 'strokes.dart';

// La puerta de entrada al dibujo: la mascota entera, la cara sola y las medidas para animarla

enum MascotEyes { sad, tired, normal, lively, happy, closed }

enum MascotMouth { sad, crooked, flat, normal, open }

const _eyes = {
  MascotEyes.sad: Eyes.sad,
  MascotEyes.tired: Eyes.tired,
  MascotEyes.normal: Eyes.normal,
  MascotEyes.lively: Eyes.lively,
  MascotEyes.happy: Eyes.happy,
  MascotEyes.closed: Eyes.closed,
};

const _mouths = {
  MascotMouth.sad: Mouth.sad,
  MascotMouth.crooked: Mouth.twisted,
  MascotMouth.flat: Mouth.straight,
  MascotMouth.normal: Mouth.normal,
  MascotMouth.open: Mouth.open,
};

class MascotPose {
  const MascotPose({this.eyes, this.mouth, this.arms, this.shadow = true, this.aura = true});

  final MascotEyes? eyes;
  final MascotMouth? mouth;
  // Con valor, los brazos suben hasta ahí: x desde el centro, y
  final Offset? arms;
  final bool shadow;
  // El resplandor del campeón
  final bool aura;
}

// Sombra del suelo; `lift` la encoge cuando salta
void paintMascotShadow(Canvas canvas, [double lift = 0]) => Pen(canvas).fill(oval(50, 94, 29 + lift * .6, 4), const Color.fromRGBO(0, 0, 0, .2));

// Sobre una caja de 100 x 100 con los pies en (50, 93)
void paintMascot(Canvas canvas, {required PetSpecies species, required PetStage stage, MascotPose pose = const MascotPose()}) {
  if (pose.shadow) paintMascotShadow(canvas);
  drawPet(canvas, species, stage, Pose(eyes: _eyes[pose.eyes] ?? Eyes.normal, mouth: _mouths[pose.mouth] ?? Mouth.normal, arms: pose.arms), aura: pose.aura);
}

// Las cinco caras de ánimo, de Fatal a A tope
const _moods = [(Eyes.sad, Mouth.sad), (Eyes.tired, Mouth.twisted), (Eyes.normal, Mouth.straight), (Eyes.lively, Mouth.normal), (Eyes.happy, Mouth.open)];

// La cara sola, llenando un cuadrado de `side`
void paintMascotFace(Canvas canvas, {required PetSpecies species, required PetStage stage, required int mood, required double side}) {
  // Un huevo no tiene cara: se enseña el cachorro
  final shown = stage == PetStage.egg ? PetStage.baby : stage;
  final frame = faceFrame(species, shown);
  final (eyes, mouth) = _moods[mood.clamp(1, 5) - 1];
  final k = Ctx(Pen(canvas), petArt[species]!, shown, Pose(eyes: eyes, mouth: mouth), faceOnly: true);
  final zoom = side / frame.size;
  canvas.save();
  canvas.translate(side / 2 - (50 + frame.x) * zoom, side / 2 - (k.g.hy + frame.y) * zoom);
  canvas.scale(zoom);
  drawHead(k);
  canvas.restore();
}

// Lo alto de la cabeza, orejas incluidas
double _crownTop(PetSpecies species, PetStage stage) => Geo(petArt[species]!, stage).hy + faceFrame(species, stage).top;

// Altura de la barra al cargar y arriba, para que nunca choque con orejas ni corona
(double, double) mascotBarHeights(PetSpecies species, PetStage stage) {
  if (stage == PetStage.egg) return (9, 9);
  final y = math.min(_crownTop(species, stage) - 6, 26.0);
  return (y, math.max(-31, y - 14));
}

// Cuánto puede saltar sin salirse del lienzo
double mascotJump(PetSpecies species, PetStage stage) => stage == PetStage.egg ? 12 : math.max(5, math.min(15, 12 + _crownTop(species, stage)));
