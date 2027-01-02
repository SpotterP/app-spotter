import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_drawing/path_drawing.dart';

import '../models/body_muscles.dart';
import '../theme/app_palette.dart';

// Los trazados de una vista de la figura (frente o espalda), ya leídos del SVG.
// El SVG tiene su dibujo en coordenadas de 0 a 200 de ancho y 0 a 430 de alto.
class BodyShapes {
  // El cuerpo entero (fondo), su contorno, la piel (cabeza, manos, pies) y los detalles finos
  final Path silhouette;
  final Path silhouetteEdge;
  final Path skin;
  final Path detail;
  // Un trazado por músculo, con su id, en el orden en que se dibujan
  final Map<String, Path> muscles;

  BodyShapes({required this.silhouette, required this.silhouetteEdge, required this.skin, required this.detail, required this.muscles});

  // El músculo que hay en un punto del dibujo (coordenadas del SVG), o null si no hay ninguno.
  // Se mira del último al primero, porque el último dibujado es el que queda encima.
  String? muscleAt(Offset point) {
    for (final id in muscles.keys.toList().reversed) {
      if (muscles[id]!.contains(point)) return id;
    }
    return null;
  }
}

// Ancho y alto del dibujo del SVG
const bodyViewBox = Size(200, 430);

// La mitad derecha del SVG es la izquierda en espejo: translate(200 0) scale(-1 1)
final _mirror = Float64List.fromList([-1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 200, 0, 0, 1]);

// Cada <path id="..." [transform="..."] d="..."/> del SVG. Los ids que salen dos veces (izquierda
// y espejo derecho) se juntan en un solo trazado.
final _pathTag = RegExp(r'<path\s+id="([^"]+)"(\s+transform="[^"]*")?\s+d="([^"]+)"\s*/>');

// Lee un SVG de la figura y saca sus trazados. Los ids que no son músculos son los del fondo
BodyShapes parseBodyShapes(String svg) {
  final paths = <String, Path>{};

  for (final match in _pathTag.allMatches(svg)) {
    final id = match.group(1)!;
    var path = parseSvgPathData(match.group(3)!);
    if (match.group(2) != null) path = path.transform(_mirror);
    paths.putIfAbsent(id, Path.new).addPath(path, Offset.zero);
  }

  const background = {'silhouette', 'silhouette-edge', 'skin', 'detail'};

  return BodyShapes(
    silhouette: paths['silhouette'] ?? Path(),
    silhouetteEdge: paths['silhouette-edge'] ?? Path(),
    skin: paths['skin'] ?? Path(),
    detail: paths['detail'] ?? Path(),
    muscles: {
      for (final e in paths.entries)
        if (!background.contains(e.key)) e.key: e.value
    },
  );
}

// Lee los dos SVG de assets/body una sola vez y se acuerda de lo leído
class BodyAssets {
  static final _loaded = <BodyView, BodyShapes>{};

  // Lo ya leído de una vista, o null si todavía no se ha leído. Así la figura sale al instante al volver a ella
  static BodyShapes? cached(BodyView view) => _loaded[view];

  static Future<BodyShapes> load(BodyView view, {AssetBundle? bundle}) async {
    final known = _loaded[view];
    if (known != null) return known;

    final name = view == BodyView.front ? 'body-front' : 'body-back';
    final svg = await (bundle ?? rootBundle).loadString('assets/body/$name.svg');

    return _loaded[view] = parseBodyShapes(svg);
  }
}

// Cómo se colorea la figura: por lo entrenado (amarillo, tonos 1 a 4) o por la recuperación
// (tonos 1 rojo, 2 naranja y 3 verde). En los dos, el tono 0 es gris
enum BodyFigureMode { trained, recovery }

// Los colores de la figura según el tema (claro u oscuro)
class BodyFigureColors {
  final Color body;
  final Color skin;
  final Color silhouette;
  final Color edge;
  // Los 4 tonos de intensidad, del más suave al más fuerte
  final List<Color> intensity;
  // Rojo, naranja y verde de la recuperación
  final List<Color> recovery;
  final Color highlight;
  final Color shadow;
  final Color selection;

  BodyFigureColors({
    required this.body,
    required this.skin,
    required this.silhouette,
    required this.edge,
    required this.intensity,
    required this.recovery,
    required this.highlight,
    required this.shadow,
    required this.selection,
  });

