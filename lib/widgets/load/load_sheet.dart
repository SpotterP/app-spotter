import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../utils/equipment.dart';
import '../../utils/weight_load.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';
import '../session/set_rows.dart';
import 'height_dialog.dart';
import 'load_drawing.dart';
import 'load_memory.dart';
import 'pin_stack.dart';

// Lo que se ve de cada lado y de frente de cada disco, en la hoja
final _sideSizes = {25.0: const Size(32, 136), 20.0: const Size(30, 136), 15.0: const Size(28, 116), 10.0: const Size(27, 96), 5.0: const Size(26, 74), 2.5: const Size(26, 58), 1.25: const Size(29, 48)};
final _faceSizes = {25.0: 48.0, 20.0: 48.0, 15.0: 45.0, 10.0: 42.0, 5.0: 39.0, 2.5: 36.0, 1.25: 34.0};

// La hoja para poner el peso de una serie, según con qué se haga: discos en la barra o en la máquina,
// lastre, mancuernas del perchero o el pasador de la máquina
Future<void> showLoadSheet(
  BuildContext context, {
  required SetRows rows,
  required int index,
  required LoadMemory memory,
  required VoidCallback onChanged,
  double? lastHeight,
}) =>
    showKitSheet<void>(
      context,
      builder: (_) => _LoadSheet(rows: rows, index: index, memory: memory, onChanged: onChanged, lastHeight: lastHeight),
    );

class _LoadSheet extends StatefulWidget {
  const _LoadSheet({required this.rows, required this.index, required this.memory, required this.onChanged, this.lastHeight});

  // La altura del asiento o la polea de la última vez
  final double? lastHeight;

  final SetRows rows;
  final int index;
  final LoadMemory memory;
  final VoidCallback onChanged;

  @override
  State<_LoadSheet> createState() => _LoadSheetState();
}

class _LoadSheetState extends State<_LoadSheet> {
  String get _id => widget.rows.exercise.exercise.id;

  Equipment get _equipment => equipmentOf(widget.rows.exercise.exercise) ?? Equipment.stack;

  double get _weight => widget.rows.weight(widget.index) ?? startWeight(_equipment);

  // La barra solo pesa en los ejercicios de barra
  double get _bar => _equipment == Equipment.barbell ? widget.memory.bar(_id) : 20;

  PlateLoad get _load => platesFor(_equipment, _weight, bar: _bar, chosen: widget.memory.plates[_id]);

  void _setWeight(double weight) {
    widget.rows.rows[widget.index].weight.text = kilos(weight.clamp(0, maxLoad));
    widget.rows.typed(widget.index);
    widget.onChanged();
    setState(() {});
  }

  // Los discos puestos a mano mandan: el total es lo que suman
  void _setPlates(List<double> plates) {
    final sorted = [...plates]..sort((a, b) => b.compareTo(a));
    widget.memory.plates[_id] = sorted;
    _setWeight(weightWithPlates(_equipment, sorted, bar: _bar));
  }

  // Si los discos los ha puesto la persona se quedan y cambia el total; si no, se queda el total
  void _setBar(double bar) {
    final load = _load;
    final manual = identical(load.plates, widget.memory.plates[_id]);
    widget.memory.setBar(_id, bar);
    if (manual) {
      _setPlates(load.plates);
    } else {
      widget.onChanged();
      setState(() {});
    }
  }

  void _setHeight(double height) {
    widget.rows.exercise.height = height;
    widget.onChanged();
    setState(() {});
  }

  Future<void> _editHeight() async {
    if (!await editMachineHeight(context, widget.rows.exercise, lastHeight: widget.lastHeight)) return;
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Widget _height(String label) => HeightStepper(
        label: label,
        exerciseId: _id,
        height: widget.rows.exercise.height,
        lastHeight: widget.lastHeight,
        onStep: _setHeight,
        onEdit: _editHeight,
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final equipment = _equipment;
    final weight = _weight;
    final title = equipment == Equipment.bodyweight
        ? (weight == 0 ? 'Sin lastre' : '+${kilos(weight)} kg')
        : '${kilos(weight)} kg';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          liveRegion: true,
          child: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(title.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 34)),
              if (equipment == Equipment.dumbbell) Text('en cada mano', style: TextStyle(fontSize: 14, color: p.inkMuted)),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text('${widget.rows.exercise.exercise.displayName()}, serie ${widget.index + 1}', style: TextStyle(color: p.inkMuted)),
        const SizedBox(height: 14),
        ...switch (equipment) {
          Equipment.barbell || Equipment.plateMachine => _plateParts(context),
          Equipment.bodyweight => _ballastParts(context),
          Equipment.dumbbell => _rackParts(context),
          Equipment.stack || Equipment.cable => _stackParts(context),
        },
        const SizedBox(height: 18),
        MetalButton(label: 'Listo', kind: MetalButtonKind.gold, onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _note(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: context.palette.inkMuted)),
      );

