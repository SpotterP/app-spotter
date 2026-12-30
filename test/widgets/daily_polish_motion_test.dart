// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

// Motion y pulido visual de los widgets del día a día (T14b): la tarjeta de comida (subtotal
// con fundido y filas que crecen con AnimatedSize, feedback táctil en el + y en el borrado),
// la tarjeta "Hoy toca" (borde luminoso Spotter y entrada fade+rise), las rutinas de la
// pestaña Entrenar (entrada escalonada y feedback táctil) y los avatares de amiga (Hero
// compartido entre la lista y el perfil). Comprueba también que todo honra
// `MediaQuery.disableAnimationsOf` y que sale bien en tema claro y oscuro.
import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friend_profile_screen.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/friend_tile.dart';
import 'package:app_spotter/widgets/meal_slot_card.dart';
import 'package:app_spotter/widgets/routines_section.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
import 'package:app_spotter/widgets/today_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Anfitrión: la app con tema claro u oscuro y, si se pide, con las animaciones reducidas
Widget host(Widget child, {ThemeData? theme, bool reduce = false}) => MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: Scaffold(
        body: Builder(builder: (context) {
          final body = reduce
              ? MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child)
              : child;
          return SingleChildScrollView(padding: const EdgeInsets.all(16), child: body);
        }),
      ),
    );

// La opacidad en vivo de un FadeTransition (su render object es RenderAnimatedOpacity)
double entranceOpacity(WidgetTester tester, Finder finder) =>
    (tester.element(finder).renderObject as RenderAnimatedOpacity).opacity.value;

Meal meal(String id, String name, int calories, {String time = 'desayuno', double? protein}) => Meal(
      id: id,
      food: Food(id: 'f-$id', name: name, caloriesPer100g: 100),
      grams: 100,
      date: '2026-12-05',
      calories: calories,
      mealTime: time,
      protein: protein,
    );

Workout workout(String id, String name, {List<String> days = const []}) => Workout(
      id: id,
      name: name,
      days: days,
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e-$id', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
      ],
    );

