import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/supplement.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/supplement_reminder_notifier.dart';
import '../services/supplement_service.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/state_view.dart';
import '../widgets/supplements/supplement_sheet.dart';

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

  static void _sort(List<Supplement> list) => list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    try {
      final list = await SupplementService.list(auth);
      if (!mounted) return;
      _sort(list);
      setState(() {
        _supplements = list;
        _error = null;
      });
      await _reminders.sync(list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _say(String text, {IconData icon = Icons.check_rounded}) => showNotice(context, text, icon: icon);

  void _fail(String text) => _say(text, icon: Icons.error_outline_rounded);

  Future<void> _openForm({Supplement? existing}) async {
    final form = await showKitSheet<SupplementResult>(
      context,
      title: existing == null ? 'Añadir suplemento' : 'Editar suplemento',
      builder: (_) => SupplementSheet(existing: existing),
    );
    if (form == null || !mounted) return;
    if (form.delete) {
      await _delete(existing!);
      return;
    }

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
      _sort(next);
      setState(() => _supplements = next);

      final ok = await _reminders.sync(next);
      if (!mounted) return;
      if (form.reminderTime != null && !ok) {
        _fail('Suplemento guardado, pero el móvil no permite programar el aviso');
      } else {
        _say(existing == null ? 'Suplemento añadido' : 'Suplemento actualizado');
      }
    } on ApiException catch (e) {
      if (mounted) _fail(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Se borra al momento, sin preguntar: el aviso deja deshacerlo
  Future<void> _delete(Supplement item) async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _supplements = [for (final s in _supplements!) if (s.id != item.id) s]);
    final deleted = SupplementService.delete(auth, item.id);
    showNotice(context, 'Suplemento borrado', onUndo: () => _restore(auth, messenger, item, deleted));

    try {
      await deleted;
      await _reminders.sync(_supplements!);
    } on ApiException catch (e) {
      if (!mounted) return;
      final next = [..._supplements!, item];
      _sort(next);
      setState(() => _supplements = next);
      _fail(e.message);
    }
  }

  // "Deshacer" lo vuelve a crear con los mismos datos. Puede pulsarse cuando ya se ha salido de la pantalla
  Future<void> _restore(AuthProvider auth, ScaffoldMessengerState messenger, Supplement item, Future<void> deleted) async {
    try {
      await deleted;
    } on ApiException {
      return; // No se llegó a borrar: ya ha vuelto a la lista
    }

    try {
      final saved = await SupplementService.create(
        auth,
        name: item.name,
        dose: item.dose,
        reminderTime: item.reminderTime,
        notes: item.notes,
      );
      final next = mounted ? [..._supplements!, saved] : await SupplementService.list(auth);
      _sort(next);
      if (mounted) setState(() => _supplements = next);
      final ok = await _reminders.sync(next);
      if (mounted && item.reminderTime != null && !ok) {
        _fail('Suplemento recuperado, pero el móvil no permite programar el aviso');
      }
    } on ApiException catch (e) {
      if (mounted) {
        _fail(e.message);
      } else {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final supplements = _supplements;

    return ChromeScaffold(
      appBar: AppBar(title: Text('SUPLEMENTOS', semanticsLabel: 'Suplementos', style: displayStyle(context, size: 24))),
      body: _error != null
          ? Center(child: SingleChildScrollView(child: StateView.error(message: _error, onRetry: _load)))
          : supplements == null
              ? const Center(child: StateView.loading())
              : supplements.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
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
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
                        children: [
                          for (var i = 0; i < supplements.length; i++) _row(supplements[i], i),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
                            child: Text(
                              'Toca uno para cambiarlo o deslízalo a la izquierda para borrarlo.',
                              style: TextStyle(fontSize: 13, color: context.palette.inkMuted),
                            ),
                          ),
                          MetalButton(
                            key: const ValueKey('add-supplement-action'),
                            label: 'Añadir suplemento',
                            icon: Icons.add,
                            onPressed: _busy ? null : () => _openForm(),
                          ),
                        ],
                      ),
                    ),
    );
  }

  Widget _row(Supplement item, int index) {
    // "09:00" se lee como "a las 9:00" y "01:30" como "a la 1:30"
    final time = item.reminderTime?.replaceFirst(RegExp('^0'), '');
    var first = [item.dose, if (time != null) '${time.startsWith('1:') ? 'a la' : 'a las'} $time'].nonNulls.join(', ');
    if (first.isNotEmpty) first = '${first[0].toUpperCase()}${first.substring(1)}';
    final subtitle = [if (first.isNotEmpty) first, item.notes].nonNulls.join('\n');

    return SwipeToDelete(
      key: ValueKey('delete-supplement-${item.id}'),
      enabled: !_busy,
      peek: index == 0,
      radius: 18,
      onDelete: () => _delete(item),
      child: KitRow(
        key: ValueKey('edit-supplement-${item.id}'),
        title: item.name,
        subtitle: subtitle.isEmpty ? null : subtitle,
        trailing: const Icon(Icons.chevron_right),
        last: index == _supplements!.length - 1,
        onTap: _busy ? null : () => _openForm(existing: item),
      ),
    );
  }
}
