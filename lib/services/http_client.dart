import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/environment.dart';

// Clase simple para guardar los errores de la API con su código HTTP
class ApiException implements Exception {
  final String message;
  final int status;

  ApiException(this.message, this.status);

  @override
  String toString() => message;
}

// Cabecera con la que la app se identifica como cliente móvil. El backend la usa para saber que no hay
// cookies HttpOnly (como en la web): devuelve el refreshToken en el cuerpo y lo lee del cuerpo al renovar.
// El nombre exacto lo fija la issue del backend; si cambia, se cambia solo aquí.
const clientHeaderName = 'X-Client';
const clientHeaderValue = 'mobile';

// Función común para hacer peticiones a la API.
// method: GET, POST, PUT, PATCH o DELETE. body: mapa que se convierte a JSON.
// token: si lo pasamos, se manda en la cabecera Authorization (para las rutas protegidas).
Future<dynamic> request(
  String path, {
  String method = 'GET',
  Map<String, dynamic>? body,
  String? token,
}) async {
  final url = Uri.parse('${Environment.apiUrl}$path');
  final headers = <String, String>{
    'Accept': 'application/json',
    // Siempre, web incluida: package:http en web no envía cookies, así que el build web se comporta como
    // cliente móvil y guarda el refresh token él mismo (el backend lo devuelve en el cuerpo con esta cabecera).
    // Sin ella llegaría solo en la cookie HttpOnly, que en web no se puede leer.
    clientHeaderName: clientHeaderValue,
    // solo mandamos Content-Type si hay cuerpo
    if (body != null) 'Content-Type': 'application/json',
    // la API espera "Authorization: Bearer <token>"
    if (token != null) 'Authorization': 'Bearer $token',
  };

  http.Response res;

  try {
    // Con http.get / http.post... según el método (en JS era fetch con method)
    switch (method) {
      case 'POST':
        res = await http.post(url, headers: headers, body: jsonEncode(body));
        break;
      case 'PUT':
        res = await http.put(url, headers: headers, body: jsonEncode(body));
        break;
      case 'PATCH':
        res = await http.patch(url, headers: headers, body: jsonEncode(body));
        break;
      case 'DELETE':
        // Casi todos los DELETE van sin cuerpo; el de borrar la cuenta lleva la contraseña
        res = await http.delete(url, headers: headers, body: body == null ? null : jsonEncode(body));
        break;
      default:
        res = await http.get(url, headers: headers);
    }
  } catch (_) {
    // Si no conecta, avisamos de que miren si el backend está arrancado
    throw ApiException(
      'No se puede conectar con la API en $url. ¿Está arrancado el backend (backend-spotter)?',
      0,
    );
  }

  return _parseResponse(res);
}

// Sube un archivo a la API como un formulario con el campo indicado (multipart), con el método que se diga (PUT, POST).
// El campo se llama "file" salvo que se diga otro (el de estimar comidas por audio es "audio").
// Devuelve lo mismo que request(): el JSON de la respuesta, o null si no trae cuerpo.
Future<dynamic> uploadFile(
  String path, {
  String method = 'PUT',
  required List<int> bytes,
  required String filename,
  required String contentType,
  String field = 'file',
  String? token,
}) async {
  final url = Uri.parse('${Environment.apiUrl}$path');
  final req = http.MultipartRequest(method, url)
    ..headers['Accept'] = 'application/json'
    ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename, contentType: MediaType.parse(contentType)));
  if (token != null) req.headers['Authorization'] = 'Bearer $token';

  http.Response res;

  try {
    res = await http.Response.fromStream(await req.send());
  } catch (_) {
    // Igual que en request(): si no conecta, avisamos de que miren si el backend está arrancado
    throw ApiException(
      'No se puede conectar con la API en $url. ¿Está arrancado el backend (backend-spotter)?',
      0,
    );
  }

  return _parseResponse(res);
}

// Descarga un archivo de la API (GET) y devuelve sus bytes tal cual, sin leerlos como JSON (puede ser un CSV).
// Si la API responde con un error, lanza un ApiException con su mensaje, igual que request().
Future<List<int>> downloadFile(String path, {String? token}) async {
  final url = Uri.parse('${Environment.apiUrl}$path');
  final headers = <String, String>{
    if (token != null) 'Authorization': 'Bearer $token',
  };

  http.Response res;

  try {
    res = await http.get(url, headers: headers);
  } catch (_) {
    // Igual que en request(): si no conecta, avisamos de que miren si el backend está arrancado
    throw ApiException(
      'No se puede conectar con la API en $url. ¿Está arrancado el backend (backend-spotter)?',
      0,
    );
  }

  // Si es un error, esto lanza el ApiException; si va bien, no hay nada más que leer
  if (res.statusCode < 200 || res.statusCode >= 300) _parseResponse(res);

  return res.bodyBytes;
}

// Lee la respuesta de la API: si es un error (400, 404, 422...) lanza un ApiException con su mensaje
// y si no, devuelve el JSON (o null si no trae cuerpo, como un 204)
dynamic _parseResponse(http.Response res) {
  if (res.statusCode < 200 || res.statusCode >= 300) {
    String message = 'Error HTTP ${res.statusCode}';
    try {
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is Map && data['message'] != null) {
        message = data['message'].toString();
      }
    } catch (_) {
      // si no es JSON dejamos el mensaje por defecto
    }
    throw ApiException(message, res.statusCode);
  }

  // Un DELETE devuelve 204 (sin cuerpo), no hay JSON que leer
  if (res.statusCode == 204 || res.body.isEmpty) {
    return null;
  }

  return jsonDecode(utf8.decode(res.bodyBytes));
}
