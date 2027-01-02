import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> deleted;
  late int tapped;
  setUp(() {
    deleted = [];
    tapped = 0;
    SwipeToDelete.resetPeek();
  });

  Future<void> pumpList(WidgetTester tester, {bool peek = false, Widget? content}) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ListView(
            children: [
              for (final name in ['uno', 'dos'])
                SwipeToDelete(
                  key: Key(name),
                  peek: peek,
                  onDelete: () => deleted.add(name),
                  child: content != null && name == 'uno'
                      ? content
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => tapped++,
                          child: SizedBox(height: 60, child: Center(child: Text(name))),
                        ),
                ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ));

  // Arrastre lento, en pasos pequeños como un dedo
  Future<void> drag(WidgetTester tester, String name, Offset offset) async {
    await tester.timedDrag(find.byKey(Key(name)), offset, const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('un poco deja el botón a 104 y el botón borra una vez', (tester) async {
    await pumpList(tester);
    await drag(tester, 'uno', const Offset(-80, 0));
    expect(deleted, isEmpty);
    expect(tester.getTopLeft(find.text('uno')).dx, lessThan(400 - 104));
    expect(find.text('Borrar'), findsOneWidget);
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(deleted, ['uno']);
    // Si quien la usa no la quita, la fila vuelve entera
    expect(tester.getSize(find.byKey(const Key('uno'))).height, 60);
    expect(find.text('Borrar'), findsNothing);
  });

  testWidgets('más de la mitad o un golpe rápido borran al soltar', (tester) async {
    await pumpList(tester);
    await drag(tester, 'uno', const Offset(-500, 0));
    expect(deleted, ['uno']);
    await tester.fling(find.byKey(const Key('dos')), const Offset(-150, 0), 2000);
    await tester.pumpAndSettle();
    expect(deleted, ['uno', 'dos']);
  });

  testWidgets('el arrastre vertical mueve la lista y el toque sigue funcionando', (tester) async {
    await pumpList(tester);
    await tester.tap(find.text('uno'));
    expect(tapped, 1);
    final before = tester.getTopLeft(find.text('dos')).dy;
    await tester.timedDrag(find.byKey(const Key('dos')), const Offset(-15, -120), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('dos')).dy, lessThan(before));
    expect(find.text('Borrar'), findsNothing);
  });

  testWidgets('solo una abierta, y tocar la fila o fuera la cierra', (tester) async {
    await pumpList(tester);
    await drag(tester, 'uno', const Offset(-80, 0));
    await drag(tester, 'dos', const Offset(-80, 0));
    expect(find.text('Borrar'), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(find.byKey(const Key('dos'))) + const Offset(100, 30));
    await tester.pumpAndSettle();
    expect(find.text('Borrar'), findsNothing);
    expect(tapped, 0);
    await drag(tester, 'uno', const Offset(-80, 0));
    await tester.tapAt(const Offset(100, 500));
    await tester.pumpAndSettle();
    expect(find.text('Borrar'), findsNothing);
    expect(deleted, isEmpty);
  });

  testWidgets('se puede borrar con la acción de accesibilidad y con Supr, pero no desde un campo de texto', (tester) async {
    final handle = tester.ensureSemantics();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await pumpList(tester, content: const SizedBox(height: 60, child: TextField()));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);

    await pumpList(tester, content: Focus(focusNode: focus, child: const SizedBox(height: 60, child: Text('uno'))));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(deleted, ['uno']);

    expect(
      tester.getSemantics(find.text('uno')),
      isSemantics(customActions: [const CustomSemanticsAction(label: 'Borrar')]),
    );
    handle.dispose();
  });

  testWidgets('se asoma una sola vez y se vuelve sola', (tester) async {
    await pumpList(tester, peek: true);
    final start = tester.getTopLeft(find.text('uno')).dx;
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.text('uno')).dx, start - 58);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('uno')).dx, start);
  });
}
