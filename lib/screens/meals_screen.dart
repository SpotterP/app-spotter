import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../models/meal.dart';
import '../models/meal_estimate.dart';
import '../models/meal_estimate_audio.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_service.dart';
import '../utils/meal_math.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/meals_ring.dart';
import '../widgets/state_view.dart';
import 'add_meal_screen.dart';

// Los estados de la grabación por audio: parado, grabando, subiendo el archivo y con la estimación lista
enum _AudioState { idle, recording, sending, ready }

// Comidas: el usuario busca un alimento, pone los gramos y la app le dice las calorías.
// Abajo ve lo que ha comido ese día y el total. Se llega desde el Perfil.
class MealsScreen extends StatefulWidget {
  const MealsScreen({super.key});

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
    if (saved == true && mounted) await _loadDay();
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
      if (copied > 0) await _loadDay();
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

  // Los gramos que se enseñan de un alimento: los escritos por el usuario, o los sugeridos si no hay ningún número válido
  int _audioItemGrams(int index) {
    final item = _audioItems[index];
    return parseGrams(_audioGramControllers[index].text) ?? item.grams;
  }

  // Las calorías de un alimento con los gramos que haya (actualizadas al escribir)
  int _audioItemCalories(int index) {
    final item = _audioItems[index];
    return mealCalories(item.food.caloriesPer100g, _audioItemGrams(index));
  }

  // Lo que suman todos los alimentos de la estimación, con los gramos editados
  int get _audioTotalCalories {
    var total = 0;
    for (var index = 0; index < _audioItems.length; index++) {
      total += _audioItemCalories(index);
    }
    return total;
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido guardar la estimación');
        _savingAudio = false;
      });
    }
  }

  Future<void> _delete(Meal meal) async {
    final auth = context.read<AuthProvider>();

    try {
      await MealService.delete(auth, meal.id);
      if (!mounted) return;
      await _loadDay();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido borrar la comida'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isToday = _date == dayKey(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Comidas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // El día: flechas para ir al anterior y al siguiente
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(onPressed: () => _changeDay(-1), icon: const Icon(Icons.chevron_left), tooltip: 'Día anterior'),
              Text(isToday ? 'Hoy ($_date)' : _date, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => _changeDay(1), icon: const Icon(Icons.chevron_right), tooltip: 'Día siguiente'),
            ],
          ),
          ..._summary(),
          if (_adding) ..._addSection(),
          const SizedBox(height: 16),
          FilledButton(onPressed: _adding ? null : () => _openAdd(), child: const Text('Apuntar comida')),
        ],
      ),
    );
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
            Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.mic, color: Theme.of(context).colorScheme.error),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Grabando… cuando termines, toca el botón de parar')),
                    TextButton(onPressed: _cancelAudio, child: const Text('Cancelar')),
                  ],
                ),
              ),
            ),
          ],
          if (_audioState == _AudioState.sending) ...[
            const SizedBox(height: 8),
            const Card(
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
            Card(
              child: ListTile(
                title: Text(food.name),
                subtitle: Text('${food.caloriesPer100g} kcal por 100 g'),
                trailing: TextButton(onPressed: () => _select(food), child: const Text('Elegir')),
              ),
            ),
          if (_selected != null) _addForm(_selected!),
    ];
  }

  // La estimación por audio: lo que se ha entendido, los alimentos agrupados por comida (con
  // los gramos y la comida editables) y el total del día. Todo aproximado: se revisa antes de guardar.
  Widget _audioEstimateCard() {
    final estimate = _audioEstimate!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Estimación por audio (aproximada)', style: TextStyle(fontWeight: FontWeight.bold)),
            if (estimate.transcription.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('He entendido: «${estimate.transcription}»', style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 6),
            Text('Revisa los gramos y la comida de cada alimento antes de guardar', style: Theme.of(context).textTheme.bodySmall),
            for (final group in groupEstimateByMealTime(_audioItems)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '${mealTimeLabel(group.time)} · ${group.indexes.fold<int>(0, (sum, index) => sum + _audioItemCalories(index))} kcal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final index in group.indexes) _audioItemRow(index),
            ],
            const SizedBox(height: 12),
            Text('Total aproximado del día: $_audioTotalCalories kcal', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(onPressed: _savingAudio ? null : _saveAudioEstimate, child: Text(_savingAudio ? 'Guardando…' : 'Guardar estimación')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _savingAudio ? null : _discardAudio, child: const Text('Descartar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Un alimento de la estimación por audio: nombre, gramos editables y la comida a la que va
  Widget _audioItemRow(int index) {
    final item = _audioItems[index];
    return Column(
      key: ValueKey('audio-item-$index'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(item.food.name),
          subtitle: Text('${_audioItemGrams(index)} g · ${_audioItemCalories(index)} kcal aprox.'),
        ),
        TextField(
          controller: _audioGramControllers[index],
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: 'Gramos de ${item.food.name}', border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: item.mealTime,
          decoration: const InputDecoration(labelText: 'Comida', border: OutlineInputBorder()),
          items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(mealTimeLabel(time)))],
          onChanged: (value) => setState(() => _audioItems[index] = item.copyWith(mealTime: value ?? 'snack')),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  // El alimento elegido: los gramos y lo que van a ser en calorías
  Widget _addForm(Food food) {
    final grams = parseGrams(_gramsController.text);
    final valid = gramsError(_gramsController.text) == null;

    return Card(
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

  // El resumen del día: anillo de kcal, las cuatro franjas y Repetir de ayer
  List<Widget> _summary() {
    final goal = context.read<AuthProvider>().user?.calorieGoal;
    final data = _data;
    final isToday = _date == dayKey(DateTime.now());

    return [
      const SizedBox(height: 8),
      if (_loadingDay)
        const Center(child: StateView.loading())
      else if (data != null) ...[
        Center(child: MealsRing(eaten: data.totalCalories, goal: goal)),
        const SizedBox(height: 4),
        if (data.meals.isNotEmpty) Center(child: Text('Total del día: ${data.totalCalories} kcal', style: Theme.of(context).textTheme.bodySmall)),
        if (data.meals.isEmpty)
          Center(child: StateView.empty(title: 'Todavía no has apuntado nada este día')),
        const SizedBox(height: 16),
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
      if (_info != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_info!)),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 8),
      Text('Las kcal son aproximadas.', style: Theme.of(context).textTheme.bodySmall),
    ];
  }
}
