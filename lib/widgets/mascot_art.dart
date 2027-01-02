import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/streak_pet.dart';
import 'mascot/mascot_painter.dart';

export 'mascot/mascot_painter.dart';

// Cómo está la mascota: viva (respira y parpadea), contenta, dormida o quieta
enum MascotMood { alive, happy, asleep, still }

// Lo que dura cada movimiento. Se para sola antes de los 5 segundos, así no hace falta un botón para pausarla
const _lifeTime = Duration(milliseconds: 4400);
const _jumpTime = Duration(milliseconds: 1500);
const _wobbleTime = Duration(milliseconds: 800);

// El lienzo mide 116 unidades: la caja de 100 con sitio para orejas y saltos
const _canvasSide = 116.0;
const _margin = Offset(8, 14);

// La mascota dibujada a mano (sin imágenes). Al aparecer respira y parpadea; al tocarla da un salto
class MascotIllustration extends StatefulWidget {
  final PetSpecies species;
  final PetStage stage;
  final double size;
  // Con false, o con "reducir movimiento", se queda quieta
  final bool animate;
  final String? semanticLabel;
  final MascotMood mood;
  // Cada vez que cambia, salta como si la hubieran tocado
  final int cheer;

  const MascotIllustration({super.key, required this.species, required this.stage, this.size = 88, this.animate = true, this.semanticLabel, this.mood = MascotMood.alive, this.cheer = 0});

  @override
  State<MascotIllustration> createState() => _MascotIllustrationState();
}