  factory BodyFigureColors.of(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = context.palette;

    return BodyFigureColors(
      body: palette.figureBody,
      skin: palette.figureSkin,
      silhouette: palette.figureSilhouette,
      edge: palette.figureEdge,
      intensity: palette.figureIntensity,
      recovery: palette.figureRecovery,
      // Brillo arriba a la izquierda y sombra abajo, para dar volumen
      highlight: Colors.white.withValues(alpha: dark ? 0.16 : 0.55),
      shadow: Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
      selection: palette.ink,
    );
  }

  // Color de un tono: 0 es gris (sin entrenar o sin datos) y desde 1 los tonos del modo (intensidad o recuperación)
  Color levelColor(int level, [BodyFigureMode mode = BodyFigureMode.trained]) {
    final tones = mode == BodyFigureMode.trained ? intensity : recovery;
    return level <= 0 ? body : tones[(level - 1).clamp(0, tones.length - 1)];
  }
}

// La figura del cuerpo, de frente y de espalda una al lado de la otra, con cada músculo coloreado según su tono (0 a 4).
// mode dice qué significan los tonos: lo entrenado (amarillo, por defecto) o la recuperación (rojo, naranja y verde).
// Es reutilizable: quien la use decide los tonos (`levels`, por id de músculo) y qué hace al tocar uno.
// Al tocar un músculo avisa con onMuscleTap y lo marca con un contorno (selectedId).
// Las dos figuras se reparten el ancho que haya (en el móvil, la mitad cada una) y se pintan en vectores
// a la resolución de la pantalla, así que no pierden calidad al cambiar de tamaño. maxWidth es el ancho máximo de cada una.
class BodyFigure extends StatelessWidget {
  const BodyFigure({super.key, required this.levels, this.selectedId, this.onMuscleTap, this.maxWidth = 220, this.mode = BodyFigureMode.trained, this.showLabels = true, this.tones});

  // Tono (0 a 4) de cada músculo, por id. Los que no salen se ven en gris
  final Map<String, int> levels;
  final String? selectedId;
  final ValueChanged<String>? onMuscleTap;
  final double maxWidth;
  final BodyFigureMode mode;
  // Color propio de algunos músculos, por id; manda sobre el de su tono (rangos de fuerza, molestias)
  final Map<String, Color>? tones;
  // Si se escribe "Frente" y "Espalda" bajo cada figura (en las tarjetas pequeñas de Plan no)
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    Widget side(BodyView view, String label) => Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BodySide(view: view, levels: levels, selectedId: selectedId, onMuscleTap: onMuscleTap, mode: mode, tones: tones),
                if (showLabels) ...[
                  const SizedBox(height: 6),
                  Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
                ],
              ],
            ),
          ),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        side(BodyView.front, 'Frente'),
        const SizedBox(width: 8),
        side(BodyView.back, 'Espalda'),
      ],
    );
  }
}

// Un lado de la figura (frente o espalda)
class _BodySide extends StatelessWidget {
  const _BodySide({required this.view, required this.levels, required this.selectedId, required this.onMuscleTap, required this.mode, required this.tones});

  final BodyView view;
  final Map<String, Color>? tones;
  final BodyFigureMode mode;
  final Map<String, int> levels;
  final String? selectedId;
  final ValueChanged<String>? onMuscleTap;

