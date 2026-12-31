import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/workout.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/initials.dart';

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// La fecha larga en español: "Jueves, 10 de diciembre". Sin intl para no depender de inicializar el idioma
String longDate(DateTime d) => '${weekDays[d.weekday - 1].$2}, ${d.day} de ${_months[d.month - 1]}';

// La cabecera de Entrenar: el logo, "HOLA, MARTA" con la fecha debajo y, a la derecha, el avatar
// (la foto si la hay, y si no las iniciales)
class TrainingHeader extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final DateTime today;

  const TrainingHeader({super.key, required this.name, this.avatarUrl, required this.today});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstName = name.trim().split(RegExp(r'\s+')).first;

    return Row(
      children: [
        SvgPicture.asset('assets/logos/spotter-simbolo.svg', height: 36, semanticsLabel: 'Spotter'),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // El saludo: la etiqueta del diseño, en MAYÚSCULAS y con aire entre letras
              Text('HOLA, ${firstName.toUpperCase()}', style: AppTheme.figure(context, size: 20)),
              const SizedBox(height: 2),
              Text(longDate(today), style: AppTheme.label(context, size: 9.5)),
            ],
          ),
        ),
        Container(
          // El avatar con el borde de la chapa, para que no quede plano sobre el fondo
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? AppColors.chromeEdge : AppColors.chromeLightEdge),
          ),
          child: CircleAvatar(
            radius: 19,
            backgroundColor: scheme.primaryContainer,
            foregroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
            // Si la foto no carga se quedan las iniciales de debajo
            onForegroundImageError: avatarUrl == null ? null : (_, __) {},
            child: Text(initialsOf(name), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: scheme.onPrimaryContainer)),
          ),
        ),
      ],
    );
  }
}
