import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/environment.dart';
import '../providers/auth_provider.dart';
import 'kit/kit.dart';

class KeycloakSignInSection extends StatelessWidget {
  const KeycloakSignInSection({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Environment.keycloakEnabled) return const SizedBox.shrink();

    final auth = context.watch<AuthProvider>();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: MetalButton(
        label: 'Entrar con Keycloak',
        icon: Icons.key_outlined,
        // Mientras Keycloak o la API responden el botón se desactiva
        onPressed: auth.loading ? null : () => context.read<AuthProvider>().loginWithKeycloak(),
      ),
    );
  }
}
