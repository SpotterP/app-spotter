import 'dart:ui' show Tristate;

import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/pressable.dart';
import 'package:app_spotter/widgets/theme_mode_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child, {ThemeData? theme, bool disableAnimations = false}) {
    return MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }

  group('ThemeModePicker', () {
    testWidgets('renders Automático, Claro, and Oscuro options with >=48dp touch targets', (tester) async {
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.system, onChanged: (_) {})),
      );

      for (final label in ['Automático', 'Claro', 'Oscuro']) {
        final labelFinder = find.text(label);
        expect(labelFinder, findsOneWidget);
        final inkWellFinder = find.ancestor(of: labelFinder, matching: find.byType(Pressable));
        expect(inkWellFinder, findsOneWidget);
        final size = tester.getSize(inkWellFinder);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('calls onChanged with tapped ThemeMode', (tester) async {
      final changes = <ThemeMode>[];
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.system, onChanged: changes.add)),
      );

      await tester.tap(find.text('Claro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oscuro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automático'));
      await tester.pumpAndSettle();

      expect(changes, [ThemeMode.light, ThemeMode.dark, ThemeMode.system]);
    });

    testWidgets('exposes button and selected semantics for active option only', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.dark, onChanged: (_) {})),
      );

      SemanticsNode nodeFor(String label) {
        return tester.getSemantics(find.bySemanticsLabel(label));
      }

      final systemNode = nodeFor('Automático');
      final lightNode = nodeFor('Claro');
      final darkNode = nodeFor('Oscuro');

      expect(systemNode.flagsCollection.isButton, isTrue);
      expect(systemNode.flagsCollection.isSelected, Tristate.isFalse);
      expect(lightNode.flagsCollection.isButton, isTrue);
      expect(lightNode.flagsCollection.isSelected, Tristate.isFalse);
      expect(darkNode.flagsCollection.isButton, isTrue);
      expect(darkNode.flagsCollection.isSelected, Tristate.isTrue);

      handle.dispose();
    });

    testWidgets('the pill sits under the active option', (tester) async {
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.light, onChanged: (_) {})),
      );

      final pill = tester.widget<AnimatedAlign>(find.byType(AnimatedAlign));
      expect(pill.alignment, Alignment.center);
    });

    testWidgets('uses Duration.zero when disableAnimations is true', (tester) async {
      await tester.pumpWidget(
        wrap(
          ThemeModePicker(selected: ThemeMode.system, onChanged: (_) {}),
          disableAnimations: true,
        ),
      );

      expect(tester.widget<AnimatedAlign>(find.byType(AnimatedAlign)).duration, Duration.zero);
    });
  });
}
