import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/home/metal_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../nav_bar_helpers.dart';

void main() {
  Future<void> pump(WidgetTester tester, {int index = 0, double width = 390, double scale = 1, bool still = false, ValueChanged<int>? onTap}) {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale), disableAnimations: still),
        child: Scaffold(bottomNavigationBar: MetalNavBar(index: index, onDestinationSelected: onTap ?? (_) {})),
      ),
    ));
  }

  Rect thumb(WidgetTester tester) => tester.getRect(find.byKey(const ValueKey<String>('nav-bar-thumb')));

  testWidgets('enseña el nombre de las cinco secciones y avisa al tocar una', (tester) async {
    int? tapped;
    await pump(tester, onTap: (i) => tapped = i);

    for (final name in ['Entrenar', 'Plan', 'Progreso', 'Comidas', 'Perfil']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.text('Comidas'));
    expect(tapped, 3);
  });

  testWidgets('el pasador queda detrás de la sección elegida', (tester) async {
    for (var i = 0; i < 5; i++) {
      await pump(tester, index: i, still: true);
      await tester.pump();

      final slot = tester.getRect(find.byKey(navSlotKey(['entrenar', 'plan', 'progreso', 'comidas', 'perfil'][i])));
      expect(thumb(tester).center.dx, moreOrLessEquals(slot.center.dx, epsilon: 0.5));
      expect(isNavSelected(tester, ['entrenar', 'plan', 'progreso', 'comidas', 'perfil'][i]), isTrue);
    }
  });

  testWidgets('a 320 px y con la letra al 130 % nada se sale y cada hueco se puede tocar', (tester) async {
    await pump(tester, width: 320, scale: 1.3);

    expect(tester.takeException(), isNull);
    expect(navPillRect(tester).height, 66);
    for (final id in ['entrenar', 'plan', 'progreso', 'comidas', 'perfil']) {
      final slot = tester.getSize(find.byKey(navSlotKey(id)));
      expect(slot.width, greaterThanOrEqualTo(44));
      expect(slot.height, greaterThanOrEqualTo(44));
    }
  });
}
