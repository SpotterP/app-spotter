import 'package:flutter/material.dart';

import '../../models/supplement.dart';
import '../access_field.dart';
import '../kit/kit.dart';

// Lo que se pide al cerrar la hoja: guardar estos datos o borrar el suplemento
class SupplementResult {
  final bool delete;
  final String name;
  final String? dose;
  final String? reminderTime;
  final String? notes;

  const SupplementResult({required this.name, this.dose, this.reminderTime, this.notes}) : delete = false;

  const SupplementResult.delete()
      : delete = true,
        name = '',
        dose = null,
        reminderTime = null,
        notes = null;
}

// La hoja para añadir o editar un suplemento
class SupplementSheet extends StatefulWidget {
  final Supplement? existing;

  const SupplementSheet({super.key, this.existing});

  @override
  State<SupplementSheet> createState() => _SupplementSheetState();
}

class _SupplementSheetState extends State<SupplementSheet> {
  late final TextEditingController _nameController = TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _doseController = TextEditingController(text: widget.existing?.dose ?? '');
  late final TextEditingController _timeController = TextEditingController(text: widget.existing?.reminderTime ?? '');
  late final TextEditingController _notesController = TextEditingController(text: widget.existing?.notes ?? '');

  String? _nameError;
  String? _timeError;

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _timeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parsed = parseReminderTime(_timeController.text);
    final picked = await showTimePicker(
      context: context,
      initialTime: parsed != null ? TimeOfDay(hour: parsed.hour, minute: parsed.minute) : const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _timeController.text = formatReminderTime(picked.hour, picked.minute);
      _timeError = null;
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    final timeText = _timeController.text.trim();

    String? nameError;
    String? timeError;
    if (name.isEmpty) {
      nameError = 'Escribe el nombre del suplemento';
    }
    if (timeText.isNotEmpty && parseReminderTime(timeText) == null) {
      timeError = 'Usa formato HH:MM (ej. 08:30)';
    }

    if (nameError != null || timeError != null) {
      setState(() {
        _nameError = nameError;
        _timeError = timeError;
      });
      return;
    }

    final dose = _doseController.text.trim();
    final notes = _notesController.text.trim();
    Navigator.of(context).pop(SupplementResult(
      name: name,
      dose: dose.isEmpty ? null : dose,
      reminderTime: timeText.isEmpty ? null : timeText,
      notes: notes.isEmpty ? null : notes,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccessField(
          key: const ValueKey('supplement-name-input'),
          label: 'Nombre',
          hintText: 'Ej. Creatina, Magnesio...',
          controller: _nameController,
          maxLength: 80,
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 14),
        AccessField(
          key: const ValueKey('supplement-dose-input'),
          label: 'Dosis (opcional)',
          hintText: 'Ej. 5 g, 1 cápsula',
          controller: _doseController,
          maxLength: 80,
        ),
        const SizedBox(height: 14),
        AccessField(
          key: const ValueKey('supplement-time-input'),
          label: 'Hora de recordatorio (opcional)',
          hintText: 'HH:MM (ej. 08:30)',
          controller: _timeController,
          errorText: _timeError,
          suffixIcon: IconButton(tooltip: 'Elegir hora', icon: const Icon(Icons.access_time), onPressed: _pickTime),
          onChanged: (_) {
            if (_timeError != null) setState(() => _timeError = null);
          },
        ),
        const SizedBox(height: 14),
        AccessField(
          key: const ValueKey('supplement-notes-input'),
          label: 'Nota (opcional)',
          hintText: 'Ej. En ayunas, con la cena',
          controller: _notesController,
          maxLength: 300,
          maxLines: 2,
        ),
        const SizedBox(height: 20),
        MetalButton(
          key: const ValueKey('supplement-save-button'),
          label: 'Guardar',
          kind: MetalButtonKind.gold,
          onPressed: _submit,
        ),
        // Para quien no use el gesto de deslizar
        if (existing != null)
          MetalButton(
            key: ValueKey('delete-button-${existing.id}'),
            label: 'Borrar suplemento',
            kind: MetalButtonKind.danger,
            onPressed: () => Navigator.of(context).pop(const SupplementResult.delete()),
          ),
      ],
    );
  }
}
