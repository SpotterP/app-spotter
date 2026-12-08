import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../screens/session_detail_screen.dart';

// Un entrenamiento en una lista: su rutina y su fecha. Al tocarlo se abre el detalle
class SessionTile extends StatelessWidget {
  final TrainingSession session;
  // Nombre de cada rutina por su id
  final Map<String, String> workoutNames;
  // Los entrenamientos cargados, para que el detalle compare con la última vez
  final List<TrainingSession> allSessions;

  const SessionTile(
      {super.key, required this.session, required this.workoutNames, required this.allSessions});

  String get _routineName {
    if (session.workoutId == null) return 'Entrenamiento libre';
    return workoutNames[session.workoutId] ?? 'Rutina borrada';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(_routineName),
        subtitle: Text(formatDate(session.startedAt)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SessionDetailScreen(
              session: session, routineName: _routineName, allSessions: allSessions),
        )),
      ),
    );
  }
}
