import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';

import '../providers/auth_provider.dart';
import '../services/usage_tracker.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para cambiar la contraseña (PUT /users/me/password). Pide la actual y la nueva, dos veces.
// Si va bien, el servidor cierra todas las sesiones, también esta: la app vuelve al login con un aviso.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _saving = false;

  // Motivo por el que la API ha rechazado la contraseña actual, para enseñarlo junto a su campo
  String? _currentError;

  // Cualquier otro error de la API (sin conexión, etc.)
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Cambiar contraseña');
  }

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);

    setState(() {
      _saving = true;
      _currentError = null;
      _error = null;
    });

    final result = await auth.changePassword(_currentController.text, _newController.text);

    if (!mounted) return;

    if (result.error == null) {
      // La sesión ya se ha cerrado y el AuthGate enseña el login, pero esta pantalla sigue encima:
      // se quitan todas las pantallas de encima para dejar ver el login con su aviso
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    setState(() {
      _saving = false;
      if (result.wrongCurrent) {
        _currentError = result.error;
      } else {
        _error = result.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Cambiar contraseña')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _currentController,
                  obscureText: true,
                  // errorText enseña el motivo si la API dice que la contraseña actual no es correcta
                  decoration: InputDecoration(labelText: 'Contraseña actual', border: const OutlineInputBorder(), errorText: _currentError),
                  onChanged: (_) {
                    if (_currentError != null) setState(() => _currentError = null);
                  },
                  validator: FormBuilderValidators.required(errorText: 'Escribe tu contraseña actual'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _newController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Contraseña nueva', border: OutlineInputBorder()),
                  // La API pide mínimo 8 caracteres: es lo único que impide enviar el formulario
                  validator: FormBuilderValidators.minLength(8, errorText: 'Mínimo 8 caracteres'),
                ),
                // Indicador de fortaleza, igual que al registrarse. Solo ayuda: no bloquea nada
                RegexUI(
                  controller: _newController,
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
                  // Solo se comprueba aquí: a la API le llega una sola contraseña
                  validator: RegexModel.validator([RegexModel.sameAs(_newController, title: 'Las contraseñas no coinciden')]),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 8),
                const Text(
                  'Al cambiarla se cerrarán todas tus sesiones y tendrás que entrar de nuevo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 16),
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
