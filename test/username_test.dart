import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/services/friend_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El nombre de usuario: se manda al añadir un amigo y se cambia en Editar perfil
void main() {
  Map<String, dynamic>? sent;
  var taken = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    sent = null;
    taken = false;
  });

  AuthProvider session() {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      sent = body;
      if (taken) throw ApiException('Ese nombre de usuario ya está cogido', 409);
      return {
        'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'username': body?['username'] ?? 'marta'}
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', username: 'marta', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  Future<void> save(WidgetTester tester, AuthProvider auth, String username) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ProfileEditScreen())));
    await tester.enterText(find.descendant(of: find.widgetWithText(AccessField, 'Nombre de usuario'), matching: find.byType(TextFormField)), username);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  test('al añadir un amigo se manda su nombre de usuario, no un email', () async {
    await FriendService.sendRequest(session(), 'ana');

    expect(sent, {'username': 'ana'});
  });

  test('el nombre de usuario se lee de la API', () {
    expect(Friend.fromJson({'_id': 'u2', 'name': 'Ana', 'username': 'ana'}).username, 'ana');
    expect(Friend.fromJson({'_id': 'u2', 'name': 'Ana'}).username, isNull);
  });

  testWidgets('Marta se pone @MartaFit y se guarda en minúsculas', (tester) async {
    final auth = session();

    await save(tester, auth, '@MartaFit');

    expect(sent!['username'], 'martafit');
    expect(auth.user!.username, 'martafit');
  });

  testWidgets('uno mal escrito no se manda', (tester) async {
    await save(tester, session(), 'con espacios');

    expect(find.text('De 3 a 20 letras, números, puntos o guiones bajos'), findsOneWidget);
    expect(sent, isNull);
  });

  testWidgets('si está cogido se avisa y se queda en la pantalla', (tester) async {
    taken = true;

    await save(tester, session(), 'ana');

    expect(find.text('Ese nombre de usuario ya está cogido'), findsOneWidget);
    expect(find.text('EDITAR PERFIL'), findsOneWidget);
  });
}
