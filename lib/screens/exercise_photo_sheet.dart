import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/exercise_suggestion.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/exercise_service.dart';
import '../services/http_client.dart';
import '../services/meal_photo_picker.dart';
import '../utils/camera_permission.dart';
import '../widgets/chrome_card.dart';
import '../widgets/exercise_media.dart';

// Cómo se elige la foto (con la cámara o de la galería). Los tests ponen la suya, igual que el
// picker de la comida
typedef ExercisePhotoPicker = Future<PickedMealPhoto?> Function({required bool camera});

// Abre la cámara o la galería y devuelve la foto de la máquina elegida, o null si se cierra sin
// elegir. Se reduce a 1600 píxeles para que pese poco y quepa en los 10 MB que acepta la API.
Future<PickedMealPhoto?> pickExercisePhoto({required bool camera}) async {
  final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85);
  if (file == null) return null;

  return PickedMealPhoto(bytes: await file.readAsBytes(), name: file.name);
}

// Las categorías en el orden del selector de ejercicios: clave de la API y nombre en español
const _categories = [
  ('LEGS', 'Pierna'),
  ('BACK', 'Espalda'),
  ('CHEST', 'Pecho'),
  ('SHOULDERS', 'Hombros'),
  ('ARMS', 'Brazos'),
  ('CORE', 'Core'),
  ('CARDIO', 'Cardio'),
];

// Nombre en español de una categoría. Si no la conocemos, se enseña la clave tal cual
String _categoryLabel(String key) {
  for (final (k, label) in _categories) {
    if (k == key) return label;
  }
  return key;
}

// Cerrar la hoja devolviendo el ejercicio, sin cerrar también la ruta que la abrió: la hoja se
// abre con useRootNavigator, así que suNavigator es el de más arriba
void closeSheet(BuildContext context, [Exercise? exercise]) {
  final nav = Navigator.of(context, rootNavigator: true);
  nav.pop(exercise);
}

// Crear un ejercicio propio a partir de una foto (app-spotter#185): se abre desde el selector de
// ejercicios, la foto se manda al endpoint de propuestas (solo para analizarla, no se guarda en el
// móvil), se enseña la propuesta clara o las varias opciones con sus diferencias, y al confirmar se
// guarda el ejercicio elegido en la cuenta, le genera su imagen con la misma foto (si falla, el
// ejercicio se guarda igual sin imagen) y se devuelve para añadirlo a la rutina o al entrenamiento.
// Si la foto no se reconoce, si se cancela o si falla la API, no se crea ningún ejercicio.
// Devuelve el ejercicio creado, o null si se canceló sin guardar.
Future<Exercise?> showExerciseFromPhoto(BuildContext context, {ExercisePhotoPicker? pick}) =>
    showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      // La hoja se abre en la ruta de más arriba: así Navigator.of(context).pop(exercise) de la
      // hoja cierra la hoja y devuelve el ejercicio a quien la abrió, sin cerrar también la ruta
      // que la abrió (que pasaría si la hoja se abriera en su ruta)
      useRootNavigator: true,
      // El provider se captura antes de la hoja: el context del builder ya es el de la hoja,
      // que no ve el provider de la pantalla
      builder: (_) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        return ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: _ExerciseFromPhotoSheet(pick: pick ?? pickExercisePhoto),
        );
      },
    );

class _ExerciseFromPhotoSheet extends StatefulWidget {
  // Cómo se elige la foto: la función de verdad o la falsa de los tests
  final ExercisePhotoPicker pick;

  const _ExerciseFromPhotoSheet({required this.pick});

  @override
  State<_ExerciseFromPhotoSheet> createState() => _ExerciseFromPhotoSheetState();
}

