import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/access_field.dart';
import '../widgets/keycloak_sign_in_section.dart';
import '../widgets/spotter_logo.dart';
import 'forgot_password_screen.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para iniciar sesión. Si el login va bien, el AuthProvider cambia
// y main.dart enseña la pantalla principal solo (no hace falta navegar a mano).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  // La entrada escalonada de la pantalla (logo, campos...) y la sacudida del error,
  // por separado para que una no reinicie la otra.
  late final AnimationController _entrance = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  late final AnimationController _shake = AnimationController.unbounded(vsync: this)..value = 0.0;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.disableAnimationsOf(context)) _entrance.forward();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _entrance.dispose();
    _shake.dispose();
    super.dispose();
  }

  // Cuando llega un error nuevo: aparece desvanecido y con una sacudida horizontal
  // amortiguada (~360ms, tres oscilaciones con decrecimiento) para que se note sin gritar.
  void _onErrorChanged(String? error) {
    if (error == null || error == _lastError) return;
    _lastError = error;
    if (MediaQuery.disableAnimationsOf(context)) return;

    _shake.stop();
    _shake.value = 0.0;
    _shake.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 620, damping: 15),
        0.0,
        1.0,
        0,
      ),
    );
  }

  // El Animation<Offset> de la sacudida: el resorte va de 0 a 1 y una curva lo
  // convierte en el desplazamiento en píxeles del banner (Offset.zero en reposo),
  // así el banner se mueve y el valor queda observable.
  late final Animation<Offset> _shakeAnimation = _shake.drive(_ShakeCurve(offsetOf: _shakeOffset));

  // El desplazamiento de la sacudida: una función del valor del resorte (0→1).
  // La fuerza del resorte (stiffness 620, damping 15) da ~3 oscilaciones amortiguadas
  // en ~360ms. Con las animaciones desactivadas, siempre en reposo.
  Offset _shakeOffset(double t) {
    if (MediaQuery.disableAnimationsOf(context)) return Offset.zero;
    // El resorte puede pasar un poco de 1.0 (desborde); el desplazamiento sigue
    // la función amortiguada en todo su recorrido.
    final v = t.clamp(-0.5, 1.5);
    return Offset(math.sin(v * math.pi * 6) * 7 * math.exp(-v * 6), 0);
  }

  Future<void> _submit() async {
    // Si algún campo no es válido, no llamamos a la API
    if (!_formKey.currentState!.validate()) return;

    await context.read<AuthProvider>().login(_emailController.text.trim(), _passwordController.text);
  }

  // Entrada escalonada: cada pieza entra con su retardo sobre la animación general,
  // subiendo unos píxeles y desvaneciéndose (300ms, easeOutCubic). Con las animaciones
  // desactivadas, todo aparece en reposo de golpe.
  Widget _staggered({required int index, required Widget child}) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final start = (index * 0.14).clamp(0.0, 0.7);
    final end = (start + 0.6).clamp(0.0, 1.0);
    final interval = Interval(start, end, curve: Curves.easeOutCubic);

    return AnimatedBuilder(
      animation: _entrance,
      builder: (context, child) {
        final t = interval.transform(disableAnimations ? 1.0 : _entrance.value);
        return Padding(
          padding: EdgeInsets.only(top: (1 - t) * 18),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    _onErrorChanged(auth.error);

    return ChromeScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // El logo de Spotter, el mismo que en la web; entra primero
                  _staggered(index: 0, child: const SpotterLogo(height: 44)),
                  const SizedBox(height: 24),
                  // En mayúsculas y con la letra de títulos del tema, como en el mockup
                  _staggered(
                    index: 1,
                    child: Text('Entra a entrenar'.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 24),
                  _staggered(
                    index: 2,
                    child: AccessField(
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
                  ),
                  const SizedBox(height: 16),
                  _staggered(
                    index: 3,
                    child: AccessField(
                      label: 'Contraseña',
                      controller: _passwordController,
                      obscureText: true,
                      // Al entrar solo se pide que no esté vacía: la longitud ya se comprobó al registrarse
                      validator: FormBuilderValidators.required(errorText: 'Escribe la contraseña'),
                    ),
                  ),
                  // Aviso y error de la API: aparecen con desvanecido y, el error, con una
                  // sacudida amortiguada. Los dos comparten el mismo Transform de sacudida,
                  // así que solo uno se mueve nunca.
                  AnimatedBuilder(
                    animation: _shakeAnimation,
                    builder: (context, child) => Transform.translate(
                      offset: _shakeAnimation.value,
                      child: child,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Aviso que no es un error (por ejemplo, "Contraseña cambiada")
                        if (auth.notice != null) ...[
                          const SizedBox(height: 16),
                          Text(auth.notice!, style: TextStyle(color: Theme.of(context).colorScheme.primary), textAlign: TextAlign.center),
                        ],
                        // Error de la API (por ejemplo "Email o contraseña incorrectos")
                        if (auth.error != null) ...[
                          const SizedBox(height: 16),
                          TweenAnimationBuilder<double>(
                            key: ValueKey<String>(auth.error!),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            builder: (context, t, child) => Opacity(opacity: t, child: child),
                            child: Text(auth.error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
                          ),
                        ],
                      ],
                    ),
                  ),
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
                      // La etiqueta y la rueda conmutan con un desvanecido corto (180ms)
                      // en vez de cambiarse de golpe
                      child: AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
                        child: auth.loading
                            ? const SizedBox(key: ValueKey<bool>(true), height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text(key: ValueKey<bool>(false), 'Entrar'),
                      ),
                    ),
                  ),
                  // «Entrar con Keycloak», bajo el formulario (solo si hay KEYCLOAK_URL)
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

// La sacudida del banner de error: el resorte va de 0 a 1 y esto lo convierte
// directamente en el desplazamiento horizontal en píxeles, con ~3 oscilaciones
// amortiguadas (Offset.zero en reposo).
class _ShakeCurve extends Animatable<Offset> {
  final Offset Function(double) offsetOf;

  const _ShakeCurve({required this.offsetOf});

  @override
  Offset transform(double t) => offsetOf(t);
}
