import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/supplement.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/supplement_reminder_notifier.dart';
import '../services/supplement_service.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/state_view.dart';

// Pantalla de suplementos del usuario: lista alfabética, alta, edición, borrado y recordatorios diarios locales.
class SupplementsScreen extends StatefulWidget {
  final SupplementReminderNotifier? reminders;

  const SupplementsScreen({super.key, this.reminders});

  @override
  State<SupplementsScreen> createState() => _SupplementsScreenState();
}

class _SupplementsScreenState extends State<SupplementsScreen> {
  late final SupplementReminderNotifier _reminders = widget.reminders ?? LocalSupplementReminderNotifier();

  List<Supplement>? _supplements;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    try {
      final list = await SupplementService.list(auth);
      if (!mounted) return;
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() {
        _supplements = list;
        _error = null;
      });
      await _reminders.sync(list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _openForm({Supplement? existing}) async {
    final form = await showDialog<_SupplementFormResult>(
      context: context,
      builder: (_) => _SupplementDialog(existing: existing),
    );
    if (form == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      final saved = existing == null
          ? await SupplementService.create(
              auth,
              name: form.name,
              dose: form.dose,
              reminderTime: form.reminderTime,
              notes: form.notes,
            )
          : await SupplementService.update(
              auth,
              existing.id,
              name: form.name,
              dose: form.dose,
              reminderTime: form.reminderTime,
              notes: form.notes,
            );
      if (!mounted) return;

      final next = [...(_supplements ?? const <Supplement>[])];
      if (existing == null) {
        next.add(saved);
      } else {
        final idx = next.indexWhere((s) => s.id == existing.id);
        if (idx >= 0) next[idx] = saved;
      }
      next.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _supplements = next);

      final ok = await _reminders.sync(next);
      if (!mounted) return;
      if (form.reminderTime != null && !ok) {
        _say('Suplemento guardado, pero el móvil no permite programar el aviso');
      } else {
        _say(existing == null ? 'Suplemento añadido' : 'Suplemento actualizado');
      }
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Supplement item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar suplemento'),
        content: Text('¿Seguro que quieres quitar «${item.name}» de tu lista?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      await SupplementService.delete(auth, item.id);
      if (!mounted) return;
      final next = [for (final s in (_supplements ?? const <Supplement>[])) if (s.id != item.id) s];
      setState(() => _supplements = next);
      await _reminders.sync(next);
      if (mounted) _say('Suplemento borrado');
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final supplements = _supplements;

    return ChromeScaffold(
      appBar: AppBar(
        title: const Text('Suplementos'),
        actions: [
          IconButton(
            key: const ValueKey('add-supplement-action'),
            tooltip: 'Añadir suplemento',
            icon: const Icon(Icons.add),
            onPressed: _busy ? null : () => _openForm(),
          ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: StateView.error(message: _error, onRetry: _load),
              ),
            )
          : supplements == null
              ? const Center(child: CircularProgressIndicator())
              : supplements.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: StateView.empty(
                          icon: Icons.medication_outlined,
                          title: 'Aún no tienes suplementos',
                          message: 'Apunta lo que tomas con su dosis y la hora para que te avisemos cada día.',
                          actionLabel: 'Añadir suplemento',
                          onAction: _busy ? null : () => _openForm(),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: supplements.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _SupplementCard(
                          supplement: supplements[index],
                          disabled: _busy,
                          onEdit: () => _openForm(existing: supplements[index]),
                          onDelete: () => _delete(supplements[index]),
                        ),
                      ),
                    ),
    );
  }
}

class _SupplementCard extends StatelessWidget {
  final Supplement supplement;
  final bool disabled;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SupplementCard({
    required this.supplement,
    required this.disabled,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(supplement.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  if (supplement.dose != null || supplement.reminderTime != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (supplement.dose != null)
                          Text(supplement.dose!, style: TextStyle(color: scheme.onSurfaceVariant)),
                        if (supplement.reminderTime != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.notifications_active_outlined, size: 15, color: scheme.primary),
                              const SizedBox(width: 4),
                              Text(
                                supplement.reminderTime!,
                                style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                  if (supplement.notes != null) ...[
                    const SizedBox(height: 6),
                    Text(supplement.notes!, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
            IconButton(
              key: ValueKey('edit-supplement-${supplement.id}'),
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: disabled ? null : onEdit,
            ),
            IconButton(
              key: ValueKey('delete-supplement-${supplement.id}'),
              tooltip: 'Borrar',
              icon: Icon(Icons.delete_outline, size: 20, color: scheme.error),
              onPressed: disabled ? null : onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplementFormResult {
  final String name;
  final String? dose;
  final String? reminderTime;
  final String? notes;

  const _SupplementFormResult({required this.name, this.dose, this.reminderTime, this.notes});
}

class _SupplementDialog extends StatefulWidget {
  final Supplement? existing;

  const _SupplementDialog({this.existing});

  @override
  State<_SupplementDialog> createState() => _SupplementDialogState();
}

class _SupplementDialogState extends State<_SupplementDialog> {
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
    Navigator.of(context).pop(_SupplementFormResult(
      name: name,
      dose: dose.isEmpty ? null : dose,
      reminderTime: timeText.isEmpty ? null : timeText,
      notes: notes.isEmpty ? null : notes,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? 'Editar suplemento' : 'Añadir suplemento'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('supplement-name-input'),
              controller: _nameController,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: 'Nombre',
                hintText: 'Ej. Creatina, Magnesio...',
                errorText: _nameError,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('supplement-dose-input'),
              controller: _doseController,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Dosis (opcional)',
                hintText: 'Ej. 5 g, 1 cápsula',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('supplement-time-input'),
              controller: _timeController,
              decoration: InputDecoration(
                labelText: 'Hora de recordatorio (opcional)',
                hintText: 'HH:MM (ej. 08:30)',
                errorText: _timeError,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Elegir hora',
                  icon: const Icon(Icons.access_time),
                  onPressed: _pickTime,
                ),
              ),
              onChanged: (_) {
                if (_timeError != null) setState(() => _timeError = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('supplement-notes-input'),
              controller: _notesController,
              maxLength: 300,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: 'Ej. En ayunas, con la cena',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          key: const ValueKey('supplement-save-button'),
          onPressed: _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
