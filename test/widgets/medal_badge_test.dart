import 'package:app_spotter/models/muscle_rank.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/achievements_screen.dart';
import 'package:app_spotter/widgets/medal_badge.dart';
import 'package:app_spotter/widgets/muscle_ranks_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('MedalBadge widget', () {
    testWidgets('renders all unlocked tiers with CustomPaint and default trophy glyph', (tester) async {
      for (final tier in MedalTier.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: MedalBadge(
                  tier: tier,
                  shape: MedalBadge.shapeForTier(tier),
                  size: 40,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(MedalBadge), findsOneWidget);
        expect(
          find.descendant(of: find.byType(MedalBadge), matching: find.byType(CustomPaint)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: find.byType(MedalBadge), matching: find.byIcon(Icons.emoji_events_rounded)),
          findsOneWidget,
        );
      }
    });

    testWidgets('renders all geometric shapes in light and dark themes', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final shape in MedalShape.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                body: Center(
                  child: MedalBadge(
                    tier: MedalTier.gold,
                    shape: shape,
                    size: 48,
                  ),
                ),
              ),
            ),
          );

          expect(find.byType(MedalBadge), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('renders accessible matte locked state with lock glyph', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MedalBadge(
                tier: MedalTier.gold,
                shape: MedalShape.shield,
                locked: true,
                size: 36,
                semanticLabel: 'Medalla bloqueada de 125 kg',
              ),
            ),
          ),
        ),
      );

      expect(
        find.descendant(of: find.byType(MedalBadge), matching: find.byIcon(Icons.lock_outline)),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Medalla bloqueada de 125 kg'), findsOneWidget);
    });

    testWidgets('respects custom icon and semanticLabel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MedalBadge(
                tier: MedalTier.emerald,
                shape: MedalShape.hexagon,
                icon: Icons.bolt_rounded,
                semanticLabel: 'Rango Diamante',
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Rango Diamante'), findsOneWidget);
    });

    test('maps muscle ranks and weights to expected medal tiers', () {
      expect(MedalBadge.tierForRank('Bronce'), MedalTier.bronze);
      expect(MedalBadge.tierForRank('Plata'), MedalTier.silver);
      expect(MedalBadge.tierForRank('Oro'), MedalTier.gold);
      expect(MedalBadge.tierForRank('Platino'), MedalTier.platinum);
      expect(MedalBadge.tierForRank('Diamante'), MedalTier.emerald);
      expect(MedalBadge.tierForRank('Principiante'), MedalTier.silver);

      expect(MedalBadge.tierForWeight(40), MedalTier.bronze);
      expect(MedalBadge.tierForWeight(75), MedalTier.silver);
      expect(MedalBadge.tierForWeight(100), MedalTier.gold);
      expect(MedalBadge.tierForWeight(125), MedalTier.platinum);
      expect(MedalBadge.tierForWeight(160), MedalTier.emerald);
    });
  });

  group('MedalBadge integration', () {
    testWidgets('AchievementsScreen renders unlocked and locked MedalBadges', (tester) async {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async => {
          'achievements': [
            {
              'exercise': {'_id': 'e1', 'name': 'Press banca'},
              'bestWeight': 100,
              'unlocked': [
                {'weight': 50, 'date': '2026-11-02T12:00:00.000Z'},
                {'weight': 100, 'date': '2026-11-20T12:00:00.000Z'},
              ],
              'next': 125,
            },
          ],
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const MaterialApp(home: AchievementsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final badges = tester.widgetList<MedalBadge>(find.byType(MedalBadge)).toList();
      expect(badges.length, 3);
      expect(badges.where((b) => !b.locked).length, 2);
      expect(badges.where((b) => b.locked).length, 1);
      expect(find.bySemanticsLabel('Medalla desbloqueada de 100 kg'), findsOneWidget);
      expect(find.bySemanticsLabel('Medalla bloqueada de 125 kg'), findsOneWidget);
    });

    testWidgets('MuscleRanksCard renders unlocked and locked MedalBadges', (tester) async {
      final ranks = MuscleRanks.fromJson({
        'bodyWeightKg': 80,
        'muscles': [
          {
            'category': 'CHEST',
            'status': 'ready',
            'relativeStrength': 1.25,
            'rank': 'Oro',
            'nextRank': {'name': 'Platino', 'minimum': 1.5},
          },
          {
            'category': 'SHOULDERS',
            'status': 'missing_valid_sets',
          },
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MuscleRanksCard(refreshKey: 'test', loader: () async => ranks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badges = tester.widgetList<MedalBadge>(find.byType(MedalBadge)).toList();
      expect(badges.length, 2);
      expect(badges[0].locked, isFalse);
      expect(badges[0].tier, MedalTier.gold);
      expect(badges[1].locked, isTrue);
      expect(find.bySemanticsLabel('Rango Oro'), findsOneWidget);
      expect(find.bySemanticsLabel('Sin rango'), findsOneWidget);
    });
  });
}
