import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/voice_dot_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false, ThemeData? theme}) {
    return MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('VoiceDotWaveform', () {
    testWidgets('renders CustomPaint with dot-matrix painter and requested size', (tester) async {
      await tester.pumpWidget(
        wrap(
          const VoiceDotWaveform(
            active: true,
            width: 120,
            height: 32,
          ),
        ),
      );

      final customPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      expect(customPaint.painter, isA<VoiceDotWaveformPainter>());
      expect(tester.getSize(find.byType(VoiceDotWaveform)), const Size(120, 32));
    });

    testWidgets('advances animation phase when active and animations are enabled', (tester) async {
      await tester.pumpWidget(
        wrap(const VoiceDotWaveform(active: true), disableAnimations: false),
      );

      final initialPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final initialPhase = (initialPaint.painter! as VoiceDotWaveformPainter).phase;

      await tester.pump(const Duration(milliseconds: 240));

      final nextPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final nextPhase = (nextPaint.painter! as VoiceDotWaveformPainter).phase;

      expect(nextPhase, isNot(equals(initialPhase)));
    });

    testWidgets('stays static when MediaQuery.disableAnimations is true', (tester) async {
      await tester.pumpWidget(
        wrap(const VoiceDotWaveform(active: true), disableAnimations: true),
      );

      final initialPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final initialPhase = (initialPaint.painter! as VoiceDotWaveformPainter).phase;

      await tester.pump(const Duration(milliseconds: 400));

      final nextPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final nextPhase = (nextPaint.painter! as VoiceDotWaveformPainter).phase;

      expect(nextPhase, equals(initialPhase));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('stays static when inactive', (tester) async {
      await tester.pumpWidget(
        wrap(const VoiceDotWaveform(active: false), disableAnimations: false),
      );

      final initialPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final initialPainter = initialPaint.painter! as VoiceDotWaveformPainter;
      expect(initialPainter.active, isFalse);

      await tester.pump(const Duration(milliseconds: 400));

      final nextPaint = tester.widget<CustomPaint>(find.descendant(
        of: find.byType(VoiceDotWaveform),
        matching: find.byType(CustomPaint),
      ));
      final nextPainter = nextPaint.painter! as VoiceDotWaveformPainter;
      expect(nextPainter.phase, equals(initialPainter.phase));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('exposes semantics label when provided', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(const VoiceDotWaveform(
          active: true,
          semanticsLabel: 'Grabando audio',
        )),
      );

      expect(find.bySemanticsLabel('Grabando audio'), findsOneWidget);
      handle.dispose();
    });
  });
}
