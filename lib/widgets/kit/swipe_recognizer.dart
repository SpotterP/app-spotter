import 'package:flutter/gestures.dart';

// El arrastre de borrar: decide a los 9 px y, si el dedo va en vertical, lo deja pasar a la lista
class SwipeRecognizer extends HorizontalDragGestureRecognizer {
  SwipeRecognizer({required this.isOpen, super.debugOwner});

  static const _slop = 9.0;

  // Con la fila abierta también se puede arrastrar hacia la derecha para cerrarla
  final bool Function() isOpen;

  Offset? _origin;
  bool _decided = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _origin = event.position;
    _decided = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_decided && _origin != null && event is PointerMoveEvent) {
      final delta = event.position - _origin!;
      if (delta.dy.abs() > _slop && delta.dy.abs() > delta.dx.abs()) {
        _decided = true;
        resolve(GestureDisposition.rejected);
        stopTrackingPointer(event.pointer);
        return;
      }
      if (delta.dx.abs() > _slop) _decided = true;
    }
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) {
    if (globalDistanceMoved > 0 && !isOpen()) return false;
    return globalDistanceMoved.abs() > _slop;
  }
}
