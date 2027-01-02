import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/friend.dart';
import '../../models/workout.dart';
import '../../providers/auth_provider.dart';
import '../../services/friend_service.dart';
import '../../services/http_client.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';
import '../state_view.dart';
import '../superset_mark.dart';

// «Sus rutinas» en la ficha de una amiga: (GET /users/me/friends/:friendId/workouts), en solo lectura:
// cada una con sus ejercicios, series y repeticiones, y el botón para copiarla a las mías
// (POST /users/me/friends/:friendId/workouts/:workoutId/copy). La copia la crea el backend a mi nombre
// y, si ya tenía una con ese nombre, viene llamada "Pierna (2)": se enseña tal cual.
class FriendRoutines extends StatefulWidget {
  final Friend friend;

  const FriendRoutines({super.key, required this.friend});

  @override
  State<FriendRoutines> createState() => _FriendRoutinesState();
}

class _FriendRoutinesState extends State<FriendRoutines> {
  // null mientras se cargan las rutinas
  List<Workout>? _workouts;
  String? _error;
  // El id de la rutina que se está copiando: mientras tanto no se puede copiar otra
  String? _copying;
  // La rutina cuya copia ha fallado: el botón Reintentar vuelve a copiarla
  Workout? _failed;
  // La API contesta 404 cuando ya no son amigas o la rutina ya no es suya
  bool _gone = false;
  // La rutina que ya no está disponible al copiarla: se avisa, pero sigue viéndose la lista
  String? _unavailable;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Pide las rutinas de la amiga a la API. `missing` es la rutina cuya copia ha dado 404: si la lista
  // carga, se avisa de que esa rutina ya no está disponible. Si la lista también da 404, ya no son amigas
  Future<void> _load({Workout? missing}) async {
    final auth = context.read<AuthProvider>();

    try {
      final workouts = await FriendService.workouts(auth, widget.friend.id);
      if (!mounted) return;
      setState(() {
        _workouts = workouts;
        _error = null;
        _failed = null;
        _unavailable = missing?.name;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 404) {
        setState(() {
          _gone = true;
          // Ya no son amigas: no se enseña ninguna rutina
          _workouts = null;
          _unavailable = null;
          _error = null;
          _failed = null;
        });
      } else {
        setState(() {
          _error = e.message;
          _failed = null;
        });
      }
    }
  }

  // Copia la rutina a mis rutinas. Si falla, se queda en la pantalla con el error y Reintentar
  Future<void> _copy(Workout workout) async {
    final auth = context.read<AuthProvider>();

    setState(() {
      _copying = workout.id;
      _error = null;
      _unavailable = null;
    });

    try {
      // El nombre que llega es el de la copia: el backend puede haberlo cambiado a "Pierna (2)"
      final copied = await FriendService.copyWorkout(auth, widget.friend.id, workout.id);
      if (!mounted) return;
      setState(() {
        _copying = null;
        _failed = null;
      });
      showNotice(context, '«${copied.name}» copiada a tus rutinas');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 404) {
        // El mismo 404 es "ya no sois amigas" o "esa rutina ya no existe": lo dice la lista.
        // Se suelta la copia siempre, para que no se quede el botón en "Copiando…"
        setState(() {
          _copying = null;
          _failed = null;
        });
        await _load(missing: workout);
      } else {
        setState(() {
          _copying = null;
          _failed = workout;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final workouts = _workouts;
    // Mientras llegan las rutinas no hay nada que enseñar: la rueda de carga
    final loading = workouts == null && _error == null && !_gone;
    final p = context.palette;
    final muted = TextStyle(color: p.inkMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Sus rutinas'),
        if (loading) const Center(child: StateView.loading()),
        if (_gone) Text('No puedes ver las rutinas de ${widget.friend.name} porque ya no está entre tus amigos.', style: muted),
        // La copia dio 404 pero la lista carga: esa rutina ya no está, las demás sí
        if (_unavailable != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('«$_unavailable» ya no está disponible: no se puede copiar.', style: muted),
          ),
        if (_error != null) ...[
          Text(_error!, style: TextStyle(color: p.danger)),
          const SizedBox(height: 8),
          MetalButton(label: 'Reintentar', height: 44, onPressed: _failed == null ? _load : () => _copy(_failed!)),
          const SizedBox(height: 12),
        ],
        // Sin rutinas (y sin una que acabe de desaparecer): un mensaje en vez de una lista vacía
        if (workouts != null && workouts.isEmpty && _error == null && _unavailable == null)
          Text('${widget.friend.name} no tiene ninguna rutina.', style: muted),
        for (final workout in workouts ?? const <Workout>[]) _workoutCard(workout),
      ],
    );
  }

  // Una rutina de la amiga: nombre, ejercicios con sus series y repeticiones, y el botón de copiar
  Widget _workoutCard(Workout workout) {
    final p = context.palette;

    return MetalSurface(
      metal: Metal.plain,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(workout.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.ink)),
          Text(
            workout.exercises.length == 1 ? '1 ejercicio' : '${workout.exercises.length} ejercicios',
            style: TextStyle(fontSize: 14, color: p.inkMuted),
          ),
          if (workout.exercises.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final item in workout.exercises) ...[
              // Los ejercicios de una misma superserie llevan su marca, igual que al editar una rutina
              if (item.supersetGroup != null) SupersetMark(group: item.supersetGroup!),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(item.exercise.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 8),
                    Text('${item.sets} × ${item.reps}', style: TextStyle(color: p.inkMuted)),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 10),
          MetalButton(
            label: _copying == workout.id ? 'Copiando…' : 'Copiar rutina',
            height: 48,
            // Mientras se copia una, no se puede empezar otra
            onPressed: _copying == null ? () => _copy(workout) : null,
          ),
        ],
      ),
    );
  }
}
