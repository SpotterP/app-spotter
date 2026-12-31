import 'package:flutter/material.dart';

import '../../models/supplement.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Los suplementos de la persona con su dosis y su hora. Al tocarlos se abre su pantalla
class SupplementsSection extends StatelessWidget {
  final List<Supplement> supplements;
  final VoidCallback onOpen;

  const SupplementsSection({super.key, required this.supplements, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Suplementos', action: 'Añadir', onAction: onOpen),
        const SizedBox(height: 6),
        if (supplements.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('Apunta los que tomas y te avisamos a su hora.', style: TextStyle(fontSize: 15, color: context.palette.inkMuted)),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            // Dos por fila, o uno si la pantalla es estrecha o la letra grande
            final columns = constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 320 ? 1 : 2;
            final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final supplement in supplements) SizedBox(width: width, child: _card(context, supplement))],
            );
          },
        ),
      ],
    );
  }

  Widget _card(BuildContext context, Supplement supplement) {
    final detail = [
      if (supplement.dose != null) supplement.dose!,
      if (supplement.reminderTime != null) 'a las ${supplement.reminderTime}',
    ].join(', ');

    return MetalSurface(
      metal: Metal.steel,
      radius: 22,
      onTap: onOpen,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(supplement.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (detail.isNotEmpty) Text(detail, style: TextStyle(fontSize: 13.5, color: context.palette.inkMuted)),
          ],
        ),
      ),
    );
  }
}
