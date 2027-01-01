import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:regex_ui/regex_ui.dart';

import '../providers/auth_provider.dart';
import '../widgets/access_field.dart';
import '../widgets/kit/kit.dart';
import '../widgets/spotter_logo.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para crear una cuenta nueva. La API no devuelve token al registrar,
// así que después volvemos al login para que el usuario inicie sesión.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final ok = await context.read<AuthProvider>().register(
          _nameController.text.trim(),
          _emailController.text.trim(),
          _passwordController.text,
        );

    // Si se ha creado la cuenta, volvemos al login y avisamos
    if (ok) {
      Get.back();
      Get.snackbar('Cuenta creada', 'Ya puedes iniciar sesión');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return ChromeScaffold(
      // Solo la flecha para volver: el título va dentro, con el logo, como en el login
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            // Aire recortado para que el enlace «¿Ya tienes cuenta? Entrar» quepa entero
            // en un móvil de 390x844 sin desplazarse (app-spotter#360)
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 2),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: SpotterLogo(height: 32)),
                  const SizedBox(height: 8),
                  Text('CREA TU CUENTA', semanticsLabel: 'Crea tu cuenta', textAlign: TextAlign.center, style: displayStyle(context, size: 28, height: 1.1)),
                  const SizedBox(height: 8),
                  AccessField(
                    label: 'Nombre',
                    controller: _nameController,
                    validator: FormBuilderValidators.required(errorText: 'Escribe tu nombre'),
                  ),
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 12),
                  AccessField(
                    label: 'Contraseña',
                    controller: _passwordController,
                    obscureText: true,
                    // errorText enseña el motivo si la API rechaza la contraseña, junto a su campo
                    errorText: auth.passwordError,
                    // Al escribir de nuevo, el motivo del rechazo anterior ya no vale
                    onChanged: (_) {
                      if (auth.passwordError != null) auth.clearError();
                    },
                    // La API pide mínimo 8 caracteres: es lo único que impide enviar el formulario
                    validator: FormBuilderValidators.minLength(8, errorText: 'Mínimo 8 caracteres'),
                  ),
                  // Indicador de fortaleza (débil, media o fuerte) y lista de lo que le falta a la contraseña.
                  // Se actualiza con cada carácter. Solo ayuda: no bloquea nada, la API solo exige 8 caracteres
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
                  const SizedBox(height: 12),
                  AccessField(
                    label: 'Repite la contraseña',
                    controller: _confirmController,
                    obscureText: true,
                    // Solo se comprueba aquí: a la API le llega una sola contraseña
                    validator: RegexModel.validator([RegexModel.sameAs(_passwordController, title: 'Las contraseñas no coinciden')]),
                  ),
                  if (auth.error != null) ...[const SizedBox(height: 16), FormMessage(auth.error!)],
                  const SizedBox(height: 12),
                  MetalButton(label: 'Crear cuenta', kind: MetalButtonKind.gold, busy: auth.loading, onPressed: _submit),
                  // Una sola línea (no Wrap): al partirse en dos, «Entrar» caía fuera de
                  // 390x844 (app-spotter#360). Si el texto no cabe, se reduce de tamaño
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('¿Ya tienes cuenta?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          auth.clearError();
                          Get.back();
                        },
                        child: const Text('Entrar'),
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
