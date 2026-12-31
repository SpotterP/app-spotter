import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// El panel de abajo: de oro cuando toca hacer una serie y liso durante el descanso, para que sus
// botones de acero se distingan
class ConsolePanel extends StatelessWidget {
  const ConsolePanel({super.key, required this.gold, required this.child});

  final bool gold;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MetalSurface(
      metal: gold ? Metal.gold : Metal.plain,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      padding: EdgeInsets.fromLTRB(18, 14, 18, 12 + MediaQuery.paddingOf(context).bottom),
      child: child,
    );
  }
}

// Lo que sobresale en el panel (los botones de − y +, el tipo de serie): sobre oro, un oro más
// claro; sobre acero, otro botón de acero
BoxDecoration raisedDecoration(BuildContext context, {required bool gold}) {
  final shape = BorderRadius.circular(99);
  if (!gold) return metalDecoration(context, Metal.steel, borderRadius: shape);
  // Opaco, para que su sombra no se transparente por dentro
  final accent = context.palette.accent;
  Color lighter(double alpha) => Color.alphaBlend(Colors.white.withValues(alpha: alpha), accent);
  return BoxDecoration(
    borderRadius: shape,
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [lighter(0.5), lighter(0.12)],
    ),
    border: Border.all(color: Colors.black.withValues(alpha: 0.1)),
    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 9, offset: const Offset(0, 4), spreadRadius: -2)],
  );
}

// El título del panel ("Serie 1 de 4") con lo que lleve a la derecha
class ConsoleTop extends StatelessWidget {
  const ConsoleTop({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 22, color: ink)),
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

// La píldora de arriba a la derecha del panel
class ConsoleChip extends StatelessWidget {
  const ConsoleChip({super.key, required this.label, required this.gold, required this.onTap, this.icon, this.semanticLabel});

  final String label;
  final bool gold;
  final VoidCallback onTap;
  final IconData? icon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color;
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: raisedDecoration(context, gold: gold),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
                  if (icon != null) ...[const SizedBox(width: 4), Icon(icon, size: 18, color: ink)],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// El − o el + grande. Si se mantiene pulsado sigue sumando
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.icon, required this.label, required this.gold, required this.onStep});

  final IconData icon;
  final String label;
  final bool gold;
  // Es null cuando no se puede seguir (sin lastre no se baja más)
  final VoidCallback? onStep;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  Timer? _timer;

  void _start() {
    widget.onStep?.call();
    // Se pregunta cada vez: al llegar al tope deja de sumar
    _timer = Timer.periodic(const Duration(milliseconds: 90), (_) => widget.onStep?.call());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Pressable(
        onTap: widget.onStep,
        semanticLabel: widget.label,
        child: Opacity(
          opacity: widget.onStep == null ? 0.4 : 1,
          child: DecoratedBox(
            decoration: raisedDecoration(context, gold: widget.gold),
            child: SizedBox.square(dimension: 62, child: Icon(widget.icon, size: 28, color: DefaultTextStyle.of(context).style.color)),
          ),
        ),
      ),
    );
  }
}

// Una fila de cifra grande entre su − y su +. La cifra es una casilla: al tocarla sale el teclado
class FigureRow extends StatelessWidget {
  const FigureRow({
    super.key,
    required this.fieldKey,
    required this.controller,
    required this.hint,
    required this.unit,
    required this.semanticLabel,
    required this.onTap,
    required this.onTyped,
    this.detail,
    this.minus,
    this.plus,
    this.small = false,
  });

  final Key fieldKey;
  final TextEditingController controller;
  // Lo que se apuntará si no se escribe nada
  final String hint;
  final String unit;
  // Debajo de la unidad: "en total", "cada una"...
  final String? detail;
  final String semanticLabel;
  final VoidCallback onTap;
  final VoidCallback onTyped;
  final Widget? minus;
  final Widget? plus;
  // En letra más pequeña, cuando en vez de una cifra hay palabras ("Tu peso")
  final bool small;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color!;
    final figure = displayStyle(context, size: small ? 31 : 56, color: ink, height: 1.1);
    const none = InputBorder.none;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Row(
        children: [
          SizedBox(width: 62, child: minus),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  IntrinsicWidth(
                    child: Semantics(
                      label: semanticLabel,
                      child: TextField(
                        key: fieldKey,
                        controller: controller,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.none,
                        showCursor: false,
                        onTap: onTap,
                        onChanged: (_) => onTyped(),
                        style: figure,
                        decoration: InputDecoration(
                          hintText: hint,
                          hintStyle: figure,
                          isCollapsed: true,
                          filled: false,
                          border: none,
                          enabledBorder: none,
                          focusedBorder: none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                      ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(unit, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
                        if (detail != null) Text(detail!, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 13, color: ink)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: 62, child: plus),
        ],
      ),
    );
  }
}

// La fila de "qué cargo": el dibujo del material, la frase y un detalle. También dice lo que viene en el descanso
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.leading,
    required this.title,
    this.heading,
    this.detail,
    required this.trailing,
    required this.onTap,
  });

  final Widget leading;
  final String? heading;
  final String title;
  final String? detail;
  final IconData trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color!;
    const small = TextStyle(fontSize: 14, height: 1.25);

    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (heading != null) Text(heading!, style: small),
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
                  if (detail != null && detail!.isNotEmpty) Text(detail!, style: small),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(trailing, size: 20, color: ink.withValues(alpha: 0.6)),
          ],
        ),
      ),
    );
  }
}

// Cuando ya está todo hecho
class DoneConsole extends StatelessWidget {
  const DoneConsole({super.key, required this.saving, required this.onFinish, required this.onAdd});

  final bool saving;
  final VoidCallback onFinish;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ConsoleTop(title: 'Rutina completa'),
        const Padding(
          padding: EdgeInsets.fromLTRB(2, 4, 2, 14),
          child: Text('Has hecho todas las series. Acaba y mira cuánto has movido.', style: TextStyle(fontSize: 17)),
        ),
        MetalButton(
          label: saving ? 'Guardando…' : 'Acabar entreno',
          kind: MetalButtonKind.dark,
          height: 60,
          fontSize: 18,
          busy: saving,
          onPressed: onFinish,
        ),
        TextButton(
          onPressed: onAdd,
          style: TextButton.styleFrom(foregroundColor: ink, minimumSize: const Size(44, 46)),
          child: const Text('Añadir otro ejercicio', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
