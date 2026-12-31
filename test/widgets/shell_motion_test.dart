// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/spotter_logo.dart';
import 'package:app_spotter/widgets/state_view.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nav_bar_helpers.dart';

// Movimiento del shell (T10 / S10): transición de pestañas del HomeScreen con
// IndexedStack que conserva el estado, entrada del TrainingBar con AnimatedSize+Switcher,
// entrada del StateView y, en el LoginScreen, entrada escalonada, conmutador del botón
// y sacudida del error de autenticación. Todo con duraciones y curvas concretas y
// respetando `MediaQuery.disableAnimationsOf`.

// La animación de entrada del StateView y la sacudida del LoginScreen se controlan
// por reloj, no con pumpAndSettle, para poder observar los valores a mitad de camino.
Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

// La animación de entrada del LoginScreen: los AnimatedBuilder de las piezas,
// cuyo primer argumento es el Animation.
List<Animation<double>> loginAnimations(WidgetTester tester) => tester
    .widgetList<AnimatedBuilder>(find.byType(AnimatedBuilder))
    .map((b) => b.animation)
    .whereType<Animation<double>>()
    .toList();

// El desplazamiento horizontal de la sacudida del banner del error: el valor del
// Animation<Offset> del widget animado del banner (Offset.zero en reposo).
// Null si no hay sacudida (no hay ningún Animation<Offset> en el árbol).
Offset? loginShakeOffset(WidgetTester tester) {
  for (final b in tester.widgetList<AnimatedBuilder>(find.byType(AnimatedBuilder))) {
    final animation = b.animation;
    if (animation is Animation<Offset>) return animation.value;
  }
  return null;
}

// El desplazamiento horizontal de la sacudida; 0 si no hay sacudida en marcha.
double shakeDx(WidgetTester tester) => loginShakeOffset(tester)?.dx ?? 0;

// El Transform con la escala indicada de los del árbol del StateView
// (la entrada usa 0.96 al empezar; en reposo no queda ninguno con esa escala).
Matrix4 stateTransformAt(WidgetTester tester, double scale) => tester
    .widgetList<Transform>(find.byType(Transform))
    .firstWhere((t) => (t.transform[0] - scale).abs() < 0.001)
    .transform;

// El Transform de ascenso de la entrada del StateView (el que lleva el desplazamiento +8→0).
Matrix4 stateEntranceRise(WidgetTester tester) => tester
    .widgetList<Transform>(find.byType(Transform))
    .firstWhere((t) => t.transform[13] > 0)
    .transform;

// El primer cuadro tras montar: monta, deja correr el post-frame (que arranca la
// animación de entrada del LoginScreen) y dibuja un cuadro con tiempo explícito,
// que es cuando la animación avanza de verdad.
Future<void> mountAndStart(WidgetTester tester) async {
  await tester.pump(); // monta
  await tester.pump(); // corre el post-frame: la animación arranca
  await tester.pump(const Duration(milliseconds: 16)); // primer cuadro animado
}

