import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import '../providers/auth_provider.dart';

// Los formatos en que se pueden descargar los datos (GET /users/me/export?format=)
enum ExportFormat {
  // Todo: perfil, rutinas, entrenamientos y pesos
  json('json', 'application/json', 'JSON', 'Todos tus datos'),
  // Solo los entrenamientos, una fila por serie: se abre en una hoja de cálculo
  csv('csv', 'text/csv', 'CSV', 'Tus entrenamientos, para una hoja de cálculo');

  final String query;
  final String mimeType;
  final String label;
  final String description;

  const ExportFormat(this.query, this.mimeType, this.label, this.description);
}

// El archivo descargado: su contenido, el nombre con el que se guarda y su tipo
class ExportFile {
  final List<int> bytes;
  final String filename;
  final String mimeType;

  ExportFile({required this.bytes, required this.filename, required this.mimeType});
}

// Cómo se entrega el archivo al usuario. Por defecto abre el menú de compartir del móvil (guardar en archivos,
// enviar por correo...); los tests ponen el suyo
typedef FileSharer = Future<void> Function(ExportFile file);

// Abre el menú de compartir con el archivo. En el navegador se descarga
Future<void> shareExportFile(ExportFile file) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(Uint8List.fromList(file.bytes), mimeType: file.mimeType)],
      fileNameOverrides: [file.filename],
    ),
  );
}

// Llamadas a la API para llevarse los datos del usuario
class ExportService {
  // GET /users/me/export?format=. Devuelve el archivo con los datos del usuario de la sesión
  static Future<ExportFile> download(AuthProvider auth, ExportFormat format) async {
    final bytes = await auth.authorizedDownload('/users/me/export?format=${format.query}');

    return ExportFile(bytes: bytes, filename: 'spotter-mis-datos.${format.query}', mimeType: format.mimeType);
  }
}
