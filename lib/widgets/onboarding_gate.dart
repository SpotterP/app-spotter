import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/onboarding_screen.dart';
import '../services/onboarding_store.dart';
import '../services/workout_service.dart';

// Envuelve la pantalla principal y muestra el tutorial dinámico de bienvenida cuando una
// cuenta nueva entra por primera vez (sin haberlo completado ni omitido y sin rutinas aún).
class OnboardingGate extends StatefulWidget {
  final Widget child;

  const OnboardingGate({super.key, required this.child});

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  String? _checkedUserId;
  bool _showOnboarding = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthProvider>().user?.id;
    if (userId != null && userId != _checkedUserId) {
      _checkedUserId = userId;
      _check(userId);
    }
  }

  Future<void> _check(String userId) async {
    final alreadyDone = await OnboardingStore.isDone(userId);
    if (!mounted || _checkedUserId != userId) return;
    if (alreadyDone) {
      setState(() => _showOnboarding = false);
      return;
    }

    // Si la cuenta ya tiene rutinas creadas (cuenta existente), no le interrumpimos con el tutorial inicial
    try {
      final auth = context.read<AuthProvider>();
      final workouts = await WorkoutService.myWorkouts(auth);
      if (!mounted || _checkedUserId != userId) return;

      if (workouts.isNotEmpty) {
        await OnboardingStore.markDone(userId);
        if (mounted && _checkedUserId == userId) setState(() => _showOnboarding = false);
      } else {
        setState(() => _showOnboarding = true);
      }
    } catch (_) {
      // Si falla la red al arrancar, no bloqueamos el acceso a la app
      if (mounted && _checkedUserId == userId) setState(() => _showOnboarding = false);
    }
  }

  Future<void> _complete() async {
    final userId = _checkedUserId;
    if (userId != null) {
      await OnboardingStore.markDone(userId);
    }
    if (mounted) setState(() => _showOnboarding = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_showOnboarding) {
      return OnboardingScreen(onFinish: _complete);
    }
    return widget.child;
  }
}
