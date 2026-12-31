import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/access_field.dart';
import '../widgets/kit/kit.dart';
import '../widgets/spotter_logo.dart';
import 'reset_password_screen.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para pedir el correo de recuperar la contraseña (POST /auth/forgot-password).
// La API responde igual exista el email o no, así que aquí se dice lo mismo en los dos casos:
// no se revela qué emails están registrados. Después se puede pasar a pegar el código del correo.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // Si el email no es válido, no llamamos a la API
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    final error = await context.read<AuthProvider>().forgotPassword(_emailController.text.trim());

    if (!mounted) return;

    setState(() {
      _sending = false;
      _error = error;
      _sent = error == null;
    });
  }

  void _openReset() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ResetPasswordScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      // Solo la flecha para volver: el título va dentro, con el logo
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: SpotterLogo(height: 44)),
                const SizedBox(height: 24),
                Text('RECUPERAR CONTRASEÑA', semanticsLabel: 'Recuperar contraseña', textAlign: TextAlign.center, style: displayStyle(context, size: 28, height: 1.1)),
                const SizedBox(height: 12),
                const Text('Escribe tu email y te enviaremos un correo con un enlace y un código para elegir una contraseña nueva.', textAlign: TextAlign.center),
                const SizedBox(height: 24),
                AccessField(
                  label: 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  validator: FormBuilderValidators.transform(
                    (value) => (value ?? '').trim(),
                    FormBuilderValidators.email(errorText: 'Escribe un email válido'),
                  ),
                ),
                if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
                if (_sent) ...[
                  const SizedBox(height: 16),
                  const FormMessage('Si hay una cuenta con ese email, te hemos enviado un correo. Caduca en 1 hora.', isError: false),
                ],
                const SizedBox(height: 24),
                MetalButton(label: _sent ? 'Enviar otra vez' : 'Enviar correo', kind: MetalButtonKind.gold, busy: _sending, onPressed: _send),
                const SizedBox(height: 8),
                TextButton(onPressed: _openReset, child: const Text('Ya tengo el código')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
