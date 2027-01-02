import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/group.dart';
import '../../theme/app_palette.dart';
import '../access_field.dart';
import '../kit/kit.dart';

// Cuántos mensajes se enseñan de golpe
const _page = 30;

// Apartado "Chat": lo último abajo y el campo fijo al pie
class GroupChat extends StatefulWidget {
  const GroupChat({
    super.key,
    required this.messages,
    required this.myId,
    required this.controller,
    required this.error,
    required this.onSend,
    required this.onRefresh,
  });

  final List<GroupMessage> messages;
  final String? myId;
  final TextEditingController controller;
  final String? error;
  final VoidCallback onSend;
  final Future<void> Function() onRefresh;

  @override
  State<GroupChat> createState() => _GroupChatState();
}

class _GroupChatState extends State<GroupChat> {
  final _scroll = ScrollController();

  // Mensajes antiguos que aún no se enseñan
  late int _hidden = widget.messages.length > _page ? widget.messages.length - _page : 0;

  // Si está abajo del todo, sigue abajo cuando llega un mensaje o sale el teclado
  bool _stick = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  @override
  void didUpdateWidget(GroupChat old) {
    super.didUpdateWidget(old);
    // Lo que acabo de mandar se ve siempre
    if (widget.messages.length > old.messages.length && widget.messages.last.author.id == widget.myId) _stick = true;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    if (mounted && _stick && _scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  // Al enseñar los anteriores, la vista se queda en el mismo mensaje
  void _showEarlier() {
    final before = _scroll.position.maxScrollExtent;
    _stick = false;
    setState(() => _hidden = _hidden > _page ? _hidden - _page : 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scroll.jumpTo(_scroll.position.pixels + _scroll.position.maxScrollExtent - before);
    });
  }

  bool _onScroll(Notification notification) {
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _stick = false;
    } else if (notification is ScrollEndNotification) {
      _stick = notification.metrics.extentAfter < 40;
    } else if (notification is ScrollMetricsNotification) {
      _toBottom();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shown = widget.messages.sublist(_hidden.clamp(0, widget.messages.length));

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: NotificationListener<Notification>(
              onNotification: _onScroll,
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  key: const ValueKey('group-chat'),
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight > 12 ? box.maxHeight - 12 : 0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_hidden > 0)
                          Center(
                            child: MetalButton(label: 'Ver anteriores', kind: MetalButtonKind.text, expand: false, height: 44, onPressed: _showEarlier),
                          ),
                        if (widget.messages.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text('Todavía no hay mensajes', textAlign: TextAlign.center, style: TextStyle(color: p.inkMuted)),
                          ),
                        for (final message in shown)
                          _Bubble(key: ValueKey('message-${message.id}'), message: message, mine: message.author.id == widget.myId),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.error != null)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: FormMessage(widget.error!)),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('message-input'),
                    controller: widget.controller,
                    maxLength: 500,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => widget.onSend(),
                    decoration: const InputDecoration(hintText: 'Escribe un mensaje', counterText: ''),
                  ),
                ),
                const SizedBox(width: 6),
                RoundMetalButton(icon: Icons.send_rounded, tooltip: 'Enviar', size: 48, onPressed: widget.onSend),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Lo mío a la derecha en acero; lo de los demás a la izquierda, liso y con su nombre
class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.message, required this.mine});

  final GroupMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final time = DateFormat('HH:mm').format(message.createdAt);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: MetalSurface(
          metal: mine ? Metal.steel : Metal.plain,
          radius: 20,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Column(
            crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!mine) Text(message.author.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.accentText)),
              Text(message.text),
              Text(time, style: TextStyle(fontSize: 12, color: p.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
