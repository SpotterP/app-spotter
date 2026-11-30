import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';

import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../utils/reset_token.dart';

// Pantalla para elegir la contraseña nueva con el código del correo (POST /auth/reset-password).
// En el correo hay un enlace y el código suelto: se puede pegar cualquiera de los dos.
// Si el código no vale, ya se usó o ha caducado, sale junto a su campo. Si va bien, la app vuelve al
// login con el aviso de contraseña cambiada.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _saving = false;

  // Motivo por el que la API ha rechazado el código, para enseñarlo junto a su campo
  String? _codeError;

  // Cualquier otro error de la API (sin conexión, etc.)
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);

    setState(() {
      _saving = true;
      _codeError = null;
      _error = null;
    });

    final result = await auth.resetPassword(extractResetToken(_codeController.text), _passwordController.text);

    if (!mounted) return;

    if (result.error == null) {
      // Se quitan las pantallas de recuperar y se ve el login con su aviso
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    setState(() {
      _saving = false;
      if (result.invalidToken) {
        _codeError = 'El código no es válido o ha caducado';
      } else {
        _error = result.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contraseña nueva')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Text('Pega el código (o el enlace) del correo y elige tu contraseña nueva.'),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _codeController,
                  decoration: InputDecoration(labelText: 'Código del correo', border: const OutlineInputBorder(), errorText: _codeError),
                  onChanged: (_) {
                    if (_codeError != null) setState(() => _codeError = null);
                  },
                  validator: FormBuilderValidators.required(errorText: 'Pega el código del correo'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Contraseña nueva', border: OutlineInputBorder()),
                  // La API pide mínimo 8 caracteres: es lo único que impide enviar el formulario
                  validator: FormBuilderValidators.minLength(8, errorText: 'Mínimo 8 caracteres'),
                ),
                // Indicador de fortaleza, igual que al registrarse. Solo ayuda: no bloquea nada
                RegexUI(
                  controller: _passwordController,
                  regexList: RegexModel.passwordRules(),
                  showStrength: true,
                  strengthMode: RegexUIStrength.password,
                  strengthLabels: const ['Débil', 'Débil', 'Media', 'Media', 'Fuerte'],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Repite la contraseña nueva', border: OutlineInputBorder()),
                  validator: RegexModel.validator([RegexModel.sameAs(_passwordController, title: 'Las contraseñas no coinciden')]),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: const TextStyle(color: AppColors.danger), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Cambiar contraseña'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
