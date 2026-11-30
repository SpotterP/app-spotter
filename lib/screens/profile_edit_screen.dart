import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';

// Pantalla para editar el nombre y el email del usuario (PUT /users/me).
// Los campos salen con los datos de ahora. Si no se cambia nada, se vuelve atrás sin llamar a la API.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: context.read<AuthProvider>().user?.name ?? '');
  late final _emailController = TextEditingController(text: context.read<AuthProvider>().user?.email ?? '');

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // Si algún campo no es válido, no llamamos a la API
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    // Sin cambios no hay nada que guardar
    if (name == auth.user?.name && email == auth.user?.email) {
      navigator.pop();
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final error = await auth.updateProfile(name: name, email: email);

    if (!mounted) return;

    if (error == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Perfil guardado')));
      navigator.pop();
    } else {
      // Por ejemplo, "email ya existe": se queda en la pantalla para corregirlo
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar perfil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
                  // Antes de mirarlo se quitan los espacios de los lados: un nombre de solo espacios no vale
                  validator: FormBuilderValidators.transform(
                    (value) => (value ?? '').trim(),
                    FormBuilderValidators.required(errorText: 'Escribe tu nombre'),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  validator: FormBuilderValidators.transform(
                    (value) => (value ?? '').trim(),
                    FormBuilderValidators.email(errorText: 'Escribe un email válido'),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: const TextStyle(color: AppColors.danger), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
