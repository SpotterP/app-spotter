import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import 'kit_text.dart';
import 'metal_surface.dart';

// La hoja que sube desde abajo, con su asa. Deja sitio al teclado y no pasa del 90 % de alto
Future<T?> showKitSheet<T>(BuildContext context, {required WidgetBuilder builder, String? title, bool scrollable = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x9E000000),
    sheetAnimationStyle: reducedMotion(context) ? AnimationStyle.noAnimation : null,
    builder: (_) => _KitSheet(builder: builder, title: title, scrollable: scrollable),
  );
}

class _KitSheet extends StatelessWidget {
  const _KitSheet({required this.builder, required this.title, required this.scrollable});

  final WidgetBuilder builder;
  final String? title;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final media = MediaQuery.of(context);
    const shape = BorderRadius.vertical(top: Radius.circular(34));
    final keyboard = media.viewInsets.bottom;
    final body = Builder(builder: builder);

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.min(media.size.height * 0.9, media.size.height - keyboard)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: p.surface,
            gradient: p.brightness == Brightness.dark ? p.cardGradient : null,
          ),
          child: MetalBevel(
            metal: Metal.plain,
            borderRadius: shape,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Handle(),
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + media.padding.bottom),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (title != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Semantics(
                                header: true,
                                child: Text(title!.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 26)),
                              ),
                            ),
                          Flexible(child: scrollable ? SingleChildScrollView(child: body) : body),
                        ],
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

// El asa moleteada, como el agarre de una barra
class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      label: 'Cerrar',
      onTap: () => Navigator.of(context).pop(),
      child: SizedBox(
        height: 32,
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: CustomPaint(
              size: const Size(58, 9),
              painter: _KnurlPainter(Color.lerp(p.borderStrong, Colors.white, 0.45)!, p.borderStrong),
            ),
          ),
        ),
      ),
    );
  }
}

class _KnurlPainter extends CustomPainter {
  const _KnurlPainter(this.top, this.bottom);

  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fill = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]).createShader(rect);
    canvas.drawRect(rect, fill);
    final line = Paint()
      ..color = const Color(0x57000000)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width + size.height; x += 4.5) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
    }
  }

  @override
  bool shouldRepaint(_KnurlPainter old) => old.top != top || old.bottom != bottom;
}
