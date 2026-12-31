import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meal.dart';
import '../models/meal_estimate.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/meal_math.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/state_view.dart';

// Los tres modos de Apuntar comida, en el orden del mockup
enum AddMealMode {
  search('Buscar'),
  ai('Describir con IA'),
  habituals('Habituales');

  final String label;
  const AddMealMode(this.label);
}

// Pantalla de Apuntar comida con tres modos: Buscar en el catálogo, Describir con IA y Habituales.
// Permite editar los gramos (recalculando las kcal al vuelo) y elegir la franja antes de guardar.
class AddMealScreen extends StatefulWidget {
  final String date;
  final String initialMealTime;
  final AddMealMode initialMode;
  // Alimentos habituales ya conocidos (por ejemplo, sacados de comidas recientes)
  final List<Food> habituals;

  const AddMealScreen({
    super.key,
    required this.date,
    this.initialMealTime = 'snack',
    this.initialMode = AddMealMode.search,
    this.habituals = const [],
  });

  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
  late AddMealMode _mode = widget.initialMode;
  late String _mealTime = slotOrder.contains(widget.initialMealTime) ? widget.initialMealTime : 'snack';

  final _searchController = TextEditingController();
  final _gramsController = TextEditingController();
  final _descriptionController = TextEditingController();
  Timer? _debounce;

  List<Food> _results = [];
  bool _searched = false;
  Food? _selected;

  bool _estimating = false;
  MealEstimate? _estimate;
  List<TextEditingController> _estimateGramControllers = [];

  List<Food> _habituals = [];
  bool _loadingHabituals = false;

