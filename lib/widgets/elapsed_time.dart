import 'dart:async';

import 'package:flutter/material.dart';

// El rato que lleva un entrenamiento: "45s", "5min 03s" o "1h 05min"
String formatElapsed(Duration time) {
  final seconds = time.isNegative ? 0 : time.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');

  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) return '${seconds ~/ 60}min ${two(seconds % 60)}s';
  return '${seconds ~/ 3600}h ${two(seconds % 3600 ~/ 60)}min';
}

// El tiempo pasado desde una hora, al día cada segundo
class ElapsedTime extends StatefulWidget {
  final DateTime since;
  final TextStyle? style;

  const ElapsedTime({super.key, required this.since, this.style});

  @override
  State<ElapsedTime> createState() => _ElapsedTimeState();
}

class _ElapsedTimeState extends State<ElapsedTime> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(formatElapsed(DateTime.now().difference(widget.since)), style: widget.style);
}
