import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/environment.dart';
import '../providers/auth_provider.dart';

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
        Text('o', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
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
            icon: const Icon(Icons.account_circle_outlined),
            label: const Text('Entrar con Google'),
          ),
        ),
      ],
    );
  }
}
