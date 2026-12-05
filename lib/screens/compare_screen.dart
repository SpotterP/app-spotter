import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/muscle_comparison.dart';
import '../models/period_muscles.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../theme/app_colors.dart';

// Comparar con una amiga: una gráfica de barras con el volumen de cada músculo, el mío y el suyo,
// en la última semana o en el último mes. Se llega desde Amigos.
class CompareScreen extends StatefulWidget {
  final Friend friend;

  const CompareScreen({super.key, required this.friend});

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  // Los días del periodo: 7 (semana) o 30 (mes, el de siempre)
  int _days = 30;
  MuscleComparison? _data;
  bool _loading = true;
  String? _error;
  // Cada petición sube su número, para ignorar las respuestas que llegan tarde
  int _request = 0;

  @override
  void initState() {
    super.initState();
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

    return Scaffold(
      appBar: AppBar(title: Text('Comparar con ${widget.friend.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // El periodo: la última semana o el último mes
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 7, label: Text('Última semana')),
              ButtonSegment(value: 30, label: Text('Último mes')),
            ],
            selected: {_days},
            onSelectionChanged: (selection) => _changePeriod(selection.first),
          ),
          const SizedBox(height: 16),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (_loading && data == null)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (data != null && data.isEmpty)
            // Sin entrenamientos de ninguna de las dos, un mensaje en vez de la gráfica vacía
            const Text('Ninguna de las dos ha entrenado en este periodo')
          else if (data != null)
            ..._chart(data),
        ],
      ),
    );
  }

  // La leyenda, la gráfica y los números de cada músculo
  List<Widget> _chart(MuscleComparison data) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final meColor = dark ? AppColors.spot : AppColors.lightSpotText;
    final friendColor = dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final textColor = Theme.of(context).colorScheme.onSurface;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return [
      Row(
        children: [
          _legend(meColor, 'Tú'),
          const SizedBox(width: 16),
          _legend(friendColor, data.friendName),
        ],
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 260,
        child: BarChart(
          BarChartData(
            barGroups: [
              for (var i = 0; i < data.muscles.length; i++)
                BarChartGroupData(
                  x: i,
                  barsSpace: 2,
                  barRods: [
                    BarChartRodData(toY: data.muscles[i].me, color: meColor, width: 9),
                    BarChartRodData(toY: data.muscles[i].friend, color: friendColor, width: 9),
                  ],
                ),
            ],
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(drawVerticalLine: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  getTitlesWidget: (value, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(value.round().toString(), style: TextStyle(fontSize: 10, color: muted)),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (value, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(categoryNames[data.muscles[value.toInt()].category] ?? '', style: TextStyle(fontSize: 10, color: textColor)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text('Volumen: repeticiones × peso, en kg', style: TextStyle(fontSize: 12, color: muted)),
      const SizedBox(height: 16),
      // Los mismos números en texto, para leerlos sin tocar la gráfica
      for (final muscle in data.muscles)
        ListTile(
          dense: true,
          title: Text(categoryNames[muscle.category] ?? muscle.category),
          trailing: Text('Tú ${muscle.me.round()} · ${data.friendName} ${muscle.friend.round()}'),
        ),
    ];
  }

  Widget _legend(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 6),
        Text(text),
      ],
    );
  }
}
