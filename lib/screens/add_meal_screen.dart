import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meal.dart';
import '../models/meal_estimate.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_photo_picker.dart';
import '../services/meal_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../utils/meal_math.dart';
import '../widgets/kit/kit.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/meals/capture_panel.dart';
import '../widgets/meals/estimate_draft.dart';
import '../widgets/meals/food_row.dart';
import '../widgets/meals/habitual_list.dart';
import '../widgets/meals/photo_capture.dart';
import '../widgets/meals/selected_food_card.dart';
import '../widgets/meals/text_estimate_card.dart';
import '../widgets/meals/voice_capture.dart';
import '../widgets/state_view.dart';

// Abre la hoja de apuntar comida sobre Comidas
Future<void> showAddMealSheet(
  BuildContext context, {
  required String date,
  required String mealTime,
  required MealPhotoPicker pick,
  required void Function(String mealTime, int calories) onSaved,
}) {
  return showKitSheet<void>(
    context,
    builder: (_) => AddMealSheet(date: date, initialMealTime: mealTime, pick: pick, onSaved: onSaved),
  );
}

// Apuntar comida: escribirlo (catálogo o IA), dictarlo, hacerle una foto o repetir lo habitual.
// Las cantidades se cambian con − y +, y la comida del día se puede cambiar antes de guardar.
class AddMealSheet extends StatefulWidget {
  final String date;
  final String initialMealTime;
  // Lo que se suele comer, si ya se conoce. Si no, se busca en los últimos días
  final List<Meal> habituals;
  // Cómo se elige la foto del plato. Los tests ponen la suya
  final MealPhotoPicker pick;
  // Se llama al guardar, aunque la hoja ya se haya cerrado
  final void Function(String mealTime, int calories)? onSaved;

  const AddMealSheet({
    super.key,
    required this.date,
    this.initialMealTime = 'snack',
    this.habituals = const [],
    this.pick = pickMealPhoto,
    this.onSaved,
  });

  @override
  State<AddMealSheet> createState() => _AddMealSheetState();
}

class _AddMealSheetState extends State<AddMealSheet> {
  static const _examples = ['Dos huevos y una tostada', 'Pollo con arroz y ensalada', '200 g de lentejas'];

  late String _mealTime = slotOrder.contains(widget.initialMealTime) ? widget.initialMealTime : 'snack';

  final _textController = TextEditingController();
  final _gramsController = TextEditingController();
  Timer? _debounce;

  List<Food> _results = [];
  bool _searched = false;
  Food? _selected;

  bool _estimating = false;
  MealEstimate? _estimate;
  List<TextEditingController> _estimateGramControllers = [];

  late final VoiceCapture _voice = VoiceCapture();
  late final PhotoCapture _photo = PhotoCapture(widget.pick);

  List<Meal> _habituals = [];
  bool _loadingHabituals = false;

