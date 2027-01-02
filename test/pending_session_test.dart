import 'package:app_spotter/models/pending_session.dart';
import 'package:app_spotter/models/soreness.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/pending_session_store.dart';
import 'package:app_spotter/services/pending_session_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Los entrenamientos terminados sin red: se guardan en el móvil y se suben una sola vez cuando se puede
void main() {
  PendingSession pending({String userId = 'u1', DateTime? start, String workout = 'w1'}) {
    final squat = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10);
    squat.sets.add(ActiveSet(reps: 10, weight: 60));
    return PendingSession(
      userId: userId,
      workoutId: workout,
      workoutName: 'Pierna',
      startedAt: start ?? DateTime.utc(2026, 12, 5, 17),
      finishedAt: DateTime.utc(2026, 12, 5, 18),
      exercises: [squat],
      note: 'Buen día',
      rating: 4,
      soreness: [Soreness(category: 'LEGS', level: 3)],
    );
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('guardar en el móvil', () {
    test('se guarda y se recupera entero', () async {
      await PendingSessionStore.add(pending());

      final list = await PendingSessionStore.list('u1');

      expect(list.length, 1);
      expect(list.first.workoutName, 'Pierna');
      expect(list.first.finishedAt, DateTime.utc(2026, 12, 5, 18));
      expect(list.first.exercises.single.sets.single.weight, 60);
      expect(list.first.note, 'Buen día');
      expect(list.first.rating, 4);
      expect(list.first.soreness.single.category, 'LEGS');
    });

    test('guardar dos veces el mismo entreno no lo duplica', () async {
      await PendingSessionStore.add(pending());
      await PendingSessionStore.add(pending());

      expect((await PendingSessionStore.list('u1')).length, 1);
    });

    test('cada usuario ve solo los suyos', () async {
      await PendingSessionStore.add(pending(userId: 'u2'));

      expect(await PendingSessionStore.list('u1'), isEmpty);
      expect((await PendingSessionStore.list('u2')).length, 1);
    });

    test('quitar uno deja los demás, y un texto roto se ignora', () async {
      final first = pending();
      await PendingSessionStore.add(first);
      await PendingSessionStore.add(pending(start: DateTime.utc(2026, 12, 6, 17)));
      await PendingSessionStore.remove(first);

      expect((await PendingSessionStore.list('u1')).length, 1);

      SharedPreferences.setMockInitialValues({'pendingSessions': 'no es json'});
      expect(await PendingSessionStore.list('u1'), isEmpty);
    });
  });

  group('subirlos', () {
    late List<Map<String, dynamic>> posted;
    late List<String> onServer;
    // Qué responde el servidor al POST: null es que va bien; si no, el error que lanza
    ApiException? postError;
    ApiException? listError;

    setUp(() {
      posted = [];
      onServer = [];
      postError = null;
      listError = null;
    });

    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') {
            if (postError != null) throw postError!;
            posted.add(body!);
            return {'session': {}};
          }
          if (listError != null) throw listError!;
          return {
            'sessions': [
              for (final start in onServer) {'_id': 's-$start', 'startedAt': start, 'exercises': <dynamic>[]},
            ],
            'pagination': {'page': 1, 'limit': 100, 'total': onServer.length, 'totalPages': 1, 'hasNextPage': false},
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    test('vuelve la red: se sube con la hora en que terminó y se quita de pendientes', () async {
      await PendingSessionStore.add(pending());

      final result = await PendingSessionSync.syncAll(session());

      expect(result.uploaded, 1);
      expect(result.offline, isFalse);
      expect(posted.single['finishedAt'], '2026-12-05T18:00:00.000Z');
      expect(posted.single['startedAt'], '2026-12-05T17:00:00.000Z');
      expect(posted.single['workout'], 'w1');
      expect(posted.single['note'], 'Buen día');
      expect(await PendingSessionStore.list('u1'), isEmpty);
    });

    test('el RPE de las series se guarda en el móvil y se sube; sin RPE no se manda el campo', () async {
      final entreno = pending();
      entreno.exercises.single.sets.add(ActiveSet(reps: 8, weight: 65, rpe: 8));
      await PendingSessionStore.add(entreno);

      expect((await PendingSessionStore.list('u1')).single.exercises.single.sets.map((s) => s.rpe), [null, 8]);

      await PendingSessionSync.syncAll(session());

      final sets = posted.single['exercises'][0]['sets'] as List;
      expect(sets[0].containsKey('rpe'), isFalse);
      expect(sets[1]['rpe'], 8);
    });

    test('si ya estaba en el servidor no se sube otra vez', () async {
      await PendingSessionStore.add(pending());
      onServer = ['2026-12-05T17:00:00.000Z'];

      final result = await PendingSessionSync.syncAll(session());

      expect(posted, isEmpty);
      expect(result.uploaded, 1);
      expect(await PendingSessionStore.list('u1'), isEmpty);
    });

    test('sin red se queda guardado para más tarde', () async {
      await PendingSessionStore.add(pending());
      listError = ApiException('No se puede conectar', 0);

      final result = await PendingSessionSync.syncAll(session());

      expect(result.offline, isTrue);
      expect(result.uploaded, 0);
      expect((await PendingSessionStore.list('u1')).length, 1);
    });

    test('si la red se va al subir, se queda guardado', () async {
      await PendingSessionStore.add(pending());
      postError = ApiException('No se puede conectar', 0);

      final result = await PendingSessionSync.syncAll(session());

      expect(result.offline, isTrue);
      expect((await PendingSessionStore.list('u1')).single.error, isNull);
    });

    test('el servidor lo rechaza con un 422: queda guardado con su error y no se reintenta solo', () async {
      await PendingSessionStore.add(pending());
      postError = ApiException('level debe ser menor o igual a 5', 422);

      final result = await PendingSessionSync.syncAll(session());

      expect(result.offline, isFalse);
      expect(result.uploaded, 0);
      expect((await PendingSessionStore.list('u1')).single.error, 'level debe ser menor o igual a 5');

      // La segunda vez ya no lo intenta
      postError = null;
      await PendingSessionSync.syncAll(session());
      expect(posted, isEmpty);
    });

    test('un rechazado no impide subir los demás', () async {
      await PendingSessionStore.add(pending());
      await PendingSessionStore.add(pending(start: DateTime.utc(2026, 12, 6, 17)));
      var calls = 0;
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') {
            calls++;
            if (calls == 1) throw ApiException('dato incorrecto', 422);
            posted.add(body!);
            return {};
          }
          return {'sessions': <dynamic>[]};
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';

      final result = await PendingSessionSync.syncAll(auth);

      expect(result.uploaded, 1);
      expect(posted.single['startedAt'], '2026-12-06T17:00:00.000Z');
      expect((await PendingSessionStore.list('u1')).single.error, 'dato incorrecto');
    });

    test('sin pendientes no pide nada', () async {
      final result = await PendingSessionSync.syncAll(session());

      expect(result.uploaded, 0);
      expect(posted, isEmpty);
    });
  });
}
