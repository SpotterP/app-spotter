import '../models/supplement.dart';
import '../providers/auth_provider.dart';

// Llamadas a /users/me/supplements: cada usuario ve y gestiona únicamente sus propios suplementos.
class SupplementService {
  static Future<List<Supplement>> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/supplements');
    return [
      for (final item in (data['supplements'] as List? ?? []))
        if (item is Map<String, dynamic>) Supplement.fromJson(item),
    ];
  }

  static Future<Supplement> create(
    AuthProvider auth, {
    required String name,
    String? dose,
    String? reminderTime,
    String? notes,
  }) async {
    final data = await auth.authorizedRequest(
      '/users/me/supplements',
      method: 'POST',
      body: _payload(name: name, dose: dose, reminderTime: reminderTime, notes: notes),
    );
    return Supplement.fromJson(Map<String, dynamic>.from(data['supplement'] as Map));
  }

  static Future<Supplement> update(
    AuthProvider auth,
    String id, {
    required String name,
    String? dose,
    String? reminderTime,
    String? notes,
  }) async {
    final data = await auth.authorizedRequest(
      '/users/me/supplements/$id',
      method: 'PUT',
      body: _payload(name: name, dose: dose, reminderTime: reminderTime, notes: notes),
    );
    return Supplement.fromJson(Map<String, dynamic>.from(data['supplement'] as Map));
  }

  static Future<void> delete(AuthProvider auth, String id) async {
    await auth.authorizedRequest('/users/me/supplements/$id', method: 'DELETE');
  }

  static Map<String, dynamic> _payload({
    required String name,
    String? dose,
    String? reminderTime,
    String? notes,
  }) {
    final cleanDose = dose?.trim();
    final cleanTime = reminderTime?.trim();
    final cleanNotes = notes?.trim();
    return {
      'name': name.trim(),
      if (cleanDose != null && cleanDose.isNotEmpty) 'dose': cleanDose,
      if (cleanTime != null && cleanTime.isNotEmpty) 'reminderTime': cleanTime,
      if (cleanNotes != null && cleanNotes.isNotEmpty) 'notes': cleanNotes,
    };
  }
}