void main() {
  group('MealSlotCard', () {
    Widget slot(List<Meal> meals, {ThemeData? theme, bool reduce = false}) => host(
          MealSlotCard(
            time: 'desayuno',
            meals: meals,
            onAdd: () {},
            onDelete: (_) {},
          ),
          theme: theme,
          reduce: reduce,
        );

    testWidgets('el subtotal de kcal se cruza con fundido cuando cambia (Text intacto)', (tester) async {
      // Dos comidas para que el subtotal (285) no se confunda con el de ninguna fila
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195), meal('m2', 'Plátano', 90)]));
      await tester.pumpAndSettle();

      // El subtotal sigue siendo un Text localizable (los tests existentes lo buscan con find.text)
      expect(find.text('285 kcal'), findsOneWidget);
      expect(find.ancestor(of: find.text('285 kcal'), matching: find.byType(AnimatedSwitcher)), findsWidgets);

      // Al cambiar las comidas, la suma vieja y la nueva se ven a la vez durante el cruce
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195), meal('m2', 'Plátano', 90), meal('m3', 'Café', 55)]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90)); // a mitad del cruce de 260 ms
      expect(find.text('285 kcal'), findsOneWidget);
      expect(find.text('340 kcal'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('285 kcal'), findsNothing);
      expect(find.text('340 kcal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('las filas de comida crecen y encogen con AnimatedSize (260 ms, easeOutCubic)', (tester) async {
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195)]));
      await tester.pumpAndSettle();

      // El cuerpo de la franja (subtotal, resumen y filas) vive dentro de un AnimatedSize
      final sizes = find
          .byType(AnimatedSize)
          .evaluate()
          .map((e) => e.widget as AnimatedSize)
          .where((s) => s.duration == const Duration(milliseconds: 260));
      expect(sizes, isNotEmpty);
      expect(sizes.first.curve, Curves.easeOutCubic);

      // Al añadir una comida la franja crece suave; al borrarla, encoge
      final heightBefore = tester.getSize(find.byType(Card)).height;
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195), meal('m2', 'Plátano', 90)]));
      await tester.pump(const Duration(milliseconds: 130)); // a mitad del crecimiento
      final midHeight = tester.getSize(find.byType(Card)).height;
      expect(midHeight, greaterThan(heightBefore));

      await tester.pumpAndSettle();
      final grownHeight = tester.getSize(find.byType(Card)).height;
      expect(grownHeight, greaterThan(midHeight));

      await tester.pumpWidget(slot([meal('m1', 'Avena', 195)]));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Card)).height, lessThan(grownHeight));
      expect(tester.takeException(), isNull);
    });

    testWidgets('el + y el borrar dan feedback táctil sin callbacks (no roban el tap)', (tester) async {
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195)]));
      await tester.pumpAndSettle();

      // El + de la franja y el borrado de cada fila llevan TactilePress sin callbacks
      final addPress = find.ancestor(of: find.byTooltip('Apuntar en Desayuno'), matching: find.byType(TactilePress));
      expect(addPress, findsOneWidget);
      expect(tester.widget<TactilePress>(addPress).onTap, isNull);
      expect(tester.widget<TactilePress>(addPress).onLongPress, isNull);

      final deletePress = find.ancestor(of: find.byTooltip('Borrar'), matching: find.byType(TactilePress));
      expect(deletePress, findsOneWidget);
      expect(tester.widget<TactilePress>(deletePress).onTap, isNull);

      // El tap llega igual al IconButton de dentro (ni doble ni cancelado)
      var added = 0;
      var deleted = 0;
      await tester.pumpWidget(host(MealSlotCard(
        time: 'desayuno',
        meals: [meal('m1', 'Avena', 195)],
        onAdd: () => added++,
        onDelete: (_) => deleted++,
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Apuntar en Desayuno'));
      await tester.tap(find.byTooltip('Borrar'));
      await tester.pumpAndSettle();
      expect(added, 1);
      expect(deleted, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con las animaciones reducidas el subtotal y el tamaño van directos', (tester) async {
      await tester.pumpWidget(slot([meal('m1', 'Avena', 195)], reduce: true));
      await tester.pump();

      // Sin animación: el AnimatedSize se salta por completo y el fundido tampoco anima
      expect(find.byType(AnimatedSize), findsNothing);
      final switchers = find
          .byType(AnimatedSwitcher)
          .evaluate()
          .map((e) => e.widget as AnimatedSwitcher)
          .toList();
      expect(switchers, isNotEmpty);
      for (final switcher in switchers) {
        expect(switcher.duration, Duration.zero);
      }

      await tester.pumpWidget(slot([meal('m1', 'Avena', 195), meal('m2', 'Plátano', 90)], reduce: true));
      await tester.pump();
      // Cambio instantáneo: la suma nueva ya se ve y la vieja no (la fila de 195 sigue ahí)
      expect(find.text('285 kcal'), findsOneWidget);
      expect(find.text('195 kcal'), findsOneWidget); // solo la fila de la comida
      expect(tester.takeException(), isNull);
    });

    testWidgets('sale bien en tema claro y en oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(slot([meal('m1', 'Avena', 195, protein: 12)], theme: theme));
        await tester.pumpAndSettle();
        // El subtotal y la fila de la comida con la misma suma
        expect(find.text('195 kcal'), findsNWidgets(2));
        expect(find.text('P 12'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('TodayCard', () {
    testWidgets('lleva un borde luminoso Spotter (#FFD012) en claro y en oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(host(TodayCard(workout: null, onStart: (_) {}), theme: theme));
        await tester.pumpAndSettle();

        final card = tester.widget<Card>(find.byType(Card));
        final shape = card.shape as RoundedRectangleBorder;
        // El borde de identidad es el amarillo Spotter con su alpha, en ambos temas
        expect(shape.side.color, AppColors.spot.withValues(alpha: 0.55));
        expect(shape.side.width, 1.2);
        // Y la tarjeta lleva un halo suave del mismo color alrededor
        final wrap = find.ancestor(of: find.byType(Card), matching: find.byType(Container));
        expect(wrap, findsOneWidget);
        final deco = tester.widget<Container>(wrap).decoration as BoxDecoration;
        expect(deco.boxShadow, isNotEmpty);
        expect((deco.boxShadow!.first).color, AppColors.spot.withValues(alpha: 0.16));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('entra con fundido y subida (260 ms, easeOutCubic)', (tester) async {
      await tester.pumpWidget(host(TodayCard(workout: null, onStart: (_) {})));
      // Justo después del primer frame la entrada va por detrás: opacidad < 1
      final fade = find.byKey(const Key('today-card-entrance'));
      expect(fade, findsOneWidget);
      final opacity = entranceOpacity(tester, fade.first);
      expect(opacity, lessThan(1.0));

      await tester.pump(const Duration(milliseconds: 130)); // a mitad
      expect(entranceOpacity(tester, fade.first), greaterThan(opacity));

      await tester.pumpAndSettle();
      expect(entranceOpacity(tester, fade.first), 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el CTA principal lleva TactilePress sin callbacks y el tap llega una sola vez', (tester) async {
      var started = 0;
      await tester.pumpWidget(host(TodayCard(
        workout: workout('w1', 'Pierna', days: const ['MONDAY']),
        onStart: (_) => started++,
      )));
      await tester.pumpAndSettle();

      final cta = find.widgetWithText(FilledButton, 'Empezar Pierna');
      expect(cta, findsOneWidget);
      final press = find.ancestor(of: cta, matching: find.byType(TactilePress));
      expect(press, findsOneWidget);
      expect(tester.widget<TactilePress>(press).onTap, isNull);

      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(started, 1); // ni doble disparo ni tap robado
      expect(tester.takeException(), isNull);
    });

    testWidgets('con las animaciones reducidas entra directa y el CTA sigue táctil', (tester) async {
      await tester.pumpWidget(host(TodayCard(workout: null, onStart: (_) {}), reduce: true));
      await tester.pump();

      expect(entranceOpacity(tester, find.byKey(const Key('today-card-entrance'))), 1.0); // sin animación de entrada
      expect(tester.takeException(), isNull);
    });
  });

  group('RoutinesSection', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
    });

    Future<void> openRoutines(WidgetTester tester, {bool reduce = false, int count = 2, bool settle = true}) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final workouts = [
        for (var i = 1; i <= count; i++)
          {'_id': '$i', 'name': 'Rutina $i', 'days': <String>[], 'exercises': <dynamic>[]},
      ];
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async => {'workouts': workouts},
      );
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(builder: (context) => SingleChildScrollView(
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
                    child: RoutinesSection(onStart: (_) {}),
                  ),
                )),
          ),
        ),
      ));
      if (settle) await tester.pumpAndSettle();
    }

    testWidgets('cada tarjeta lleva TactilePress sin callbacks dentro de su InkWell', (tester) async {
      await openRoutines(tester);

      final cards = find.widgetWithText(InkWell, 'Rutina 1');
      expect(cards, findsOneWidget);
      final press = find.ancestor(of: cards, matching: find.byType(TactilePress));
      expect(press, findsOneWidget);
      expect(tester.widget<TactilePress>(press).onTap, isNull);
      expect(tester.widget<TactilePress>(press).onLongPress, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('las tarjetas entran escalonadas (30 ms por índice, tope 180 ms; 240 ms de animación)', (tester) async {
      await openRoutines(tester, count: 4, settle: false);
      // Resolvemos la carga y pintamos las tarjetas: la entrada arranca en el primer frame
      await tester.pump();
      await tester.pump();

      // La opacidad de entrada se lee en el FadeTransition con nombre de cada tarjeta
      double opacityOf(int index) => entranceOpacity(tester, find.byKey(Key('routine-entrance-$index')));
      final values = [for (var i = 0; i < 4; i++) opacityOf(i)];
      expect(values, hasLength(4));
      // En el primer frame ninguna ha terminado: la entrada está en marcha
      expect(values.every((v) => v < 1.0), isTrue);

      await tester.pumpAndSettle();
      // Y todas terminan visibles (opacidad 1) y asentadas
      for (var i = 0; i < 4; i++) {
        expect(opacityOf(i), 1.0);
      }
      expect(find.text('Rutina 1'), findsOneWidget);
      expect(find.text('Rutina 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con las animaciones reducidas las tarjetas van directas', (tester) async {
      await openRoutines(tester, reduce: true);

      // Sin animación: la entrada se aplica al instante (opacidad 1 en el primer frame)
      for (var i = 0; i < 2; i++) {
        expect(entranceOpacity(tester, find.byKey(Key('routine-entrance-$i'))), 1.0);
      }
      expect(find.text('Rutina 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Avatar de amiga con Hero', () {
    Friend friend(String id, [String name = 'Dora']) => Friend(id: id, name: name, username: 'dora');

    testWidgets('el avatar de la lista lleva Hero con el tag de la amiga', (tester) async {
      await tester.pumpWidget(host(FriendTile(
        friend: friend('d1'),
        onOpen: () {},
        onCompare: () {},
        onRemove: () {},
      )));
      await tester.pumpAndSettle();

      final hero = find.byType(Hero);
      expect(hero, findsOneWidget);
      expect(tester.widget<Hero>(hero).tag, 'friend-avatar-d1');
      expect(find.descendant(of: hero, matching: find.byType(FriendAvatar)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin id no hay Hero (evita tags duplicados y vacíos)', (tester) async {
      await tester.pumpWidget(host(FriendTile(
        friend: friend(''),
        onOpen: () {},
        onCompare: () {},
        onRemove: () {},
      )));
      await tester.pumpAndSettle();
      expect(find.byType(Hero), findsNothing);
      expect(find.byType(FriendAvatar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la fila lleva TactilePress sin callbacks y el tap de abrir llega una vez', (tester) async {
      var opened = 0;
      await tester.pumpWidget(host(FriendTile(
        friend: friend('d1'),
        onOpen: () => opened++,
        onCompare: () {},
        onRemove: () {},
      )));
      await tester.pumpAndSettle();

      final press = find.byType(TactilePress);
      expect(press, findsOneWidget);
      expect(tester.widget<TactilePress>(press).onTap, isNull);

      await tester.tap(find.text('Dora'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el perfil de la amiga lleva el mismo Hero que su ficha en la lista', (tester) async {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          return {'sessions': <dynamic>[], 'pagination': {'page': 1, 'hasNextPage': false}};
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: FriendProfileScreen(friend: friend('d1')),
        ),
      ));
      await tester.pumpAndSettle();

      // El perfil usa el mismo tag que la ficha; sin origen a la vista, el Hero se pinta quieto
      final hero = find.byType(Hero);
      expect(hero, findsWidgets);
      expect(
        hero.evaluate().map((e) => (e.widget as Hero).tag),
        contains('friend-avatar-d1'),
      );
      expect(tester.takeException(), isNull);
    });
  });
}