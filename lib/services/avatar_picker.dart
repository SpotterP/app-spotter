import 'package:image_picker/image_picker.dart';

// Una foto elegida de la galería: su contenido y su nombre (el nombre dice si es JPG, PNG o WebP)
class PickedAvatar {
  final List<int> bytes;
  final String name;

  PickedAvatar({required this.bytes, required this.name});
}

// Cómo se elige la foto. Por defecto abre la galería del móvil; los tests ponen la suya
typedef AvatarPicker = Future<PickedAvatar?> Function();

// Abre la galería y devuelve la foto elegida, o null si se cierra sin elegir.
// Se reduce a 1024 píxeles y calidad 85 para que pese poco y quepa en los 2 MB que acepta la API.
Future<PickedAvatar?> pickAvatarFromGallery() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
  if (file == null) return null;

  return PickedAvatar(bytes: await file.readAsBytes(), name: file.name);
}
