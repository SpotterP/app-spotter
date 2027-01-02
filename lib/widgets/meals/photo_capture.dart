import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../providers/auth_provider.dart';
import '../../services/http_client.dart';
import '../../services/meal_photo_picker.dart';
import '../../services/meal_service.dart';
import '../../utils/camera_permission.dart';
import 'estimate_draft.dart';

// La foto del plato: elegirla, subirla y lo que la API ve en ella
class PhotoCapture extends ChangeNotifier {
  final MealPhotoPicker pick;

  PhotoCapture(this.pick);

  PickedMealPhoto? photo;
  bool sending = false;
  String? error;
  EstimateDraft? draft;
  bool _disposed = false;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  void _clear() {
    draft?.dispose();
    draft = null;
    error = null;
    photo = null;
    sending = false;
  }

  void discard() {
    _clear();
    _update();
  }

  // Abre la cámara o la galería. Si se cierra sin elegir, no pasa nada
  Future<void> choose({required bool camera}) async {
    final PickedMealPhoto? picked;
    try {
      picked = await pick(camera: camera);
    } on PlatformException catch (e) {
      // Por ejemplo, si no ha dado permiso para la cámara
      error = photoPickError(e);
      _update();
      return;
    }
    if (picked == null || _disposed) return;

    // La foto nueva sustituye a la anterior (y a su estimación)
    _clear();
    photo = picked;
    _update();
  }

  // Sube la foto. Si falla, sigue elegida: se puede reintentar, probar con otra o apuntar a mano
  Future<void> estimate(AuthProvider auth) async {
    final current = photo;
    if (current == null) return;
    sending = true;
    error = null;
    _update();

    try {
      final result = await MealService.estimateMealPhoto(auth, bytes: current.bytes, filename: current.name);
      if (_disposed) return;
      draft = EstimateDraft(
        title: 'Estimación por foto (aproximada)',
        understood: result.description.isEmpty ? '' : 'En la foto veo: «${result.description}»',
        items: result.items,
      );
    } catch (e) {
      error = _message(e);
    }
    sending = false;
    _update();
  }

  // Con 422 (la foto no tiene comida) y con 503 (servicio caído) dice qué se puede hacer
  String _message(Object e) {
    if (e is ApiException) {
      if (e.status == 422) return 'No se reconoce ninguna comida en la foto. Prueba con otra foto o apunta la comida a mano.';
      if (e.status == 503) return 'El servicio de estimación no está disponible. Prueba con otra foto o apunta la comida a mano.';
      return e.message;
    }
    return 'No se ha podido estimar la comida por foto. Vuelve a intentarlo.';
  }

  @override
  void dispose() {
    _disposed = true;
    draft?.dispose();
    super.dispose();
  }
}
