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
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/meals/capture_panel.dart';
import '../widgets/meals/estimate_draft.dart';
import '../widgets/meals/food_row.dart';
import '../widgets/meals/grams_stepper.dart';
import '../widgets/meals/photo_capture.dart';
import '../widgets/meals/voice_capture.dart';
import '../widgets/state_view.dart';

// Apuntar comida: escribirlo (catálogo o IA), dictarlo, hacerle una foto o repetir lo habitual.
// Las cantidades se cambian con − y +, y la franja se elige antes de guardar.
class AddMealScreen extends StatefulWidget {
  final String date;
  final String initialMealTime;
  // Alimentos habituales ya conocidos (por ejemplo, sacados de comidas recientes)
  final List<Food> habituals;
  // Cómo se elige la foto del plato. Los tests ponen la suya
  final MealPhotoPicker pick;

  const AddMealScreen({
    super.key,
    required this.date,
    this.initialMealTime = 'snack',
    this.habituals = const [],
    this.pick = pickMealPhoto,
  });

  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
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

  List<Food> _habituals = [];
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

  // Los habituales: los alimentos más repetidos de los últimos 7 días
  Future<void> _loadHabituals() async {
    final auth = context.read<AuthProvider>();
    setState(() => _loadingHabituals = true);
    final base = DateTime.tryParse(widget.date) ?? DateTime.now();
    final counts = <String, int>{};
    final byId = <String, Food>{};
    for (var d = 0; d < 7; d++) {
      try {
        final day = await MealService.day(auth, dayKey(DateTime(base.year, base.month, base.day - d)));
        for (final meal in day.meals) {
          if (meal.food.id.isEmpty) continue;
          counts[meal.food.id] = (counts[meal.food.id] ?? 0) + 1;
          byId[meal.food.id] = meal.food;
        }
      } catch (_) {
        // Un día que falla solo deja de contar
      }
    }
    final sorted = byId.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    if (!mounted) return;
    setState(() {
      _habituals = [for (final id in sorted.take(5)) byId[id]!];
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

  // Guarda y vuelve a Comidas. Si falla, se queda con el mensaje
  Future<void> _save(Future<void> Function(AuthProvider auth) send, String failure) async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await send(auth);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, failure);
        _saving = false;
      });
    }
  }

  Future<void> _saveSelected() async {
    final food = _selected;
    final grams = parseGrams(_gramsController.text);
    if (food == null || grams == null || gramsError(_gramsController.text) != null) return;
    await _save(
      (auth) => MealService.add(auth, foodId: food.id, grams: grams, date: widget.date, mealTime: _mealTime),
      'No se ha podido apuntar la comida',
    );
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
    await _save(
      (auth) => MealService.addBatch(auth, items: estimate.items, grams: grams, date: widget.date, mealTime: _mealTime),
      'No se ha podido guardar la estimación',
    );
  }

  Future<void> _saveDraft(EstimateDraft draft) async {
    if (draft.items.isEmpty) return;
    final grams = _checkedGrams(draft.gramControllers);
    if (grams == null) return;
    await _save(
      (auth) => MealService.addEstimatedMeal(auth, items: draft.items, grams: grams, date: widget.date),
      'No se ha podido guardar la estimación',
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
    final muted = theme.textTheme.bodyLarge?.copyWith(color: context.palette.inkMuted);
    final recording = _voice.state == VoiceState.recording;
    final voiceBusy = _voice.state == VoiceState.sending || _saving;
    final photoBusy = _photo.sending || _saving;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Apuntar comida')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          PillSelector<String>(
            semanticLabel: 'Comida del día',
            options: [for (final slot in slotOrder) PillOption(slot, slotLabel(slot), key: Key('slot-$slot'))],
            value: _mealTime,
            onChanged: (slot) => setState(() => _mealTime = slot),
          ),
          const SizedBox(height: 14),
          Text('Escríbelo, dilo o hazle una foto.', style: muted),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  onChanged: _onTextChanged,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: const InputDecoration(labelText: 'Qué has comido', counterText: '', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              RoundMetalButton(
                icon: recording ? Icons.stop_rounded : Icons.mic,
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
      child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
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
      if (_selected != null) _selectedFood(),
      _heading('Lo que sueles comer'),
      for (var i = 0; i < _habituals.length; i++)
        FoodRow(food: _habituals[i], onTap: () => _selectFood(_habituals[i]), last: i == _habituals.length - 1),
    ];
  }

  // Con algo escrito: estimarlo con IA o elegirlo del catálogo
  List<Widget> _matches() {
    return [
      if (_selected != null) _selectedFood(),
      if (_estimate == null)
        MetalButton(
          label: _estimating ? 'Buscando referencias fiables…' : 'Estimar con IA',
          icon: Icons.auto_awesome,
          busy: _estimating,
          onPressed: _estimating || _text.length < 3 ? null : _estimateByText,
        )
      else
        _textEstimate(_estimate!),
      const SizedBox(height: 10),
      if (_searched && _results.isEmpty) const Text('No hay ningún alimento con ese nombre'),
      for (var i = 0; i < _results.length; i++)
        FoodRow(food: _results[i], onTap: () => _selectFood(_results[i]), last: i == _results.length - 1),
    ];
  }

  // El alimento elegido: los gramos, sus calorías y el botón para añadirlo
  Widget _selectedFood() {
    final food = _selected!;
    final error = gramsError(_gramsController.text);
    final grams = parseGrams(_gramsController.text);
    final kcal = error == null && grams != null ? mealCalories(food.caloriesPer100g, grams) : null;

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(food.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GramsStepper(controller: _gramsController, label: 'Gramos', errorText: error, onChanged: _repaint),
          const SizedBox(height: 12),
          MetalButton(
            label: _saving ? 'Guardando…' : (kcal == null ? 'Añadir' : 'Añadir $kcal kcal'),
            kind: MetalButtonKind.gold,
            onPressed: _saving || kcal == null ? null : _saveSelected,
          ),
        ],
      ),
    );
  }

  // Lo que la IA ha entendido del texto, con sus gramos para corregirlos
  Widget _textEstimate(MealEstimate estimate) {
    final theme = Theme.of(context);
    final calories = [
      for (var i = 0; i < estimate.items.length; i++)
        mealCalories(estimate.items[i].food.caloriesPer100g, parseGrams(_estimateGramControllers[i].text) ?? estimate.items[i].grams),
    ];
    final total = calories.fold<int>(0, (sum, kcal) => sum + kcal);

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < estimate.items.length; i++) ...[
            Text(estimate.items[i].food.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text('${calories[i]} kcal', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            GramsStepper(fieldKey: Key('ai-grams-$i'), controller: _estimateGramControllers[i], label: 'Gramos', onChanged: _repaint),
            const SizedBox(height: 12),
          ],
          Text(
            'Estimación aproximada. Referencias: USDA FoodData Central. Corrige los gramos si no cuadran.',
            style: theme.textTheme.bodySmall?.copyWith(color: context.palette.inkMuted),
          ),
          const SizedBox(height: 12),
          MetalButton(
            label: _saving ? 'Guardando…' : 'Añadir $total kcal',
            kind: MetalButtonKind.gold,
            onPressed: _saving || estimate.items.isEmpty ? null : _saveEstimate,
          ),
        ],
      ),
    );
  }
}
