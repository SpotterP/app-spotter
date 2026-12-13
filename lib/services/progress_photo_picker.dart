import 'package:image_picker/image_picker.dart';

// Una foto de progreso elegida de la galería: su contenido y su nombre (el nombre dice si es JPG o PNG)
class PickedProgressPhoto {
  final List<int> bytes;
  final String name;

  PickedProgressPhoto({required this.bytes, required this.name});
}

// Cómo se elige la foto. Por defecto abre la galería del móvil; los tests ponen la suya
typedef ProgressPhotoPicker = Future<PickedProgressPhoto?> Function();

// Abre la galería y devuelve la foto elegida, o null si se cierra sin elegir.
// Se reduce a 1600 píxeles para que pese poco y quepa en los 10 MB que acepta la API.
Future<PickedProgressPhoto?> pickProgressPhotoFromGallery() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
  if (file == null) return null;

  return PickedProgressPhoto(bytes: await file.readAsBytes(), name: file.name);
}
