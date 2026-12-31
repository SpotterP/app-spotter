// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/exercise_picker_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/exercise_media.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/plan/routine_thumb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El selector de ejercicios: buscador, filtro por músculo, lo último que se ha hecho y "Ver más".
// La petición se sustituye por una falsa que hace lo mismo que GET /exercises
// (page, limit=20, search y category) para no salir a la red.
void main() {
  // El catálogo de la API falsa: 45 ejercicios. Los 5 primeros son de piernas, el resto de core
  final catalog = [
    for (var i = 0; i < 45; i++)
      {
        '_id': 'e$i',
        'name': i < 5 ? 'Sentadilla ${i + 1}' : 'Plancha ${i + 1}',
        'category': i < 5 ? 'LEGS' : 'CORE',
      },
  ];

  // La respuesta de GET /exercises para una petición: filtra y pagina como lo hace el backend
  Map<String, dynamic> apiResponse(String path) {
    final query = Uri.parse(path).queryParameters;
    final page = int.parse(query['page']!);
    final limit = int.parse(query['limit']!);
    final search = (query['search'] ?? '').toLowerCase();
    final category = query['category'];

    final found = catalog
        .where((e) => (category == null || e['category'] == category) && (e['name'] as String).toLowerCase().contains(search))
        .toList();
    final from = (page - 1) * limit;
    final items = found.skip(from).take(limit).toList();

    return {
      'exercises': items,
      'pagination': {'page': page, 'limit': limit, 'total': found.length, 'hasNextPage': from + limit < found.length},
    };
  }

  // Una sesión abierta, igual que en los otros tests: el token no se valida, sólo viaja
  AuthProvider loggedIn(Future<dynamic> Function(String path) answer, List<String> called) {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 'token-ana', 'refreshToken': 'refresh-ana'});

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      // Lo último que se ha hecho pide las sesiones y las rutinas; aquí no hay ninguna
      if (path.startsWith('/users/me')) return {'sessions': <dynamic>[], 'workouts': <dynamic>[]};
      called.add(path);
      return answer(path);
    });
    auth.token = 'token-ana';
    auth.refreshToken = 'refresh-ana';
    return auth;
  }

  Future<void> openPicker(WidgetTester tester, AuthProvider auth, {Set<String> selected = const {}}) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: ExercisePickerScreen(selectedIds: selected)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('al abrirlo pide la primera página con limit=20 y enseña los ejercicios', (tester) async {
    final called = <String>[];
    await openPicker(tester, loggedIn((path) async => apiResponse(path), called));

    expect(called, ['/exercises?limit=20&page=1&sort=name&order=asc']);
    expect(find.text('Sentadilla 1'), findsOneWidget);
    // Cada ejercicio enseña su categoría en español
    expect(find.text('Pierna'), findsWidgets);
  });

  testWidgets('sin buscar ni elegir músculo salen unos pocos y la frase de ayuda', (tester) async {
    await openPicker(tester, loggedIn((path) async => apiResponse(path), []));

    expect(find.text('Para empezar'), findsOneWidget);
    expect(find.byKey(const Key('exercise-e5')), findsOneWidget);
    expect(find.byKey(const Key('exercise-e6')), findsNothing);
    expect(find.text('Elige un músculo o busca por nombre para ver todos.'), findsOneWidget);
    expect(find.text('Ver más'), findsNothing);
  });

  testWidgets('con un músculo, Ver más enseña unos cuantos más y pide la página siguiente solo cuando hace falta', (tester) async {
    final called = <String>[];
    await openPicker(tester, loggedIn((path) async => apiResponse(path), called));
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Core'));
    called.clear();

    for (var i = 0; i < 8 && find.text('Ver más').evaluate().isNotEmpty; i++) {
      await tapVisible(tester, find.text('Ver más'));
    }

    // 40 ejercicios de core con 20 por página: solo falta la segunda
    expect(called, ['/exercises?limit=20&page=2&sort=name&order=asc&category=CORE']);
    expect(find.text('Plancha 45'), findsOneWidget);
    expect(find.text('Ver más'), findsNothing);
  });

  testWidgets('si falla al pedir más se ve el error y al tocarlo se reintenta', (tester) async {
    var failing = true;
    await openPicker(tester, loggedIn((path) async {
      if (failing && path.contains('page=2')) throw ApiException('sin conexión', 0);
      return apiResponse(path);
    }, []));
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Core'));
    await tapVisible(tester, find.text('Ver más'));
    await tapVisible(tester, find.text('Ver más'));

    expect(find.text('Toca para reintentar'), findsOneWidget);

    failing = false;
    await tapVisible(tester, find.text('Toca para reintentar'));
    expect(find.text('Toca para reintentar'), findsNothing);
    expect(find.text('Ver más'), findsOneWidget);
  });

  testWidgets('arriba sale lo último que se ha hecho con su marca', (tester) async {
    final auth = loggedIn((path) async => apiResponse(path), []);
    final recent = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/users/me/sessions')) {
        return {
          'sessions': [
            {
              '_id': 's1',
              'startedAt': '2026-12-20T10:00:00.000Z',
              'exercises': [
                {'exercise': {'_id': 'e1', 'name': 'Sentadilla 2'}, 'sets': [{'reps': 10, 'weight': 40}]},
              ],
            },
          ],
        };
      }
      if (path.startsWith('/users/me/workouts')) {
        return {
          'workouts': [
            {'_id': 'w1', 'name': 'Pierna', 'exercises': [{'exercise': {'_id': 'e1', 'name': 'Sentadilla 2', 'category': 'LEGS'}, 'sets': 3, 'reps': 10}]},
          ],
        };
      }
      return apiResponse(path);
    });
    recent.token = auth.token;
    recent.refreshToken = auth.refreshToken;

    await openPicker(tester, recent);

    expect(find.text('Lo último que has hecho'), findsOneWidget);
    expect(find.text('Pierna. La última vez, 40 kg × 10'), findsOneWidget);
    expect(find.text('Para empezar'), findsNothing);
  });

  testWidgets('al elegir una categoría vuelve a la primera página y solo salen ejercicios de ella', (tester) async {
    final called = <String>[];
    await openPicker(tester, loggedIn((path) async => apiResponse(path), called));

    await tester.tap(find.text('Pierna').first);
    await tester.pumpAndSettle();

    expect(called.last, '/exercises?limit=20&page=1&sort=name&order=asc&category=LEGS');
    expect(find.text('Sentadilla 1'), findsOneWidget);
    expect(find.textContaining('Plancha'), findsNothing);
  });

  testWidgets('el buscador espera a que se deje de escribir y filtra por el texto', (tester) async {
    final called = <String>[];
    await openPicker(tester, loggedIn((path) async => apiResponse(path), called));
    called.clear();

    await tester.enterText(find.byType(TextField), 'sent');
    // A los 300 ms todavía no se ha pedido nada: se sigue esperando
    await tester.pump(const Duration(milliseconds: 300));
    expect(called, isEmpty);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(called, ['/exercises?limit=20&page=1&sort=name&order=asc&search=sent']);
    expect(find.text('Sentadilla 1'), findsOneWidget);
    expect(find.textContaining('Plancha'), findsNothing);
  });

  testWidgets('si no hay ejercicios con esos filtros lo dice', (tester) async {
    await openPicker(tester, loggedIn((path) async => apiResponse(path), []));

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(find.text('No hay ejercicios con esos filtros'), findsOneWidget);
  });

  testWidgets('si la API falla enseña el mensaje de error', (tester) async {
    await openPicker(tester, loggedIn((path) async => throw ApiException('sin conexión', 0), []));

    expect(find.textContaining('sin conexión'), findsOneWidget);
  });

  testWidgets('los ejercicios que ya están en la rutina salen marcados y no se pueden elegir', (tester) async {
    await openPicker(tester, loggedIn((path) async => apiResponse(path), []), selected: {'e0'});

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.widget<KitRow>(find.byKey(const Key('exercise-e0'))).onTap, isNull);
    expect(tester.widget<KitRow>(find.byKey(const Key('exercise-e1'))).onTap, isNotNull);
  });

  testWidgets('al tocar un ejercicio el selector se cierra y lo devuelve', (tester) async {
    final auth = loggedIn((path) async => apiResponse(path), []);
    Object? chosen;

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExercisePickerScreen())),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sentadilla 2'));
    await tester.pumpAndSettle();

    expect((chosen as dynamic).name, 'Sentadilla 2');
  });

  testWidgets('teclear rápido no deja los resultados de una búsqueda anterior', (tester) async {
    // La búsqueda "sent" tarda en contestar; la siguiente, "plan", contesta enseguida
    final slowSent = Completer<dynamic>();
    final auth = loggedIn((path) {
      if (path.endsWith('search=sent')) return slowSent.future;
      return Future.value(apiResponse(path));
    }, []);
    await openPicker(tester, auth);

    await tester.enterText(find.byType(TextField), 'sent');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.enterText(find.byType(TextField), 'plan');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(find.text('Plancha 6'), findsOneWidget);

    // Ahora llega tarde la respuesta de "sent": no debe pisar la de "plan"
    slowSent.complete(apiResponse('/exercises?limit=20&page=1&search=sent'));
    await tester.pumpAndSettle();

    expect(find.text('Plancha 6'), findsOneWidget);
    expect(find.text('Sentadilla 1'), findsNothing);
  });

  testWidgets('una respuesta vieja tampoco cambia si hay más páginas en la búsqueda nueva', (tester) async {
    // "sent" (la API diría que hay otra página) sale primero y contesta tarde. Después sale
    // "sentadilla 5" (un solo resultado, sin otra página). Las dos contestan seguidas, la nueva
    // primero: si la respuesta vieja pisara el dato de "hay otra página", al repintarse la lista
    // se pediría una página 2 que no existe.
    final called = <String>[];
    final slowSent = Completer<dynamic>();
    final newSearch = Completer<dynamic>();
    final auth = loggedIn((path) {
      if (path.endsWith('search=sent')) return slowSent.future;
      if (path.contains('search=sentadilla')) return newSearch.future;
      return Future.value(apiResponse(path));
    }, called);
    await openPicker(tester, auth);

    await tester.enterText(find.byType(TextField), 'sent');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.enterText(find.byType(TextField), 'sentadilla 5');
    await tester.pump(const Duration(milliseconds: 450));

    newSearch.complete(apiResponse('/exercises?limit=20&page=1&search=sentadilla 5'));
    slowSent.complete({
      'exercises': catalog.take(20).toList(),
      'pagination': {'hasNextPage': true},
    });
    await tester.pumpAndSettle();

    expect(find.text('Sentadilla 5'), findsOneWidget);
    expect(called.where((p) => p.contains('page=2')), isEmpty);
  });

  testWidgets('el botón de información abre la ficha con su GIF, sin elegir el ejercicio', (tester) async {
    final withGif = {
      '_id': 'g1',
      'name': 'Sentadilla búlgara',
      'category': 'LEGS',
      'mediaUrl': 'http://files/exercise-media/bulgara.gif',
      'mediaType': 'GIF',
    };
    final auth = loggedIn((path) async => {'exercises': [withGif], 'pagination': {'page': 1, 'limit': 20, 'total': 1, 'hasNextPage': false}}, []);

    await openPicker(tester, auth);
    // En la lista no se carga ninguna imagen
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.byTooltip('Ver cómo se hace'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ExerciseMedia), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Añadir a la rutina'), findsOneWidget);
    // El selector sigue abierto: abrir la ficha no elige nada
    expect(find.byType(ExercisePickerScreen), findsOneWidget);
  });

  testWidgets('la ficha de un ejercicio sin imagen enseña el hueco con su nombre', (tester) async {
    final auth = loggedIn((path) async => apiResponse(path), []);

    await openPicker(tester, auth);
    await tester.tap(find.byTooltip('Ver cómo se hace').first);
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseMedia), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(find.text('Sentadilla 1'), findsWidgets);
  });

  testWidgets('desde la ficha se puede añadir el ejercicio y el selector lo devuelve', (tester) async {
    final auth = loggedIn((path) async => apiResponse(path), []);
    Object? chosen;

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExercisePickerScreen())),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ver cómo se hace').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir a la rutina'));
    await tester.pumpAndSettle();

    expect((chosen as dynamic).name, 'Sentadilla 2');
  });

  testWidgets('como hoja y con el teclado abierto nada se sale y los resultados se ven', (tester) async {
    for (final width in [390.0, 320.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      addTearDown(tester.view.reset);

      final auth = loggedIn((path) async => apiResponse(path), []);
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          key: ValueKey(width),
          home: Builder(builder: (context) => TextButton(onPressed: () => showExercisePicker(context), child: const Text('abrir'))),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'plancha');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // El buscador queda a la vista, por encima del teclado, y los resultados se pueden alcanzar
      expect(tester.getBottomLeft(find.byType(TextField)).dy, lessThan(844 - 336));
      await tester.ensureVisible(find.byKey(const Key('exercise-e5')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const Key('exercise-e5'))).dy, lessThan(844 - 336));
    }
  });

  testWidgets('cada ejercicio de la lista enseña su miniatura fija sin tener que abrirlo', (tester) async {
    final withGif = {'_id': 'g1', 'name': 'Sentadilla búlgara', 'category': 'LEGS', 'mediaUrl': 'http://files/exercise-media/bulgara.gif', 'mediaType': 'GIF'};
    final plain = {'_id': 'g2', 'name': 'Prensa', 'category': 'LEGS'};
    final auth = loggedIn((path) async => {'exercises': [withGif, plain], 'pagination': {'hasNextPage': false}}, []);

    await openPicker(tester, auth);

    // Con imagen, su miniatura; sin ella, la figura con lo que trabaja
    expect(find.descendant(of: find.byKey(const Key('exercise-g1')), matching: find.byType(ExerciseThumbnail)), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('exercise-g2')), matching: find.byType(RoutineThumb)), findsOneWidget);
  });
}