class _ExerciseFromPhotoSheetState extends State<_ExerciseFromPhotoSheet> {
  // Las propuestas de la última foto analizada. null mientras se espera la respuesta
  List<ExerciseSuggestion>? _suggestions;
  // El error del último intento (foto no reconocida, servicio caído, sin conexión...)
  String? _error;
  // El código HTTP del último error, para decidir qué salida se enseña (422 = foto no reconocida)
  int? _errorStatus;
  // true mientras se sube la foto o se espera la respuesta
  bool _busy = false;
  // El índice de la propuesta elegida cuando hay varias opciones (con una sola no hace falta elegir)
  int? _chosen;
  // La foto elegida, para poder reintentar sin volver a abrir la cámara o la galería
  PickedMealPhoto? _photo;
  // Si la última foto vino de la cámara (true) o de la galería (false), para volver a abrir
  // el mismo origen al probar con otra foto
  bool _lastFromCamera = true;

  // Error de red o del servicio: se reenvía la misma foto que ya está guardada.
  // Si no hay foto (no se pudo abrir la cámara), se vuelve a intentar abrir
  void _retry() => _photo == null ? _pick(camera: _lastFromCamera) : _analyze();

  // La foto no se reconoce: se vuelve a abrir el selector (cámara o galería, lo último que se usó)
  void _anotherPhoto() => _pick(camera: _lastFromCamera);

  // Abre la cámara o la galería, manda la foto al endpoint de propuestas y enseña lo que salga
  Future<void> _pick({required bool camera}) async {
    final PickedMealPhoto? photo;
    try {
      photo = await widget.pick(camera: camera);
    } on PlatformException catch (e) {
      // Por ejemplo, si no ha dado permiso para la cámara
      if (!mounted) return;
      setState(() {
        _error = photoPickError(e);
        _errorStatus = null;
        _photo = null;
        _lastFromCamera = camera;
      });
      return;
    }
    // Cerró sin elegir foto: no pasa nada y no se crea nada
    if (photo == null || !mounted) return;

    setState(() {
      _photo = photo;
      _lastFromCamera = camera;
    });
    await _analyze();
  }

