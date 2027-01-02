import '../models/exercise_suggestion.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import 'meal_service.dart';

// Llamadas a la API para crear ejercicios propios. Son rutas protegidas, así que usan
// auth.authorizedRequest / auth.authorizedUpload (mandan el token y lo renuevan si caduca).
class ExerciseService {
  // POST /users/me/exercises/suggest-photo. Sube la foto (multipart, campo "photo") y devuelve las
  // propuestas de ejercicio: de una a tres, con nombre, categoría, músculo, material e instrucciones
  // cuando se conocen. La foto solo se manda para analizarla: no se guarda, y esta llamada no
  // guarda ningún ejercicio. 422 si la foto no se reconoce (con el motivo), 429 si se pasa del
  // límite de propuestas y 503 si el servicio de propuestas no está disponible.
  static Future<List<ExerciseSuggestion>> suggestExercisesFromPhoto(AuthProvider auth, {required List<int> bytes, required String filename}) async {
    final data = await auth.authorizedUpload(
      '/users/me/exercises/suggest-photo',
      method: 'POST',
      bytes: bytes,
      filename: filename.isEmpty ? 'foto.jpg' : filename,
      contentType: mealPhotoContentType(filename),
      field: 'photo',
    );

    return ((data['suggestions'] as List? ?? [])).map((s) => ExerciseSuggestion.fromJson(s as Map<String, dynamic>)).toList();
  }

  // POST /users/me/exercises. Guarda una propuesta (o unos datos escritos a mano) como ejercicio
  // propio de la cuenta. Devuelve el ejercicio creado, tal cual llega de la API.
  static Future<Exercise> createMyExercise(
    AuthProvider auth, {
    required String name,
    required String category,
    String? nameEn,
    String? muscle,
    String? equipment,
    List<String>? instructions,
  }) async {
    final data = await auth.authorizedRequest(
      '/users/me/exercises',
      method: 'POST',
      body: {
        'name': name,
        'category': category,
        if (nameEn?.isNotEmpty == true) 'nameEn': nameEn,
        if (muscle?.isNotEmpty == true) 'muscle': muscle,
        if (equipment?.isNotEmpty == true) 'equipment': equipment,
        if (instructions?.isNotEmpty == true) 'instructions': instructions,
      },
    );

    return Exercise.fromJson(data['exercise'] as Map<String, dynamic>);
  }

  // POST /users/me/exercises/:exerciseId/image. Genera la imagen del ejercicio (GIF del mismo
  // formato que los del catálogo de la app) a partir de la foto de la máquina y devuelve el
  // ejercicio actualizado, con su mediaUrl y mediaType. El ejercicio tiene que ser de la cuenta
  // y no estar borrado (404 si no); 503 si el servicio de imágenes no está configurado o falla
  // (el ejercicio no cambia) y 422 si la foto no vale.
  static Future<Exercise> generatePhotoImage(AuthProvider auth, String exerciseId, {required List<int> bytes, required String filename}) async {
    final data = await auth.authorizedUpload(
      '/users/me/exercises/$exerciseId/image',
      method: 'POST',
      bytes: bytes,
      filename: filename.isEmpty ? 'foto.jpg' : filename,
      contentType: mealPhotoContentType(filename),
      field: 'photo',
    );

    return Exercise.fromJson(data['exercise'] as Map<String, dynamic>);
  }
}