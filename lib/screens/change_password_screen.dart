import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';

import '../providers/auth_provider.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/access_field.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';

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
      appBar: AppBar(title: FittedBox(fit: BoxFit.scaleDown, child: Text('CAMBIAR CONTRASEÑA', semanticsLabel: 'Cambiar contraseña', style: displayStyle(context, size: 24)))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AccessField(
                  label: 'Contraseña actual',
                  controller: _currentController,
                  obscureText: true,
                  // errorText enseña el motivo si la API dice que la contraseña actual no es correcta
                  errorText: _currentError,
                  onChanged: (_) {
                    if (_currentError != null) setState(() => _currentError = null);
                  },
                  validator: FormBuilderValidators.required(errorText: 'Escribe tu contraseña actual'),
                ),
                const SizedBox(height: 16),
                AccessField(
                  label: 'Contraseña nueva',
                  controller: _newController,
                  obscureText: true,
                  // La API pide mínimo 8 caracteres: es lo único que impide enviar el formulario
                  validator: FormBuilderValidators.minLength(8, errorText: 'Mínimo 8 caracteres'),
                ),
                // Indicador de fortaleza, igual que al registrarse. Solo ayuda: no bloquea nada
                RegexUI(
                  controller: _newController,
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
                  // Solo se comprueba aquí: a la API le llega una sola contraseña
                  validator: RegexModel.validator([RegexModel.sameAs(_newController, title: 'Las contraseñas no coinciden')]),
                ),
                if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
                const SizedBox(height: 16),
                Text(
                  'Al cambiarla se cerrarán todas tus sesiones y tendrás que entrar de nuevo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: context.palette.inkMuted),
                ),
                const SizedBox(height: 16),
                MetalButton(label: 'Cambiar contraseña', kind: MetalButtonKind.gold, busy: _saving, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
