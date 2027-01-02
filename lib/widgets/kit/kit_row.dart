import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'pressable.dart';

// Una fila de lista: algo a la izquierda, título y subtítulo, algo a la derecha y la raya de separación
class KitRow extends StatelessWidget {
  const KitRow({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.onTap, this.last = false});

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  // La última de la lista no lleva raya
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = DecoratedBox(
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: p.border))),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          child: Row(
            children: [
              if (leading != null) ...[
                IconTheme.merge(data: IconThemeData(color: p.inkMuted), child: leading!),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.ink)),
                    if (subtitle != null)
                      Text(subtitle!, style: TextStyle(fontSize: 14, height: 1.35, color: p.inkMuted)),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                IconTheme.merge(data: IconThemeData(color: p.inkMuted), child: trailing!),
              ],
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return row;
    return Pressable(onTap: onTap, borderRadius: BorderRadius.circular(12), child: row);
  }
}
