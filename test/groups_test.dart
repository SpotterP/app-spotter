// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/group_screen.dart';
import 'package:app_spotter/screens/groups_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las pantallas de grupos: la lista (invitar, aceptar, rechazar, crear) y un grupo por dentro
// (personas, chat y volumen). La API es falsa y apunta cada llamada.
Map<String, dynamic> person(String id, String name, String username) => {'_id': id, 'name': name, 'username': username};

final marta = person('u1', 'Marta Soler', 'marta_s');
final nil = person('u2', 'Nil Ferrer', 'nilferrer');
final pol = person('u4', 'Pol Vidal', 'polvidal');

class FakeApi {
  final calls = <String>[];
  final bodies = <Object?>[];
  // La ruta ("MÉTODO /ruta") que falla y con qué
  final fail = <String, ApiException>{};

  List<Map<String, dynamic>> groups = [
    {'_id': 'g1', 'name': 'Pierna los jueves', 'date': '2027-01-07T12:00:00.000Z', 'owner': marta, 'members': ['u1', 'u2', 'u3']},
  ];
  List<Map<String, dynamic>> invitations = [
    {'_id': 'g2', 'name': 'Torso con Pol', 'owner': pol, 'members': ['u4']},
  ];
  List<Map<String, dynamic>> messages = [
    {'_id': 'm1', 'group': 'g1', 'author': nil, 'text': '¿Quedamos a las seis?', 'createdAt': '2026-12-31T10:00:00.000Z'},
  ];
  Map<String, dynamic> owner = marta;

