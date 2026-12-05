import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meal.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_service.dart';
import '../utils/calorie_goal.dart';
import '../utils/meal_math.dart';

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
      _mealTime = 'snack';
      _gramsController.clear();
    });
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
          const SizedBox(height: 8),
          Text('Apuntar una comida', style: Theme.of(context).textTheme.titleMedium),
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
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          Text('Lo que has comido', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_loadingDay)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (_data != null) ..._dayList(_data!),
        ],
      ),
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
              items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(mealTimeLabel(time)))],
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

  // Las comidas del día y el total. Sin comidas, un mensaje en vez de la lista vacía
  List<Widget> _dayList(DayMeals data) {
    // Cuánto falta para el objetivo, o cuánto se ha pasado. Sin objetivo, un aviso para ponerlo en el perfil
    final goal = context.read<AuthProvider>().user?.calorieGoal;
    final goalLine = goal == null
        ? const Text('Pon tu objetivo de calorías en tu perfil para ver cuánto te queda')
        : Text(goalMessage(data.totalCalories, goal), style: const TextStyle(fontWeight: FontWeight.bold));

    if (data.meals.isEmpty) return [const Text('Todavía no has apuntado nada este día'), const SizedBox(height: 8), goalLine];

    return [
      // Las comidas del día, separadas por franja y con lo que suma cada una
      for (final group in groupByMealTime(data.meals)) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('${mealTimeLabel(group.time)} · ${group.calories} kcal', style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final meal in group.meals)
          Card(
            child: ListTile(
              title: Text(meal.food.name),
              subtitle: Text('${meal.grams} g'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${meal.calories} kcal'),
                  IconButton(onPressed: () => _delete(meal), icon: const Icon(Icons.delete_outline), tooltip: 'Borrar'),
                ],
              ),
            ),
          ),
      ],
      const SizedBox(height: 8),
      Text('Total del día: ${data.totalCalories} kcal', style: const TextStyle(fontWeight: FontWeight.bold)),
      goalLine,
    ];
  }
}
