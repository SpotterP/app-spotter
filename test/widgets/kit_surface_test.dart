import 'dart:math' as math;

import 'package:app_spotter/theme/app_palette.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Widget host(Widget child, {ThemeData? theme}) =>
    MaterialApp(theme: theme ?? AppTheme.dark(), home: Scaffold(body: child));

Widget everything() => ListView(
      children: [
        for (final metal in Metal.values) MetalSurface(metal: metal, padding: const EdgeInsets.all(12), child: Text(metal.name)),
        for (final kind in MetalButtonKind.values)
          MetalButton(label: 'Empezar entrenamiento', kind: kind, icon: Icons.add, onPressed: () {}),
        const MetalButton(label: 'Guardando', busy: true, onPressed: null),
        RoundMetalButton(icon: Icons.add, tooltip: 'Añadir', onPressed: () {}),
        PillSelector<int>(
          options: const [PillOption(0, 'Calendario'), PillOption(1, 'Rutinas'), PillOption(2, 'Recordatorios')],
          value: 1,
          onChanged: (_) {},
        ),
        SectionTitle('Tu semana que viene', detail: '3 entrenos', action: 'Ver todo', onAction: () {}),
        KitRow(leading: const Icon(Icons.star), title: 'Press banca', subtitle: '4 series de 10', trailing: const Icon(Icons.chevron_right), onTap: () {}),
      ],
    );

void main() {
  testWidgets('todas las piezas caben a 320 px con letra al 130 % en los ocho temas', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final theme in VisualTheme.values) {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.theme(theme, brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3), disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(body: everything()),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: '${theme.name} ${brightness.name}');
      }
    }
  });

  testWidgets('la tinta de cada material se lee en los ocho temas', (tester) async {
    for (final theme in VisualTheme.values) {
      for (final brightness in Brightness.values) {
        late BuildContext context;
        await tester.pumpWidget(host(Builder(builder: (c) {
          context = c;
          return const SizedBox();
        }), theme: AppTheme.theme(theme, brightness)));
        await tester.pumpAndSettle();
        for (final metal in Metal.values) {
          final decoration = metalDecoration(context, metal);
          for (final stop in (decoration.gradient! as LinearGradient).colors) {
            expect(contrast(onMetal(context, metal), stop), greaterThanOrEqualTo(4.5),
                reason: '${theme.name} ${brightness.name} ${metal.name}');
          }
        }
        final night = brightness == Brightness.dark ? context.palette : context.palette.oppositeBrightness;
        for (final stop in [night.buttonAltTop, night.bg]) {
          expect(contrast(night.accent, stop), greaterThanOrEqualTo(4.5), reason: '${theme.name} botón oscuro');
        }
        expect(contrast(context.palette.onDanger, context.palette.danger), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('los botones responden y el selector marca la opción elegida', (tester) async {
    final handle = tester.ensureSemantics();
    var pressed = 0;
    var value = 'a';
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => Column(children: [
        MetalButton(label: 'Guardar', onPressed: () => pressed++),
        MetalButton(label: 'Ocupado', busy: true, onPressed: () => pressed++),
        RoundMetalButton(icon: Icons.add, tooltip: 'Añadir', size: 40, onPressed: () => pressed++),
        PillSelector<String>(
          options: const [PillOption('a', 'Uno'), PillOption('b', 'Dos', key: Key('dos'))],
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      ]),
    )));
    await tester.tap(find.text('Guardar'));
    await tester.tap(find.text('Ocupado'));
    await tester.tap(find.byTooltip('Añadir'));
    expect(pressed, 2);
    expect(tester.getSize(find.byTooltip('Añadir')), const Size(44, 44));
    await tester.tap(find.byKey(const Key('dos')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(value, 'b');
    expect(tester.getSemantics(find.byKey(const Key('dos'))), isSemantics(isSelected: true, isButton: true));
    handle.dispose();
  });

  testWidgets('el aviso nuevo sustituye al anterior, deshace y se va solo', (tester) async {
    late BuildContext context;
    var undone = 0;
    await tester.pumpWidget(host(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    showNotice(context, 'Primero');
    await tester.pump();
    showNotice(context, 'Serie borrada', onUndo: () => undone++);
    await tester.pumpAndSettle();
    expect(find.text('Primero'), findsNothing);
    await tester.tap(find.text('Deshacer'));
    await tester.pump();
    expect(undone, 1);
    expect(find.text('Serie borrada'), findsNothing);
    showNotice(context, 'Guardado');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    expect(find.text('Guardado'), findsNothing);
  });

  testWidgets('la hoja enseña el título y se cierra', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(host(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    showKitSheet<void>(context, title: 'Descanso', builder: (_) => const SizedBox(height: 2000, child: Text('Contenido')));
    await tester.pumpAndSettle();
    expect(find.text('DESCANSO'), findsOneWidget);
    expect(tester.getSize(find.byType(BottomSheet)).height, lessThanOrEqualTo(600 * 0.9 + 0.1));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    expect(find.text('Contenido'), findsNothing);
  });
}
