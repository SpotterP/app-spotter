import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/usage_tracker.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para borrar la cuenta (DELETE /users/me). Pide la contraseña y luego una confirmación más,
// para no borrarla sin querer. Si va bien, el servidor cierra todas las sesiones y la app vuelve al login con un aviso.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  bool _deleting = false;

  // Motivo por el que la API ha rechazado la contraseña, junto a su campo
  String? _passwordError;

  // Cualquier otro error de la API (sin conexión, único administrador...)
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Borrar mi cuenta');
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  // La segunda confirmación. true si el usuario dice que sí
  Future<bool> _confirm() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Borrar tu cuenta?'),
        content: const Text('Se borrarán tu cuenta y tus datos. No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Borrar', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    );

    return yes ?? false;
  }

  Future<void> _delete() async {
    if (!_formKey.currentState!.validate()) return;
    if (!await _confirm()) return;
    if (!mounted) return;

    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);

    setState(() {
      _deleting = true;
      _passwordError = null;
      _error = null;
    });

    final result = await auth.deleteAccount(_passwordController.text);

    if (!mounted) return;

    if (result.error == null) {
      // La sesión ya se ha cerrado y el AuthGate enseña el login, pero esta pantalla sigue encima:
      // se quitan todas las pantallas de encima para dejar ver el login con su aviso
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    setState(() {
      _deleting = false;
      if (result.wrongPassword) {
        _passwordError = result.error;
      } else {
        _error = result.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Borrar mi cuenta')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Text('Se borrarán tu cuenta y tus datos y se cerrarán todas tus sesiones. No se puede deshacer.'),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  // errorText enseña el motivo si la API dice que la contraseña no es correcta
                  decoration: InputDecoration(labelText: 'Tu contraseña', border: const OutlineInputBorder(), errorText: _passwordError),
                  onChanged: (_) {
                    if (_passwordError != null) setState(() => _passwordError = null);
                  },
                  validator: FormBuilderValidators.required(errorText: 'Escribe tu contraseña'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                    onPressed: _deleting ? null : _delete,
                    child: _deleting
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Borrar mi cuenta'),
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
