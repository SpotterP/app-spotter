import 'dart:async';

import 'package:flutter/material.dart';

import 'kit_text.dart';
import 'metal_surface.dart';
import 'pressable.dart';

// El aviso que hay en pantalla: uno nuevo lo sustituye
OverlayEntry? _current;

void _dismiss(OverlayEntry entry) {
  if (_current != entry) return;
  _current = null;
  entry.remove();
}

// Aviso en píldora abajo. Con onUndo sale «Deshacer» y dura 6 s; sin él, 2,6 s
void showNotice(BuildContext context, String message, {IconData icon = Icons.check_rounded, VoidCallback? onUndo, double bottom = 24}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (_current != null) _dismiss(_current!);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Notice(
      key: ObjectKey(entry),
      message: message,
      icon: icon,
      bottom: bottom,
      onDone: () => _dismiss(entry),
      onUndo: onUndo,
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class _Notice extends StatefulWidget {
  const _Notice({super.key, required this.message, required this.icon, required this.bottom, required this.onDone, this.onUndo});

  final String message;
  final IconData icon;
  final double bottom;
  final VoidCallback onDone;
  final VoidCallback? onUndo;

  @override
  State<_Notice> createState() => _NoticeState();
}

class _NoticeState extends State<_Notice> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: widget.onUndo == null ? 2600 : 6000), widget.onDone);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _undo() {
    if (!_timer.isActive) return;
    _timer.cancel();
    widget.onDone();
    widget.onUndo!();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final ink = onMetal(context, Metal.chrome);
    final shape = BorderRadius.circular(99);
    final decoration = metalDecoration(context, Metal.chrome, borderRadius: shape);

    return Positioned(
      left: 16,
      right: 16,
      bottom: widget.bottom + media.viewInsets.bottom + media.padding.bottom,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reducedMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child)),
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              container: true,
              liveRegion: true,
              child: DecoratedBox(
                decoration: decoration,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18, 7, widget.onUndo == null ? 18 : 8, 7),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 28),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, size: 20, color: ink),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.message,
                            style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 15, fontWeight: FontWeight.w700, color: ink),
                          ),
                        ),
                        if (widget.onUndo != null) ...[
                          const SizedBox(width: 10),
                          Pressable(
                            onTap: _undo,
                            child: DecoratedBox(
                              decoration: BoxDecoration(borderRadius: shape, color: ink.withValues(alpha: 0.13)),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 44),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 15),
                                  child: Center(
                                    widthFactor: 1,
                                    heightFactor: 1,
                                    child: Text(
                                      'Deshacer',
                                      style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 15, fontWeight: FontWeight.w700, color: ink),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
