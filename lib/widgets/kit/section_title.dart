import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'pressable.dart';

// El título de un apartado, con un detalle a la derecha o una acción. Trae su separación de arriba y abajo
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.detail, this.action, this.onAction, this.trailing});

  final String title;
  final String? detail;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // La acción y lo de la derecha miden 44: se quita margen para que el título no se mueva
    final tall = action != null || trailing != null;
    // Lo de la derecha ocupa lo suyo, y como mucho media pantalla: el resto es para el título
    final pieces = [detail, action, trailing].nonNulls.length;
    final side = BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width / (pieces > 1 ? pieces + 2 : 2));
    return Padding(
      padding: EdgeInsets.fromLTRB(4, tall ? 16 : 26, 4, tall ? 0 : 10),
      child: Row(
        crossAxisAlignment: tall ? CrossAxisAlignment.center : CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 19, height: 1.25, fontWeight: FontWeight.w700, color: p.ink),
              ),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: side,
              child: Text(detail!, textAlign: TextAlign.end, style: TextStyle(fontSize: 14, color: p.inkMuted)),
            ),
          ],
          if (action != null) ...[
            const SizedBox(width: 10),
            Pressable(
              onTap: onAction,
              child: ConstrainedBox(
                constraints: side.copyWith(minWidth: 44, minHeight: 44),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(action!, textAlign: TextAlign.end, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accentText)),
                ),
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}
