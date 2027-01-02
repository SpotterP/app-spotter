import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Progreso: el error con Reintentar y el vacío sin entrenamientos usan el componente común
void main() {
  late bool fail;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    fail = false;
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (fail) throw ApiException('No se pudo conectar', 500);
      if (path == '/users/me/progress') return {'progress': {'totalSessions': 0, 'trainedDays': [], 'exercises': []}};
      if (path.startsWith('/users/me/sessions?')) return {'sessions': [], 'pagination': {'hasNextPage': false}};
      if (path == '/users/me/workouts') return {'workouts': []};
      throw ApiException('Sin datos', 500);
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ProgressScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('si falla la carga sale el error con Reintentar, y reintentar vuelve a pedir', (tester) async {
    fail = true;
    await open(tester);

    expect(find.byType(StateView), findsOneWidget);
    expect(find.text('No se ha podido cargar'), findsOneWidget);
    expect(find.text('No se pudo conectar'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('No se ha podido cargar'), findsNothing);
    expect(find.text('Tu progreso'), findsOneWidget);
    expect(find.text('Todavía sin entrenos'), findsOneWidget);
  });

  testWidgets('sin entrenamientos sale "Todavía no has entrenado" y Empezar entreno abre uno vacío', (tester) async {
    await open(tester);
    await tester.tap(find.text('Historial'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Todavía no has entrenado'), findsOneWidget);
    expect(find.text('Cuando termines un entreno, aparecerá aquí.'), findsOneWidget);
    expect(find.text('Todavía no has hecho ningún entrenamiento'), findsNothing);

    await tester.ensureVisible(find.text('Empezar entreno'));
    await tester.tap(find.text('Empezar entreno'));
    await tester.pumpAndSettle();

    expect(find.byType(TrainingSessionScreen), findsOneWidget);
  });
}
