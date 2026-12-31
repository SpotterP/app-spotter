import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/muscle_comparison.dart';
import '../models/period_muscles.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../theme/app_colors.dart';
import '../widgets/friend_tile.dart';
import 'friend_profile_screen.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';

// Comparar con una amiga: Tú frente al amigo, selector Semana/Mes, y el volumen por grupo en barras enfrentadas.
// Se llega desde Amigos o desde el perfil de la amiga.
class CompareScreen extends StatefulWidget {
  final Friend friend;

  const CompareScreen({super.key, required this.friend});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  // Los días del periodo: 7 (Semana) o 30 (Mes)
  int _days = 30;
  MuscleComparison? _data;
  bool _loading = true;
  String? _error;
  // Cada petición sube su número, para ignorar las respuestas que llegan tarde
  int _request = 0;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Comparar');
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final request = ++_request;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await FriendService.compare(auth, widget.friend.id, _days);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e is ApiException ? e.message : 'No se ha podido cargar la comparación';
        _loading = false;
      });
    }
  }

  void _changePeriod(int days) {
    if (days == _days) return;
    _days = days;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final meName = context.watch<AuthProvider>().user?.name ?? 'Tú';
    final scheme = Theme.of(context).colorScheme;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Comparar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Cabecera Tú frente a <amigo>
          ChromeCard(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        FriendAvatar(name: meName),
                        const SizedBox(height: 6),
                        const Text('Tú', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Text('frente a', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  Expanded(
                    child: Column(
                      children: [
                        FriendAvatar(name: widget.friend.name),
                        const SizedBox(height: 6),
                        Text(widget.friend.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // El periodo: Semana o Mes
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 7, label: Text('Semana')),
              ButtonSegment(value: 30, label: Text('Mes')),
            ],
            selected: {_days},
            onSelectionChanged: (selection) => _changePeriod(selection.first),
          ),
          const SizedBox(height: 16),
          if (_error != null) Text(_error!, style: TextStyle(color: scheme.error)),
          if (_loading && data == null)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (data != null && data.isEmpty)
            const Text('Ninguna de las dos ha entrenado en este periodo')
          else if (data != null)
            ..._bars(context, data),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => FriendProfileScreen(friend: widget.friend)),
            ),
            child: Text('Ver el perfil de ${widget.friend.name}'),
          ),
        ],
      ),
    );
  }

  // Leyenda y barras enfrentadas por grupo muscular
  List<Widget> _bars(BuildContext context, MuscleComparison data) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final meColor = dark ? AppColors.spot : AppColors.lightSpotText;
    final friendColor = dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final maxVal = data.muscles.fold<double>(1, (m, item) => math.max(m, math.max(item.me, item.friend)));

    return [
      Row(
        children: [
          _legend(meColor, 'Tú'),
          const SizedBox(width: 14),
          _legend(friendColor, data.friendName),
          const Spacer(),
          Text('Volumen en kg', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
        ],
      ),
      const SizedBox(height: 12),
      for (final muscle in data.muscles) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(categoryNames[muscle.category] ?? muscle.category, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '${muscle.me.round()} · ${muscle.friend.round()}',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: (muscle.me / maxVal).clamp(0.0, 1.0),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(color: meColor, borderRadius: const BorderRadius.horizontal(left: Radius.circular(6))),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (muscle.friend / maxVal).clamp(0.0, 1.0),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(color: friendColor, borderRadius: const BorderRadius.horizontal(right: Radius.circular(6))),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _legend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}
