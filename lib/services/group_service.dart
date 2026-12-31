import '../models/group.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de grupos (todas protegidas con token)
class GroupService {
  static Future<GroupsData> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/groups');

    return GroupsData.fromJson(data as Map<String, dynamic>);
  }

  static Future<void> create(
      AuthProvider auth, String name, DateTime? date, String? workoutId) async {
    await auth.authorizedRequest('/users/me/groups', method: 'POST', body: {
      'name': name,
      if (date != null) 'date': date.toUtc().toIso8601String(),
      if (workoutId != null) 'workout': workoutId,
    });
  }

  static Future<Group> get(AuthProvider auth, String groupId) async {
    final data = await auth.authorizedRequest('/users/me/groups/$groupId');

    return Group.fromJson(data['group'] as Map<String, dynamic>);
  }

  static Future<void> delete(AuthProvider auth, String groupId) async {
    await auth.authorizedRequest('/users/me/groups/$groupId', method: 'DELETE');
  }

  static Future<void> invite(
      AuthProvider auth, String groupId, String username) async {
    await auth.authorizedRequest('/users/me/groups/$groupId/invitations',
        method: 'POST', body: {'username': username});
  }

  static Future<void> accept(AuthProvider auth, String groupId) async {
    await auth.authorizedRequest('/users/me/groups/$groupId/accept',
        method: 'POST');
  }

  static Future<void> reject(AuthProvider auth, String groupId) async {
    await auth.authorizedRequest('/users/me/groups/$groupId/invitations',
        method: 'DELETE');
  }

  static Future<void> removeMember(
      AuthProvider auth, String groupId, String memberId) async {
    await auth.authorizedRequest('/users/me/groups/$groupId/members/$memberId',
        method: 'DELETE');
  }

  static Future<List<GroupMessage>> messages(
      AuthProvider auth, String groupId) async {
    final data =
        await auth.authorizedRequest('/users/me/groups/$groupId/messages');

    return ((data['messages'] as List?) ?? [])
        .map((m) => GroupMessage.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  static Future<GroupMessage> sendMessage(
      AuthProvider auth, String groupId, String text) async {
    final data = await auth.authorizedRequest(
        '/users/me/groups/$groupId/messages',
        method: 'POST',
        body: {'text': text});

    return GroupMessage.fromJson(data['message'] as Map<String, dynamic>);
  }

  static Future<GroupStats> stats(
      AuthProvider auth, String groupId, int days) async {
    final data = await auth
        .authorizedRequest('/users/me/groups/$groupId/stats?days=$days');

    return GroupStats.fromJson(data['stats'] as Map<String, dynamic>);
  }
}
