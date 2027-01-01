import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';

import '../providers/auth_provider.dart';
import '../utils/reset_token.dart';
import '../widgets/access_field.dart';
import '../widgets/kit/kit.dart';
import '../widgets/spotter_logo.dart';
import '../widgets/chrome_scaffold.dart';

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
                Text('CONTRASEÑA NUEVA', semanticsLabel: 'Contraseña nueva', textAlign: TextAlign.center, style: displayStyle(context, size: 28, height: 1.1)),
                const SizedBox(height: 12),
                const Text('Pega el código (o el enlace) del correo y elige tu contraseña nueva.', textAlign: TextAlign.center),
                const SizedBox(height: 24),
                AccessField(
                  label: 'Código del correo',
                  controller: _codeController,
                  errorText: _codeError,
                  onChanged: (_) {
                    if (_codeError != null) setState(() => _codeError = null);
                  },
                  validator: FormBuilderValidators.required(errorText: 'Pega el código del correo'),
                ),
                const SizedBox(height: 16),
                AccessField(
                  label: 'Contraseña nueva',
                  controller: _passwordController,
                  obscureText: true,
                  // La API pide mínimo 8 caracteres: es lo único que impide enviar el formulario
                  validator: FormBuilderValidators.minLength(8, errorText: 'Mínimo 8 caracteres'),
                ),
                // Indicador de fortaleza, igual que al registrarse. Solo ayuda: no bloquea nada
                RegexUI(
                  controller: _passwordController,
                  regexList: RegexModel.passwordRules(),
                  showStrength: true,
                  // La fuerza sale de las reglas cumplidas, no de la entropía: con la entropía
                  // «Abcdef1!» (las cinco reglas en verde) salía «Débil», contradiciendo los
                  // requisitos mostrados (app-spotter#350)
                  strengthMode: RegexUIStrength.rules,
                  // El nivel lo elige el número de reglas cumplidas (k de 5) y ocupa el hueco k
                  // de esta lista: con las cinco cumplidas, la etiqueta y la barra dicen «Fuerte»
                  strengthLabels: const ['Débil', 'Débil', 'Débil', 'Media', 'Media', 'Fuerte'],
                ),
                const SizedBox(height: 16),
                AccessField(
                  label: 'Repite la contraseña nueva',
                  controller: _confirmController,
                  obscureText: true,
                  validator: RegexModel.validator([RegexModel.sameAs(_passwordController, title: 'Las contraseñas no coinciden')]),
                ),
                if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
                const SizedBox(height: 24),
                MetalButton(label: 'Cambiar contraseña', kind: MetalButtonKind.gold, busy: _saving, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