  // No caben más de diez discos ni se pasa del peso máximo
  bool _fits(PlateLoad load, double size) =>
      load.plates.length < 10 && weightWithPlates(_equipment, [...load.plates, size], bar: _bar) <= maxLoad;

  // La fila de discos que se pueden poner
  Widget _plateRow(BuildContext context, PlateLoad load, String where) {
    return Row(
      children: [
        for (final size in plateSizes)
          Expanded(
            child: Pressable(
              semanticLabel: 'Poner uno de ${kilos(size)} $where',
              onTap: _fits(load, size) ? () => _setPlates([...load.plates, size]) : null,
              child: SizedBox(
                height: 58,
                child: Center(
                  child: FittedBox(
                    child: MetalSurface(
                      metal: Metal.steel,
                      radius: 99,
                      child: SizedBox.square(
                        dimension: _faceSizes[size],
                        child: Center(child: Text(kilos(size), textScaler: TextScaler.noScaling, style: displayStyle(context, size: 13.5))),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _plateParts(BuildContext context) {
    final p = context.palette;
    final load = _load;
    final barbell = _equipment == Equipment.barbell;
    final total = load.plates.fold<double>(0, (sum, plate) => sum + _sideSizes[plate]!.width);
    final steel = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [p.borderStrong, p.inkMuted, p.borderStrong],
      ),
      borderRadius: BorderRadius.circular(4),
    );

    return [
      SizedBox(
        height: 146,
        child: LayoutBuilder(
          builder: (context, box) {
            // Si no caben, los discos se estrechan. La barra, los topes y los huecos no
            final room = box.maxWidth - 77 - 3 * load.plates.length;
            final scale = total == 0 ? 1.0 : (room / total).clamp(0.3, 1.0);
            // La barra llega de lado a lado de la hoja
            return OverflowBox(
              maxWidth: box.maxWidth + 40,
              child: Row(
                children: [
                  Container(
                    width: 70,
                    height: 13,
                    decoration: steel,
                    child: const CustomPaint(painter: _KnurlPainter()),
                  ),
                  Container(width: 11, height: 42, decoration: steel),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(height: 20, decoration: steel),
                        Row(
                          children: [
                            const SizedBox(width: 4),
                            for (var i = 0; i < load.plates.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 3),
                                child: Pressable(
                                  semanticLabel: 'Quitar el de ${kilos(load.plates[i])} de cada lado',
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _setPlates([...load.plates]..removeAt(i)),
                                  child: MetalSurface(
                                    metal: Metal.chrome,
                                    radius: 8,
                                    child: SizedBox(
                                      width: _sideSizes[load.plates[i]]!.width * scale,
                                      height: _sideSizes[load.plates[i]]!.height,
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            kilos(load.plates[i]),
                                            textScaler: TextScaler.noScaling,
                                            style: displayStyle(context, size: 13, color: onMetal(context, Metal.chrome)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (load.plates.isNotEmpty)
                              Container(width: 9, height: 32, margin: const EdgeInsets.only(left: 1), decoration: steel),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 22),
                ],
              ),
            );
          },
        ),
      ),
      _note(
        context,
        load.lighter
            ? 'La barra sola ya pesa ${kilos(load.base)} kg'
            : load.missing > 0
                ? 'No sale justo: sobran ${kilos(load.missing * load.sides)} kg'
                : load.plates.isNotEmpty
                    ? '${platesLabel(load.plates)} por lado'
                    : barbell
                        ? 'Solo la barra'
                        : 'Sin discos',
      ),
      const SizedBox(height: 8),
      _plateRow(context, load, 'a cada lado'),
      _note(context, 'Toca un disco para ponerlo a los dos lados. Tócalo en la barra para quitarlo.'),
      if (barbell) ...[
        const SizedBox(height: 18),
        Text('¿Cuánto pesa la barra?', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        PillSelector<double>(
          options: [for (final bar in barWeights) PillOption(bar, '${kilos(bar)} kg')],
          value: _bar,
          onChanged: _setBar,
          semanticLabel: 'Peso de la barra',
        ),
      ] else ...[
        const SizedBox(height: 18),
        _height('Asiento'),
      ],
    ];
  }

  List<Widget> _ballastParts(BuildContext context) {
    final load = _load;
    return [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 96),
        child: Center(
          child: load.plates.isEmpty
              ? LoadDrawing(equipment: Equipment.bodyweight, weight: 0, plates: const [], color: context.palette.inkMuted)
              : Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    for (var i = 0; i < load.plates.length; i++)
                      Pressable(
                        semanticLabel: 'Quitar el de ${kilos(load.plates[i])}',
                        onTap: () => _setPlates([...load.plates]..removeAt(i)),
                        child: MetalSurface(
                          metal: Metal.chrome,
                          radius: 99,
                          child: SizedBox.square(
                            dimension: _faceSizes[load.plates[i]]! + 14,
                            child: Center(
                              child: Text(
                                kilos(load.plates[i]),
                                textScaler: TextScaler.noScaling,
                                style: displayStyle(context, size: 17, color: onMetal(context, Metal.chrome)),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
      const SizedBox(height: 8),
      _plateRow(context, load, 'en el cinturón'),
      _note(context, load.plates.isEmpty ? 'Toca los discos que te cuelgues del cinturón.' : 'Toca uno de arriba para quitarlo.'),
    ];
  }

  List<Widget> _rackParts(BuildContext context) {
    final p = context.palette;
    final weight = _weight;
    // El perchero enseña hasta un poco más de lo que se lleva
    final top = const [20.0, 30.0, 40.0].firstWhere((limit) => limit >= weight + 2, orElse: () => 50);
    final rack = {...dumbbellRack.where((kg) => kg <= top), if (weight > 0) weight}.toList()..sort();

    return [
      LayoutBuilder(
        builder: (context, box) => Wrap(
          runSpacing: 10,
          children: [
            for (final kg in rack)
              SizedBox(
                width: box.maxWidth / 5,
                child: Pressable(
                  semanticLabel: '${kilos(kg)} kilos',
                  selected: kg == weight,
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _setWeight(kg),
                  child: _Dumbbell(weight: kg, chosen: kg == weight),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text('Se apunta lo que pesa una sola.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: p.inkMuted)),
    ];
  }

  List<Widget> _stackParts(BuildContext context) {
    final load = stackLoad(_weight);
    final cable = _equipment == Equipment.cable;
    final tower = PinStack(weight: _weight, onChanged: _setWeight);
    final settings = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Toca una placa o arrastra el pasador.', style: TextStyle(color: context.palette.inkMuted)),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pesa pequeña'),
          subtitle: const Text('2,5 kg más'),
          value: load.extra > 0,
          onChanged: (on) => _setWeight(load.pin + (on ? smallWeight : 0)),
        ),
        const SizedBox(height: 12),
        _height(cable ? 'Altura de la polea' : 'Asiento'),
      ],
    );

    return [
      LayoutBuilder(
        // Al lado de la torre tienen que caber el − , el número y el +
        builder: (context, box) => box.maxWidth < 336
            ? Column(children: [tower, const SizedBox(height: 14), settings])
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [tower, const SizedBox(width: 24), Expanded(child: settings)],
              ),
      ),
    ];
  }
}

// Una mancuerna del perchero: la elegida sale de cromo y un poco levantada
class _Dumbbell extends StatelessWidget {
  const _Dumbbell({required this.weight, required this.chosen});

  final double weight;
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = 42 + 16 * (weight / 40).clamp(0.0, 1.0);
    final ink = chosen ? onMetal(context, Metal.chrome) : p.ink;

    return SizedBox(
      height: 62,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Container(height: 6, color: p.borderStrong),
          Padding(
            padding: EdgeInsets.only(bottom: chosen ? 12 : 7),
            child: CustomPaint(
              foregroundPainter: _HexOutline(chosen ? p.bg : p.borderStrong),
              child: ClipPath(
                clipper: const _HexClipper(),
                child: DecoratedBox(
                  decoration: metalDecoration(context, chosen ? Metal.chrome : Metal.steel, radius: 0),
                  child: SizedBox(
                    width: size,
                    height: size * 0.88,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(kilos(weight), textScaler: TextScaler.noScaling, style: displayStyle(context, size: 17, color: ink)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HexClipper extends CustomClipper<Path> {
  const _HexClipper();

  @override
  Path getClip(Size size) => Path()
    ..addPolygon([
      Offset(size.width * 0.25, 0),
      Offset(size.width * 0.75, 0),
      Offset(size.width, size.height / 2),
      Offset(size.width * 0.75, size.height),
      Offset(size.width * 0.25, size.height),
      Offset(0, size.height / 2),
    ], true);

  @override
  bool shouldReclip(_HexClipper oldClipper) => false;
}

// El filo de la mancuerna, que el recorte se comería
class _HexOutline extends CustomPainter {
  const _HexOutline(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(const _HexClipper().getClip(size), line);
  }

  @override
  bool shouldRepaint(_HexOutline old) => old.color != color;
}

// El moleteado de la barra: rayas finas cruzadas
class _KnurlPainter extends CustomPainter {
  const _KnurlPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.black.withValues(alpha: 0.34)
      ..strokeWidth = 1;
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width + size.height; x += 4.5) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), line);
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), line);
    }
  }

  @override
  bool shouldRepaint(_KnurlPainter old) => false;
}
