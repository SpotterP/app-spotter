import 'package:image_picker/image_picker.dart';

// La foto de la comida elegida: su contenido y su nombre (el nombre dice si es JPG, PNG o WEBP)
class PickedMealPhoto {
  final List<int> bytes;
  final String name;

  PickedMealPhoto({required this.bytes, required this.name});
}

// Cómo se elige la foto de la comida (con la cámara o de la galería). Los tests ponen la suya.
typedef MealPhotoPicker = Future<PickedMealPhoto?> Function({required bool camera});

// Abre la cámara o la galería y devuelve la foto elegida, o null si se cierra sin elegir.
// Se reduce a 1600 píxeles para que pese poco y quepa en los 10 MB que acepta la API.
Future<PickedMealPhoto?> pickMealPhoto({required bool camera}) async {
  final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85);
  if (file == null) return null;

  return PickedMealPhoto(bytes: await file.readAsBytes(), name: file.name);
}