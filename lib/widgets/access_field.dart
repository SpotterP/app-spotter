import 'package:flutter/material.dart';

// Un campo de las pantallas de acceso: la etiqueta va encima del cuadro (como en el mockup) y no dentro.
// Para buscarlo en un test: find.widgetWithText(AccessField, 'Email') y, dentro, el TextFormField.
class AccessField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final bool obscureText;
  // Motivo que da la API junto al campo (por ejemplo, contraseña rechazada)
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;

  const AccessField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType,
    this.obscureText = false,
    this.errorText,
    this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          // Sin labelText: la etiqueta ya está encima
          decoration: InputDecoration(errorText: errorText),
          onChanged: onChanged,
          validator: validator,
        ),
      ],
    );
  }
}