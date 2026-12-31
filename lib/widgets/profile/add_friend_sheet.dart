import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/friend_service.dart';
import '../../services/http_client.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// «Añadir a alguien» por su nombre de usuario. Devuelve true si se ha enviado la solicitud
Future<bool> showAddFriendSheet(BuildContext context) async {
  final sent = await showKitSheet<bool>(context, title: 'Añadir a alguien', builder: (_) => const AddFriendForm());
  return sent ?? false;
}

class AddFriendForm extends StatefulWidget {
  const AddFriendForm({super.key});

  @override
  State<AddFriendForm> createState() => _AddFriendFormState();
}

class _AddFriendFormState extends State<AddFriendForm> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // La @ se puede escribir o no
    final username = _controller.text.trim().replaceFirst('@', '').toLowerCase();
    if (username.isEmpty || _sending) return;

    final auth = context.read<AuthProvider>();
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await FriendService.sendRequest(auth, username);
      if (!mounted) return;
      showNotice(context, 'Solicitud enviada a @$username');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is ApiException && e.status == 404
            ? 'No hay nadie con el nombre de usuario @$username'
            : e is ApiException
                ? e.message
                : 'No se ha podido enviar la solicitud';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Escribe su nombre de usuario.', style: TextStyle(color: p.inkMuted)),
        const SizedBox(height: 14),
        TextField(
          controller: _controller,
          autocorrect: false,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
            hintText: 'Por ejemplo, aina.fit',
            prefixText: '@',
            filled: true,
            fillColor: p.bg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: p.border)),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: p.danger)),
        ],
        const SizedBox(height: 14),
        MetalButton(label: 'Enviar solicitud', kind: MetalButtonKind.gold, busy: _sending, onPressed: _send),
      ],
    );
  }
}
