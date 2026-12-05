import 'package:app_spotter/models/user.dart';
import 'package:flutter_test/flutter_test.dart';

// La foto de perfil del usuario: la dirección que manda la API
void main() {
  final base = {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'};

  test('la API manda la dirección de la foto y se lee', () {
    final user = User.fromJson({...base, 'avatarUrl': 'http://localhost:9000/exercise-media/avatar-u1-1.jpg'});

    expect(user.avatarUrl, 'http://localhost:9000/exercise-media/avatar-u1-1.jpg');
  });

  test('sin foto, avatarUrl es null (no viene, viene null o viene vacío)', () {
    expect(User.fromJson(base).avatarUrl, isNull);
    expect(User.fromJson({...base, 'avatarUrl': null}).avatarUrl, isNull);
    expect(User.fromJson({...base, 'avatarUrl': ''}).avatarUrl, isNull);
  });

  test('se guarda y se recupera del móvil', () {
    final user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', avatarUrl: 'http://x/avatar.png');

    expect(User.fromJson(user.toJson()).avatarUrl, 'http://x/avatar.png');
    expect(User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER').toJson().containsKey('avatarUrl'), isFalse);
  });
}
