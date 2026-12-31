import 'package:flutter/material.dart';

import 'chrome_card.dart';

// Un solo componente para lo que se ve cuando no hay datos, cargan o fallan (pantalla 17 del mockup):
// un icono en un círculo amarillo tenue, una frase en negrita, una línea de ayuda y hasta dos acciones.
// La primera es el botón amarillo; la segunda, un botón con borde.
class StateView extends StatelessWidget {
  // null para el estado de carga, que enseña la rueda en vez del icono
  final IconData? icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const StateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  // Sin datos: la frase, la ayuda y hasta dos acciones
  const StateView.empty({
    super.key,
    required this.title,
    this.icon = Icons.inbox_outlined,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  // Cargando: la rueda y "Cargando"
  const StateView.loading({super.key})
      : icon = null,
        title = 'Cargando',
        message = null,
        actionLabel = null,
        onAction = null,
        secondaryLabel = null,
        onSecondary = null;

  // Ha fallado: "No se ha podido cargar", el motivo (si se sabe) y Reintentar
  const StateView.error({super.key, String? message, required VoidCallback onRetry})
      : icon = Icons.error_outline,
        title = 'No se ha podido cargar',
        message = message ?? 'Revisa la conexión. Tus entrenos no se pierden.',
        actionLabel = 'Reintentar',
        onAction = onRetry,
        secondaryLabel = null,
        onSecondary = null;

  @override
  Widget build(BuildContext context) {
    final isLoading = icon == null;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    // Entrada suave al montar (280ms, easeOutCubic): opacidad 0→1, escala 0.96→1.0 y un
    // pequeño ascenso (+8→0). Con las animaciones desactivadas, todo en reposo de golpe.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: disableAnimations ? 1.0 : 0.0, end: 1.0),
      duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 8),
          child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
        ),
      ),
      child: _StateViewContent(
        isLoading: isLoading,
        icon: icon,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        secondaryLabel: secondaryLabel,
        onSecondary: onSecondary,
      ),
    );
  }
}

// El contenido del estado. El icono además hace un pequeño pop al entrar (easeOutBack).
class _StateViewContent extends StatelessWidget {
  final bool isLoading;
  final IconData? icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _StateViewContent({
    required this.isLoading,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconPop(
              animate: !disableAnimations,
              child: Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                // El círculo del icono, con el borde de la chapa y el tinte amarillo tenue
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
                ),
                child: isLoading
                    ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: scheme.primary))
                    : Icon(icon, size: 26, color: scheme.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: onAction, child: Text(actionLabel!))),
            ],
            if (secondaryLabel != null) ...[
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: OutlinedButton(onPressed: onSecondary, child: Text(secondaryLabel!))),
            ],
          ],
        ),
      ),
    );
  }
}

// Pop elástico del icono al montar: de 0.6 a 1.0 con un ligero desborde (easeOutBack),
// sobre los 280ms de la entrada. Con las animaciones desactivadas, estático.
class _IconPop extends StatefulWidget {
  final bool animate;
  final Widget child;

  const _IconPop({required this.animate, required this.child});

  @override
  State<_IconPop> createState() => _IconPopState();
}

class _IconPopState extends State<_IconPop> with SingleTickerProviderStateMixin {
  // El valor del controlador ES la escala en vivo: de 0.6 a 1.0 con desborde elástico
  // (easeOutBack) durante el pop, y 1.0 en reposo. Unbounded empieza en 0, así que se
  // fija a 1.0 en el alta; si se anima, arranca de 0.6.
  late final AnimationController _controller = AnimationController.unbounded(vsync: this)..value = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller.value = 0.6;
      _controller.animateTo(1.0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutBack);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: widget.animate ? _controller.value : 1.0,
        child: child,
      ),
      child: widget.child,
    );
  }
}