  // Lo que dice el lector de pantalla de esta vista: qué músculos hay en cada estado
  String _summary(BodyShapes shapes) {
    final title = view == BodyView.front ? 'Figura del cuerpo de frente' : 'Figura del cuerpo de espalda';
    List<String> names(bool Function(int level) test) =>
        [for (final m in bodyMuscles.values) if (shapes.muscles.containsKey(m.id) && test(levels[m.id] ?? 0)) m.name];

    if (mode == BodyFigureMode.trained) {
      final marked = names((l) => l > 0);
      return marked.isEmpty ? '$title. Ningún músculo marcado.' : '$title. Músculos marcados: ${marked.join(', ')}.';
    }

    final groups = [
      ('Cargados', names((l) => l == 1)),
      ('Casi recuperados', names((l) => l == 2)),
      ('Recuperados', names((l) => l >= 3)),
    ];
    final parts = [for (final (label, list) in groups) if (list.isNotEmpty) '$label: ${list.join(', ')}.'];
    return parts.isEmpty ? '$title. Sin datos de recuperación.' : '$title. ${parts.join(' ')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = BodyFigureColors.of(context);

    return AspectRatio(
      aspectRatio: bodyViewBox.width / bodyViewBox.height,
      child: FutureBuilder<BodyShapes>(
        future: BodyAssets.load(view),
        initialData: BodyAssets.cached(view),
        builder: (context, snapshot) {
          final shapes = snapshot.data;
          if (shapes == null) return const SizedBox.shrink();

          return LayoutBuilder(
            builder: (context, box) {
              // El dibujo se escala para llenar el ancho; el toque se devuelve a coordenadas del SVG
              final scale = box.maxWidth / bodyViewBox.width;

              return Semantics(
                container: true,
                explicitChildNodes: true,
                label: _summary(shapes),
                hint: onMuscleTap == null ? null : 'Toca un músculo para ver sus detalles',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // El lector de pantalla no tiene coordenadas: activa los nodos por músculo del pintor
                  excludeFromSemantics: true,
                  onTapUp: (details) {
                    final id = shapes.muscleAt(details.localPosition / scale);
                    if (id != null) onMuscleTap?.call(id);
                  },
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _BodyPainter(shapes: shapes, levels: levels, selectedId: selectedId, colors: colors, mode: mode, onMuscleTap: onMuscleTap, tones: tones),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  _BodyPainter({required this.shapes, required this.levels, required this.selectedId, required this.colors, required this.mode, required this.onMuscleTap, required this.tones});

  final Map<String, Color>? tones;

  final ValueChanged<String>? onMuscleTap;

  final BodyShapes shapes;
  final Map<String, int> levels;
  final String? selectedId;
  final BodyFigureColors colors;
  final BodyFigureMode mode;

  // Una pasada de brillo y sombra sobre una pieza: da relieve sin cambiar su color
  void _volume(Canvas canvas, Path path) {
    final shader = RadialGradient(
      center: const Alignment(-0.24, -0.44),
      radius: 0.85,
      colors: [colors.highlight, colors.highlight.withValues(alpha: 0), colors.shadow],
      stops: const [0, 0.45, 1],
    ).createShader(path.getBounds());

    canvas.drawPath(path, Paint()..shader = shader);
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / bodyViewBox.width);

    canvas.drawPath(shapes.silhouette, Paint()..color = colors.silhouette);
    canvas.drawPath(shapes.silhouetteEdge, _stroke(colors.edge, 1.3));
    canvas.drawPath(shapes.skin, Paint()..color = colors.skin);
    _volume(canvas, shapes.skin);

    for (final entry in shapes.muscles.entries) {
      canvas.drawPath(entry.value, Paint()..color = tones?[entry.key] ?? colors.levelColor(levels[entry.key] ?? 0, mode));
      _volume(canvas, entry.value);
    }

    // Contorno del músculo tocado
    final selected = shapes.muscles[selectedId];
    if (selected != null) canvas.drawPath(selected, _stroke(colors.selection, 1.2));

    canvas.drawPath(shapes.detail, _stroke(colors.edge, 0.8));
  }

  String _muscleState(int level) {
    if (mode == BodyFigureMode.trained) return level > 0 ? 'marcado' : 'sin marcar';
    return switch (level) { <= 0 => 'sin datos', 1 => 'cargado', 2 => 'casi recuperado', _ => 'recuperado' };
  }

  // Un nodo activable por músculo, solo si la figura se puede tocar
  @override
  SemanticsBuilderCallback? get semanticsBuilder {
    final onTap = onMuscleTap;
    if (onTap == null) return null;

    return (size) {
      final scale = size.width / bodyViewBox.width;
      return [
        for (final entry in shapes.muscles.entries)
          if (bodyMuscles[entry.key] case final muscle?)
            CustomPainterSemantics(
              key: ValueKey(entry.key),
              rect: Rect.fromPoints(entry.value.getBounds().topLeft * scale, entry.value.getBounds().bottomRight * scale),
              properties: SemanticsProperties(
                label: '${muscle.name}, ${_muscleState(levels[entry.key] ?? 0)}',
                textDirection: TextDirection.ltr,
                button: true,
                selected: entry.key == selectedId,
                onTap: () => onTap(entry.key),
              ),
            ),
      ];
    };
  }

  @override
  bool shouldRebuildSemantics(_BodyPainter old) => true;

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.shapes != shapes ||
      old.tones != tones ||
      old.levels != levels ||
      old.selectedId != selectedId ||
      old.mode != mode ||
      old.colors.body != colors.body ||
      old.colors.selection != colors.selection;
}