class _MascotIllustrationState extends State<MascotIllustration> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: _lifeTime);
  // Cada gesto se dibuja una vez y luego solo se mueve
  final _pictures = <MascotPose, ui.Picture>{};
  bool _reduceMotion = false;
  bool _started = false;
  bool _tapped = false;

  bool get _moves => widget.animate && !_reduceMotion && widget.mood != MascotMood.still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!_started || reduce != _reduceMotion) {
      _started = true;
      _reduceMotion = reduce;
      _play();
    }
  }

  @override
  void didUpdateWidget(MascotIllustration old) {
    super.didUpdateWidget(old);
    final other = old.species != widget.species || old.stage != widget.stage;
    if (other) _clearPictures();
    if (old.cheer != widget.cheer) {
      _play(tapped: true);
    } else if (other || old.animate != widget.animate || old.mood != widget.mood) {
      _play();
    }
  }

  void _play({bool tapped = false}) {
    _tapped = tapped;
    _controller.duration = !tapped ? _lifeTime : (widget.stage == PetStage.egg ? _wobbleTime : _jumpTime);
    if (_moves) {
      _controller.forward(from: 0);
    } else {
      _controller.value = 0;
    }
  }

  void _clearPictures() {
    for (final picture in _pictures.values) {
      picture.dispose();
    }
    _pictures.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    _clearPictures();
    super.dispose();
  }

  void _tap() {
    HapticFeedback.lightImpact();
    setState(() => _play(tapped: true));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.titleLarge;
    Widget art = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _MascotPainter(
          clock: _controller,
          pictures: _pictures,
          species: widget.species,
          stage: widget.stage,
          mood: widget.mood,
          moving: _moves,
          tapped: _tapped,
          zColor: DefaultTextStyle.of(context).style.color ?? Theme.of(context).colorScheme.onSurface,
          zFont: text?.fontFamily,
        ),
      ),
    );
    if (_moves) art = GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tap, child: art);
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? '${petSpeciesNames[widget.species]}, ${petNames[widget.stage]}',
      child: art,
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({
    required this.clock,
    required this.pictures,
    required this.species,
    required this.stage,
    required this.mood,
    required this.moving,
    required this.tapped,
    required this.zColor,
    required this.zFont,
  }) : super(repaint: clock);

  final AnimationController clock;
  final Map<MascotPose, ui.Picture> pictures;
  final PetSpecies species;
  final PetStage stage;
  final MascotMood mood;
  final bool moving;
  final bool tapped;
  final Color zColor;
  final String? zFont;

  // Los gestos posibles son pocos y constantes, así que sirven de clave
  static const _idle = MascotPose(shadow: false);
  static const _blink = MascotPose(shadow: false, eyes: MascotEyes.closed);
  static const _happy = MascotPose(shadow: false, eyes: MascotEyes.happy, mouth: MascotMouth.open);
  static const _happyBlink = MascotPose(shadow: false, eyes: MascotEyes.closed, mouth: MascotMouth.open);
  static const _asleep = MascotPose(shadow: false, eyes: MascotEyes.closed, mouth: MascotMouth.flat);
  static const _cheer = MascotPose(shadow: false, eyes: MascotEyes.happy, mouth: MascotMouth.open, arms: Offset(36, 26));

  @override
  void paint(Canvas canvas, Size size) {
    final running = moving && clock.isAnimating;
    final ms = clock.value * (clock.duration?.inMilliseconds ?? 0);
    var pose = switch (mood) {
      MascotMood.asleep => _asleep,
      MascotMood.happy => _happy,
      MascotMood.alive || MascotMood.still => _idle,
    };
    var lift = 0.0, scaleX = 1.0, scaleY = 1.0, wobble = 0.0;
    final seconds = ms / 1000;

    if (running && tapped && stage != PetStage.egg) {
      // El salto feliz, con los brazos arriba
      pose = _cheer;
      final s = math.sin(seconds * math.pi * 1.35).abs() * (1 - seconds / 1.6);
      lift = -s * mascotJump(species, stage);
      scaleY = 1 + s * .05;
      scaleX = 1 - s * .03;
    } else if (running && tapped) {
      // El huevo solo se menea
      wobble = math.sin(seconds * 40) * 3 * (1 - seconds / .8);
    } else if (running && mood == MascotMood.asleep) {
      final r = ms < 3455 ? math.sin(ms / 1100) : 0.0;
      scaleY = 1 + r * .022;
      scaleX = 1 - r * .008;
    } else if (running) {
      final r = ms < 3896 ? math.sin(ms / 620) : 0.0;
      scaleY = 1 + r * .012;
      scaleX = 1 - r * .005;
      // Parpadea a los 4,1 s
      if (ms >= 4100 && ms < 4230) pose = mood == MascotMood.happy ? _happyBlink : _blink;
    }

    canvas.save();
    canvas.scale(size.width / _canvasSide);
    canvas.translate(_margin.dx + wobble, _margin.dy);
    paintMascotShadow(canvas, lift);
    canvas.save();
    canvas.translate(50, 93 + lift);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-50, -93);
    canvas.drawPicture(pictures.putIfAbsent(pose, () => _record(pose)));
    canvas.restore();
    if (mood == MascotMood.asleep) _paintZ(canvas, running ? (ms / 1500) % 1 : .4);
    canvas.restore();
  }

  ui.Picture _record(MascotPose pose) {
    final recorder = ui.PictureRecorder();
    paintMascot(Canvas(recorder), species: species, stage: stage, pose: pose);
    return recorder.endRecording();
  }

  void _paintZ(Canvas canvas, double z) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'z',
        style: TextStyle(fontFamily: zFont, fontSize: 13, fontWeight: FontWeight.w700, color: zColor.withValues(alpha: 1 - z)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.paint(canvas, Offset(84 + z * 5, 26 - z * 16 - baseline));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      old.species != species || old.stage != stage || old.mood != mood || old.moving != moving || old.tapped != tapped || old.zColor != zColor || old.zFont != zFont;
}

// La cara sola, para los avatares. El ánimo va de 1 (Fatal) a 5 (A tope)
class MascotFace extends StatelessWidget {
  final PetSpecies species;
  final PetStage stage;
  final int mood;
  final double size;
  // Sin etiqueta es decorativa: se usa junto al nombre
  final String? semanticLabel;

  const MascotFace({super.key, required this.species, required this.stage, this.mood = 4, this.size = 44, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final art = RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _FacePainter(species, stage, mood)));
    if (semanticLabel == null) return ExcludeSemantics(child: art);
    return Semantics(image: true, label: semanticLabel, child: art);
  }
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.species, this.stage, this.mood);

  final PetSpecies species;
  final PetStage stage;
  final int mood;

  @override
  void paint(Canvas canvas, Size size) => paintMascotFace(canvas, species: species, stage: stage, mood: mood, side: size.width);

  @override
  bool shouldRepaint(_FacePainter old) => old.species != species || old.stage != stage || old.mood != mood;
}