  AuthProvider auth() {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      final call = '$method $path';
      calls.add(call);
      if (body != null) bodies.add(body);
      final error = fail[call];
      if (error != null) throw error;

      if (call == 'GET /users/me/groups') return {'groups': groups, 'invitations': invitations};
      if (call == 'GET /users/me/workouts') {
        return {'workouts': [{'_id': 'w1', 'name': 'Pierna', 'days': [], 'exercises': []}]};
      }
      if (call == 'GET /users/me/groups/g1') {
        return {
          'group': {
            '_id': 'g1',
            'name': 'Pierna los jueves',
            'date': '2027-01-07T12:00:00.000Z',
            'owner': owner,
            'members': [marta, nil],
            'invited': [pol],
            'workout': {'name': 'Pierna', 'exercises': [{'exercise': {'name': 'Sentadilla'}, 'sets': 4, 'reps': 10}]},
          },
        };
      }
      if (call == 'GET /users/me/groups/g1/messages') return {'messages': messages};
      if (call == 'POST /users/me/groups/g1/messages') {
        return {'message': {'_id': 'm-new', 'group': 'g1', 'author': marta, 'text': (body as Map)['text'], 'createdAt': '2026-12-31T11:00:00.000Z'}};
      }
      if (path.startsWith('/users/me/groups/g1/stats')) {
        return {
          'stats': {
            'muscles': [{'category': 'LEGS', 'volume': 12000}, {'category': 'BACK', 'volume': 8000}],
            'members': [{'name': 'Marta Soler', 'volume': 11000}, {'name': 'Nil Ferrer', 'volume': 9000}],
          },
        };
      }
      return {};
    });
    auth.user = User(id: 'u1', name: 'Marta Soler', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> open(WidgetTester tester, FakeApi api, Widget screen, {Size size = const Size(400, 900), double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: api.auth(),
        child: MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Cierra las pantallas para que se cierren el socket y sus temporizadores
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 7));
  }

  Finder field(Key key) => find.descendant(of: find.byKey(key), matching: find.byType(TextFormField));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('lista de grupos', () {
    testWidgets('enseña la invitación, tus grupos y el botón, sin formulario a la vista', (tester) async {
      await open(tester, FakeApi(), const GroupsScreen());

      expect(find.text('Te invita Pol Vidal'), findsOneWidget);
      expect(find.text('3 personas, el jueves 7 de enero'), findsOneWidget);
      expect(find.widgetWithText(MetalButton, 'Nuevo grupo'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await close(tester);
    });

    testWidgets('crear: pide nombre, manda rutina y día, y cierra la hoja', (tester) async {
      final api = FakeApi();
      await open(tester, api, const GroupsScreen());
      await tap(tester, find.widgetWithText(MetalButton, 'Nuevo grupo'));

      await tap(tester, find.widgetWithText(MetalButton, 'Crear grupo'));
      expect(find.text('Escribe un nombre para el grupo'), findsOneWidget);
      expect(api.calls, isNot(contains('POST /users/me/groups')));

      await tester.enterText(field(const ValueKey('group-name')), 'Espalda');
      await tap(tester, find.text('Pierna'));
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      const weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
      await tap(tester, find.text('${weekdays[tomorrow.weekday - 1]} ${tomorrow.day}'));
      await tap(tester, find.widgetWithText(MetalButton, 'Crear grupo'));

      expect(api.calls, contains('POST /users/me/groups'));
      expect(api.bodies.last, {'name': 'Espalda', 'date': tomorrow.toUtc().toIso8601String(), 'workout': 'w1'});
      expect(find.text('¿Qué vais a entrenar?'), findsNothing);
      await close(tester);
    });

    testWidgets('si crear falla, el motivo sale en la hoja y no se cierra', (tester) async {
      final api = FakeApi()..fail['POST /users/me/groups'] = ApiException('Ya tienes un grupo con ese nombre', 409);
      await open(tester, api, const GroupsScreen());
      await tap(tester, find.widgetWithText(MetalButton, 'Nuevo grupo'));

      await tester.enterText(field(const ValueKey('group-name')), 'Pierna');
      await tap(tester, find.widgetWithText(MetalButton, 'Crear grupo'));

      expect(find.text('Ya tienes un grupo con ese nombre'), findsOneWidget);
      expect(find.text('¿Qué vais a entrenar?'), findsOneWidget);
      await close(tester);
    });

    testWidgets('"Otro día" abre el calendario', (tester) async {
      await open(tester, FakeApi(), const GroupsScreen());
      await tap(tester, find.widgetWithText(MetalButton, 'Nuevo grupo'));
      await tap(tester, find.byKey(const ValueKey('group-other-day')));

      expect(find.byType(DatePickerDialog), findsOneWidget);
      await close(tester);
    });

    testWidgets('un día del calendario fuera de la semana se ve con su mes y se manda', (tester) async {
      final api = FakeApi();
      await open(tester, api, const GroupsScreen());
      await tap(tester, find.widgetWithText(MetalButton, 'Nuevo grupo'));
      await tester.enterText(field(const ValueKey('group-name')), 'Espalda');

      await tap(tester, find.byKey(const ValueKey('group-other-day')));
      final now = DateTime.now();
      await tap(tester, find.byTooltip('Next month'));
      await tap(tester, find.byTooltip('Next month'));
      await tap(tester, find.text('15'));
      await tap(tester, find.text('Aceptar').last);

      final picked = DateTime(now.year, now.month + 2, 15);
      const weekdays = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
      const months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
      expect(find.text('${weekdays[picked.weekday - 1]} 15 de ${months[picked.month - 1]}'), findsOneWidget);
      await tap(tester, find.widgetWithText(MetalButton, 'Crear grupo'));

      expect(api.bodies.last, {'name': 'Espalda', 'date': picked.toUtc().toIso8601String()});
      await close(tester);
    });

    testWidgets('aceptar y rechazar llaman a la API y recargan', (tester) async {
      final api = FakeApi();
      await open(tester, api, const GroupsScreen());

      await tap(tester, find.widgetWithText(MetalButton, 'Aceptar'));
      expect(api.calls, contains('POST /users/me/groups/g2/accept'));

      await tap(tester, find.widgetWithText(MetalButton, 'Rechazar'));
      expect(api.calls, contains('DELETE /users/me/groups/g2/invitations'));
      expect(api.calls.where((c) => c == 'GET /users/me/groups'), hasLength(3));
      await close(tester);
    });

    testWidgets('si aceptar falla, se ve el motivo en la lista', (tester) async {
      final api = FakeApi()..fail['POST /users/me/groups/g2/accept'] = ApiException('El grupo ya no existe', 404);
      await open(tester, api, const GroupsScreen());

      await tap(tester, find.widgetWithText(MetalButton, 'Aceptar'));

      expect(find.text('El grupo ya no existe'), findsOneWidget);
      await close(tester);
    });

    testWidgets('sin grupos: un solo botón de "Nuevo grupo"', (tester) async {
      final api = FakeApi()
        ..groups = []
        ..invitations = [];
      await open(tester, api, const GroupsScreen());

      expect(find.text('Todavía no estás en ningún grupo'), findsOneWidget);
      expect(find.text('Nuevo grupo'), findsOneWidget);
      await tap(tester, find.text('Nuevo grupo'));
      expect(find.text('Crear grupo'), findsOneWidget);
      await close(tester);
    });

    testWidgets('si no cargan, se puede reintentar', (tester) async {
      final api = FakeApi()..fail['GET /users/me/groups'] = ApiException('Sin conexión', 0);
      await open(tester, api, const GroupsScreen());

      expect(find.text('Sin conexión'), findsOneWidget);
      api.fail.clear();
      await tap(tester, find.text('Reintentar'));
      expect(find.text('Pierna los jueves'), findsOneWidget);
      await close(tester);
    });
  });

  group('un grupo', () {
    Widget screen() => const GroupScreen(groupId: 'g1');

    testWidgets('el apartado Grupo dice el día, la rutina y las personas', (tester) async {
      await open(tester, FakeApi(), screen());

      expect(find.text('Jueves 7 de enero'), findsOneWidget);
      expect(find.text('Lo creó Marta Soler'), findsOneWidget);
      expect(find.text('Sentadilla'), findsOneWidget);
      expect(find.text('4 × 10'), findsOneWidget);
      expect(find.text('Invitación pendiente'), findsOneWidget);
      await close(tester);
    });

    testWidgets('quien no lo creó no puede invitar, quitar ni borrar', (tester) async {
      await open(tester, FakeApi()..owner = nil, screen());

      expect(find.text('Invitar'), findsNothing);
      expect(find.byTooltip('Quitar'), findsNothing);
      expect(find.byTooltip('Borrar grupo'), findsNothing);
      await close(tester);
    });

    testWidgets('invitar: quita la arroba, avisa si no existe y cierra si va bien', (tester) async {
      final api = FakeApi()..fail['POST /users/me/groups/g1/invitations'] = ApiException('No encontrado', 404);
      await open(tester, api, screen());
      await tap(tester, find.widgetWithText(MetalButton, 'Invitar'));

      await tester.enterText(field(const ValueKey('invite-username')), '@NoExiste');
      await tap(tester, find.widgetWithText(MetalButton, 'Enviar invitación'));
      expect(find.text('No hay nadie con el nombre de usuario @noexiste'), findsOneWidget);

      api.fail.clear();
      await tester.enterText(field(const ValueKey('invite-username')), '@Lara');
      await tap(tester, find.widgetWithText(MetalButton, 'Enviar invitación'));
      expect(api.bodies.last, {'username': 'lara'});
      expect(find.text('Enviar invitación'), findsNothing);
      await close(tester);
    });

    testWidgets('quitar a alguien pide confirmación', (tester) async {
      final api = FakeApi();
      await open(tester, api, screen());

      await tap(tester, find.byTooltip('Quitar'));
      await tap(tester, find.text('Cancelar'));
      expect(api.calls, isNot(contains('DELETE /users/me/groups/g1/members/u2')));

      await tap(tester, find.byTooltip('Quitar'));
      expect(find.text('¿Quitar a Nil Ferrer del grupo?'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Quitar'));
      expect(api.calls, contains('DELETE /users/me/groups/g1/members/u2'));
      await close(tester);
    });

    testWidgets('si quitar falla, el motivo sale en el apartado', (tester) async {
      final api = FakeApi()..fail['DELETE /users/me/groups/g1/members/u2'] = ApiException('No se puede quitar', 403);
      await open(tester, api, screen());

      await tap(tester, find.byTooltip('Quitar'));
      await tap(tester, find.widgetWithText(TextButton, 'Quitar'));

      expect(find.text('No se puede quitar'), findsOneWidget);
      await close(tester);
    });

    testWidgets('borrar el grupo pide confirmación y vuelve atrás', (tester) async {
      final api = FakeApi();
      await open(tester, api, const GroupsScreen());
      await tap(tester, find.text('Pierna los jueves'));

      await tap(tester, find.byTooltip('Borrar grupo'));
      expect(find.text('¿Quieres borrar el grupo? También se borra el chat.'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Borrar'));

      expect(api.calls, contains('DELETE /users/me/groups/g1'));
      expect(find.byType(GroupScreen), findsNothing);
      await close(tester);
    });

    testWidgets('chat: se ven los mensajes, se envía y el campo se vacía', (tester) async {
      final api = FakeApi();
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-chat')));

      expect(find.text('¿Quedamos a las seis?'), findsOneWidget);
      expect(find.text('Nil Ferrer'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('message-input')), '  Vale  ');
      await tap(tester, find.byTooltip('Enviar'));

      expect(api.bodies.last, {'text': 'Vale'});
      expect(find.text('Vale'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('message-input'))).controller!.text, isEmpty);
      await close(tester);
    });

    testWidgets('chat: si no sale, se avisa y el texto no se pierde al cambiar de apartado', (tester) async {
      final api = FakeApi()..fail['POST /users/me/groups/g1/messages'] = ApiException('Sin conexión', 0);
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-chat')));

      await tester.enterText(find.byKey(const ValueKey('message-input')), 'Llego tarde');
      await tap(tester, find.byTooltip('Enviar'));
      expect(find.text('Sin conexión'), findsOneWidget);

      await tap(tester, find.byKey(const ValueKey('group-tab-info')));
      expect(find.text('Sin conexión'), findsNothing);
      await tap(tester, find.byKey(const ValueKey('group-tab-chat')));
      expect(find.text('Llego tarde'), findsOneWidget);
      await close(tester);
    });

    testWidgets('chat: salen los 30 últimos, abajo del todo, y "Ver anteriores" enseña el resto', (tester) async {
      final api = FakeApi()
        ..messages = [
          for (var i = 1; i <= 45; i++)
            {'_id': 'm$i', 'group': 'g1', 'author': nil, 'text': 'Mensaje $i', 'createdAt': '2026-12-31T10:00:00.000Z'},
        ];
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-chat')));

      expect(find.text('Mensaje 15'), findsNothing);
      expect(find.text('Mensaje 16'), findsOneWidget);
      // Lo último se ve sin mover nada
      expect(find.text('Mensaje 45').hitTestable(), findsOneWidget);

      await tap(tester, find.text('Ver anteriores'));
      expect(find.text('Mensaje 1'), findsOneWidget);
      expect(find.text('Ver anteriores'), findsNothing);
      await close(tester);
    });

    testWidgets('chat: tirar hacia abajo recarga', (tester) async {
      final api = FakeApi();
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-chat')));
      api.calls.clear();

      await tester.fling(find.byKey(const ValueKey('group-chat')), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(api.calls, contains('GET /users/me/groups/g1/messages'));
      expect(api.calls, contains('GET /users/me/groups/g1/stats?days=30'));
      await close(tester);
    });

    testWidgets('volumen: barras con sus kilos, la mayor en oro, y cambia de Mes a Semana', (tester) async {
      final api = FakeApi();
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-volume')));

      expect(find.text('12.000 kg', findRichText: true), findsOneWidget);
      expect(find.byKey(const ValueKey('bar-top')), findsNWidgets(2));
      expect(find.text('Volumen en kg (repeticiones × peso)'), findsOneWidget);

      await tap(tester, find.text('Semana'));
      expect(api.calls, contains('GET /users/me/groups/g1/stats?days=7'));
      await close(tester);
    });

    testWidgets('volumen: si fallan las gráficas se puede reintentar', (tester) async {
      final api = FakeApi()..fail['GET /users/me/groups/g1/stats?days=30'] = ApiException('Fallo', 500);
      await open(tester, api, screen());
      await tap(tester, find.byKey(const ValueKey('group-tab-volume')));

      expect(find.text('No se ha podido cargar'), findsOneWidget);
      api.fail.clear();
      await tap(tester, find.text('Reintentar'));
      expect(find.text('12.000 kg', findRichText: true), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('chat: el teclado no tapa el campo de escribir', (tester) async {
    await open(tester, FakeApi(), const GroupScreen(groupId: 'g1'), size: const Size(320, 640), scale: 1.3);
    await tap(tester, find.byKey(const ValueKey('group-tab-chat')));

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(find.byKey(const ValueKey('message-input'))).dy, lessThanOrEqualTo(340));
    expect(find.text('¿Quedamos a las seis?').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a 320 px con letra al 130 % no se sale nada', (tester) async {
    const size = Size(320, 640);
    await open(tester, FakeApi(), const GroupsScreen(), size: size, scale: 1.3);
    await tester.scrollUntilVisible(find.text('Nuevo grupo'), 200);
    await tap(tester, find.text('Nuevo grupo'));
    await tester.ensureVisible(find.text('Crear grupo'));
    expect(tester.takeException(), isNull);
    await close(tester);

    await open(tester, FakeApi(), const GroupScreen(groupId: 'g1'), size: size, scale: 1.3);
    await tester.scrollUntilVisible(find.text('Invitar'), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, find.widgetWithText(MetalButton, 'Invitar'));
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    for (final tab in ['group-tab-chat', 'group-tab-volume']) {
      await tap(tester, find.byKey(ValueKey(tab)));
      expect(tester.takeException(), isNull);
    }
    await close(tester);
  });
}
