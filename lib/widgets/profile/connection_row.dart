import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Una conexión del Perfil: su estado, el interruptor y, si ha fallado, el error con «Reintentar»
class ConnectionRow extends StatelessWidget {
  const ConnectionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.status,
    this.connected,
    this.onChanged,
    this.notice,
    this.noticeIsError = true,
    this.onRetry,
    this.children = const [],
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String status;
  // Null si ahora no se puede conectar ni desconectar: no sale interruptor
  final bool? connected;
  // Null mientras se está conectando o desconectando
  final ValueChanged<bool>? onChanged;
  final String? notice;
  final bool noticeIsError;
  final VoidCallback? onRetry;
  // Lo que se puede hacer con la cuenta conectada
  final List<Widget> children;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final extra = [
      ...children,
      if (notice != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Text(notice!, style: TextStyle(color: noticeIsError ? p.danger : p.inkMuted)),
        ),
      if (onRetry != null) MetalButton(label: 'Reintentar', icon: Icons.refresh, height: 44, onPressed: onRetry),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: KitRow(
            leading: Icon(icon),
            title: title,
            subtitle: status,
            trailing: connected == null ? null : Switch(value: connected!, onChanged: onChanged),
            last: last || extra.isNotEmpty,
          ),
        ),
        ...extra,
      ],
    );
  }
}
