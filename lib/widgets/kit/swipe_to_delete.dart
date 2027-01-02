import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../theme/app_palette.dart';
import 'kit_text.dart';
import 'swipe_recognizer.dart';

// Fila que se borra deslizándola a la izquierda: un poco descubre el botón «Borrar» y más de la mitad
// (o un golpe rápido) la borra al soltar. Sin gesto: acción de accesibilidad y tecla Supr
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({
    required Key super.key,
    required this.child,
    required this.onDelete,
    this.enabled = true,
    this.peek = false,
    this.radius = 99,
    this.label = 'Borrar',
  });

  final Widget child;
  final VoidCallback onDelete;
  final bool enabled;
  // La primera vez se asoma un momento para enseñar que se desliza
  final bool peek;
  final double radius;
  final String label;

  // El asomo sale una sola vez mientras la app está abierta
  @visibleForTesting
  static void resetPeek() => _SwipeToDeleteState._peeked = false;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete> with TickerProviderStateMixin {
  static const _openWidth = 104.0;
  static _SwipeToDeleteState? _open;
  static bool _peeked = false;

  // Lo que se ha desplazado la fila hacia la izquierda
  late final AnimationController _slide = AnimationController.unbounded(vsync: this);
  late final AnimationController _collapse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  Timer? _peekTimer;
  double _drag = 0;
  bool _dragging = false;
  bool _past = false;
  bool _deleting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.peek || !widget.enabled || _peeked || reducedMotion(context)) return;
    _peeked = true;
    _peekTimer = Timer(const Duration(milliseconds: 1300), () {
      if (_dragging || _open != null) return;
      _animateTo(58);
      _peekTimer = Timer(const Duration(milliseconds: 620), () {
        if (!_dragging && _open != this) _animateTo(0);
      });
    });
  }

  @override
  void didUpdateWidget(SwipeToDelete oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _slide.value != 0) {
      if (_open == this) _open = null;
      _slide.value = 0;
    }
  }

  @override
  void dispose() {
    if (_open == this) _open = null;
    _peekTimer?.cancel();
    _slide.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _animateTo(double x) {
    if (reducedMotion(context)) {
      _slide.value = x;
    } else {
      _slide.animateTo(x, duration: const Duration(milliseconds: 260), curve: const Cubic(0.2, 0.85, 0.25, 1));
    }
  }

  void _close() {
    if (_open == this) _open = null;
    if (!_deleting && _slide.value != 0) _animateTo(0);
  }

  void _start(DragStartDetails details) {
    if (_deleting) return;
    _peekTimer?.cancel();
    if (_open != this) _open?._close();
    _slide.stop();
    _drag = _slide.value;
    _dragging = true;
    _past = false;
  }

  void _update(DragUpdateDetails details) {
    if (!_dragging) return;
    final width = context.size!.width;
    _drag -= details.primaryDelta!;
    final x = _drag.clamp(0.0, width);
    final past = x > width / 2;
    if (past != _past) {
      _past = past;
      past ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick();
    }
    _slide.value = x;
  }

  void _end(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    // Positiva hacia la derecha, en píxeles por segundo
    final velocity = details.primaryVelocity ?? 0;
    final x = _slide.value;
    if (_past || (velocity < -1000 && x > 90)) {
      _delete();
    } else if (x > 40 && velocity < 300) {
      _open = this;
      _animateTo(_openWidth);
    } else {
      _close();
    }
  }

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    _close();
  }

  Future<void> _delete() async {
    if (_deleting || !widget.enabled) return;
    if (_open == this) _open = null;
    _peekTimer?.cancel();
    HapticFeedback.mediumImpact();
    if (reducedMotion(context)) {
      _slide.value = 0;
      widget.onDelete();
      return;
    }
    setState(() => _deleting = true);
    _animateTo(context.size!.width + 20);
    await _collapse.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    // La fila vuelve a su sitio por si quien la usa no la quita
    setState(() {
      _deleting = false;
      _past = false;
      _slide.value = 0;
      _collapse.value = 0;
    });
    widget.onDelete();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!widget.enabled || event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.delete) {
      return KeyEventResult.ignored;
    }
    // Dentro de un campo de texto Supr borra letras, no la fila
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorStateOfType<EditableTextState>() != null) return KeyEventResult.ignored;
    _delete();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: TapRegion(
        onTapOutside: (_) {
          if (_open == this) _close();
        },
        child: Semantics(
          container: true,
          customSemanticsActions: widget.enabled ? {CustomSemanticsAction(label: widget.label): _delete} : null,
          child: RawGestureDetector(
            gestures: widget.enabled
                ? {
                    SwipeRecognizer: GestureRecognizerFactoryWithHandlers<SwipeRecognizer>(
                      () => SwipeRecognizer(isOpen: () => _slide.value > 0, debugOwner: this),
                      (recognizer) => recognizer
                        ..onStart = _start
                        ..onUpdate = _update
                        ..onEnd = _end
                        ..onCancel = _cancel,
                    ),
                  }
                : const {},
            child: AnimatedBuilder(
              animation: Listenable.merge([_slide, _collapse]),
              child: widget.child,
              builder: (context, child) => _row(context, child!),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Widget child) {
    final x = math.max(0.0, _slide.value);
    // La altura se recoge en la segunda mitad del borrado
    final height = 1 - const Interval(0.45, 1, curve: Cubic(0.3, 0, 0.2, 1)).transform(_collapse.value);
    return IgnorePointer(
      ignoring: _deleting,
      child: ClipRect(
        clipper: _SwipeClipper(x > 0 || _deleting),
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: height,
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Transform.translate(offset: Offset(-x, 0), child: child),
              if (x > 8) Positioned(right: 0, top: 2, bottom: 2, width: x - 8, child: _button(context, x)),
              // Abierta, tocar la fila solo la cierra
              if (x > 0 && !_dragging && _open == this)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  right: x,
                  child: GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: _close),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // El botón rojo que queda debajo. El lector de pantalla usa la acción de la fila
  Widget _button(BuildContext context, double x) {
    final p = context.palette;
    final shown = ((x - 72) / 28).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: GestureDetector(
        onTap: _delete,
        child: DecoratedBox(
          decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(widget.radius)),
          child: ClipRect(
            child: OverflowBox(
              minWidth: 0,
              maxWidth: double.infinity,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: ((x - 22) / 22).clamp(0.0, 1.0),
                    child: AnimatedScale(
                      scale: _past ? 1.3 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.delete_outline_rounded, size: 21, color: p.onDanger),
                    ),
                  ),
                  ClipRect(
                    child: Align(
                      widthFactor: shown,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: Opacity(
                          opacity: shown,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.onDanger),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Recorta lo que sale por la izquierda al deslizar, dejando sitio a las sombras
class _SwipeClipper extends CustomClipper<Rect> {
  const _SwipeClipper(this.active);

  final bool active;

  @override
  Rect getClip(Size size) => active
      ? Rect.fromLTRB(-20, -14, size.width, size.height + 14)
      : Rect.fromLTRB(-40, -40, size.width + 40, size.height + 40);

  @override
  bool shouldReclip(_SwipeClipper old) => old.active != active;
}
