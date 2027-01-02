import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import 'kit/kit.dart';

// El campo de los formularios: la etiqueta va encima del cuadro (como en el mockup) y no dentro.
// Para buscarlo en un test: find.widgetWithText(AccessField, 'Email') y, dentro, el TextFormField.
class AccessField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool autocorrect;
  final bool enabled;
  final int? maxLength;
  final int maxLines;
  final String? hintText;
  final String? helperText;
  final String? prefixText;
  final Widget? suffixIcon;
  // Motivo que da la API junto al campo (por ejemplo, contraseña rechazada)
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;

  const AccessField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.autocorrect = true,
    this.enabled = true,
    this.maxLength,
    this.maxLines = 1,
    this.hintText,
    this.helperText,
    this.prefixText,
    this.suffixIcon,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.inkMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cuatro puntos hacia dentro, como los títulos de apartado y las filas
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: muted)),
        ),
        // Sin la etiqueta dentro, hay que decirle al lector de pantalla cómo se llama el campo
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            obscureText: obscureText,
            autocorrect: autocorrect,
            enabled: enabled,
            maxLength: maxLength,
            maxLines: maxLines,
            // Sin labelText: la etiqueta ya está encima
            decoration: InputDecoration(
              hintText: hintText,
              helperText: helperText,
              helperMaxLines: 3,
              errorMaxLines: 3,
              prefixText: prefixText,
              suffixIcon: suffixIcon,
              errorText: errorText,
              counterText: '',
            ),
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            validator: validator,
          ),
        ),
      ],
    );
  }
}

// Un error o un aviso de un formulario: una placa lisa con su icono, para que no dependa solo del color
class FormMessage extends StatelessWidget {
  const FormMessage(this.message, {super.key, this.isError = true});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Semantics(
      liveRegion: true,
      child: MetalSurface(
        metal: Metal.plain,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
                size: 22, color: isError ? p.danger : p.accentText),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: TextStyle(color: p.ink, height: 1.35))),
          ],
        ),
      ),
    );
  }
}
