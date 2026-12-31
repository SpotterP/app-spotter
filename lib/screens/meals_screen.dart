import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meal.dart';
import '../models/supplement.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/meal_photo_picker.dart';
import '../services/meal_service.dart';
import '../services/supplement_service.dart';
import '../theme/app_palette.dart';
import '../utils/meal_math.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/macros_card.dart';
import '../widgets/meal_slot_card.dart';
import '../widgets/meals/calorie_balance.dart';
import '../widgets/meals/meals_header.dart';
import '../widgets/meals/next_meal_card.dart';
import '../widgets/meals/supplements_section.dart';
import '../widgets/state_view.dart';
import 'add_meal_screen.dart';
import 'supplements_screen.dart';

// Comidas: lo que queda del día, los macros y las comidas por franja.
class MealsScreen extends StatefulWidget {
  // Cómo se elige la foto del plato (con la cámara o de la galería). Los tests ponen la suya
  final MealPhotoPicker pick;
  // Se avisa cuando se apunta o se borra una comida: cambian el día de Entrenar y las cifras de Perfil
  final VoidCallback? onMealsChanged;
  // La hora actual. Los tests ponen la suya
  final DateTime Function() now;

  const MealsScreen({super.key, this.pick = pickMealPhoto, this.onMealsChanged, this.now = DateTime.now});

  @override
  State<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends State<MealsScreen> {
  // Lo que dura el aviso con «Deshacer» antes de borrar de verdad
  static const _undoTime = Duration(seconds: 6);

  // El día que se está viendo (empieza en hoy)
  late DateTime _day = widget.now();

  DayMeals? _data;
  // Las comidas del día anterior al que se ve, para repetirlas por franja
  List<Meal> _previous = [];
  // Los suplementos de la persona, o null si no se han podido cargar
  List<Supplement>? _supplements;
  bool _loadingDay = true;
  bool _repeating = false;
  String? _error;
  String? _info;

  // El borrado que todavía se puede deshacer, y los alimentos que ya no se enseñan
  Meal? _pending;
  Timer? _deleteTimer;
  final _hidden = <String>{};
  late AuthProvider _auth;

  // Cada carga de día sube su número, para ignorar las respuestas que llegan tarde
  int _dayId = 0;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    // Si la app se va al fondo, lo quitado se borra ya
    _lifecycle = AppLifecycleListener(onPause: _commitDelete);
    _loadDay();
    _loadSupplements();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _deleteTimer?.cancel();
    final meal = _pending;
    if (meal != null) unawaited(MealService.delete(_auth, meal.id).catchError((Object _) {}));
    super.dispose();
  }

  String get _date => dayKey(_day);

  DateTime get _dayBefore => DateTime(_day.year, _day.month, _day.day - 1);

  // Mensaje legible de un fallo de la API
  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  // Con silent no sale el indicador de carga: se usa al refrescar el mismo día
  Future<void> _loadDay({bool silent = false}) async {
    final id = ++_dayId;
    setState(() {
      if (!silent) {
        _loadingDay = true;
        _previous = [];
      }
      _error = null;
    });
    final previousDate = dayKey(_dayBefore);

    try {
      final data = await MealService.day(_auth, _date);
      if (!mounted || id != _dayId) return;
      setState(() {
        _data = data;
        _loadingDay = false;
      });
    } catch (e) {
      if (!mounted || id != _dayId) return;
      setState(() {
        _error = _message(e, 'No se han podido cargar tus comidas');
        _data = null;
        _loadingDay = false;
      });
      return;
    }

    try {
      final previous = await MealService.day(_auth, previousDate);
      if (mounted && id == _dayId) setState(() => _previous = previous.meals);
    } catch (_) {
      // Sin el día anterior solo se pierde el atajo de repetir
    }
  }

  void _changeDay(int days) {
    _commitDelete();
    _day = DateTime(_day.year, _day.month, _day.day + days);
    _info = null;
    _loadDay();
  }

  // Sin suplementos la sección no sale y Comidas sigue igual
  Future<void> _loadSupplements() async {
    try {
      final list = await SupplementService.list(_auth);
      if (mounted) setState(() => _supplements = list);
    } catch (_) {
      if (mounted) setState(() => _supplements = null);
    }
  }

