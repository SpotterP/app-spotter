import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Un récord o un logro, con su moneda de oro: dentro lleva el peso del récord o un icono
class RecordCard extends StatelessWidget {
  final String title;
  final String detail;
  final String? coin;
  final IconData icon;

  const RecordCard({super.key, required this.title, required this.detail, this.coin, this.icon = Icons.emoji_events});

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.inkMuted;

    return MetalSurface(
      metal: Metal.plain,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          MetalSurface(
            metal: Metal.gold,
            radius: 99,
            child: SizedBox.square(
              dimension: 52,
              child: Center(
                child: coin == null
                    ? Icon(icon, size: 26)
                    : Padding(
                        padding: const EdgeInsets.all(6),
                        child: FittedBox(child: Text(coin!, style: displayStyle(context, size: 18, color: onMetal(context, Metal.gold)))),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text(detail, style: TextStyle(height: 1.35, color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
