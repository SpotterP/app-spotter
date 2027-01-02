// El entreno de un amigo se cuenta como los míos: la fecha, los kilos con la mancuerna y sus ejercicios,
// que se abren para ver las series. Y si ya no se puede ver, se dice
import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friend_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/finish/dumbbell_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  Future<void> open(WidgetTester tester, {int status = 200}) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (status != 200) throw ApiException('not found', status);
      return {
        'session': {
          '_id': 's1',
          'workoutName': 'Pierna',
          'startedAt': DateTime(2026, 12, 9, 18).toUtc().toIso8601String(),
          'finishedAt': DateTime(2026, 12, 9, 18, 52).toUtc().toIso8601String(),
          'exercises': [
            {
              'exercise': {'_id': 'e1', 'name': 'Sentadilla', 'muscle': 'cuádriceps'},
              'sets': [
                {'reps': 10, 'weight': 62.5},
                {'reps': 8, 'weight': 62.5, 'isRecord': true},
              ],
            },
          ],
        },
      };
    })
      ..token = 't'
      ..refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: FriendSessionScreen(friend: Friend(id: 'd', name: 'Dora', username: 'dora'), sessionId: 's1', title: 'Pierna'),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('se ve de quién es, qué día fue, lo que levantó y sus ejercicios', (tester) async {
    await open(tester);

    expect(find.text('Entreno de Dora'), findsOneWidget);
    expect(find.text('Miércoles 9 de diciembre, 52 minutos'), findsOneWidget);
    expect(find.byType(LoadedDumbbell), findsOneWidget);
    expect(find.textContaining('1.125 kg en 2 series', findRichText: true), findsOneWidget);
    expect(find.text('62,5 kg × 10, 8'), findsOneWidget);
    // Sin fotos compartidas, no hay hueco para ellas
    expect(find.text('Sus fotos'), findsNothing);
  });

  testWidgets('al tocar un ejercicio se abren sus series, con el récord marcado', (tester) async {
    await open(tester);
    expect(find.text('Récord'), findsNothing);

    await tester.tap(find.text('Sentadilla'));
    await tester.pumpAndSettle();

    expect(find.textContaining('62,5 kg × 8', findRichText: true), findsWidgets);
    expect(find.text('Récord'), findsOneWidget);
  });

  testWidgets('si ya no sois amigos, lo dice en vez de quedarse cargando', (tester) async {
    await open(tester, status: 404);

    expect(find.text('Ya no puedes ver este entrenamiento.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