  bool _saving = false;
  String? _error;
  int _searchId = 0;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Apuntar comida');
    _voice.addListener(_repaint);
    _photo.addListener(_repaint);
    _habituals = widget.habituals;
    if (_habituals.isEmpty) _loadHabituals();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _textController.dispose();
    _gramsController.dispose();
    _clearEstimate();
    _voice.dispose();
    _photo.dispose();
    super.dispose();
  }

  void _repaint() {
    if (mounted) setState(() {});
  }

  String get _text => _textController.text.trim();

  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  // Los habituales: los alimentos más repetidos de los últimos 7 días, con su última cantidad
  Future<void> _loadHabituals() async {
    final auth = context.read<AuthProvider>();
    setState(() => _loadingHabituals = true);
    final base = DateTime.tryParse(widget.date) ?? DateTime.now();
    // Los siete días a la vez, para no hacer esperar. Un día que falla solo deja de contar
    final days = await Future.wait([
      for (var d = 0; d < 7; d++)
        MealService.day(auth, dayKey(DateTime(base.year, base.month, base.day - d)))
            .then<List<Meal>>((day) => day.meals, onError: (_) => const <Meal>[]),
    ]);
    final counts = <String, int>{};
    final latest = <String, Meal>{};
    for (final meal in days.expand((meals) => meals)) {
      final id = meal.food.id;
      if (id.isEmpty) continue;
      counts[id] = (counts[id] ?? 0) + 1;
      latest.putIfAbsent(id, () => meal);
    }
    final sorted = latest.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    if (!mounted) return;
    setState(() {
      _habituals = [for (final id in sorted.take(5)) latest[id]!];
      _loadingHabituals = false;
    });
  }

  void _onTextChanged(String text) {
    setState(() {
      if (text.trim().isEmpty) _selected = null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(text.trim()));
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
        _error = null;
      });
    } catch (e) {
      if (!mounted || id != _searchId) return;
      setState(() => _error = _message(e, 'No se han podido cargar los alimentos'));
    }
  }

  void _useExample(String text) {
    _textController.text = text;
    _onTextChanged(text);
  }

  void _selectFood(Food food) {
    setState(() {
      _selected = food;
      _gramsController.text = '100';
      _error = null;
    });
  }

  // Guarda y cierra la hoja. Si falla, se queda con el mensaje
  Future<void> _save(Future<void> Function(AuthProvider auth) send, String failure, {required String mealTime, required int calories}) async {
    final auth = context.read<AuthProvider>();
    final onSaved = widget.onSaved;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await send(auth);
      if (mounted) Navigator.of(context).pop();
      onSaved?.call(mealTime, calories);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, failure);
        _saving = false;
      });
    }
  }

  Future<void> _addFood(Food food, int grams) {
    final time = _mealTime;
    return _save(
      (auth) => MealService.add(auth, foodId: food.id, grams: grams, date: widget.date, mealTime: time),
      'No se ha podido apuntar la comida',
      mealTime: time,
      calories: mealCalories(food.caloriesPer100g, grams),
    );
  }

  Future<void> _saveSelected() async {
    final food = _selected;
    final grams = parseGrams(_gramsController.text);
    if (food == null || grams == null || gramsError(_gramsController.text) != null) return;
    await _addFood(food, grams);
  }

  Future<void> _estimateByText() async {
    final description = _text;
    if (description.length < 3) return;
    setState(() {
      _estimating = true;
      _error = null;
      _clearEstimate();
    });
    try {
      final estimate = await MealService.estimate(context.read<AuthProvider>(), description);
      if (!mounted) return;
      setState(() {
        _estimate = estimate;
        _estimateGramControllers = [for (final item in estimate.items) TextEditingController(text: '${item.grams}')];
        _estimating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido estimar la comida');
        _estimating = false;
      });
    }
  }

  void _clearEstimate() {
    for (final controller in _estimateGramControllers) {
      controller.dispose();
    }
    _estimateGramControllers = [];
    _estimate = null;
  }

  // Los gramos revisados, o null (con el aviso puesto) si alguno no vale
  List<int>? _checkedGrams(List<TextEditingController> controllers) {
    final grams = [for (final controller in controllers) gramsError(controller.text) == null ? parseGrams(controller.text) : null];
    if (grams.any((value) => value == null)) {
      setState(() => _error = 'Revisa las cantidades: deben estar entre 1 y 5000 gramos.');
      return null;
    }
    return grams.cast<int>();
  }

  Future<void> _saveEstimate() async {
    final estimate = _estimate;
    if (estimate == null || estimate.items.isEmpty) return;
    final grams = _checkedGrams(_estimateGramControllers);
    if (grams == null) return;
    final time = _mealTime;
    await _save(
      (auth) => MealService.addBatch(auth, items: estimate.items, grams: grams, date: widget.date, mealTime: time),
      'No se ha podido guardar la estimación',
      mealTime: time,
      calories: [for (var i = 0; i < grams.length; i++) mealCalories(estimate.items[i].food.caloriesPer100g, grams[i])].fold(0, (sum, kcal) => sum + kcal),
    );
  }

  Future<void> _saveDraft(EstimateDraft draft) async {
    if (draft.items.isEmpty) return;
    final grams = _checkedGrams(draft.gramControllers);
    if (grams == null) return;
    await _save(
      (auth) => MealService.addEstimatedMeal(auth, items: draft.items, grams: grams, date: widget.date),
      'No se ha podido guardar la estimación',
      mealTime: _mealTime,
      calories: draft.totalCalories,
    );
  }

  void _toggleVoice() {
    if (_voice.state == VoiceState.recording) {
      _voice.stop(context.read<AuthProvider>());
    } else {
      _voice.start();
    }
  }

  Future<void> _choosePhoto() async {
    final camera = await showKitSheet<bool>(
      context,
      title: 'Foto del plato',
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MetalButton(label: 'Hacer foto', icon: Icons.photo_camera_outlined, onPressed: () => Navigator.of(sheet).pop(true)),
          const SizedBox(height: 8),
          MetalButton(label: 'Elegir foto', icon: Icons.photo_library_outlined, onPressed: () => Navigator.of(sheet).pop(false)),
        ],
      ),
    );
    if (camera != null) await _photo.choose(camera: camera);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final recording = _voice.state == VoiceState.recording;
    final voiceBusy = _voice.state == VoiceState.sending || _saving;
    final photoBusy = _photo.sending || _saving;
    final title = slotLabel(_mealTime);
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: palette.border));

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 470),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 26))),
          const SizedBox(height: 8),
          Text('Escríbelo, dilo o hazle una foto.', style: theme.textTheme.bodyLarge?.copyWith(color: palette.inkMuted)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'Qué has comido',
                  child: TextField(
                    key: const Key('meal-text'),
                    controller: _textController,
                    onChanged: _onTextChanged,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Dos huevos y una tostada',
                      counterText: '',
                      filled: true,
                      fillColor: palette.bg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      border: border,
                      enabledBorder: border,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoundMetalButton(
                icon: recording ? Icons.stop_rounded : Icons.mic_none,
                tooltip: recording ? 'Parar de grabar' : 'Grabar un audio',
                size: 52,
                onPressed: voiceBusy ? null : _toggleVoice,
              ),
              const SizedBox(width: 8),
              RoundMetalButton(icon: Icons.photo_camera_outlined, tooltip: 'Hacer una foto', size: 52, onPressed: photoBusy ? null : _choosePhoto),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
          ],
          CapturePanel(
            voice: _voice,
            photo: _photo,
            auth: context.read<AuthProvider>(),
            saving: _saving,
            onSave: _saveDraft,
            onChanged: _repaint,
          ),
          const SizedBox(height: 14),
          if (_text.isEmpty) ..._suggestions() else ..._matches(),
        ],
      ),
    );
  }

  Widget _heading(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700))),
    );
  }

  // Con el buscador vacío: lo que se suele comer, o unos ejemplos para probar
  List<Widget> _suggestions() {
    if (_loadingHabituals) return [const Center(child: StateView.loading())];
    if (_habituals.isEmpty) {
      return [
        _heading('Prueba con'),
        for (var i = 0; i < _examples.length; i++)
          KitRow(title: _examples[i], onTap: () => _useExample(_examples[i]), last: i == _examples.length - 1),
      ];
    }

    return [
      _heading('Lo que sueles comer'),
      HabitualList(meals: _habituals, onAdd: _saving ? null : (meal) => _addFood(meal.food, meal.grams)),
    ];
  }

  // Con algo escrito: estimarlo con IA o elegirlo del catálogo
  List<Widget> _matches() {
    final selected = _selected;
    final estimate = _estimate;

    return [
      if (selected != null)
        SelectedFoodCard(
          food: selected,
          controller: _gramsController,
          mealTime: _mealTime,
          onMealTimeChanged: _changeMealTime,
          onGramsChanged: _repaint,
          onSave: _saveSelected,
          saving: _saving,
        ),
      if (estimate == null)
        MetalButton(
          label: _estimating ? 'Buscando referencias fiables…' : 'Estimar con IA',
          icon: Icons.auto_awesome,
          busy: _estimating,
          onPressed: _estimating || _text.length < 3 ? null : _estimateByText,
        )
      else
        TextEstimateCard(
          estimate: estimate,
          controllers: _estimateGramControllers,
          mealTime: _mealTime,
          onMealTimeChanged: _changeMealTime,
          onGramsChanged: _repaint,
          onSave: _saveEstimate,
          saving: _saving,
        ),
      const SizedBox(height: 10),
      if (_searched && _results.isEmpty) const Text('No hay ningún alimento con ese nombre'),
      for (var i = 0; i < _results.length; i++)
        FoodRow(food: _results[i], onTap: () => _selectFood(_results[i]), last: i == _results.length - 1),
    ];
  }

  void _changeMealTime(String time) => setState(() => _mealTime = time);
}
