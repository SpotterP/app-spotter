import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// La tarjeta de la app: una chapa de metal con el degradado en diagonal, el borde de 1px y el bisel
// (una línea clara por arriba y una oscura por abajo) que le da el relieve. Radio 20.
//
// Sigue siendo un Card por dentro, así que hereda lo que ya hacía Card (el margen, el recorte de las
// esquinas, el InkWell si algún día se le pone) y los sitios que buscan el Card lo siguen encontrando.
// En oscuro el metal es oscuro; en claro es blanco. El degradado se recorta con el radio de la tarjeta.
class ChromeCard extends StatelessWidget {
  final Widget child;
  // Igual que en Card: separación con lo de al lado
  final EdgeInsetsGeometry margin;
  final double radius;
  // Tinte plano encima del metal, para las tarjetas de aviso (la banda amarilla del entreno pendiente)
  final Color? tint;
  // Si se pasa, la tarjeta se puede pulsar y se hunde al tocarla
  final VoidCallback? onTap;
  // El borde, cuando la tarjeta es lo destacado de la pantalla (el ejercicio que toca, un récord): amarillo.
  // El grosor existe para las tarjetas que lo suben con una animación al aparecer
  final Color? borderColor;
  final double borderWidth;
  // Igual que en Card: el degradado se recorta siempre con el radio, esto solo decide si además
  // se recorta el contenido (una foto, un InkWell)
  final Clip? clipBehavior;

  const ChromeCard({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
    this.radius = 20,
    this.tint,
    this.onTap,
    this.borderColor,
    this.borderWidth = 1,
    this.clipBehavior,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);

    // El degradado base del metal, de arriba a la izquierda a abajo a la derecha. Con tinte, los
    // mismos tres tonos pero mezclados con el color del aviso
    Color mix(Color base) => tint == null ? base : Color.alphaBlend(tint!, base);
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: dark
          ? [mix(AppColors.chromeTop), mix(AppColors.chromeMid), mix(AppColors.chromeEnd)]
          : [mix(AppColors.chromeLightTop), mix(AppColors.chromeLightMid), mix(AppColors.chromeLightEnd)],
      // El tono más oscuro cae pasada la mitad: es lo que hace que parezca una chapa y no un plano
      stops: const [0, 0.58, 1],
    );

    final card = Card(
      margin: EdgeInsets.zero,
      color: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: clipBehavior ?? Clip.antiAlias,
      // El borde va también en la forma del Card (el mismo sitio y color que el del degradado), para que
      // quien mire la tarjeta por dentro vea el borde que tiene
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(color: borderColor ?? (dark ? AppColors.chromeEdge : AppColors.chromeLightEdge), width: borderWidth),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: gradient,
          border: Border.all(color: borderColor ?? (dark ? AppColors.chromeEdge : AppColors.chromeLightEdge), width: borderWidth),
        ),
        // El bisel va encima de todo, debajo del contenido: 1px claro arriba y oscuro abajo
        child: CustomPaint(
          painter: _BevelPainter(
            light: dark ? AppColors.chromeBevelLight : Colors.white,
            edge: borderRadius,
          ),
          child: onTap == null ? child : InkWell(onTap: onTap, child: child),
        ),
      ),
    );

    // La sombra suave de abajo, fuera del Card para que no la recorte el clip de las esquinas
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: dark ? AppColors.chromeShadow : AppColors.chromeLightShadow,
              blurRadius: dark ? 18 : 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: card,
      ),
    );
  }
}

// Pinta el bisel: un trazo de 1px pegado al borde interior, con un degradado que va del blanco de
// arriba a la izquierda al negro de abajo a la derecha. Eso es lo que hace que la tarjeta tenga relieve
class _BevelPainter extends CustomPainter {
  final Color light;
  final BorderRadius edge;

  const _BevelPainter({required this.light, required this.edge});

  @override
  void paint(Canvas canvas, Size size) {
    // Medio píxel hacia dentro para que el trazo no se salga del borde de la tarjeta
    final rect = Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      // El degradado es el bisel: claro arriba, apagado en medio y oscuro abajo
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, light.withValues(alpha: 0), Colors.black.withValues(alpha: 0.55)],
        stops: const [0, 0.55, 1],
      ).createShader(rect);

    canvas.drawRRect(edge.toRRect(rect).deflate(0), paint);
  }

  @override
  bool shouldRepaint(_BevelPainter old) => old.light != light || old.edge != edge;
}