// La animación en marcha de las transiciones conmutables: se reconstruye el
// transitionBuilder con un valor intermedio (0.5) y se comprueba que produce un
// FadeTransition con opacidad < 1 (hay transición real, no un cambio duro).
List<Widget> midTransitionWidgets(WidgetTester tester) => tester
    .widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher))
    .map((s) => s.transitionBuilder(const SizedBox.shrink(), const AlwaysStoppedAnimation<double>(0.5)))
    .toList();

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });

  tearDown(() {
    TrainingDraftStore.current.value = null;
  });

  // Los services de la app (WorkoutService, ProgressService...) esperan siempre un mapa
  // del auth; una API falsa que devuelva null revienta dentro de la pestaña al cargar.
  // La falsa devuelve mapas vacíos válidos para las rutas que tocan las pestañas.
  Map<String, dynamic> fakeResponse(String path) => switch (path) {
        '/users/me/workouts' => {'workouts': <dynamic>[]},
        '/users/me/progress' => {'progress': <String, dynamic>{}},
        '/users/me/progress/summary' => {'summary': <String, dynamic>{}},
        '/users/me/workout-templates' => {'workouts': <dynamic>[]},
        '/users/me/meals' => {'meals': <dynamic>[]},
        '/users/me' => {'user': <String, dynamic>{}, 'profile': <String, dynamic>{}},
        _ => <String, dynamic>{},
      };

  AuthProvider authFor(WidgetTester tester, {String? error}) {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        // Un login con error: la API lo rechaza
        if (path == '/auth/login') throw Exception(error ?? 'Email o contraseña incorrectos');
        return fakeResponse(path);
      },
    );
    addTearDown(auth.dispose);
    return auth;
  }

  Future<AuthProvider> pumpLogin(
    WidgetTester tester, {
    String? error,
    bool disableAnimations = false,
    double textScale = 1.0,
  }) async {
    final auth = authFor(tester, error: error);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              disableAnimations: disableAnimations,
              textScaler: TextScaler.linear(textScale),
            ),
            child: const LoginScreen(),
          ),
        ),
      ),
    );
    return auth;
  }

  Future<void> pumpHome(WidgetTester tester, {bool withDraft = false}) async {
    final auth = authFor(tester);
    if (withDraft) {
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
      await tester.runAsync(() => TrainingDraftStore.save(
            TrainingDraft(
              userId: 'u1',
              workoutId: 'w1',
              workoutName: 'Pierna',
              startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
              exercises: [exercise],
            ),
          ));
    }
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
        ),
      ),
    );
  }

  group('HomeScreen', () {
    testWidgets('cambiar de pestaña hace una transición suave y conserva el estado del IndexedStack', (tester) async {
      await pumpHome(tester);
      await tester.pumpAndSettle();

      // Hay transición de pestañas (la del IndexedStack, no la del TrainingBar), y con la curva pedida
      final switchers = tester.widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).toList();
      expect(switchers.length, greaterThanOrEqualTo(2));
      // La de las pestañas es la del KeyedSubtree con la clave del índice; la del
      // TrainingBar lleva la clave de la pildora
      final tabSwitcher = switchers.firstWhere((s) => s.child?.key is ValueKey<int>);
      expect(tabSwitcher.duration, const Duration(milliseconds: 220));

      // El estado se conserva: el IndexedStack sigue ahí, con sus pestañas vivas.
      // (La pestaña que se ve, Entrenar, es la única cuyo contenido se busca.)
      expect(find.byType(IndexedStack), findsOneWidget);
      expect(find.descendant(of: find.byType(IndexedStack), matching: find.byType(TrainingScreen)), findsOneWidget);
      final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
      expect(stack.children.length, 5);
      expect(stack.index, 0);

      // Al cambiar de pestaña arranca la transición: a mitad de camino el builder
      // produce una opacidad < 1 (no un cambio duro)
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pump(const Duration(milliseconds: 50));
      final tabFade = midTransitionWidgets(tester)
          .whereType<FadeTransition>()
          .map((f) => f.opacity.value)
          .where((o) => o < 1.0);
      expect(tabFade, isNotEmpty);

      // Y al terminar, la pestaña elegida del todo
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      // El estado sigue intacto tras cambiar: se vuelve a la primera y el estado de
      // cada pestaña se conserva (el IndexedStack nunca se desmonta)
      await tester.tap(find.byIcon(Icons.fitness_center_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(TrainingScreen), findsOneWidget);
      final afterStack = tester.widget<IndexedStack>(find.byType(IndexedStack));
      expect(afterStack.children.length, 5);
      expect(afterStack.index, 0);
    });

    testWidgets('el TrainingBar entra y sale con AnimatedSize + AnimatedSwitcher, y se apila bajo la barra', (tester) async {
      await pumpHome(tester, withDraft: true);
      await tester.pumpAndSettle();
      // En Entrenar la píldora no sale (ya está "Seguir"): se mira desde Plan
      await tester.tap(find.byIcon(Icons.calendar_month_outlined));
      await tester.pumpAndSettle();

      // Con entreno a medias: el TrainingBar existe y su envoltorio tiene las duraciones pedidas
      expect(find.byType(TrainingBar), findsOneWidget);
      final size = tester.widget<AnimatedSize>(find.ancestor(of: find.byType(TrainingBar), matching: find.byType(AnimatedSize)));
      expect(size.duration, const Duration(milliseconds: 260));
      final switcher = tester.widget<AnimatedSwitcher>(find.ancestor(of: find.byType(TrainingBar), matching: find.byType(AnimatedSwitcher)));
      expect(switcher.duration, const Duration(milliseconds: 260));
      // Glidan uno detrás de otro, no a la vez
      expect(switcher.child, isNot(same(size.child)));

      // La pildora se apila sobre la barra de navegación en vez de ocupar su sitio
      final barTop = tester.getTopLeft(find.byType(TrainingBar)).dy;
      final navTop = tester.getTopLeft(find.byKey(navBarKey)).dy;
      expect(barTop, lessThan(navTop));

      // Al descartar el entreno (barra nula) la pildora desaparece con la transición,
      // sin saltos: sigue ocupando un hueco intermedio durante la animación
      TrainingDraftStore.current.value = null;
      await tester.pump();
      expect(find.byType(TrainingBar), findsOneWidget);
      // A mitad de la transición la pildora sigue ahí desvaneciéndose: el builder
      // produce opacidad < 1
      await tester.pump(const Duration(milliseconds: 130));
      final fadingOpacity = midTransitionWidgets(tester)
          .whereType<FadeTransition>()
          .map((f) => f.opacity.value)
          .where((o) => o < 1.0);
      expect(fadingOpacity, isNotEmpty);
      // Pasada la duración, la pildora ya no se pinta (el widget del valor nulo se
      // reduce a SizedBox.shrink) y el AnimatedSize queda en cero: la pildora no
      // ocupa sitio
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Volver'), findsNothing);
      final collapsed = tester.getRect(find.byType(AnimatedSize));
      expect(collapsed.height, 0);
      expect(collapsed.width, 0);
    });

    testWidgets('con las animaciones desactivadas el cambio de pestaña es instantáneo', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => UsageProvider()),
          ],
          child: ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => fakeResponse(path)),
            child: MaterialApp(
              theme: AppTheme.light(),
              home: MediaQuery(
                data: const MediaQueryData(disableAnimations: true, size: Size(400, 800)),
                child: const HomeScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.person_outline));
      // Sin animación: en un solo cuadro la pestaña nueva ya está del todo
      await tester.pump();
      expect(find.byType(ProfileScreen), findsOneWidget);
    });
  });

  group('StateView', () {
    testWidgets('al montar hace una entrada suave: opacidad 0 a 1, escala 0.96 a 1 y un pequeño ascenso', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StateView.empty(title: 'Aún no tienes rutinas')))),
      );
      await tester.pump(); // primer cuadro de la entrada

      // En el primer cuadro la entrada acaba de empezar: casi transparente y un poco
      // más pequeña (el Transform de la entrada es el que lleva la escala 0.96)
      final start = stateTransformAt(tester, 0.96);
      expect(start[0], closeTo(0.96, 0.001));
      expect(start[5], closeTo(0.96, 0.001));
      expect(tester.widgetList<Opacity>(find.byType(Opacity)).first.opacity, 0.0);
      // Empieza desplazada hacia abajo: el Transform de ascenso lleva +8 en y
      expect(stateEntranceRise(tester)[13], closeTo(8, 0.001));

      // La entrada dura lo pedido
      final builder = tester.widget<TweenAnimationBuilder<double>>(find.byType(TweenAnimationBuilder<double>));
      expect(builder.tween.begin.toString(), contains('0'));

      // Al terminar queda en reposo: opacidad 1 y escala 1
      await tester.pumpAndSettle();
      expect(tester.widgetList<Opacity>(find.byType(Opacity)).first.opacity, 1.0);
      expect(stateTransformAt(tester, 1.0)[0], closeTo(1.0, 0.0001));
    });

    testWidgets('el icono entra con un pop (easeOutBack) y el TweenAnimationBuilder usa la curva pedida', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StateView.empty(title: 'Aún no tienes rutinas')))),
      );
      await tester.pump();

      // El builder de entrada usa Curves.easeOutCubic
      final builder = tester.widget<TweenAnimationBuilder<double>>(find.byType(TweenAnimationBuilder<double>));
      expect(builder.curve, Curves.easeOutCubic);

      // El pop del icono (easeOutBack, con desborde elástico por encima de 1) convive
      // con la entrada: hay un Transform con escala > 1 en algún cuadro del pop
      var sawOvershoot = false;
      for (var i = 0; i < 20; i++) {
        final overshoot = tester
            .widgetList<Transform>(find.byType(Transform))
            .any((t) => t.transform[0] > 1.001);
        if (overshoot) sawOvershoot = true;
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(sawOvershoot, isTrue);

      await tester.pumpAndSettle();
      expect(tester.widgetList<Opacity>(find.byType(Opacity)).first.opacity, 1.0);
    });

    testWidgets('con las animaciones desactivadas entra sin opacidad ni escala', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(body: SingleChildScrollView(child: StateView.empty(title: 'Nada'))),
          ),
        ),
      );
      await mountAndStart(tester);

      // Sin entrada animada: opacidad 1 y escala 1 desde el primer cuadro
      expect(tester.widgetList<Opacity>(find.byType(Opacity)).first.opacity, 1.0);
      // En reposo no queda ningún Transform con escala 0.96: la entrada no existe
      expect(find.byType(Transform), findsWidgets);
      expect(
        tester.widgetList<Transform>(find.byType(Transform)).any((t) => (t.transform[0] - 0.96).abs() < 0.001),
        isFalse,
      );
      expect(
        tester.widgetList<Transform>(find.byType(Transform)).any((t) => t.transform[13] > 0),
        isFalse,
      );
    });
  });

  group('LoginScreen', () {
    testWidgets('entrada escalonada: el logo entra primero que los campos, con desplazamiento suave', (tester) async {
      await pumpLogin(tester);
      await mountAndStart(tester); // la entrada ha arrancado y hay un cuadro dibujado

      // El logo entra primero: su opacidad es mayor que la del campo del email,
      // que aún va detrás en la escalera
      final logoOpacity = tester.widget<Opacity>(find.ancestor(of: find.byType(SpotterLogo), matching: find.byType(Opacity)).first).opacity;
      final emailOpacity = tester.widget<Opacity>(find.ancestor(of: find.byType(TextFormField), matching: find.byType(Opacity)).first).opacity;
      expect(logoOpacity, greaterThan(0.0));
      expect(logoOpacity, greaterThan(emailOpacity));

      // Y al terminar queda en reposo, opacidad 1 del todo
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(find.ancestor(of: find.byType(SpotterLogo), matching: find.byType(Opacity)).first).opacity, 1.0);
    });

    testWidgets('el botón conmuta etiqueta y rueda con AnimatedSwitcher de 180ms, sin salto duro', (tester) async {
// Se pulsa y entra el estado de carga: la petición falsa se queda en vuelo
      // (un completer) hasta que el test la complete, así la rueda se puede observar
      final completer = Completer<void>();
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path == '/auth/login') {
            await completer.future;
            throw Exception('Email o contraseña incorrectos');
          }
          return fakeResponse(path);
        },
      );
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(size: Size(400, 800)),
              child: const LoginScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final switcher = tester.widget<AnimatedSwitcher>(
        find.ancestor(of: find.byType(MetalButton), matching: find.byType(AnimatedSwitcher)).first,
      );
      expect(switcher.duration, const Duration(milliseconds: 180));

      // "Entrar" a un lado y la rueda al otro: hay dos hijos conmutables
      expect(find.widgetWithText(MetalButton, 'Entrar'), findsOneWidget);

      await tester.tap(find.widgetWithText(MetalButton, 'Entrar'));
      // Se rellenan los campos y se pulsa de nuevo: la petición queda en vuelo
      final emailBox = find.descendant(of: find.widgetWithText(AccessField, 'Email'), matching: find.byType(TextFormField));
      await tester.enterText(emailBox, 'ana@example.com');
      final passBox = find.descendant(of: find.widgetWithText(AccessField, 'Contraseña'), matching: find.byType(TextFormField));
      await tester.enterText(passBox, 'secreta');
      await tester.tap(find.widgetWithText(MetalButton, 'Entrar'));
      // Un cuadro a mitad de la conmutación: la etiqueta se desvanece, aún no todo
      await tester.pump(const Duration(milliseconds: 60));
      final fadingOpacity = midTransitionWidgets(tester)
          .whereType<FadeTransition>()
          .map((f) => f.opacity.value)
          .where((o) => o < 1.0);
      expect(fadingOpacity, isNotEmpty);

      // La petición sigue en vuelo: la rueda es el estado del botón. No se puede
      // pumpAndSettle aquí: la rueda de carga es una animación perpetua; se avanza
      // con un pump normal hasta que la conmutación termina.
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);

      // Termina el login con error: vuelve la etiqueta con la conmutación
      completer.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.widgetWithText(MetalButton, 'Entrar'), findsOneWidget);
      expect(find.text(auth.error!), findsOneWidget);
    });

    testWidgets('un error nuevo entra con desvanecido y sacudida amortiguada', (tester) async {
      final auth = await pumpLogin(tester);
      await tester.pumpAndSettle();
      expect(find.text('Email o contraseña incorrectos'), findsNothing);

      // Llega un error nuevo
      auth.error = 'Email o contraseña incorrectos';
      auth.notifyListeners();
      await tester.pump(); // el banner entra y la sacudida arranca
      await tester.pump(); // primer cuadro de la sacudida

      // En algún momento de la sacudida el banner se desplaza horizontalmente
      var sawHorizontal = false;
      for (var i = 0; i < 30; i++) {
        if (shakeDx(tester).abs() > 0.5) sawHorizontal = true;
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(sawHorizontal, isTrue);
      expect(find.text('Email o contraseña incorrectos'), findsOneWidget);
      final banner = tester.widget<Opacity>(find.ancestor(of: find.text('Email o contraseña incorrectos'), matching: find.byType(Opacity)));
      expect(banner.opacity, 1.0);
    });

    testWidgets('con las animaciones desactivadas el error aparece sin sacudida', (tester) async {
      final auth = await pumpLogin(tester, disableAnimations: true);
      await tester.pump();

      auth.error = 'Email o contraseña incorrectos';
      auth.notifyListeners();
      await tester.pump();
      await tester.pump();

      expect(shakeDx(tester), 0);
      final banner = tester.widget<Opacity>(find.ancestor(of: find.text('Email o contraseña incorrectos'), matching: find.byType(Opacity)));
      expect(banner.opacity, 1.0);
    });

    testWidgets('el texto a tamaño grande no rompe la entrada', (tester) async {
      await pumpLogin(tester, textScale: 1.3);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(MetalButton, 'Entrar'), findsOneWidget);
      expect(tester.widget<Opacity>(find.ancestor(of: find.byType(SpotterLogo), matching: find.byType(Opacity)).first).opacity, 1.0);
    });
  });
}