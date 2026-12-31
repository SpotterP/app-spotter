import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/dumbbell_load.dart';
import '../kit/kit.dart';
import '../session_detail_stats.dart';
import 'finish_celebration.dart';
import 'finish_pet.dart';
import 'lifting_scene.dart';

// La cabecera de oro del resumen: volver, la rutina, lo levantado, el tiempo y las series,
// con la mancuerna ya cargada a la derecha
class SummaryHeader extends StatelessWidget {
  final DumbbellLoad load;
  final int minutes;
  final String? routineName;
  final FinishPet pet;
  final VoidCallback onBack;

  const SummaryHeader({super.key, required this.load, required this.minutes, required this.pet, required this.onBack, this.routineName});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ink = palette.onAccent;
    final sets = load.totalSets;
    final setsText = sets == 1 ? '1 serie' : '$sets series';
    final weighted = load.totalKg > 0;
    final text = TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w700, height: 1.25);
    final width = MediaQuery.sizeOf(context).width;
    final sceneWidth = (width * .5).clamp(0.0, 204.0);

    final gold = finishBackground(palette);
    final header = DecoratedBox(
      decoration: gold,
      child: Column(
        children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(tooltip: 'Volver al entreno', icon: Icon(Icons.arrow_back_ios_new_rounded, color: ink), onPressed: onBack),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(routineName ?? 'Tu entreno', maxLines: 2, overflow: TextOverflow.ellipsis, style: text),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(weighted ? formatThousands(load.totalKg.round()) : '$sets',
                                style: displayStyle(context, size: 40, color: ink, height: 1.2)),
                            const SizedBox(width: 4),
                            Text(weighted ? 'kg' : (sets == 1 ? 'serie' : 'series'), style: text),
                          ],
                        ),
                      ),
                      Text(weighted ? '$minutes min, $setsText' : '$minutes min', style: text),
                    ],
                  ),
                ),
              ),
              ExcludeSemantics(
                child: SizedBox(
                  width: sceneWidth,
                  height: sceneWidth * sceneSize.height / sceneSize.width,
                  child: FittedBox(
                    child: LiftingScene(load: load, time: loadingSeconds(load.plates.length), species: pet.species, stage: pet.stage),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          const SizedBox(height: 14),
        ],
      ),
    );

    return Column(
      children: [
        header,
        // El comienzo de la hoja que sube sobre el oro. El oro solo llega detrás de las esquinas:
        // si cubriera todo el alto se colaría una raya por debajo
        Stack(
          children: [
            Positioned(top: 0, left: 0, right: 0, height: 23, child: ColoredBox(color: (gold.gradient! as LinearGradient).colors.last)),
            Container(
              height: 24,
              decoration: BoxDecoration(color: palette.bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(34))),
            ),
          ],
        ),
      ],
    );
  }
}
