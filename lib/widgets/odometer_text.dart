import 'package:flutter/material.dart';

// Cuenta odómetro al estilo recent.design: cada cifra es una ventana con forma de
// rodillo; cuando el dígito de esa posición cambia, las cifras rodantes pasan por
// dentro (la siguiente sube si el número crece, baja si decrece) mientras los
// caracteres que no cambian (",", ".", "%", letras, espacios) se quedan quietos y
// nítidos. El ancho se reserva siempre con el ancho del dígito máximo (tabular),
// así el texto nunca salta de tamaño aunque el número cambie de longitud.
class OdometerText extends StatelessWidget {
  final String value;
  final TextStyle? style;
  final Duration duration;
  final Curve curve;
  final TextAlign? textAlign;
  final String? semanticsLabel;
  final bool disableAnimations;

  const OdometerText({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 360),
    this.curve = Curves.easeOutCubic,
    this.textAlign,
    this.semanticsLabel,
    this.disableAnimations = false,
  });

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final effective = (style ?? base).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final reducedMotion = disableAnimations || MediaQuery.disableAnimationsOf(context);

    final text = Semantics(
      label: semanticsLabel ?? value,
      excludeSemantics: true,
      child: _OdometerLayout(
        value: value,
        style: effective,
        textAlign: textAlign,
        animate: !reducedMotion,
        duration: duration,
        curve: curve,
      ),
    );
    return text;
  }
}

// Con varias posiciones, cada dígito necesita su propia animación independiente.
class _OdometerLayout extends StatelessWidget {
  final String value;
  final TextStyle style;
  final TextAlign? textAlign;
  final bool animate;
  final Duration duration;
  final Curve curve;

  const _OdometerLayout({
    required this.value,
    required this.style,
    required this.textAlign,
    required this.animate,
    required this.duration,
    required this.curve,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate) return _StaticRun(value: value, style: style, textAlign: textAlign);

    final cells = <Widget>[];
    for (final ch in value.characters) {
      final isDigit = _isDigit(ch);
      cells.add(
        isDigit
            ? _DigitCell(character: ch, style: style, duration: duration, curve: curve)
            : _OdometerSizedBox(style: style, child: Text(ch, style: style)),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: cells,
    );
  }
}

// Valor sin animar (o modo "menos movimiento"): el texto tal cual, con el ancho
// reservado para que los layouts sean idénticos a la versión animada.
class _StaticRun extends StatelessWidget {
  final String value;
  final TextStyle style;
  final TextAlign? textAlign;

  const _StaticRun({required this.value, required this.style, this.textAlign});

  @override
  Widget build(BuildContext context) => _OdometerSizedBox(
        style: style,
        child: Text(value, style: style, textAlign: textAlign),
      );
}

bool _isDigit(String ch) {
  if (ch.characters.length != 1) return false;
  final code = ch.codeUnitAt(0);
  return code >= 0x30 && code <= 0x39;
}

// Cache de anchos: el ancho reservado de cada dígito es el del dígito más ancho
// (tabular), para que el texto no salte de tamaño cuando cambian las cifras.
class _DigitWidthCache {
  final Map<TextStyle, double> cache = {};

  double digitWidth(TextStyle style) => cache.putIfAbsent(style, () {
        final painter = TextPainter(textDirection: TextDirection.ltr);
        var widest = 0.0;
        for (var d = 0; d <= 9; d++) {
          painter
            ..text = TextSpan(text: '$d', style: style)
            ..layout();
          if (painter.width > widest) widest = painter.width;
        }
        return widest;
      });
}

// Un cache global basta aquí: el TextStyle clave solo crece cuando cambia el estilo,
// que es lo que se espera en una app con temas fijos.
final _DigitWidthCache _sharedDigitWidths = _DigitWidthCache();

// Ventana con recorte vertical (clip) por la que rodan las cifras del dígito.
class _DigitCell extends StatefulWidget {
  final String character;
  final TextStyle style;
  final Duration duration;
  final Curve curve;

  const _DigitCell({
    required this.character,
    required this.style,
    required this.duration,
    required this.curve,
  });

  @override
  State<_DigitCell> createState() => _DigitCellState();
}

class _DigitCellState extends State<_DigitCell> {
  String _current = '';
  bool _increasing = true;

  @override
  void initState() {
    super.initState();
    _current = widget.character;
  }

  @override
  void didUpdateWidget(covariant _DigitCell old) {
    super.didUpdateWidget(old);
    if (widget.character != old.character && _current != widget.character) {
      _increasing = widget.character.codeUnitAt(0) >= _current.codeUnitAt(0);
      _current = widget.character;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _OdometerSizedBox(
      style: widget.style,
      child: ClipRect(
        child: AnimatedSwitcher(
          duration: widget.duration,
          switchInCurve: widget.curve,
          switchOutCurve: widget.curve,
          transitionBuilder: (child, animation) => _RollingTransition(
            animation: animation,
            // Al crecer la cifra nueva entra desde abajo y la vieja sale hacia arriba;
            // al decrecer, al revés (efecto rodillo).
            slideUp: _increasing,
            child: child,
          ),
          child: Text(_current, style: widget.style, key: ValueKey<String>(_current)),
        ),
      ),
    );
  }
}

// Caja con el ancho reservado del dígito más ancho para la celda que se le pase.
class _OdometerSizedBox extends StatelessWidget {
  final TextStyle style;
  final Widget child;

  const _OdometerSizedBox({required this.style, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: _sharedDigitWidths.digitWidth(style),
        child: child,
      );
}

class _RollingTransition extends StatelessWidget {
  final Widget child;
  final Animation<double> animation;
  final bool slideUp;

  const _RollingTransition({
    required this.child,
    required this.animation,
    required this.slideUp,
  });

  @override
  Widget build(BuildContext context) {
    final t = animation.value;
    // El rodillo siempre sube (el nuevo dígito entra desde abajo) salvo al
    // decrecer, que baja. La saliente se aleja en el sentido contrario al
    // entrar. Opacidad suave para que el rodillo no parpadee.
    final progress = slideUp ? 1.0 - t : t - 1.0;
    return Opacity(
      opacity: 0.35 + 0.65 * t,
      child: FractionalTranslation(
        translation: Offset(0, progress),
        child: child,
      ),
    );
  }
}