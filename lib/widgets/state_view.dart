import 'package:flutter/material.dart';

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
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isLoading = icon == null;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: isLoading
                  ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: scheme.primary))
                  : Icon(icon, size: 26, color: scheme.primary),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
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
