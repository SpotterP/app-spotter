import 'package:flutter/material.dart';

import '../kit/kit.dart';
import '../meal_slot_card.dart';

// En qué comida del día se guarda
class SlotSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const SlotSelector({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return PillSelector<String>(
      semanticLabel: 'Comida del día',
      options: [for (final slot in slotOrder) PillOption(slot, slotLabel(slot), key: Key('slot-$slot'))],
      value: value,
      onChanged: onChanged,
    );
  }
}
