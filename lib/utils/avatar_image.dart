// Comprobaciones de la foto de perfil antes de subirla, las mismas que hace la API (JPEG, PNG o WebP de hasta 2 MB).
// Así se avisa al momento y no se gasta una subida que se sabe que no va a valer.
library;

// El tamaño máximo de la foto: 2 MB
const maxAvatarBytes = 2 * 1024 * 1024;

// El tipo de la imagen según la extensión del nombre del archivo. Es null si no es JPEG, PNG ni WebP
// (un GIF, por ejemplo, no vale para una foto de perfil)
String? avatarMimeType(String filename) {
  final dot = filename.lastIndexOf('.');
  if (dot == -1) return null;

  return switch (filename.substring(dot + 1).toLowerCase()) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => null,
  };
}

// El mensaje de por qué no vale esta foto, o null si vale
String? avatarError(String filename, int length) {
  if (avatarMimeType(filename) == null) return 'Elige una imagen JPG, PNG o WebP';
  if (length > maxAvatarBytes) return 'La foto no puede pasar de 2 MB';

  return null;
}
