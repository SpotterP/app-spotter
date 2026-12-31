import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../access_field.dart';
import '../kit/kit.dart';
import 'choice_pills.dart';
import 'group_dates.dart';

// Devuelve el motivo si no se ha podido crear, o null si ha ido bien
typedef CreateGroup = Future<String?> Function(String name, DateTime? date, String? workoutId);

// La hoja de "Nuevo grupo": nombre, rutina y día. Solo se cierra si el grupo se crea
class NewGroupSheet extends StatefulWidget {
  const NewGroupSheet({super.key, required this.workouts, required this.onCreate});

  // Puede que las rutinas aún no hayan llegado cuando se abre la hoja
  final Future<List<Workout>> workouts;
  final CreateGroup onCreate;

  @override
  State<NewGroupSheet> createState() => _NewGroupSheetState();
}

class _NewGroupSheetState extends State<NewGroupSheet> {
  final _nameController = TextEditingController();

  DateTime? _date;
  String? _workoutId;
  bool _creating = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
      // Los textos en español (la app no tiene las traducciones de Flutter, asi que los meses salen en ingles)
      helpText: 'Día del entreno',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para el grupo');
      return;
    }

    setState(() {
      _creating = true;
      _error = null;
    });

    final error = await widget.onCreate(name, _date, _workoutId);
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _creating = false;
        _error = error;
      });
    }
  }

  Widget _question(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = [for (var i = 1; i <= 7; i++) DateTime(now.year, now.month, now.day + i)];
    final date = _date;
    final otherDay = date != null && !week.contains(date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AccessField(
          key: const ValueKey('group-name'),
          label: 'Nombre del grupo',
          controller: _nameController,
          maxLength: 60,
        ),
        _question('¿Qué vais a entrenar?'),
        FutureBuilder<List<Workout>>(
          future: widget.workouts,
          builder: (context, snapshot) => ChoicePills<String?>(
            value: _workoutId,
            onChanged: (value) => setState(() => _workoutId = value),
            options: [
              const PillOption(null, 'Sin rutina'),
              for (final workout in snapshot.data ?? const <Workout>[]) PillOption(workout.id, workout.name),
            ],
          ),
        ),
        _question('¿Qué día?'),
        ChoicePills<DateTime?>(
          // El día elegido en el calendario no está en la semana: se marca "Otro día"
          value: otherDay ? DateTime(0) : date,
          onChanged: (value) => value == DateTime(0) ? _pickDate() : setState(() => _date = value),
          options: [
            const PillOption(null, 'Sin día'),
            for (final day in week) PillOption(day, shortDay(day)),
            PillOption(DateTime(0), otherDay ? capitalized(longDay(date)) : 'Otro día', key: const ValueKey('group-other-day')),
          ],
        ),
        if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
        const SizedBox(height: 20),
        MetalButton(label: 'Crear grupo', kind: MetalButtonKind.gold, busy: _creating, onPressed: _create),
      ],
    );
  }
}
