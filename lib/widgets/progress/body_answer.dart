import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../body_figure.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// Los seis grupos del cuerpo, de abajo arriba como en las barras
const bodyGroups = ['LEGS', 'BACK', 'CHEST', 'SHOULDERS', 'ARMS', 'CORE'];

// "piernas", "piernas y core" o "piernas, pecho y core"
String joinGroups(Iterable<String> names) {
  final list = [for (final name in names) name.toLowerCase()];
  if (list.length < 2) return list.join();
  return '${list.sublist(0, list.length - 1).join(', ')} y ${list.last}';
}

String capitalize(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

// La frase grande que contesta a la pregunta de cada vista del cuerpo, con la línea que la explica
class BodyHeadline extends StatelessWidget {
  final String title;
  final String text;

  const BodyHeadline({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: displayStyle(context, size: 28))),
        const SizedBox(height: 6),
        Text(text, style: TextStyle(color: context.palette.inkMuted)),
      ],
    );
  }
}

// Los colores de la figura, con su nombre
class BodyLegend extends StatelessWidget {
  final List<(Color, String)> items;

  const BodyLegend(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final (color, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: p.border)),
              ),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 5),
                Flexible(child: Text(label, style: TextStyle(fontSize: 13, color: p.inkMuted))),
              ],
            ],
          ),
      ],
    );
  }
}

// Un grupo en la lista: su nombre, una barra fina y lo que se lee a la derecha
class BodyRow extends StatelessWidget {
  final String label;
  // Cuánto de la barra se llena, de 0 a 1
  final double fill;
  final Color color;
  final String value;
  final Widget? badge;
  // Una línea más debajo
  final String? detail;
  final VoidCallback? onTap;

  const BodyRow({
    super.key,
    required this.label,
    required this.fill,
    required this.color,
    required this.value,
    this.badge,
    this.detail,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(flex: 4, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: fill, minHeight: 6, color: color, backgroundColor: p.border),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (badge != null) ...[badge!, const SizedBox(width: 6)],
                      Flexible(
                        // Con insignia, el lector de pantalla ya lo dice por ella
                        child: ExcludeSemantics(
                          excluding: badge != null,
                          child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontSize: 14, color: p.inkMuted)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (detail != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(detail!, style: TextStyle(fontSize: 13, color: p.inkMuted)),
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Pressable(onTap: onTap, borderRadius: BorderRadius.circular(12), child: row);
  }
}

// La figura centrada, sin crecer demasiado en pantallas anchas
class BodyAnswerFigure extends StatelessWidget {
  final BodyFigure figure;

  const BodyAnswerFigure(this.figure, {super.key});

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child: figure));
}