  // Sube la foto elegida y guarda las propuestas. En el error se queda la foto para reintentar
  Future<void> _analyze() async {
    final photo = _photo;
    if (photo == null) return;
    // La sesión se lee antes de los awaits: el context no se usa después de un hueco async
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
      _errorStatus = null;
      _suggestions = null;
      _chosen = null;
    });

    try {
      final suggestions = await ExerciseService.suggestExercisesFromPhoto(auth, bytes: photo.bytes, filename: photo.name);
      if (!mounted) return;
      setState(() {
        _suggestions = suggestions;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _errorMessage(e);
        _errorStatus = e is ApiException ? e.status : null;
        _busy = false;
      });
    }
  }

  // El mensaje que ve Marta según el fallo. Con 422 (la foto no tiene ejercicio reconocible) le
  // dice qué puede hacer; con el resto se enseña el motivo tal cual
  String _errorMessage(Object e) {
    if (e is ApiException) return e.message;
    return 'No se ha podido proponer ejercicios con la foto. Vuelve a intentarlo.';
  }

  // Guarda la propuesta elegida como ejercicio propio y cierra devolviéndolo.
  // Si falla la API se queda abierta con el error para poder reintentar
  Future<void> _save() async {
    final suggestions = _suggestions;
    if (suggestions == null) return;
    final suggestion = suggestions[_chosen ?? 0];
    final auth = context.read<AuthProvider>();

    setState(() { _busy = true; _error = null; });

    final photo = _photo;
    final Exercise created;
    try {
      created = await ExerciseService.createMyExercise(
        auth,
        name: suggestion.name,
        nameEn: suggestion.nameEn,
        category: suggestion.category,
        muscle: suggestion.muscle,
        equipment: suggestion.equipment,
        instructions: suggestion.instructions,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'No se ha podido guardar el ejercicio. Vuelve a intentarlo.';
        _busy = false;
      });
      return;
    }

    // El ejercicio ya está creado: se le genera la imagen con la misma foto. Si la generación
    // falla, la hoja se cierra igualmente con el ejercicio sin imagen para no perder el alta.
    // Mientras se genera, la hoja sigue ocupada (el indicador de carga sigue puesto).
    var exercise = created;
    if (photo != null) {
      try {
        exercise = await ExerciseService.generatePhotoImage(auth, created.id, bytes: photo.bytes, filename: photo.name);
      } catch (_) {
        // La imagen es un extra: se devuelve el ejercicio creado tal cual
      }
    }
    if (!mounted) return;
    closeSheet(context, exercise);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Crear ejercicio con una foto', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Haz una foto de la máquina o del espacio y te propongo ejercicios con ella. La foto no se guarda.'),
            const SizedBox(height: 16),
            if (_error != null) ...[_buildError(), const SizedBox(height: 8)],
            if (_suggestions != null) ...[
              for (var i = 0; i < _suggestions!.length; i++) ...[
                _buildSuggestion(_suggestions![i], i),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              _buildConfirmButtons(),
            ],
            if (!_busy && _suggestions == null && _error == null) _buildPhotoButtons(),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  // Los dos caminos para tener la foto: hacerla con la cámara o elegirla de la galería
  Widget _buildPhotoButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () => _pick(camera: true),
          icon: const Icon(Icons.photo_camera),
          label: const Text('Hacer una foto'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _pick(camera: false),
          icon: const Icon(Icons.photo_library),
          label: const Text('Elegir de la galería'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
      ],
    );
  }

  // El error con su salida: si la foto no se reconoce (422), probar con otra foto (vuelve a abrir
  // el selector) o volver al catálogo sin crear nada; si es un fallo de red o del servicio,
  // reintentar con la misma foto
  Widget _buildError() {
    // La foto no tiene ejercicio reconocible: se puede probar con otra o volver al catálogo
    final unrecognized = _errorStatus == 422 && _photo != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 8),
        if (unrecognized) ...[
          FilledButton(onPressed: _anotherPhoto, child: const Text('Probar con otra foto')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver al catálogo')),
        ] else ...[
          // Un fallo de conexión o del servicio: se reintenta con la foto que hay
          FilledButton(onPressed: _retry, child: const Text('Reintentar')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        ],
      ],
    );
  }

  // Una propuesta: su nombre, músculo, material e instrucciones, y lo que la distingue si hay
  // varias opciones. Con varias, se elige una antes de guardar
  Widget _buildSuggestion(ExerciseSuggestion suggestion, int index) {
    final multiple = (_suggestions?.length ?? 0) > 1;
    final chosen = _chosen == index;

    // La sugerencia elegida se marca con el borde amarillo de lo destacado
    return ChromeCard(
      borderColor: chosen ? Theme.of(context).colorScheme.primary : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // La animación del ejercicio del catálogo, la misma que tendrá al guardarlo.
            // Sin imagen no se enseña nada (el nombre ya está debajo)
            if (suggestion.hasMedia) ...[
              ExerciseMedia(exercise: suggestion.toPreviewExercise(), height: 160),
              const SizedBox(height: 8),
            ],
            Text(suggestion.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Músculo: ${_categoryLabel(suggestion.category)}${suggestion.muscle == null ? '' : ' · ${suggestion.muscle}'}'),
            if (suggestion.equipment != null) Text('Material: ${suggestion.equipment}'),
            if (suggestion.difference != null) ...[
              const SizedBox(height: 4),
              Text(suggestion.difference!, style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            if (suggestion.instructions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Cómo se hace:', style: Theme.of(context).textTheme.labelLarge),
              for (final step in suggestion.instructions) Text('· $step'),
            ],
            if (multiple) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  // Con varias opciones, cada tarjeta tiene su botón para elegirla
                  onPressed: () => setState(() => _chosen = index),
                  icon: chosen ? const Icon(Icons.check) : const Icon(Icons.radio_button_unchecked),
                  label: Text(chosen ? 'Elegida' : 'Elegir esta'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Guardar y añadir (solo con una opción, o con la elegida), probar con otra foto, volver al
  // catálogo o cancelar. Ninguna de estas sale crea ningún ejercicio
  Widget _buildConfirmButtons() {
    final ready = (_suggestions?.length ?? 0) == 1 || _chosen != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          onPressed: ready ? _save : null,
          child: const Text('Guardar y añadir'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _anotherPhoto, child: const Text('Probar con otra foto')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Buscar en el catálogo')),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
      ],
    );
  }
}