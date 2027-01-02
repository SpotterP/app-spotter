import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import 'http_client.dart';
import 'workout_import_parser.dart';

// Cómo se elige el archivo. Por defecto abre el selector de archivos del móvil; los tests ponen el suyo.
// Devuelve el contenido del archivo, o null si se cierra sin elegir
typedef ImportPicker = Future<List<int>?> Function();

// Abre el selector de archivos para elegir el archivo a importar. Se aceptan todos los formatos
// (JSON del export de Spotter, CSV de Hevy, CSV de Strong, CSV genérico...): restringirlo a .json
// dejaba en gris los .csv de Hevy en los selectores de iOS y Android
Future<List<int>?> pickImportFile() async {
  final files = await FilePicker.pickFiles(type: FileType.any);
  if (files.isEmpty) return null;

  return files.first.readAsBytes();
}

// Cuántas cosas nuevas se han guardado
class ImportResult {
  final int routines;
  final int sessions;
  final int bodyWeights;
  final int bodyMeasurements;
  // Ejercicios del archivo que no estaban en el catálogo y se han omitido
  final int skipped;

  ImportResult({required this.routines, required this.sessions, required this.bodyWeights, this.bodyMeasurements = 0, this.skipped = 0});

  factory ImportResult.fromJson(Map<String, dynamic> json) {
    return ImportResult(
      routines: (json['routines'] as num?)?.toInt() ?? 0,
      sessions: (json['sessions'] as num?)?.toInt() ?? 0,
      bodyWeights: (json['bodyWeights'] as num?)?.toInt() ?? 0,
      bodyMeasurements: (json['bodyMeasurements'] as num?)?.toInt() ?? 0,
    );
  }

  // El aviso para el usuario, con lo que se ha importado
  String get message {
    if (routines == 0 && sessions == 0 && bodyWeights == 0 && bodyMeasurements == 0) return 'No había nada nuevo que importar';

    return 'Importado: ${_count(routines, 'rutina', 'rutinas')}, ${_count(sessions, 'entrenamiento', 'entrenamientos')} y ${_count(bodyWeights, 'peso', 'pesos')}'
        // Las medidas solo se nombran si ha entrado alguna
        '${bodyMeasurements > 0 ? '. También ${_count(bodyMeasurements, 'registro de medidas', 'registros de medidas')}' : ''}'
        // Los ejercicios que no están en el catálogo se nombran si se ha omitido alguno
        '${skipped > 0 ? '. ${skipped == 1 ? '1 ejercicio omitido' : '$skipped ejercicios omitidos'} por no estar en el catálogo' : ''}';
  }

  static String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
}

// Llamadas a la API para traer de vuelta los datos del usuario
class ImportService {
  // POST /users/me/import. El JSON del export de Spotter se manda tal cual (compatibilidad
  // total, sin tocar el catálogo). Los archivos de otras apps (CSV de Hevy, de Strong, CSV
  // genérico o JSON de entrenamientos) se leen con WorkoutImportParser, los ejercicios se
  // emparejan con el catálogo y se manda un payload válido. Si el archivo no se puede leer,
  // se lanza un ApiException sin llamar a la API; si la API lo rechaza (422), el mensaje trae
  // el motivo. catalogLoader existe para los tests; sin él, el catálogo se pide a GET /exercises.
  static Future<ImportResult> importData(
    AuthProvider auth,
    List<int> bytes, {
    Future<List<Exercise>> Function()? catalogLoader,
  }) async {
    final text = _decodeText(bytes);
    final (Map<String, dynamic> payload, int skipped) = await _buildPayload(auth, text, catalogLoader);

    final response = await auth.authorizedRequest('/users/me/import', method: 'POST', body: payload);
    final result = ImportResult.fromJson(response as Map<String, dynamic>);

    return ImportResult(
      routines: result.routines,
      sessions: result.sessions,
      bodyWeights: result.bodyWeights,
      bodyMeasurements: result.bodyMeasurements,
      skipped: skipped,
    );
  }

