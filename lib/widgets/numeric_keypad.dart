import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../theme/app_palette.dart';
import 'tactile_press.dart';

// Qué casilla está editando el teclado numérico y qué pasa al cambiar o pulsar Siguiente
class NumericKeypadTarget {
  final TextEditingController controller;
  // true para kg (permite coma y ±2,5); false para reps (enteros y ±1)
  final bool decimal;
  final String label;
  final VoidCallback onChanged;
  final VoidCallback onNext;
  // Peso del que parte ±2,5 cuando el campo está vacío: el último anotado en la tabla.
  // Si es null no hay nada de qué partir y el campo se queda como está
  final double? Function()? baseWeight;
  // La primera cifra que se escribe sustituye lo que había, en vez de añadirse al final
  final bool replaceOnType;

  const NumericKeypadTarget({
    required this.controller,
    required this.decimal,
    required this.label,
    required this.onChanged,
    required this.onNext,
    this.baseWeight,
    this.replaceOnType = false,
  });
}

// Teclado numérico propio para apuntar kg y reps durante el entrenamiento:
// dígitos 0–9, coma decimal, −2,5 / +2,5 (o −1 / +1 en reps), Borrar, flecha para ocultar y Siguiente.
// Al salir sube desde abajo con un fundido y cada tecla se hunde al pulsarla.
class NumericKeypad extends StatefulWidget {
  final NumericKeypadTarget target;
  final VoidCallback onHide;

  const NumericKeypad({super.key, required this.target, required this.onHide});

  @override
  State<NumericKeypad> createState() => _NumericKeypadState();
}

class _NumericKeypadState extends State<NumericKeypad>
    with SingleTickerProviderStateMixin {
  // Una sola pasada al montarse el teclado: no se repite al cambiar de casilla
  late final AnimationController _entrance = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220));
  late final Animation<double> _slide =
      CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic);
  late final Animation<double> _fade = CurvedAnimation(
      parent: _entrance, curve: const Interval(0, 0.8, curve: Curves.easeOut));
  bool _started = false;
  // true mientras no se ha tocado lo que ya había en la casilla
  late bool _fresh = widget.target.replaceOnType;

  @override
  void didUpdateWidget(covariant NumericKeypad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) _fresh = widget.target.replaceOnType;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1.0;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  NumericKeypadTarget get target => widget.target;

  // Lo que hay en la casilla antes de añadir algo: nada si la cifra va a sustituirlo
  String _take() {
    final text = _fresh ? '' : target.controller.text;
    _fresh = false;
    return text;
  }

  void _appendDigit(String digit) {
    final text = _take();
    target.controller.text = '$text$digit';
    target.onChanged();
  }

  void _appendComma() {
    if (!target.decimal) return;
    final text = _take();
    if (text.contains(',') || text.contains('.')) return;
    target.controller.text = text.isEmpty ? '0,' : '$text,';
    target.onChanged();
  }

  void _backspace() {
    final text = target.controller.text;
    if (text.isEmpty) return;
    // Recién abierta, borrar quita todo lo que había
    target.controller.text = _fresh ? '' : text.substring(0, text.length - 1);
    _fresh = false;
    target.onChanged();
  }

  void _step(double delta) {
    _fresh = false;
    final raw = target.controller.text.trim().replaceAll(',', '.');
    var current = double.tryParse(raw);
    if (current == null && target.decimal) {
      // Campo vacío: ±2,5 parte del último peso anotado en la tabla. Sin fila previa no se inventa nada
      current = target.baseWeight?.call();
      if (current == null) return;
    }
    // Las reps, en cambio, siguen saltando desde 0 como siempre
    current ??= 0;
    final next = (current + delta).clamp(0.0, 9999.0);
    target.controller.text = target.decimal
        ? formatWeight(next).replaceAll('.', ',')
        : next.round().toString();
    target.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final step = target.decimal ? 2.5 : 1.0;
    final minusLabel = target.decimal ? '−2,5' : '−1';
    final plusLabel = target.decimal ? '+2,5' : '+1';
    final reduce = MediaQuery.disableAnimationsOf(context);

    final keypad = DecoratedBox(
      // El teclado sale como una chapa más: radio arriba, degradado y borde, en vez de un plano gris
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.buttonAltTop, palette.buttonAltBottom],
        ),
        border: Border(
            top: BorderSide(
                color: palette.cardEdge)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                target.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              _row([
                _key(context, '1', () => _appendDigit('1')),
                _key(context, '2', () => _appendDigit('2')),
                _key(context, '3', () => _appendDigit('3')),
                _key(context, 'Borrar', _backspace, secondary: true),
              ]),
              const SizedBox(height: 6),
              _row([
                _key(context, '4', () => _appendDigit('4')),
                _key(context, '5', () => _appendDigit('5')),
                _key(context, '6', () => _appendDigit('6')),
                _key(context, minusLabel, () => _step(-step), secondary: true),
              ]),
              const SizedBox(height: 6),
              _row([
                _key(context, '7', () => _appendDigit('7')),
                _key(context, '8', () => _appendDigit('8')),
                _key(context, '9', () => _appendDigit('9')),
                _key(context, plusLabel, () => _step(step), secondary: true),
              ]),
              const SizedBox(height: 6),
              _row([
                _key(context, ',', target.decimal ? _appendComma : null),
                _key(context, '0', () => _appendDigit('0')),
                _iconKey(context, Icons.keyboard_arrow_down, 'Ocultar teclado',
                    widget.onHide,
                    secondary: true),
                _key(context, 'Siguiente', target.onNext, accent: true),
              ]),
            ],
          ),
        ),
      ),
    );

    if (reduce) return keypad;

    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
          .animate(_slide),
      child: FadeTransition(opacity: _fade, child: keypad),
    );
  }

  Widget _row(List<Widget> children) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: children[i]),
        ],
      ],
    );
  }

  Widget _key(BuildContext context, String label, VoidCallback? onPressed,
      {bool secondary = false, bool accent = false}) {
    return _buildKey(
      context,
      onPressed: onPressed,
      secondary: secondary,
      accent: accent,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _iconKey(BuildContext context, IconData icon, String tooltip,
      VoidCallback? onPressed,
      {bool secondary = false, bool accent = false}) {
    return Tooltip(
      message: tooltip,
      child: _buildKey(
        context,
        onPressed: onPressed,
        secondary: secondary,
        accent: accent,
        child: Icon(icon, size: 24, semanticLabel: tooltip),
      ),
    );
  }

  Widget _buildKey(BuildContext context,
      {required VoidCallback? onPressed,
      required Widget child,
      bool secondary = false,
      bool accent = false}) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final bg = accent
        ? palette.accent
        : (secondary ? scheme.surfaceContainerHighest : scheme.surface);
    final fg = accent ? palette.onAccent : scheme.onSurface;

    return TactilePress(
      pressedScale: 0.93,
      duration: const Duration(milliseconds: 90),
      enabled: onPressed != null,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 44,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          // Sin el degradado de oro del tema: de oro solo «Siguiente»
          ).copyWith(backgroundBuilder: (context, states, child) => child!),
          child: child,
        ),
      ),
    );
  }
}
