import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../models/meal.dart';
import '../models/meal_estimate.dart';
import '../models/meal_estimate_audio.dart';
import '../models/meal_estimate_photo.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_photo_picker.dart';
import '../services/meal_service.dart';
import '../utils/camera_permission.dart';
import '../utils/meal_math.dart';
import '../widgets/macros_card.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/meals_ring.dart';
import '../widgets/state_view.dart';
import '../widgets/voice_dot_waveform.dart';
import 'add_meal_screen.dart';

// Los estados de la grabación por audio: parado, grabando, subiendo el archivo y con la estimación lista
enum _AudioState { idle, recording, sending, ready }

// Comidas: el usuario busca un alimento, pone los gramos y la app le dice las calorías.
// Abajo ve lo que ha comido ese día y el total. Se llega desde el Perfil.
class MealsScreen extends StatefulWidget {
  // Cómo se elige la foto del plato (con la cámara o de la galería). Los tests ponen la suya
  final MealPhotoPicker pick;
  // Se avisa cuando se apunta o se borra una comida: cambian el día de Entrenar y las cifras de Perfil
  final VoidCallback? onMealsChanged;

  const MealsScreen({super.key, this.pick = pickMealPhoto, this.onMealsChanged});

  @override
  State<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends State<MealsScreen> {
  final _searchController = TextEditingController();
  final _gramsController = TextEditingController();
  final _descriptionController = TextEditingController();
  Timer? _debounce;

  // El día que se está viendo (empieza en hoy)
  DateTime _day = DateTime.now();

  DayMeals? _data;
  bool _loadingDay = true;
  String? _error;

  // El buscador: lo que ha encontrado y si ya ha buscado alguna vez
  List<Food> _results = [];
  bool _searched = false;
  Food? _selected;
  // La franja donde se apunta. Si no se toca, es snack (igual que en la API)
  String _mealTime = 'snack';
  bool _saving = false;
  // El bloque de apuntar (IA y catálogo) solo sale al pulsar un + o Apuntar comida
  bool _adding = false;
  final _addKey = GlobalKey();
  bool _repeating = false;
  String? _info;
  bool _estimating = false;
  MealEstimate? _estimate;
  List<TextEditingController> _estimateGramControllers = [];

  // La estimación por audio: el recorder, en qué estado está y lo que ha devuelto la API.
  // Los gramos y la comida de cada alimento se pueden editar antes de guardar, así que se
  // guardan aparte: _audioItems lleva la franja de cada uno y los controladores, los gramos.
  AudioRecorder? _recorder;
  _AudioState _audioState = _AudioState.idle;
  String? _audioPath;
  MealEstimateAudio? _audioEstimate;
  List<MealEstimateAudioItem> _audioItems = [];
  List<TextEditingController> _audioGramControllers = [];
  String? _audioError;
  bool _savingAudio = false;

  // La estimación por foto: la foto del plato (de la galería o de la cámara), si se está
  // subiendo y lo que ha devuelto la API. Los gramos y la comida de cada alimento se pueden
  // editar antes de guardar, igual que en la estimación por audio.
  PickedMealPhoto? _photo;
  bool _photoSending = false;
  bool _savingPhoto = false;
  MealEstimatePhoto? _photoEstimate;
  List<MealEstimateAudioItem> _photoItems = [];
  List<TextEditingController> _photoGramControllers = [];
  String? _photoError;

  // Cada búsqueda y cada carga de día suben su número, para ignorar las respuestas que llegan tarde
  int _searchId = 0;
  int _dayId = 0;

  @override
  void initState() {
    super.initState();
    _loadDay();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _gramsController.dispose();
    _descriptionController.dispose();
    for (final controller in _estimateGramControllers) { controller.dispose(); }
    for (final controller in _audioGramControllers) { controller.dispose(); }
    for (final controller in _photoGramControllers) { controller.dispose(); }
    // Si se sale de la pantalla con una grabación en curso, se para (y se suelta el micrófono)
    _recorder?.dispose();
    super.dispose();
  }

  String get _date => dayKey(_day);

  // Mensaje legible de un fallo de la API
  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  Future<void> _loadDay() async {
    final auth = context.read<AuthProvider>();
    final id = ++_dayId;
    setState(() {
      _loadingDay = true;
      _error = null;
    });

    try {
      final data = await MealService.day(auth, _date);
      if (!mounted || id != _dayId) return;
      setState(() {
        _data = data;
        _loadingDay = false;
      });
    } catch (e) {
      if (!mounted || id != _dayId) return;
      setState(() {
        _error = _message(e, 'No se han podido cargar tus comidas');
        _loadingDay = false;
      });
    }
  }

  void _changeDay(int days) {
    _day = _day.add(Duration(days: days));
    _loadDay();
  }

  // Busca cuando el usuario deja de escribir, para no llamar a la API con cada letra
  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(text.trim()));
  }

  Future<void> _search(String text) async {
    if (text.isEmpty) {
      setState(() {
        _results = [];
        _searched = false;
      });
      return;
    }

    final auth = context.read<AuthProvider>();
    final id = ++_searchId;

    try {
      final foods = await MealService.foods(auth, text);
      if (!mounted || id != _searchId) return;
      setState(() {
        _results = foods;
        _searched = true;
      });
    } catch (e) {
      if (!mounted || id != _searchId) return;
      setState(() => _error = _message(e, 'No se han podido cargar los alimentos'));
    }
  }

  void _select(Food food) {
    setState(() {
      _selected = food;
      _gramsController.clear();
    });
  }

  // Abre la pantalla de Apuntar comida (con la franja del + si viene de una) y recarga el día si guardó algo
  Future<void> _openAdd([String? time]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddMealScreen(
          date: _date,
          initialMealTime: time ?? _mealTime,
        ),
      ),
    );
    if (saved == true && mounted) {
      await _loadDay();
      widget.onMealsChanged?.call();
    }
  }

  // Repetir de ayer: copia las comidas del día anterior al que se está viendo
  Future<void> _repeatYesterday() async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _repeating = true;
      _error = null;
      _info = null;
    });
    try {
      final copied = await MealService.repeatDay(auth, from: dayKey(_day.subtract(const Duration(days: 1))), to: _date);
      if (!mounted) return;
      setState(() {
        _repeating = false;
        if (copied == 0) _info = 'Ayer no apuntaste nada';
      });
      if (copied > 0) {
        await _loadDay();
        widget.onMealsChanged?.call();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se han podido repetir las comidas de ayer');
        _repeating = false;
      });
    }
  }

  Future<void> _add() async {
    final food = _selected;
    final grams = parseGrams(_gramsController.text);
    if (food == null || grams == null || gramsError(_gramsController.text) != null) return;

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await MealService.add(auth, foodId: food.id, grams: grams, date: _date, mealTime: _mealTime);
      if (!mounted) return;
      // Vuelve a pedir el día: así el total sale tal cual lo calcula la API
      setState(() {
        _selected = null;
        _adding = false;
        _mealTime = 'snack';
        _saving = false;
        _searchController.clear();
        _results = [];
        _searched = false;
      });
      await _loadDay();
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido apuntar la comida');
        _saving = false;
      });
    }
  }

  Future<void> _estimateByText() async {
    final description = _descriptionController.text.trim();
    if (description.length < 3) return;
    setState(() { _estimating = true; _error = null; _estimate = null; });
    try {
      final estimate = await MealService.estimate(context.read<AuthProvider>(), description);
      if (!mounted) return;
      for (final controller in _estimateGramControllers) { controller.dispose(); }
      _estimateGramControllers = [for (final item in estimate.items) TextEditingController(text: '${item.grams}')];
      setState(() { _estimate = estimate; _estimating = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = _message(e, 'No se ha podido estimar la comida'); _estimating = false; });
    }
  }

  Future<void> _saveEstimate() async {
    final estimate = _estimate;
    if (estimate == null || estimate.items.isEmpty) return;
    final grams = _estimateGramControllers.map((controller) => parseGrams(controller.text)).toList();
    if (grams.any((value) => value == null)) {
      setState(() => _error = 'Revisa las cantidades: deben estar entre 1 y 5000 gramos.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await MealService.addBatch(
        context.read<AuthProvider>(),
        items: estimate.items,
        grams: grams.cast<int>(),
        date: _date,
        mealTime: _mealTime,
      );
      if (!mounted) return;
      setState(() { _estimate = null; _descriptionController.clear(); _saving = false; _adding = false; _mealTime = 'snack'; });
      await _loadDay();
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = _message(e, 'No se ha podido guardar la estimación'); _saving = false; });
    }
  }

  // ---------------- Estimación por audio ----------------

  // El micrófono funciona como botón de grabar/parar: si se está grabando, para y sube; si no, empieza
  Future<void> _toggleAudio() {
    return _audioState == _AudioState.recording ? _stopAudio() : _startAudio();
  }

  // Mientras se sube el audio o se guarda la estimación, no se puede empezar otra grabación
  bool get _audioBusy => _audioState == _AudioState.sending || _savingAudio;

  // Descarta la estimación por audio y sus controladores, para empezar de cero
  void _clearAudio() {
    for (final controller in _audioGramControllers) { controller.dispose(); }
    _audioGramControllers = [];
    _audioItems = [];
    _audioEstimate = null;
    _audioError = null;
    _audioState = _AudioState.idle;
  }

  Future<void> _startAudio() async {
    // Si había una estimación anterior, esta grabación la sustituye
    _clearAudio();

    final recorder = AudioRecorder();
    String? path;

    try {
      // La primera vez abre el diálogo de permiso del micrófono
      final granted = await recorder.hasPermission();
      if (!granted) {
        await recorder.dispose();
        if (!mounted) return;
        setState(() => _audioError = 'No has dado permiso para usar el micrófono. Puedes escribir lo que has comido y estimarlo con IA.');
        return;
      }

      // El audio se guarda en la carpeta temporal del móvil, como .m4a (AAC)
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/spotter-audio-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100, numChannels: 1), path: path);
    } catch (_) {
      await recorder.dispose();
      if (!mounted) return;
      setState(() => _audioError = 'No se ha podido empezar a grabar');
      return;
    }

    _recorder = recorder;
    _audioPath = path;
    if (!mounted) return;
    setState(() {
      _audioState = _AudioState.recording;
      _audioError = null;
    });
  }

  // Para la grabación y sube el audio a la API. Si falla, se queda el mensaje y se puede reintentar
  Future<void> _stopAudio() async {
    final recorder = _recorder;
    if (recorder == null) return;
    _recorder = null;
    // La sesión se lee antes de los awaits: el context no se usa después de un hueco async
    final auth = context.read<AuthProvider>();

    setState(() => _audioState = _AudioState.sending);

    String? path;
    try {
      path = await recorder.stop() ?? _audioPath;
    } catch (_) {
      // Si parar falla, el archivo a medias no vale: se borra
      try { if (_audioPath != null) await File(_audioPath!).delete(); } catch (_) {}
    }
    await recorder.dispose();

    if (path == null) {
      if (!mounted) return;
      setState(() {
        _audioError = 'No se ha podido terminar de grabar';
        _audioState = _AudioState.idle;
      });
      return;
    }

    final file = File(path);
    try {
      final estimate = await MealService.estimateMealAudio(auth, file);
      if (!mounted) return;
      for (final controller in _audioGramControllers) { controller.dispose(); }
      _audioGramControllers = [for (final item in estimate.items) TextEditingController(text: '${item.grams}')];
      _audioItems = estimate.items;
      setState(() {
        _audioEstimate = estimate;
        _audioState = _AudioState.ready;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _audioError = _message(e, 'No se ha podido subir el audio');
        _audioState = _AudioState.idle;
      });
    } finally {
      // El archivo temporal ya no hace falta, se suba o no
      try { await file.delete(); } catch (_) {}
    }
  }

  // Cancela la grabación: el audio se descarta, no se sube ni se guarda
  Future<void> _cancelAudio() async {
    final recorder = _recorder;
    if (recorder == null) return;
    _recorder = null;

    try {
      // cancel() para la grabación y borra el archivo
      await recorder.cancel();
    } catch (_) {
      // Si cancel falla, se borra el archivo a mano para no dejarlo tirado
      try { if (_audioPath != null) await File(_audioPath!).delete(); } catch (_) {}
    }
    await recorder.dispose();

    if (!mounted) return;
    setState(() => _audioState = _AudioState.idle);
  }

  void _discardAudio() {
    setState(_clearAudio);
  }

  // Guarda la estimación por audio: una llamada por comida (y en tandas de 8 si una comida
  // pasa de 8 alimentos), con los gramos y la franja revisados por el usuario
  Future<void> _saveAudioEstimate() async {
    final items = _audioItems;
    if (items.isEmpty) return;
    final grams = _audioGramControllers.map((controller) => parseGrams(controller.text)).toList();
    if (grams.any((value) => value == null)) {
      setState(() => _error = 'Revisa las cantidades: deben estar entre 1 y 5000 gramos.');
      return;
    }

    setState(() { _savingAudio = true; _error = null; });
    try {
      final auth = context.read<AuthProvider>();
      for (final group in groupEstimateByMealTime(items)) {
        for (final batch in chunksOf(group.indexes, maxBatchItems)) {
          await MealService.addBatch(
            auth,
            items: [for (final index in batch) items[index]],
            grams: [for (final index in batch) grams[index]!],
            date: _date,
            mealTime: group.time,
          );
        }
      }
      if (!mounted) return;
      setState(() { _clearAudio(); _savingAudio = false; });
      // Vuelve a pedir el día: así el total sale tal cual lo calcula la API
      await _loadDay();
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido guardar la estimación');
        _savingAudio = false;
      });
    }
  }

  // ---------------- Estimación por foto ----------------

  // Descarta la foto y la estimación, con sus controladores, para empezar de cero
  void _clearPhoto() {
    for (final controller in _photoGramControllers) { controller.dispose(); }
    _photoGramControllers = [];
    _photoItems = [];
    _photoEstimate = null;
    _photoError = null;
    _photo = null;
    _photoSending = false;
  }

  // Abre la cámara o la galería y guarda la foto como vista previa.
  // Si se cierra sin elegir, no pasa nada
  Future<void> _pickMealPhoto({required bool camera}) async {
    final PickedMealPhoto? picked;
    try {
      picked = await widget.pick(camera: camera);
    } on PlatformException catch (e) {
      // Por ejemplo, si no ha dado permiso para la cámara
      if (mounted) setState(() => _photoError = photoPickError(e));
      return;
    }
    if (picked == null) return;

    // La foto nueva sustituye a la que hubiera (y a su estimación anterior)
    _clearPhoto();
    if (!mounted) return;
    setState(() => _photo = picked);
  }

  // El mensaje que ve Marta cuando la foto falla. Con 422 (la foto no tiene comida) y con 503
  // (el servicio caído) le dice qué puede hacer: probar con otra foto o apuntarla a mano
  String _photoErrorMessage(Object e) {
    if (e is ApiException) {
      if (e.status == 422) return 'No se reconoce ninguna comida en la foto. Prueba con otra foto o apunta la comida a mano.';
      if (e.status == 503) return 'El servicio de estimación no está disponible. Prueba con otra foto o apunta la comida a mano.';
      return e.message;
    }
    return 'No se ha podido estimar la comida por foto. Vuelve a intentarlo.';
  }

  // Sube la foto a la API y guarda lo que sugiere. Si falla, se queda el mensaje y la foto
  // sigue elegida: se puede reintentar, probar con otra o apuntar la comida a mano
  Future<void> _estimateByPhoto() async {
    final photo = _photo;
    if (photo == null) return;
    // La sesión se lee antes de los awaits: el context no se usa después de un hueco async
    final auth = context.read<AuthProvider>();

    setState(() { _photoSending = true; _photoError = null; });

    try {
      final estimate = await MealService.estimateMealPhoto(auth, bytes: photo.bytes, filename: photo.name);
      if (!mounted) return;
      for (final controller in _photoGramControllers) { controller.dispose(); }
      _photoGramControllers = [for (final item in estimate.items) TextEditingController(text: '${item.grams}')];
      _photoItems = estimate.items;
      setState(() {
        _photoEstimate = estimate;
        _photoSending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _photoError = _photoErrorMessage(e);
        _photoSending = false;
      });
    }
  }

  void _discardPhoto() {
    setState(_clearPhoto);
  }

  // Guarda la estimación por foto: una llamada por comida (y en tandas de 8 si una comida pasa
  // de 8 alimentos), con los gramos y la franja revisados por el usuario
  Future<void> _savePhotoEstimate() async {
    final items = _photoItems;
    if (items.isEmpty) return;
    final grams = _photoGramControllers.map((controller) => parseGrams(controller.text)).toList();
    if (grams.any((value) => value == null)) {
      setState(() => _error = 'Revisa las cantidades: deben estar entre 1 y 5000 gramos.');
      return;
    }

    setState(() { _savingPhoto = true; _error = null; });
    try {
      await MealService.addEstimatedMeal(
        context.read<AuthProvider>(),
        items: items,
        grams: grams.cast<int>(),
        date: _date,
      );
      if (!mounted) return;
      setState(() { _clearPhoto(); _savingPhoto = false; });
      // Vuelve a pedir el día: así el total sale tal cual lo calcula la API
      await _loadDay();
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido guardar la estimación');
        _savingPhoto = false;
      });
    }
  }

  Future<void> _delete(Meal meal) async {
    final auth = context.read<AuthProvider>();

    try {
      await MealService.delete(auth, meal.id);
      if (!mounted) return;
      await _loadDay();
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido borrar la comida'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _date == dayKey(DateTime.now());

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Comidas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _dateBar(isToday),
          ..._summary(),
          if (_adding) ..._addSection(),
          ..._photoSection(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _adding ? null : () => _openAdd(),
              child: const Text('Apuntar comida'),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // La foto del plato: elegirla de la galería y pedir la estimación
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _photoSending || _savingPhoto ? null : () => _pickMealPhoto(camera: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Elegir foto'),
                ),
              ),
              const SizedBox(width: 8),
              // La foto del plato: hacerla con la cámara y pedir la estimación
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _photoSending || _savingPhoto ? null : () => _pickMealPhoto(camera: true),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Hacer foto'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // La foto del plato: la vista previa antes de subirla, la estimación para revisar y el error
  // si la API falla. No sale nada mientras no haya foto elegida
  List<Widget> _photoSection() {
    return [
      // La vista previa: se ve antes de subirla, para confirmar que es la comida buena
      if (_photo != null && _photoEstimate == null) ...[
        const SizedBox(height: 8),
        ChromeCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(Uint8List.fromList(_photo!.bytes), height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text(_photoSending ? 'Enviando la foto…' : 'Foto del plato')),
                    TextButton(onPressed: _photoSending ? null : _discardPhoto, child: const Text('Quitar foto')),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _photoSending ? null : _estimateByPhoto,
                  icon: _photoSending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_photoSending ? 'Analizando la foto…' : 'Estimar con foto'),
                ),
              ],
            ),
          ),
        ),
      ],
      if (_photoEstimate != null) ...[
        const SizedBox(height: 8),
        _photoEstimateCard(),
      ],
      if (_photoError != null) ...[
        const SizedBox(height: 8),
        Semantics(liveRegion: true, child: Text(_photoError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ],
    ];
  }

  // El bloque de apuntar: describir con IA o buscar en el catálogo
  List<Widget> _addSection() {
    return [
          const SizedBox(height: 16),
          Text('Apuntar una comida', key: _addKey, style: Theme.of(context).textTheme.titleMedium),
          Text('Franja: ${slotLabel(_mealTime)}'),
          const SizedBox(height: 8),
          const SizedBox(height: 8),
          TextField(
            controller: _descriptionController,
            onChanged: (_) => setState(() {}),
            minLines: 1,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Describe lo que has comido', prefixIcon: Icon(Icons.auto_awesome), border: OutlineInputBorder()),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _estimating || _descriptionController.text.trim().length < 3 ? null : _estimateByText,
                  icon: _estimating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.calculate_outlined),
                  label: Text(_estimating ? 'Buscando referencias fiables…' : 'Estimar con IA'),
                ),
              ),
              const SizedBox(width: 8),
              // Micrófono: grabar un audio y estimar las calorías con IA
              IconButton(
                onPressed: _audioBusy ? null : _toggleAudio,
                icon: _audioState == _AudioState.sending
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_audioState == _AudioState.recording ? Icons.stop_circle_outlined : Icons.mic),
                tooltip: _audioState == _AudioState.recording ? 'Parar de grabar' : 'Grabar un audio',
                style: _audioState == _AudioState.recording
                    ? IconButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)
                    : null,
              ),
            ],
          ),
          if (_estimate != null) ...[
            const SizedBox(height: 8),
            ChromeCard(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Estimación basada en USDA FoodData Central', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              for (var index = 0; index < _estimate!.items.length; index++) ...[
                ListTile(contentPadding: EdgeInsets.zero, title: Text(_estimate!.items[index].food.name), subtitle: Text('${mealCalories(_estimate!.items[index].food.caloriesPer100g, parseGrams(_estimateGramControllers[index].text) ?? _estimate!.items[index].grams)} kcal aprox. · ${_estimate!.items[index].source?['dataType'] ?? 'USDA'}')),
                TextField(controller: _estimateGramControllers[index], keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: 'Gramos de ${_estimate!.items[index].food.name}', border: const OutlineInputBorder())),
                const SizedBox(height: 8),
              ],
              Text('Total aproximado: ${_estimate!.items.asMap().entries.fold<int>(0, (sum, entry) => sum + mealCalories(entry.value.food.caloriesPer100g, parseGrams(_estimateGramControllers[entry.key].text) ?? entry.value.grams))} kcal'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _mealTime,
                decoration: const InputDecoration(labelText: 'Franja', border: OutlineInputBorder()),
                items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(slotLabel(time)))],
                onChanged: (value) => setState(() => _mealTime = value ?? 'snack'),
              ),
              const SizedBox(height: 8),
              FilledButton(onPressed: _saving ? null : _saveEstimate, child: const Text('Guardar estimación')),
            ]))),
          ],
          // La grabación por audio: estado, error y estimación
          if (_audioState == _AudioState.recording) ...[
            const SizedBox(height: 8),
            ChromeCard(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    VoiceDotWaveform(
                      active: true,
                      width: 44,
                      height: 22,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Grabando… cuando termines, toca el botón de parar')),
                    TextButton(onPressed: _cancelAudio, child: const Text('Cancelar')),
                  ],
                ),
              ),
            ),
          ],
          if (_audioState == _AudioState.sending) ...[
            const SizedBox(height: 8),
            const ChromeCard(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Expanded(child: Text('Enviando el audio…')),
                  ],
                ),
              ),
            ),
          ],
          if (_audioEstimate != null) _audioEstimateCard(),
          if (_audioError != null) ...[
            const SizedBox(height: 8),
            Text(_audioError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            TextButton(onPressed: _audioBusy ? null : _startAudio, child: const Text('Reintentar')),
          ],
          const SizedBox(height: 16),
          const Text('O busca en el catálogo'),
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: const InputDecoration(hintText: 'Buscar alimento', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          ),
          if (_searched && _results.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 12), child: Text('No hay ningún alimento con ese nombre')),
          for (final food in _results)
            ChromeCard(
              child: ListTile(
                title: Text(food.name),
                subtitle: Text('${food.caloriesPer100g} kcal por 100 g'),
                trailing: TextButton(onPressed: () => _select(food), child: const Text('Elegir')),
              ),
            ),
          if (_selected != null) _addForm(_selected!),
    ];
  }

  // La revisión de una estimación por IA (la del audio o la de la foto), compartida: los alimentos
  // agrupados por comida (con los gramos y la comida editables) y el total del día. Todo
  // aproximado: Marta lo revisa antes de guardar.
  Widget _estimateReview({
    required String title,
    required String understood,
    required List<MealEstimateAudioItem> items,
    required List<TextEditingController> gramControllers,
    required bool saving,
    required VoidCallback onSave,
    required VoidCallback onDiscard,
    required void Function(int index, String? mealTime) onMealTimeChanged,
    required String keyPrefix,
  }) {
    // Los gramos que se enseñan de un alimento: los escritos por el usuario, o los sugeridos
    // si no hay ningún número válido
    int itemGrams(int index) => parseGrams(gramControllers[index].text) ?? items[index].grams;
    // Las calorías de un alimento con los gramos que haya (actualizadas al escribir)
    int itemCalories(int index) => mealCalories(items[index].food.caloriesPer100g, itemGrams(index));

    // Lo que suman todos los alimentos de la estimación, con los gramos editados
    var total = 0;
    for (var index = 0; index < items.length; index++) {
      total += itemCalories(index);
    }

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (understood.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(understood, style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 6),
            Text('Revisa los gramos y la comida de cada alimento antes de guardar', style: Theme.of(context).textTheme.bodySmall),
            for (final group in groupEstimateByMealTime(items)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '${mealTimeLabel(group.time)} · ${group.indexes.fold<int>(0, (sum, index) => sum + itemCalories(index))} kcal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final index in group.indexes)
                Column(
                  key: ValueKey('$keyPrefix-$index'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(items[index].food.name),
                      subtitle: Text('${itemGrams(index)} g · ${itemCalories(index)} kcal aprox.'),
                    ),
                    TextField(
                      controller: gramControllers[index],
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(labelText: 'Gramos de ${items[index].food.name}', border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: items[index].mealTime,
                      decoration: const InputDecoration(labelText: 'Comida', border: OutlineInputBorder()),
                      items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(mealTimeLabel(time)))],
                      onChanged: (value) => onMealTimeChanged(index, value),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
            ],
            const SizedBox(height: 12),
            Text('Total aproximado del día: $total kcal', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(onPressed: saving ? null : onSave, child: Text(saving ? 'Guardando…' : 'Guardar estimación')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: saving ? null : onDiscard, child: const Text('Descartar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // La estimación por audio: lo que se ha entendido del audio y la revisión de los alimentos
  Widget _audioEstimateCard() {
    final estimate = _audioEstimate!;
    return _estimateReview(
      title: 'Estimación por audio (aproximada)',
      understood: estimate.transcription.isEmpty ? '' : 'He entendido: «${estimate.transcription}»',
      items: _audioItems,
      gramControllers: _audioGramControllers,
      saving: _savingAudio,
      onSave: _saveAudioEstimate,
      onDiscard: _discardAudio,
      onMealTimeChanged: (index, mealTime) => setState(() => _audioItems[index] = _audioItems[index].copyWith(mealTime: mealTime ?? 'snack')),
      keyPrefix: 'audio-item',
    );
  }

  // La estimación por foto: lo que se ha visto en la foto y la revisión de los alimentos
  Widget _photoEstimateCard() {
    final estimate = _photoEstimate!;
    return _estimateReview(
      title: 'Estimación por foto (aproximada)',
      understood: estimate.description.isEmpty ? '' : 'En la foto veo: «${estimate.description}»',
      items: _photoItems,
      gramControllers: _photoGramControllers,
      saving: _savingPhoto,
      onSave: _savePhotoEstimate,
      onDiscard: _discardPhoto,
      onMealTimeChanged: (index, mealTime) => setState(() => _photoItems[index] = _photoItems[index].copyWith(mealTime: mealTime ?? 'snack')),
      keyPrefix: 'photo-item',
    );
  }

  // El alimento elegido: los gramos y lo que van a ser en calorías
  Widget _addForm(Food food) {
    final grams = parseGrams(_gramsController.text);
    final valid = gramsError(_gramsController.text) == null;

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(food.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _gramsController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Gramos',
                border: const OutlineInputBorder(),
                // Mientras escribe, el error solo sale si ya ha escrito algo que no vale
                errorText: _gramsController.text.isEmpty ? null : gramsError(_gramsController.text),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              // Con la clave, al elegir otro alimento el selector vuelve a empezar en snack
              key: ValueKey(food.id),
              initialValue: _mealTime,
              decoration: const InputDecoration(labelText: 'Franja', border: OutlineInputBorder()),
              items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(slotLabel(time)))],
              onChanged: (value) => setState(() => _mealTime = value ?? 'snack'),
            ),
            if (valid && grams != null) ...[
              const SizedBox(height: 8),
              Text('${mealCalories(food.caloriesPer100g, grams)} kcal (aproximadas)'),
            ],
            const SizedBox(height: 8),
            FilledButton(onPressed: valid && !_saving ? _add : null, child: const Text('Añadir al día')),
          ],
        ),
      ),
    );
  }

  // El selector de día: flechas para ir al anterior y al siguiente
  Widget _dateBar(bool isToday) {
    final theme = Theme.of(context);
    const target = BoxConstraints(minWidth: 48, minHeight: 48);

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999), side: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            IconButton(constraints: target, onPressed: () => _changeDay(-1), icon: const Icon(Icons.chevron_left), tooltip: 'Día anterior'),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(isToday ? 'Hoy ($_date)' : _date, textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ),
            ),
            IconButton(constraints: target, onPressed: () => _changeDay(1), icon: const Icon(Icons.chevron_right), tooltip: 'Día siguiente'),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, {String? semanticsLabel}) {
    return Semantics(
      container: true,
      header: true,
      excludeSemantics: true,
      label: semanticsLabel ?? title,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      ),
    );
  }

  // Lo que oye el lector de pantalla al llegar al resumen: las cifras del día de una vez
  String _summaryLabel(DayMeals data, int? goal) {
    final macros = dayMacros(data);
    final kcal = '${formatKcal(data.totalCalories)} kcal${goal == null ? '' : ' de ${formatKcal(goal)}'}';
    return 'Resumen del día: $kcal. Proteína ${formatGrams(macros.protein)} gramos, '
        'Hidratos ${formatGrams(macros.carbs)} gramos, Grasas ${formatGrams(macros.fat)} gramos';
  }

  // La tarjeta principal: anillo de kcal y, dentro, las barras de macros
  Widget _summaryCard(DayMeals data, int? goal) {
    final theme = Theme.of(context);

    return ChromeCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MealsRing(eaten: data.totalCalories, goal: goal),
            ),
            if (data.meals.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Total del día: ${data.totalCalories} kcal', style: theme.textTheme.bodySmall),
            ],
            // Compacto, para que las franjas y los botones de apuntar queden a mano
            if (data.meals.isEmpty)
              const ListTile(
                leading: Icon(Icons.restaurant_outlined),
                title: Text('Todavía no has apuntado nada este día'),
                subtitle: Text('Apunta tu primera comida con el + de una franja o con Apuntar comida.'),
              ),
            const Divider(height: 24),
            // Sin borde ni fondo propios, para que no haya una tarjeta dentro de otra.
            // Un día sin comidas sale a 0 g, y las comidas sin macros no inventan valores
            Theme(
              data: theme.copyWith(cardTheme: const CardThemeData(color: Colors.transparent, elevation: 0, margin: EdgeInsets.zero)),
              child: MacrosCard(macros: dayMacros(data)),
            ),
          ],
        ),
      ),
    );
  }

  // El resumen del día, las cuatro franjas y Repetir de ayer
  List<Widget> _summary() {
    final goal = context.read<AuthProvider>().user?.calorieGoal;
    final data = _data;
    final isToday = _date == dayKey(DateTime.now());

    return [
      const SizedBox(height: 8),
      if (_loadingDay)
        const Center(child: StateView.loading())
      else if (data != null) ...[
        _sectionTitle('Resumen del día', semanticsLabel: _summaryLabel(data, goal)),
        _summaryCard(data, goal),
        const SizedBox(height: 16),
        _sectionTitle('Comidas del día'),
        for (final time in slotOrder)
          MealSlotCard(
            time: time,
            meals: data.meals.where((meal) => meal.mealTime == time).toList(),
            onAdd: () => _openAdd(time),
            onDelete: _delete,
          ),
      ],
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _repeating || _loadingDay ? null : _repeatYesterday,
        icon: const Icon(Icons.replay),
        label: Text(isToday ? 'Repetir de ayer' : 'Repetir del día anterior'),
      ),
      if (_info != null) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_info!))),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
      const SizedBox(height: 8),
      Text('Las kcal son aproximadas.', style: Theme.of(context).textTheme.bodySmall),
    ];
  }
}
