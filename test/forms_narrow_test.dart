// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/change_password_screen.dart';
import 'package:app_spotter/screens/delete_account_screen.dart';
import 'package:app_spotter/screens/forgot_password_screen.dart';
import 'package:app_spotter/screens/login_screen.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/screens/register_screen.dart';
import 'package:app_spotter/screens/reset_password_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/usage_question.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Los formularios en un móvil estrecho y con la letra grande: nada se sale
void main() {
  final screens = <String, Widget>{
    'entrar': const LoginScreen(),
    'crear cuenta': const RegisterScreen(),
    'recuperar contraseña': const ForgotPasswordScreen(),
    'contraseña nueva': const ResetPasswordScreen(),
    'editar perfil': const ProfileEditScreen(),
    'cambiar contraseña': const ChangePasswordScreen(),
    'borrar la cuenta': const DeleteAccountScreen(),
    'la pregunta de uso': const UsageQuestion(child: Scaffold()),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name cabe a 320 px con letra al 130 %', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => null);
      auth.user = User(id: 'u1', name: 'Marta Soler', email: 'marta@example.com', role: 'USER');
      auth.token = 't';

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => UsageProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
