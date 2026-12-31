import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// El botón de la app. Primario: amarillo con degradado vertical (parece metal pulido), texto oscuro,
// radio 18 y las letras en MAYÚSCULAS con tracking ancho. Secundario: la misma chapa que las tarjetas.
// El amarillo es SOLO para la acción principal de cada pantalla.
class ChromeButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  // El primario es el amarillo; el secundario, la chapa oscura con borde
  final bool primary;
  // Ocupa todo el ancho disponible (los botones de guardar, entrar, empezar...)
  final bool expand;
  // Más bajo, para los botones dentro de una tarjeta pequeña
  final bool dense;

  const ChromeButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.primary = true,
    this.expand = false,
    this.dense = false,
  });

  const ChromeButton.secondary({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.expand = false,
    this.dense = false,
  }) : primary = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null;
    const radius = 18.0;

    // El degradado del primario es el del amarillo de Spotter, de claro arriba a intenso abajo
    final gradient = primary
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.spotMetalTop, AppColors.spotMetalMid, AppColors.spotMetalBottom],
            stops: [0, 0.55, 1],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [AppColors.chromeButtonTop, AppColors.chromeButtonBottom]
                : const [AppColors.chromeLightTop, AppColors.chromeLightEnd],
          );

    final foreground = primary
        ? AppColors.onSpotMetal
        : (dark ? AppColors.darkInk : AppColors.lightInk);
    final border = primary
        ? Border.all(color: AppColors.spotPressed.withValues(alpha: 0.55))
        : Border.all(color: dark ? AppColors.chromeEdge : AppColors.chromeLightEdge);

    final button = Opacity(
      // Apagado, el botón que no se puede pulsar se ve entero pero sin brillo
      opacity: enabled ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: gradient,
          border: border,
          boxShadow: primary
              ? [
                  BoxShadow(
                    color: AppColors.spot.withValues(alpha: dark ? 0.22 : 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            // El destello del toque, oscuro sobre el amarillo y claro sobre la chapa
            splashColor: foreground.withValues(alpha: 0.12),
            highlightColor: foreground.withValues(alpha: 0.06),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 20, vertical: dense ? 9 : 14),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: dense ? 16 : 18, color: foreground),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      // Las letras del botón van siempre en mayúsculas, como en el diseño
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Hanken Grotesk',
                        fontSize: dense ? 11 : 12.5,
                        fontWeight: FontWeight.w800,
                        // 0.14em del tamaño: el tracking ancho del diseño
                        letterSpacing: (dense ? 11 : 12.5) * 0.14,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
