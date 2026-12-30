import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/usage_provider.dart';

// Envuelve la pantalla principal y pregunta, una sola vez, si se quieren compartir los datos de uso.
// Si se cierra sin contestar no se comparte nada, y se vuelve a preguntar al abrir la app otro día.
class UsageQuestion extends StatefulWidget {
  final Widget child;

  const UsageQuestion({super.key, required this.child});

  @override
  State<UsageQuestion> createState() => _UsageQuestionState();
}

class _UsageQuestionState extends State<UsageQuestion> {
  // Para no abrir la pregunta dos veces
  bool _asked = false;

  Future<void> _ask() async {
    final usage = context.read<UsageProvider>();
    final share = await showDialog<bool>(context: context, builder: (_) => const _QuestionDialog());
    if (share != null) await usage.setShare(share);
  }

  @override
  Widget build(BuildContext context) {
    final usage = context.watch<UsageProvider>();

    if (!usage.loading && !usage.answered && !_asked) {
      _asked = true;
      // Un diálogo no se puede abrir mientras se pinta: se abre justo después
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ask();
      });
    }

    return widget.child;
  }
}

class _QuestionDialog extends StatelessWidget {
  const _QuestionDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Nos ayudas a mejorar Spotter?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Si quieres, puedes compartir cómo usas la app: qué pantallas abres, si terminas los '
              'entrenamientos y qué ejercicios buscas y no encuentras. Así sabemos qué mejorar.',
            ),
            const SizedBox(height: 12),
            const Text(
              'No se comparten tu nombre, tu correo, tu peso, tus comidas ni tus datos de salud. '
              'Puedes cambiarlo cuando quieras en Perfil.',
            ),
            const SizedBox(height: 20),
            // Los dos botones son iguales a propósito: decir que no es tan fácil como decir que sí
            OutlinedButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Sí, compartir')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('No, gracias')),
          ],
        ),
      ),
    );
  }
}