  bool _saving = false;
  String? _error;
  int _searchId = 0;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Apuntar comida');
    _habituals = widget.habituals;
    if (_habituals.isEmpty) _loadHabituals();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _gramsController.dispose();
    _descriptionController.dispose();
    for (final c in _estimateGramControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  // Saca los habituales contando los alimentos más repetidos de los últimos 7 días
  Future<void> _loadHabituals() async {
    final auth = context.read<AuthProvider>();
    setState(() => _loadingHabituals = true);
    try {
      final base = DateTime.tryParse(widget.date) ?? DateTime.now();
      final counts = <String, int>{};
      final byId = <String, Food>{};
      for (var d = 0; d < 7; d++) {
        try {
          final day = await MealService.day(auth, dayKey(base.subtract(Duration(days: d))));
          for (final meal in day.meals) {
            if (meal.food.id.isEmpty) continue;
            counts[meal.food.id] = (counts[meal.food.id] ?? 0) + 1;
            byId[meal.food.id] = meal.food;
          }
        } catch (_) {}
      }
      final sorted = byId.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
      if (!mounted) return;
      setState(() {
        _habituals = [for (final id in sorted) byId[id]!];
        _loadingHabituals = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingHabituals = false);
    }
  }

  void _onSearchChanged(String text) {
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

  void _selectFood(Food food) {
    setState(() {
      _selected = food;
      _gramsController.text = '100';
      _error = null;
    });
  }

  Future<void> _saveSelected() async {
    final food = _selected;
    final grams = parseGrams(_gramsController.text);
    if (food == null || grams == null || gramsError(_gramsController.text) != null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await MealService.add(context.read<AuthProvider>(), foodId: food.id, grams: grams, date: widget.date, mealTime: _mealTime);
      if (!mounted) return;
      Navigator.of(context).pop(true);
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
    setState(() {
      _estimating = true;
      _error = null;
      _estimate = null;
    });
    try {
      final estimate = await MealService.estimate(context.read<AuthProvider>(), description);
      if (!mounted) return;
      for (final c in _estimateGramControllers) {
        c.dispose();
      }
      _estimateGramControllers = [for (final item in estimate.items) TextEditingController(text: '${item.grams}')];
      setState(() {
        _estimate = estimate;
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

  Future<void> _saveEstimate() async {
    final estimate = _estimate;
    if (estimate == null || estimate.items.isEmpty) return;
    final grams = _estimateGramControllers.map((c) => parseGrams(c.text)).toList();
    if (grams.any((v) => v == null)) {
      setState(() => _error = 'Revisa las cantidades: deben estar entre 1 y 5000 gramos.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await MealService.addBatch(
        context.read<AuthProvider>(),
        items: estimate.items,
        grams: grams.cast<int>(),
        date: widget.date,
        mealTime: _mealTime,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido guardar la estimación');
        _saving = false;
      });
    }
  }

  String get _saveSlotLabel => 'Guardar en ${slotLabel(_mealTime).toLowerCase()}';

  Widget _slotSelector() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('FRANJA', style: TextStyle(fontSize: 11, letterSpacing: 0.5, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in slotOrder)
              ChoiceChip(
                label: Text(slotLabel(slot)),
                selected: _mealTime == slot,
                onSelected: (_) => setState(() => _mealTime = slot),
              ),
          ],
        ),
      ],
    );
  }

  Widget _selectedFoodCard() {
    final food = _selected!;
    final gError = gramsError(_gramsController.text);
    final grams = parseGrams(_gramsController.text);
    final kcal = grams == null ? 0 : mealCalories(food.caloriesPer100g, grams);

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(food.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                Text('$kcal kcal', style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _gramsController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Gramos',
                suffixText: 'g',
                errorText: gError,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            _slotSelector(),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving || grams == null || gError != null ? null : _saveSelected,
              child: Text(_saving ? 'Guardando…' : _saveSlotLabel),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSearchMode() {
    return [
      TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: const InputDecoration(
          hintText: 'Buscar alimento',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder(),
        ),
      ),
      if (_selected != null) ...[
        const SizedBox(height: 12),
        _selectedFoodCard(),
      ],
      if (_searched && _results.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 12), child: Text('No hay ningún alimento con ese nombre')),
      const SizedBox(height: 8),
      for (final food in _results)
        ChromeCard(
          child: ListTile(
            title: Text(food.name),
            subtitle: Text('${food.caloriesPer100g} kcal por 100 g'),
            trailing: TextButton(onPressed: () => _selectFood(food), child: const Text('Elegir')),
          ),
        ),
    ];
  }

  List<Widget> _buildAiMode() {
    final scheme = Theme.of(context).colorScheme;
    final estimate = _estimate;
    final total = estimate == null
        ? 0
        : estimate.items.asMap().entries.fold<int>(
              0,
              (sum, entry) => sum + mealCalories(entry.value.food.caloriesPer100g, parseGrams(_estimateGramControllers[entry.key].text) ?? entry.value.grams),
            );

    return [
      TextField(
        controller: _descriptionController,
        onChanged: (_) => setState(() {}),
        minLines: 2,
        maxLines: 4,
        maxLength: 500,
        decoration: const InputDecoration(
          hintText: 'Describe lo que has comido',
          prefixIcon: Icon(Icons.auto_awesome),
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _estimating || _descriptionController.text.trim().length < 3 ? null : _estimateByText,
        icon: _estimating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
        label: Text(_estimating ? 'Buscando referencias fiables…' : 'Estimar con IA'),
      ),
      if (estimate != null) ...[
        const SizedBox(height: 16),
        const Row(
          children: [
            Expanded(child: Text('Resultado', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text('Aproximado', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < estimate.items.length; i++)
          ChromeCard(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(estimate.items[i].food.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                          '${mealCalories(estimate.items[i].food.caloriesPer100g, parseGrams(_estimateGramControllers[i].text) ?? estimate.items[i].grams)} kcal',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      key: Key('ai-grams-$i'),
                      controller: _estimateGramControllers[i],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.right,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        isDense: true,
                        suffixText: 'g',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Total', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('≈ $total kcal', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Estimación aproximada. Referencias: USDA FoodData Central. Corrige los gramos si no cuadran.',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _slotSelector(),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _saving ? null : _saveEstimate,
          child: Text(_saving ? 'Guardando…' : _saveSlotLabel),
        ),
      ],
    ];
  }

  List<Widget> _buildHabitualsMode() {
    if (_loadingHabituals) return [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))];
    if (_habituals.isEmpty) {
      return [
        StateView.empty(
          icon: Icons.history,
          title: 'Sin habituales todavía',
          message: 'Cuando apuntes comidas varios días, aparecerán aquí las que más repites.',
          actionLabel: 'Buscar alimento',
          onAction: () => setState(() => _mode = AddMealMode.search),
        ),
      ];
    }

    return [
      if (_selected != null) ...[
        _selectedFoodCard(),
        const SizedBox(height: 12),
      ],
      for (final food in _habituals)
        ChromeCard(
          child: ListTile(
            title: Text(food.name),
            subtitle: Text('${food.caloriesPer100g} kcal por 100 g'),
            trailing: TextButton(onPressed: () => _selectFood(food), child: const Text('Elegir')),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Apuntar comida')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final mode in AddMealMode.values) ...[
                  if (mode != AddMealMode.values.first) const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(mode.label),
                    selected: _mode == mode,
                    onSelected: (_) => setState(() {
                      _mode = mode;
                      _error = null;
                    }),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
          ],
          if (_mode == AddMealMode.search) ..._buildSearchMode(),
          if (_mode == AddMealMode.ai) ..._buildAiMode(),
          if (_mode == AddMealMode.habituals) ..._buildHabitualsMode(),
        ],
      ),
    );
  }
}