  Future<void> _openSupplements() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupplementsScreen()));
    if (mounted) await _loadSupplements();
  }

  // Abre la hoja de apuntar (con la franja del + si viene de una) y refresca el día al guardar
  Future<void> _openAdd(String time) async {
    await _commitDelete();
    if (!mounted) return;
    await showAddMealSheet(context, date: _date, mealTime: time, pick: widget.pick, onSaved: _onSaved);
  }

  void _onSaved(String time, int calories) {
    if (!mounted) return;
    showNotice(context, '${slotLabel(time)}: ${formatKcal(calories)} kcal');
    _loadDay(silent: true);
    widget.onMealsChanged?.call();
  }

  // Hace una copia al día que se ve y lo refresca. copy devuelve cuántas comidas ha apuntado
  Future<void> _repeat(Future<int> Function() copy, String failure) async {
    if (_repeating) return;
    await _commitDelete();
    if (!mounted) return;
    setState(() {
      _repeating = true;
      _error = null;
      _info = null;
    });
    try {
      final copied = await copy();
      if (!mounted) return;
      setState(() {
        _repeating = false;
        if (copied == 0) _info = 'Ayer no apuntaste nada';
      });
      if (copied > 0) {
        await _loadDay(silent: true);
        widget.onMealsChanged?.call();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, failure);
        _repeating = false;
      });
    }
  }

  Future<void> _repeatDay() {
    return _repeat(
      () => MealService.repeatDay(_auth, from: dayKey(_dayBefore), to: _date),
      'No se han podido repetir las comidas de ayer',
    );
  }

  Future<void> _repeatSlot(String time, List<Meal> meals) {
    final date = _date;
    return _repeat(() async {
      for (final meal in meals) {
        await MealService.add(_auth, foodId: meal.food.id, grams: meal.grams, date: date, mealTime: time);
      }
      return meals.length;
    }, 'No se ha podido repetir la comida de ayer');
  }

  // Quita el alimento de la vista y lo borra cuando ya no se puede deshacer
  void _remove(Meal meal) {
    _commitDelete();
    setState(() {
      _pending = meal;
      _hidden.add(meal.id);
    });
    _deleteTimer = Timer(_undoTime, _commitDelete);
    showNotice(context, '${meal.food.name}, quitado', icon: Icons.delete_outline, onUndo: () => _undo(meal));
  }

  void _undo(Meal meal) {
    if (!mounted || _pending?.id != meal.id) return;
    _deleteTimer?.cancel();
    setState(() {
      _pending = null;
      _hidden.remove(meal.id);
    });
  }

  Future<void> _commitDelete() async {
    final meal = _pending;
    if (meal == null) return;
    _pending = null;
    _deleteTimer?.cancel();

    try {
      await MealService.delete(_auth, meal.id);
      if (!mounted) return;
      await _loadDay(silent: true);
      widget.onMealsChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hidden.remove(meal.id);
        _error = _message(e, 'No se ha podido borrar la comida');
      });
    }
  }

  // El día tal y como se ve: sin lo que se acaba de quitar
  DayMeals? get _visible {
    final data = _data;
    if (data == null || !data.meals.any((meal) => _hidden.contains(meal.id))) return data;
    final meals = [for (final meal in data.meals) if (!_hidden.contains(meal.id)) meal];
    return DayMeals(date: data.date, meals: meals, totalCalories: meals.fold<int>(0, (sum, meal) => sum + meal.calories));
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final isToday = _date == dayKey(now);
    final data = _visible;

    return ChromeScaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            MealsHeader(dayLabel: mealDayLabel(_day, now), onPrevious: () => _changeDay(-1), onNext: () => _changeDay(1)),
            const SizedBox(height: 12),
            if (_loadingDay)
              const Center(child: StateView.loading())
            else if (data != null)
              ..._dayContent(data, now, isToday),
            ..._footer(isToday),
          ],
        ),
      ),
    );
  }

  List<Widget> _dayContent(DayMeals data, DateTime now, bool isToday) {
    final goal = context.read<AuthProvider>().user?.calorieGoal;
    List<Meal> of(List<Meal> meals, String time) => meals.where((meal) => meal.mealTime == time).toList();
    // Solo se pueden repetir los alimentos que vienen del catálogo
    List<Meal> repeatable(String time) => of(_previous, time).where((meal) => meal.food.id.isNotEmpty).toList();

    final due = isToday ? mealDueAt(now) : null;
    final missing = due != null && of(data.meals, due).isEmpty ? due : null;
    final dueRepeat = missing == null ? const <Meal>[] : repeatable(missing);

    return [
      Semantics(
        container: true,
        header: true,
        excludeSemantics: true,
        label: _summaryLabel(data, goal),
        child: Column(
          children: [
            CalorieBalance(eaten: data.totalCalories, goal: goal, isToday: isToday),
            const SizedBox(height: 20),
            MacrosCard(macros: dayMacros(data)),
          ],
        ),
      ),
      const SizedBox(height: 22),
      if (missing != null)
        NextMealCard(
          now: now,
          time: missing,
          left: goal == null ? null : goal - data.totalCalories,
          onAdd: () => _openAdd(missing),
          onRepeat: dueRepeat.isEmpty || _repeating ? null : () => _repeatSlot(missing, dueRepeat),
        ),
      for (final time in slotOrder)
        if (time != missing)
          MealSlotCard(
            time: time,
            meals: of(data.meals, time),
            previous: repeatable(time),
            onRepeat: _repeating ? null : () => _repeatSlot(time, repeatable(time)),
            onAdd: () => _openAdd(time),
            onDelete: _remove,
          ),
      if (isToday && _supplements != null) SupplementsSection(supplements: _supplements!, onOpen: _openSupplements),
    ];
  }

  // Lo que oye el lector de pantalla al llegar al resumen: las cifras del día de una vez
  String _summaryLabel(DayMeals data, int? goal) {
    final macros = dayMacros(data);
    final kcal = '${formatKcal(data.totalCalories)} kcal${goal == null ? '' : ' de ${formatKcal(goal)}'}';
    return 'Resumen del día: $kcal. Proteína ${formatGrams(macros.protein)} gramos, '
        'Hidratos ${formatGrams(macros.carbs)} gramos, Grasas ${formatGrams(macros.fat)} gramos';
  }

  // Repetir el día entero, los avisos y la nota de que las cifras son aproximadas
  List<Widget> _footer(bool isToday) {
    final theme = Theme.of(context);

    return [
      const SizedBox(height: 20),
      MetalButton(
        label: isToday ? 'Repetir de ayer' : 'Repetir del día anterior',
        icon: Icons.autorenew,
        kind: MetalButtonKind.text,
        onPressed: _repeating || _loadingDay ? null : _repeatDay,
      ),
      if (_info != null)
        Semantics(liveRegion: true, child: Text(_info!, textAlign: TextAlign.center)),
      if (_error != null)
        Semantics(liveRegion: true, child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error))),
      const SizedBox(height: 8),
      Text('Las kcal son aproximadas.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: context.palette.inkMuted)),
    ];
  }
}
