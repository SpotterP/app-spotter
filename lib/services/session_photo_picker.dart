import 'package:image_picker/image_picker.dart';

// La foto elegida: su contenido y su nombre
class PickedPhoto {
  final List<int> bytes;
  final String name;

  PickedPhoto({required this.bytes, required this.name});
}

// Cómo se elige la foto (con la cámara o de la galería). Los tests ponen la suya
typedef SessionPhotoPicker = Future<PickedPhoto?> Function({required bool camera});

// Devuelve null si se cierra sin elegir. Se reduce a 1600 píxeles para que pese poco
Future<PickedPhoto?> pickSessionPhoto({required bool camera}) async {
  final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85);
  if (file == null) return null;

  return PickedPhoto(bytes: await file.readAsBytes(), name: file.name);
}
