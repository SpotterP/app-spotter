import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

// Micro-interacción de pulsación táctil al estilo iOS (recent.design): al presionar,
// el hijo se encoge a [pressedScale] con una animación corta y nítida
// (easeOutCubic); al soltar, vuelve a 1.0 con un resorte (SpringSimulation) que da
// el "clic" elástico, y si se suelta a mitad del encogido rebota desde donde está.
// Con `MediaQuery.disableAnimationsOf` no hay escala. Si no se pasan callbacks,
// sigue dando feedback visual con `Listener` sin robarle el tap a un InkWell o
// ElevatedButton interior.
class TactilePress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final Duration duration;
  final bool enabled;
  final BorderRadius? borderRadius;

  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
    this.duration = const Duration(milliseconds: 110),
    this.enabled = true,
    this.borderRadius,
  });

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> with SingleTickerProviderStateMixin {
  // El valor del controlador ES la escala en vivo: 1.0 en reposo, el objetivo
  // mientras se pulsa y el rebote del resorte al soltar. Unbounded empieza en 0,
  // así que se fija a 1.0 en el alta.
  late final AnimationController _controller = AnimationController.unbounded(vsync: this)..value = 1.0;
  bool _pressed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pressDown() {
    if (!widget.enabled) return;
    setState(() => _pressed = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      // Sin animaciones: la escala se queda en 1.0 directamente.
      _controller.stop();
      _controller.value = 1.0;
      return;
    }

    _controller.animateTo(
      widget.pressedScale,
      duration: widget.duration,
      curve: Curves.easeOutCubic,
    );
  }

  void _pressUp(VoidCallback? tap) {
    if (_pressed) setState(() => _pressed = false);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1.0;
      if (tap != null) tap();
      return;
    }

    // Resorte desde la escala actual (aunque se suelte a mitad del encogido)
    // hasta 1.0, con ligero desborde elástico.
    final simulation = SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 380, damping: 24),
      _controller.value,
      1.0,
      0,
    );
    _controller.animateWith(simulation);
    if (tap != null) tap();
  }

  @override
  Widget build(BuildContext context) {
    final child = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Transform.scale(
        scale: MediaQuery.disableAnimationsOf(context) ? 1.0 : _controller.value,
        child: widget.child,
      ),
    );

    final content = widget.borderRadius != null
        ? ClipRRect(borderRadius: widget.borderRadius!, child: child)
        : child;

    // Con callbacks, GestureDetector para tener tap/long-press con la mecánica
    // estándar (multitap, cancelación con scroll). Sin callbacks, solo Listener:
    // feedback visual sin competir con el InkWell interior.
    if (widget.onTap != null || widget.onLongPress != null) {
      return GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled ? (_) => _pressDown() : null,
        onTapUp: widget.enabled ? (_) => _pressUp(widget.onTap) : null,
        onTapCancel: widget.enabled ? () => _pressUp(null) : null,
        child: content,
      );
    }
    return Listener(
      onPointerDown: widget.enabled ? (_) => _pressDown() : null,
      onPointerUp: widget.enabled ? (_) => _pressUp(null) : null,
      onPointerCancel: widget.enabled ? (_) => _pressUp(null) : null,
      child: content,
    );
  }
}