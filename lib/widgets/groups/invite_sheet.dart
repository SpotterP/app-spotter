import 'package:flutter/material.dart';

import '../access_field.dart';
import '../kit/kit.dart';

// La hoja para invitar a alguien por su @usuario. Solo se cierra si la invitación sale
class InviteSheet extends StatefulWidget {
  const InviteSheet({super.key, required this.onInvite});

  // Devuelve el motivo si no se ha podido invitar, o null si ha ido bien
  final Future<String?> Function(String username) onInvite;

  @override
  State<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<InviteSheet> {
  final _controller = TextEditingController();

  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final username = _controller.text.trim().replaceFirst('@', '').toLowerCase();
    if (username.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    final error = await widget.onInvite(username);
    if (!mounted) return;

    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _sending = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AccessField(
          key: const ValueKey('invite-username'),
          label: 'Nombre de usuario',
          prefixText: '@',
          controller: _controller,
          autocorrect: false,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _send(),
        ),
        if (_error != null) ...[const SizedBox(height: 16), FormMessage(_error!)],
        const SizedBox(height: 20),
        MetalButton(label: 'Enviar invitación', kind: MetalButtonKind.gold, busy: _sending, onPressed: _send),
      ],
    );
  }
}
