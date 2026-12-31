import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Lo que se enseña si la persona no deja usar la cámara, al medir las pulsaciones o al hacer una foto
String cameraDeniedMessage() {
  final settings = defaultTargetPlatform == TargetPlatform.iOS
      ? 'Ajustes > Spotter > Cámara'
      : 'Ajustes > Aplicaciones > Spotter > Permisos > Cámara';

  return 'Spotter no tiene permiso para usar la cámara. Actívalo en $settings y vuelve a intentarlo.';
}

// El motivo por el que image_picker no ha podido dar la foto
String photoPickError(PlatformException e) =>
    e.code == 'camera_access_denied' ? cameraDeniedMessage() : 'No se ha podido abrir la foto. Inténtalo de nuevo.';
