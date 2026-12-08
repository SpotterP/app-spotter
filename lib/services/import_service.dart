import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import '../providers/auth_provider.dart';
import 'http_client.dart';

// Cómo se elige el archivo. Por defecto abre el selector de archivos del móvil; los tests ponen el suyo.
// Devuelve el contenido del archivo, o null si se cierra sin elegir
typedef ImportPicker = Future<List<int>?> Function();

// Abre el selector de archivos para elegir el JSON que se descargó con "Descargar mis datos"
Future<List<int>?> pickImportFile() async {
  final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
  if (files.isEmpty) return null;

  return files.first.readAsBytes();
}

// Cuántas cosas nuevas se han guardado
class ImportResult {
  final int routines;
  final int sessions;
  final int bodyWeights;
  final int bodyMeasurements;

  ImportResult({required this.routines, required this.sessions, required this.bodyWeights, this.bodyMeasurements = 0});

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
        '${bodyMeasurements > 0 ? '. También ${_count(bodyMeasurements, 'registro de medidas', 'registros de medidas')}' : ''}';
  }

  static String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
}

// Llamadas a la API para traer de vuelta los datos del usuario
class ImportService {
  // POST /users/me/import. Lee el JSON y lo manda tal cual. Si el archivo no es un JSON o no es un objeto,
  // lo dice sin llamar a la API; si la API lo rechaza (422), el mensaje trae el motivo
  static Future<ImportResult> importData(AuthProvider auth, List<int> bytes) async {
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw ApiException('El archivo no es un JSON de Spotter', 422);
    }
    if (data is! Map<String, dynamic>) throw ApiException('El archivo no es un JSON de Spotter', 422);

    final response = await auth.authorizedRequest('/users/me/import', method: 'POST', body: data);

    return ImportResult.fromJson(response as Map<String, dynamic>);
  }
}
