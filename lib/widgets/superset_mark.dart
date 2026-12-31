import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

// La etiqueta que marca los ejercicios de una misma superserie
class SupersetMark extends StatelessWidget {
  final int group;

  const SupersetMark({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: palette.accent, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.link, size: 14, color: palette.onAccent),
          const SizedBox(width: 4),
          Text('Superserie $group', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: palette.onAccent)),
        ],
      ),
    );
  }
}
