import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/environment.dart';
import '../providers/auth_provider.dart';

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

// La línea "o" y el botón «Entrar con Google», para el login y el registro (igual que en la web).
// Sin client ID de Google (GOOGLE_CLIENT_ID) no enseña nada.
// El error de la API sale donde ya salen los de cada pantalla (auth.error).
class GoogleSignInSection extends StatelessWidget {
  // Se llama cuando Marta ha entrado, por si la pantalla tiene que cerrarse (el registro)
  final VoidCallback? onSignedIn;

  const GoogleSignInSection({super.key, this.onSignedIn});

  @override
  Widget build(BuildContext context) {
    if (!Environment.googleEnabled) return const SizedBox.shrink();

    final auth = context.watch<AuthProvider>();

    return Column(
      children: [
        const SizedBox(height: 16),
        // La "o" entre dos líneas, como en el mockup
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('o', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            // Mientras la API o Google responden el botón se desactiva
            onPressed: auth.loading
                ? null
                : () async {
                    final ok = await context.read<AuthProvider>().loginWithGoogle();
                    if (ok) onSignedIn?.call();
                  },
            // La "G" en un círculo, como en el mockup
            icon: CircleAvatar(
              radius: 12,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Text('G', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface)),
            ),
            label: const Text('Entrar con Google'),
          ),
        ),
      ],
    );
  }
}
