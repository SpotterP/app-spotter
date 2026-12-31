import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../screens/heart_rate_screen.dart';
import '../../screens/progress_photos_screen.dart';
import '../body_measurements_card.dart';
import '../body_weight_card.dart';
import '../kit/kit.dart';

// Progreso > Medidas: el peso corporal, los contornos, las pulsaciones y las fotos
class MeasuresTab extends StatelessWidget {
  const MeasuresTab({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const BodyWeightCard(),
        const SizedBox(height: 16),
        const BodyMeasurementsCard(),
        const SizedBox(height: 16),
        // Hace falta la cámara y el flash del móvil: en el navegador no sale
        if (!kIsWeb)
          KitRow(
            leading: const Icon(Icons.favorite_border_rounded),
            title: 'Pulsaciones',
            subtitle: 'Mídelas con el dedo en la cámara',
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => open(const HeartRateScreen()),
          ),
        KitRow(
          leading: const Icon(Icons.photo_library_outlined),
          title: 'Fotos de progreso',
          subtitle: 'Solo las ves tú',
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => open(const ProgressPhotosScreen()),
          last: true,
        ),
      ],
    );
  }
}
