import 'dart:ui' show Tristate;

import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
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
    testWidgets('renders Sistema, Claro, and Oscuro options with >=48dp touch targets', (tester) async {
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.system, onChanged: (_) {})),
      );

      for (final label in ['Sistema', 'Claro', 'Oscuro']) {
        final labelFinder = find.text(label);
        expect(labelFinder, findsOneWidget);
        final inkWellFinder = find.ancestor(of: labelFinder, matching: find.byType(InkWell));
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
      await tester.tap(find.text('Sistema'));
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

      final systemNode = nodeFor('Sistema');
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

    testWidgets('highlights active option with AppColors.spot border', (tester) async {
      await tester.pumpWidget(
        wrap(ThemeModePicker(selected: ThemeMode.light, onChanged: (_) {})),
      );

      final containers = tester.widgetList<AnimatedContainer>(find.descendant(
        of: find.byType(ThemeModePicker),
        matching: find.byType(AnimatedContainer),
      )).toList();

      expect(containers, hasLength(3));

      bool hasSpotBorder(AnimatedContainer c) {
        final decoration = c.decoration;
        if (decoration is BoxDecoration && decoration.border is Border) {
          final border = decoration.border! as Border;
          return border.top.color == AppColors.spot;
        }
        return false;
      }

      expect(containers.where(hasSpotBorder), hasLength(1));
      expect(hasSpotBorder(containers[1]), isTrue);
    });

    testWidgets('uses Duration.zero when disableAnimations is true', (tester) async {
      await tester.pumpWidget(
        wrap(
          ThemeModePicker(selected: ThemeMode.system, onChanged: (_) {}),
          disableAnimations: true,
        ),
      );

      final containers = tester.widgetList<AnimatedContainer>(find.descendant(
        of: find.byType(ThemeModePicker),
        matching: find.byType(AnimatedContainer),
      ));

      for (final container in containers) {
        expect(container.duration, Duration.zero);
      }
    });
  });
}
