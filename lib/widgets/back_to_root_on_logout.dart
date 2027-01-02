import 'package:flutter/material.dart';

// Cuando la sesión se cierra, quita las pantallas que haya abiertas encima de la raíz para que se
// vea el login. Hace falta porque la sesión puede caducar en cualquier pantalla (app-spotter#347)
class BackToRootOnLogout extends StatefulWidget {
  final bool loggedIn;
  final Widget child;

  const BackToRootOnLogout({super.key, required this.loggedIn, required this.child});

  @override
  State<BackToRootOnLogout> createState() => _BackToRootOnLogoutState();
}

class _BackToRootOnLogoutState extends State<BackToRootOnLogout> {
  @override
  void didUpdateWidget(BackToRootOnLogout old) {
    super.didUpdateWidget(old);
    if (!old.loggedIn || widget.loggedIn) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
