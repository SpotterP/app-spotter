// Saca el código de recuperar la contraseña de lo que el usuario ha pegado. En el correo hay un enlace
// (https://.../restablecer?token=CODIGO) y el código suelto: sirve pegar cualquiera de los dos, y se
// quitan los espacios y saltos de línea que se cuelan al copiar.
String extractResetToken(String pasted) {
  final text = pasted.trim();
  final fromLink = RegExp(r'[?&]token=([0-9a-fA-F]+)').firstMatch(text);

  return fromLink != null ? fromLink.group(1)! : text.replaceAll(RegExp(r'\s'), '');
}
