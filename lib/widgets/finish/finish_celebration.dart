import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_palette.dart';
import '../../utils/dumbbell_load.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../mascot_art.dart';
import '../session_detail_stats.dart';
import 'finish_pet.dart';
import 'lifting_scene.dart';

const _animalMascots = {
  WeightAnimal.kangaroo: PetSpecies.canguro,
  WeightAnimal.tiger: PetSpecies.tigre,
  WeightAnimal.hippo: PetSpecies.hipopotamo,
  WeightAnimal.elephant: PetSpecies.elefante,
};

// El fondo de oro del final y de la cabecera del resumen
BoxDecoration finishBackground(AppPalette palette) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.accent, Color.lerp(palette.accent, palette.accentPressed, .6)!],
      ),
    );

// La pantalla de oro al terminar: la mancuerna se va cargando con los kilos del entreno.
// Se puede tocar en cualquier sitio para saltar. Con "reducir movimiento" sale ya cargada
class FinishCelebration extends StatefulWidget {
  final DumbbellLoad load;
  final int minutes;
  final FinishPet pet;
  final VoidCallback onDone;

  const FinishCelebration({super.key, required this.load, required this.minutes, required this.pet, required this.onDone});

  @override
  State<FinishCelebration> createState() => _FinishCelebrationState();
}

class _FinishCelebrationState extends State<FinishCelebration> with SingleTickerProviderStateMixin {
  late final double _seconds = loadingSeconds(widget.load.plates.length);
  late final _controller = AnimationController(vsync: this, duration: Duration(milliseconds: (_seconds * 1000).round()));
  int _landed = 0;
  bool _started = false;
  bool _skipped = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_vibrate);
    _controller.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      if (!_skipped) HapticFeedback.mediumImpact();
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotion(context)) {
      _skipped = true;
      _controller.value = 1;
    } else if (!_started) {
      _controller.forward();
    }
    _started = true;
  }

  // Una vibración suave cada vez que cae un disco
  void _vibrate() {
    final n = widget.load.plates.length;
    final landed = [for (var i = 0; i < n; i++) i].where((i) => plateProgress(i, _controller.value * _seconds, n) >= 1).length;
    if (landed > _landed && !_skipped) HapticFeedback.lightImpact();
    _landed = landed;
  }

  void _skip() {
    if (_controller.isCompleted) return;
    _skipped = true;
    _controller.value = 1;
    setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ink = palette.onAccent;
    final load = widget.load;
    final weighted = load.totalKg > 0;
    final done = _controller.value == 1;

    return Material(
      child: DecoratedBox(
        decoration: finishBackground(palette),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -.5), radius: .9, colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)]),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: done ? null : _skip,
            excludeFromSemantics: true,
            child: SafeArea(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: box.maxHeight),
                            child: AnimatedBuilder(animation: _controller, builder: (context, _) => _content(context, box, done)),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60),
                        child: Center(
                          heightFactor: 1,
                          child: done
                              ? MetalButton(
                                  label: 'Ver el resumen',
                                  kind: MetalButtonKind.dark,
                                  height: 60,
                                  fontSize: 18,
                                  onPressed: widget.onDone,
                                )
                              : TextButton(
                                  onPressed: _skip,
                                  style: TextButton.styleFrom(foregroundColor: ink, minimumSize: const Size(88, 48)),
                                  child: Text(weighted ? 'Saltar' : 'Saltar animación',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Los textos arriba y la escena abajo; si no caben (letra grande o móvil bajo) se puede desplazar
  Widget _content(BuildContext context, BoxConstraints box, bool done) {
    final ink = context.palette.onAccent;
    final load = widget.load;
    final weighted = load.totalKg > 0;
    final time = _controller.value * _seconds;
    final sets = load.totalSets;
    final number = weighted ? formatThousands(countedKg(load, time).round()) : '$sets';
    final unit = weighted ? 'kg' : (sets == 1 ? 'serie' : 'series');
    final plate = currentPlate(time, load.plates.length);
    final stats = '${widget.minutes} min, ${sets == 1 ? '1 serie' : '$sets series'}';

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          // En móviles bajos sobra menos arriba, para que la mascota se vea entera
          padding: EdgeInsets.fromLTRB(20, box.maxHeight < 600 ? 8 : 32, 20, 4),
          child: Column(
            children: [
              Text(weighted ? 'Hoy has movido' : 'Hoy has hecho', style: const TextStyle(fontSize: 19)),
              Semantics(
                liveRegion: done,
                label: '$number $unit',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(number, style: displayStyle(context, size: 92, color: ink, height: 1.15)),
                      const SizedBox(width: 8),
                      Text(unit, style: const TextStyle(fontSize: 26)),
                    ],
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 78),
                child: done
                    ? _comparison()
                    : (plate < 0
                        ? const SizedBox.shrink()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(load.plates[plate].name, style: const TextStyle(fontSize: 21)),
                              Text('${formatThousands(load.plates[plate].kg.round())} kg',
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                            ],
                          )),
              ),
              if (done) Padding(padding: const EdgeInsets.only(top: 6), child: Text(stats, style: const TextStyle(fontSize: 16))),
            ],
          ),
        ),
        Semantics(
          image: true,
          label: 'La mascota levanta una mancuerna con un disco por cada ejercicio',
          child: SizedBox(
            width: box.maxWidth,
            height: (box.maxHeight * .46).clamp(130.0, box.maxWidth * sceneSize.height / sceneSize.width),
            child: FittedBox(
              alignment: Alignment.bottomCenter,
              child: LiftingScene(load: load, time: time, species: widget.pet.species, stage: widget.pet.stage),
            ),
          ),
        ),
      ],
    );
  }

  // Con qué se compara lo levantado
  Widget _comparison() {
    final found = compareWeight(widget.load.totalKg);
    Widget lines(String first, String second, {required bool boldSecond, TextAlign align = TextAlign.center}) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: align == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Text(first, textAlign: align, style: TextStyle(fontSize: boldSecond ? 17 : 21, fontWeight: boldSecond ? FontWeight.w500 : FontWeight.w700)),
            Text(second, textAlign: align, style: TextStyle(fontSize: boldSecond ? 21 : 17, fontWeight: boldSecond ? FontWeight.w700 : FontWeight.w500)),
          ],
        );

    if (found == null) {
      return Center(
        heightFactor: 1,
        child: lines(widget.load.totalKg > 0 ? 'Buen trabajo' : 'Hoy, sin pesas', 'También cuenta para tu semana', boldSecond: false),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExcludeSemantics(child: MascotFace(species: _animalMascots[found.animal]!, stage: PetStage.young, mood: 4, size: 62)),
        const SizedBox(width: 12),
        Flexible(child: lines('Como levantar', found.text, boldSecond: true, align: TextAlign.start)),
      ],
    );
  }
}
