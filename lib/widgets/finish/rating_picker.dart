import 'package:flutter/material.dart';

import '../kit/kit.dart';
import '../mascot_art.dart';
import 'finish_pet.dart';

const ratingNames = ['Fatal', 'Mal', 'Normal', 'Bien', 'A tope'];

// ¿Qué tal ha ido? Cinco caras de la mascota, de 1 a 5. Tocar la elegida la quita: es opcional
class RatingPicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;
  final FinishPet pet;

  const RatingPicker({super.key, required this.value, required this.onChanged, required this.pet});

  @override
  Widget build(BuildContext context) {
    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          for (var rating = 1; rating <= 5; rating++) Expanded(child: _face(context, rating)),
        ],
      ),
    );
  }

  Widget _face(BuildContext context, int rating) {
    final selected = value == rating;
    final metal = selected ? Metal.chrome : Metal.plain;
    final ink = onMetal(context, metal);
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(child: MascotFace(species: pet.species, stage: pet.stage, mood: rating, size: 48)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(ratingNames[rating - 1], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink)),
          ),
        ],
      ),
    );

    return Semantics(
      key: ValueKey('rating-$rating'),
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onChanged(selected ? null : rating),
        child: selected ? MetalSurface(metal: Metal.chrome, radius: 18, child: content) : content,
      ),
    );
  }
}
