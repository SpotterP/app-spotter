import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/google_sign_in_section.dart';
import '../widgets/keycloak_sign_in_section.dart';
import '../widgets/spotter_logo.dart';
import 'forgot_password_screen.dart';

// Pantalla para iniciar sesión. Si el login va bien, el AuthProvider cambia
// y main.dart enseña la pantalla principal solo (no hace falta navegar a mano).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Si algún campo no es válido, no llamamos a la API
    if (!_formKey.currentState!.validate()) return;

    await context.read<AuthProvider>().login(_emailController.text.trim(), _passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // El logo de Spotter, el mismo que en la web
                  const SpotterLogo(height: 44),
                  const SizedBox(height: 24),
                  // En mayúsculas y con la letra de títulos del tema, como en el mockup
                  Text('Entra a entrenar'.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 24),
                  AccessField(
                    label: 'Email',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    // Regla ya hecha de email: un email como "a@b" no vale. Antes de mirarlo se quitan los espacios
                    // de los lados, porque el teclado del móvil los suele añadir al autocompletar
                    validator: FormBuilderValidators.transform(
                      (value) => (value ?? '').trim(),
                      FormBuilderValidators.email(errorText: 'Escribe un email válido'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AccessField(
                    label: 'Contraseña',
                    controller: _passwordController,
                    obscureText: true,
                    // Al entrar solo se pide que no esté vacía: la longitud ya se comprobó al registrarse
                    validator: FormBuilderValidators.required(errorText: 'Escribe la contraseña'),
                  ),
                  // Aviso que no es un error (por ejemplo, "Contraseña cambiada")
                  if (auth.notice != null) ...[
                    const SizedBox(height: 16),
                    Text(auth.notice!, style: TextStyle(color: Theme.of(context).colorScheme.primary), textAlign: TextAlign.center),
                  ],
                  // Error de la API (por ejemplo "Email o contraseña incorrectos")
                  if (auth.error != null) ...[
                    const SizedBox(height: 16),
                    Text(auth.error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
                  ],
                  // Enlace a la recuperación, a la derecha y encima del botón, como en el mockup
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        auth.clearError();
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()));
                      },
                      child: const Text('He olvidado mi contraseña'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      // Con loading a true el botón se desactiva
                      onPressed: auth.loading ? null : _submit,
                      child: auth.loading
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Entrar'),
                    ),
                  ),
                  // "o" y el botón de Google, bajo el formulario (si hay client ID)
                  const GoogleSignInSection(),
                  const KeycloakSignInSection(),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('¿No tienes cuenta?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      TextButton(
                        onPressed: () {
                          auth.clearError();
                          Get.toNamed('/register');
                        },
                        child: const Text('Crear cuenta'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
