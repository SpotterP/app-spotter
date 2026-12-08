import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// La etiqueta que marca los ejercicios de una misma superserie
class SupersetMark extends StatelessWidget {
  final int group;

  const SupersetMark({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: AppColors.spot, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.link, size: 14, color: AppColors.onSpot),
          const SizedBox(width: 4),
          Text('Superserie $group', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.onSpot)),
        ],
      ),
    );
  }
}
