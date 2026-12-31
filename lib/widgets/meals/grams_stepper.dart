import 'package:flutter/material.dart';

import '../../utils/meal_math.dart';
import '../kit/kit.dart';

// Los gramos con − y +, de 10 en 10, sin dejar de poder escribirlos
class GramsStepper extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final Key? fieldKey;
  final String? errorText;

  const GramsStepper({super.key, required this.controller, required this.label, required this.onChanged, this.fieldKey, this.errorText});

  void _step(int grams) {
    final next = ((parseGrams(controller.text) ?? 0) + grams).clamp(minGrams, maxGrams);
    controller.text = '$next';
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RoundMetalButton(icon: Icons.remove, tooltip: 'Diez gramos menos', size: 44, onPressed: () => _step(-10)),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(labelText: label, suffixText: 'g', errorText: errorText, errorMaxLines: 3, border: const OutlineInputBorder()),
          ),
        ),
        const SizedBox(width: 8),
        RoundMetalButton(icon: Icons.add, tooltip: 'Diez gramos más', size: 44, onPressed: () => _step(10)),
      ],
    );
  }
}