  // UTF-8 estricto y, si no es UTF-8 (exportes viejos con acentos), Latin-1, que nunca falla
  static String _decodeText(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  // El body de POST /users/me/import y cuántos ejercicios se han omitido por no estar en el catálogo
  static Future<(Map<String, dynamic>, int)> _buildPayload(
    AuthProvider auth,
    String text,
    Future<List<Exercise>> Function()? catalogLoader,
  ) async {
    var body = text;
    if (body.startsWith('\uFEFF')) body = body.substring(1);
    final trimmed = body.trimLeft();

    // JSON: el del export de Spotter pasa tal cual; el de otras apps se convierte
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      Object? decoded;
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        decoded = null;
      }
      if (decoded == null) throw ApiException('El archivo no es un JSON de Spotter', 422);

      if (decoded is Map<String, dynamic>) {
        if (_isSpotterImportFile(decoded)) return (_withRoutines(decoded), 0);
      }
      if (decoded is List && _isSpotterSessionsList(decoded)) {
        return ({'routines': [], 'sessions': decoded}, 0);
      }

      // JSON de entrenamientos de cualquier app: ejercicios por nombre, a emparejar con el catálogo
      final parsed = _parseOrThrow(body);
      final loader = catalogLoader ?? (() => _defaultCatalogLoader(auth));
      final catalog = await loader();

      return _genericPayload(parsed, catalog);
    }

    // CSV / TSV / TXT delimited
    final parsed = _parseOrThrow(body);
    final loader = catalogLoader ?? (() => _defaultCatalogLoader(auth));
    final catalog = await loader();

    return _genericPayload(parsed, catalog);
  }

  // Un mapa del export de Spotter: trae routines, o sesiones con los ejercicios por id
  static bool _isSpotterImportFile(Map<String, dynamic> json) {
    if (json['routines'] is List) return true;
    final sessions = json['sessions'];

    return sessions is List &&
        sessions.isNotEmpty &&
        sessions.every((s) => s is Map<String, dynamic> && s.containsKey('startedAt') && (s['exercises'] as List? ?? []).every((e) => e is Map && e.containsKey('exercise')));
  }

  static bool _isSpotterSessionsList(List list) =>
      list.isNotEmpty && list.every((s) => s is Map && s.containsKey('startedAt') && s.containsKey('finishedAt') && (s['exercises'] as List? ?? []).every((e) => e is Map && e.containsKey('exercise')));

  // El backend exige routines (aunque vaya vacía)
  static Map<String, dynamic> _withRoutines(Map<String, dynamic> json) {
    final payload = Map<String, dynamic>.from(json);
    payload.putIfAbsent('routines', () => []);

    return payload;
  }

  static ParsedImport _parseOrThrow(String body) {
    try {
      return WorkoutImportParser.parse(body);
    } on ImportParseException catch (e) {
      throw ApiException(e.message, 422);
    }
  }

  // Entrenamientos con los ejercicios ya emparejados con el catálogo. Los que no están se
  // omiten y se cuentan; si no queda ninguno, error claro sin llamar a la API
  static (Map<String, dynamic>, int) _genericPayload(ParsedImport parsed, List<Exercise> catalog) {
    final sessions = <Map<String, dynamic>>[];
    var skipped = 0;

    for (final ps in parsed.sessions) {
      final exercises = <Map<String, dynamic>>[];

      for (final pe in ps.exercises) {
        final id = WorkoutImportParser.matchExerciseId(pe.name, catalog);
        if (id == null) {
          skipped++;
          continue;
        }
        exercises.add({
          'exercise': id,
          'sets': pe.sets
              .map((s) => {
                    'reps': s.reps,
                    'weight': s.weight,
                    if (s.rpe != null) 'rpe': s.rpe,
                    if (s.note != null) 'note': s.note,
                    if (s.type != null) 'type': s.type,
                  })
              .toList(),
          if (pe.supersetGroup != null) 'supersetGroup': pe.supersetGroup,
        });
      }
      // Un entrenamiento sin ningún ejercicio emparejado no se manda
      if (exercises.isEmpty) continue;
      sessions.add({
        'startedAt': ps.startedAt,
        'finishedAt': ps.finishedAt ?? ps.startedAt,
        if (ps.note != null) 'note': ps.note,
        'exercises': exercises,
      });
    }

    if (sessions.isEmpty) {
      throw ApiException('Ningún ejercicio del archivo está en tu catálogo de ejercicios. Añádelos primero e inténtalo de nuevo.', 422);
    }

    return ({'routines': [], 'sessions': sessions}, skipped);
  }

  // GET /exercises paginado: el catálogo entero, para emparejar los nombres del archivo
  static Future<List<Exercise>> _defaultCatalogLoader(AuthProvider auth) async {
    final exercises = <Exercise>[];

    for (var page = 1; page <= 50; page++) {
      final data = await auth.authorizedRequest('/exercises?limit=100&page=$page');
      final list = (data['exercises'] as List? ?? []);
      for (final e in list) {
        exercises.add(Exercise.fromJson(e as Map<String, dynamic>));
      }
      final pagination = data['pagination'];
      if (list.isEmpty || pagination is! Map || pagination['hasNextPage'] != true) break;
    }

    return exercises;
  }
}